import Foundation
import SwiftUI

struct ExportChat: Identifiable {
    let id: Int
    let title: String
}

@MainActor
final class ReportRunner: ObservableObject {
    enum Speed { case normal
        var pauseNs: UInt64 { 300_000_000 }
    }
    @Published var isRunning = false
    @Published var isPaused = false
    @Published var log = ""
    @Published var folderDraft: FolderDraft?
    @Published var yearReport: [String]?
    @Published var chats: [ExportChat] = []
    @Published var exportURL: URL?
    @Published var exportedCount = 0
    var worker: Task<Void, Never>?
    var pauseNs: UInt64 = Speed.normal.pauseNs

    func append(_ text: String) {
        log = (log + text + "\n").split(separator: "\n").suffix(100).joined(separator: "\n")
    }
    func stop() { isPaused = false; worker?.cancel() }
    func checkpoint() async throws {
        try Task.checkCancellation()
        while isPaused {
            try await Task.sleep(nanoseconds: 200_000_000)
            try Task.checkCancellation()
        }
    }
    func call(_ client: TDLibClient, _ request: [String: Any]) async throws -> [String: Any] {
        for attempt in 0...5 {
            try await checkpoint()
            do {
                let value: [String: Any] = try await withCheckedThrowingContinuation { continuation in
                    client.send(request) { continuation.resume(with: $0) }
                }
                try await Task.sleep(nanoseconds: pauseNs)
                return value
            } catch let error as TDError where error.code == 429 && attempt < 5 {
                let seconds = Int(error.message.split(whereSeparator: { !$0.isNumber }).last ?? "") ?? 60
                append("Ограничение Telegram: ожидание \(seconds) с.")
                try await Task.sleep(nanoseconds: UInt64(max(1, min(seconds, 86400))) * 1_000_000_000)
            }
        }
        throw TDError(code: 429, message: "Повторите позже")
    }
    func loadChats(client: TDLibClient) {
        guard !isRunning else { return }
        isRunning = true
        isPaused = false
        worker = Task {
            defer { isRunning = false; isPaused = false }
            do {
                var found: [Int: ExportChat] = [:]
                for list in ["chatListMain", "chatListArchive"] {
                    while true {
                        do {
                            _ = try await call(client, ["@type": "loadChats", "chat_list": ["@type": list], "limit": 100])
                        } catch let e as TDError where e.code == 404 { break }
                    }
                    let result = try await call(client, ["@type": "getChats", "chat_list": ["@type": list], "limit": 10000])
                    for number in result["chat_ids"] as? [NSNumber] ?? [] {
                        let id = number.intValue
                        let chat = try await call(client, ["@type": "getChat", "chat_id": id])
                        found[id] = ExportChat(id: id, title: chat["title"] as? String ?? String(id))
                    }
                }
                chats = found.values.sorted { $0.title.localizedCompare($1.title) == .orderedAscending }
                append("Загружено чатов: \(chats.count)")
            } catch { report(error) }
        }
    }
    private func report(_ error: Error) {
        if error is CancellationError { append("Остановлено. Незавершённый экспорт не сохраняется.") }
        else if let e = error as? TDError { append("Ошибка \(e.code): \(e.message)") }
        else { append("Ошибка: \(error.localizedDescription)") }
    }
    func export(client: TDLibClient, chat: ExportChat, accountId: Int) {
        guard !isRunning else { return }
        isRunning = true
        isPaused = false
        exportedCount = 0
        exportURL = nil
        worker = Task {
            defer { isRunning = false; isPaused = false }
            do { try await writeExport(client: client, chat: chat, accountId: accountId) }
            catch { report(error) }
        }
    }
    private func writeExport(client: TDLibClient, chat: ExportChat, accountId: Int) async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("TelegramToolsExports")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let destination = directory.appendingPathComponent("chat-\(chat.id)-\(UUID().uuidString).json")
        let partial = destination.appendingPathExtension("partial")
        guard FileManager.default.createFile(atPath: partial.path, contents: nil,
                                             attributes: [.protectionKey: FileProtectionType.complete]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        let handle = try FileHandle(forWritingTo: partial)
        defer {
            try? handle.close()
            try? FileManager.default.removeItem(at: partial)
        }
        func write(_ text: String) throws { try handle.write(contentsOf: Data(text.utf8)) }
        let metadata: [String: Any] = [
            "format": "telegram-tools", "schema_version": 1,
            "exported_at": ISO8601DateFormatter().string(from: Date()),
            "account_id": String(accountId), "chat_id": String(chat.id),
            "chat_title": chat.title, "order": "newest_first",
            "media_files_included": false
        ]
        var header = String(decoding: try JSONSerialization.data(withJSONObject: metadata, options: [.sortedKeys]), as: UTF8.self)
        header.removeLast()
        try write(header + ",\"messages\":[\n")
        var cursor = 0
        var previous = Int.max
        var first = true
        while true {
            let response = try await call(client, ["@type": "getChatHistory", "chat_id": chat.id,
                "from_message_id": cursor, "offset": 0, "limit": 100, "only_local": false])
            let batch = response["messages"] as? [[String: Any]] ?? []
            if batch.isEmpty { break }
            for message in batch {
                try await checkpoint()
                guard let id = (message["id"] as? NSNumber)?.intValue, id < previous else { continue }
                previous = id
                var row: [String: Any] = [
                    "id": String(id),
                    "date_unix": message["date"] ?? NSNull(),
                    "is_outgoing": message["is_outgoing"] ?? false,
                    "sender": message["sender_id"] ?? NSNull(),
                    "reply_to": message["reply_to"] ?? NSNull(),
                    "content": message["content"] ?? NSNull(),
                    "edit_date_unix": message["edit_date"] ?? NSNull()
                ]
                let content = message["content"] as? [String: Any] ?? [:]
                let formatted = (content["text"] ?? content["caption"]) as? [String: Any]
                row["text"] = formatted?["text"] as? String ?? ""
                let data = try JSONSerialization.data(withJSONObject: row, options: [.sortedKeys])
                if !first { try write(",\n") }
                try handle.write(contentsOf: data)
                first = false
                exportedCount += 1
            }
            let next = (batch.last?["id"] as? NSNumber)?.intValue ?? 0
            if next == 0 || next == cursor { break }
            cursor = next
        }
        try await checkpoint()
        try write("\n],\"message_count\":\(exportedCount),\"complete\":true}\n")
        try handle.synchronize()
        try handle.close()
        try FileManager.default.moveItem(at: partial, to: destination)
        exportURL = destination
        append("Сохранено сообщений: \(exportedCount). Нажми «Сохранить JSON» и выбери «Сохранить в Файлы».")
    }
}
