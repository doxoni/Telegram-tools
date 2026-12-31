import Foundation
import SwiftUI

@MainActor
final class BotCleanupService: ObservableObject {
    @Published var bots: [CleanupBot] = []
    @Published var isRunning = false
    @Published var status = ""
    @Published var errorMessage = ""
    @Published var outcomes: [Int: String] = [:]
    @Published var processed = Set<Int>()
    @Published var completedQueries = 0
    @Published var totalQueries = 0
    private let auth: AuthViewModel
    private var worker: Task<Void, Never>?
    private var operationID = UUID()
    private var scannedAccount: String?

    init(auth: AuthViewModel) { self.auth = auth }

    func stop() {
        worker?.cancel()
        operationID = UUID()
        isRunning = false
        status = "Остановлено. Уже выполненные блокировки сохраняются."
    }

    func reset() {
        stop()
        bots = []
        processed = []
        outcomes = [:]
        scannedAccount = nil
        errorMessage = ""
        status = ""
        completedQueries = 0
        totalQueries = 0
    }

    private func check(_ client: TDLibClient, token: UUID) throws {
        try Task.checkCancellation()
        guard operationID == token, auth.client === client, auth.step == .ready else {
            throw CancellationError()
        }
    }

    private func request(_ client: TDLibClient, _ body: [String: Any], token: UUID) async throws -> [String: Any] {
        try check(client, token: token)
        let result: [String: Any] = try await withCheckedThrowingContinuation { continuation in
            client.send(body) { continuation.resume(with: $0) }
        }
        try check(client, token: token)
        // Sequential requests; stop on flood limits rather than retrying in a loop.
        try await Task.sleep(nanoseconds: 400_000_000)
        try check(client, token: token)
        return result
    }

    func scan(alphabets: Set<String>, includePublic: Bool) {
        guard !isRunning, let client = auth.client, auth.step == .ready else { return }
        let queries = BotSearchAlphabet.queries(for: alphabets)
        guard !queries.isEmpty else { errorMessage = "Выбери хотя бы один алфавит."; return }
        reset()
        scannedAccount = auth.activeId
        let token = operationID
        isRunning = true
        let methods = includePublic ? ["searchChats", "searchChatsOnServer", "searchPublicChats"] : ["searchChats", "searchChatsOnServer"]
        totalQueries = queries.count * methods.count
        worker = Task {
            defer { if operationID == token { isRunning = false } }
            var seen = Set<Int>()
            var skipped = 0
            do {
                for query in queries {
                    for method in methods {
                        status = "Поиск «\(query)»: \(completedQueries + 1) из \(totalQueries)"
                        var body: [String: Any] = ["@type": method, "query": query]
                        if method != "searchPublicChats" { body["limit"] = 100 }
                        let response: [String: Any]
                        do {
                            response = try await request(client, body, token: token)
                        } catch let e as TDError where e.code == 400 {
                            skipped += 1
                            completedQueries += 1
                            continue
                        }
                        for number in response["chat_ids"] as? [NSNumber] ?? [] {
                            let id = number.intValue
                            guard seen.insert(id).inserted else { continue }
                            let chat = try await request(client, ["@type": "getChat", "chat_id": id], token: token)
                            guard let type = chat["type"] as? [String: Any],
                                  type["@type"] as? String == "chatTypePrivate",
                                  let userID = (type["user_id"] as? NSNumber)?.intValue else { continue }
                            let user = try await request(client, ["@type": "getUser", "user_id": userID], token: token)
                            if let bot = CleanupBot.parse(chat: chat, user: user,
                                source: method == "searchPublicChats" ? "Глобальный поиск" : "Поиск аккаунта") {
                                bots.append(bot)
                            }
                        }
                        completedQueries += 1
                    }
                }
                bots.sort { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
                status = "Найдено ботов: \(bots.count). Поиск завершён."
                if skipped > 0 { status += " Telegram отклонил запросов: \(skipped)." }
            } catch { report(error, token: token) }
        }
    }

    func block(ids: Set<Int>, deleteChats: Bool) {
        guard !isRunning, auth.step == .ready, let client = auth.client,
              scannedAccount == auth.activeId else { return }
        let selected = bots.filter { ids.contains($0.id) && !processed.contains($0.id) }
        guard !selected.isEmpty else { return }
        let token = operationID
        isRunning = true
        errorMessage = ""
        worker = Task {
            defer { if operationID == token { isRunning = false } }
            var blocked = 0
            var deleted = 0
            do {
                for bot in selected {
                    status = "Обработка: \(blocked + 1) из \(selected.count)"
                    // Revalidate the chat and bot immediately before mutation.
                    let chat = try await request(client, ["@type": "getChat", "chat_id": bot.id], token: token)
                    let user = try await request(client, ["@type": "getUser", "user_id": bot.userID], token: token)
                    let alreadyBlocked = (chat["block_list"] as? [String: Any])?["@type"] as? String == "blockListMain"
                    var validationChat = chat
                    validationChat.removeValue(forKey: "block_list")
                    guard let checked = CleanupBot.parse(chat: validationChat, user: user, source: bot.source),
                          checked.userID == bot.userID else {
                        outcomes[bot.id] = "Пропущен: это больше не чат с ботом."
                        continue
                    }
                    if !alreadyBlocked {
                        _ = try await request(client, BotCleanupRequests.block(userID: bot.userID), token: token)
                    }
                    blocked += 1
                    outcomes[bot.id] = "Заблокирован"
                    processed.insert(bot.id)
                    if deleteChats {
                        do {
                            _ = try await request(client, BotCleanupRequests.deleteHistory(chatID: bot.id), token: token)
                            deleted += 1
                            outcomes[bot.id] = "Заблокирован, переписка удалена у тебя"
                        } catch {
                            outcomes[bot.id] = "Заблокирован; удалить переписку не удалось."
                            throw error
                        }
                    }
                }
                status = "Заблокировано: \(blocked). Удалено переписок: \(deleted)."
            } catch { report(error, token: token) }
        }
    }

    private func report(_ error: Error, token: UUID) {
        guard operationID == token else { return }
        if error is CancellationError { status = "Остановлено."; return }
        if let e = error as? TDError {
            errorMessage = e.code == 429
                ? "Telegram ограничил частоту запросов: \(e.message). Остановлено, повтори позже."
                : "Telegram: \(e.message) (\(e.code)). Незавершённая операция остановлена."
        } else { errorMessage = error.localizedDescription }
        status = "Операция остановлена. Список и результаты частичной обработки сохранены."
    }
}
