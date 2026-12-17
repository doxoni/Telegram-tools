import Foundation

extension ReportRunner {
    func previewFolder(client: TDLibClient, accountId: Int, rules: FolderRules) {
        guard !isRunning, accountId != 0, rules.validName else { return }
        folderDraft = nil
        isRunning = true
        isPaused = false
        worker = Task {
            defer { isRunning = false; isPaused = false }
            do {
                var found: [Int: ExportChat] = [:]
                let now = Date()
                for list in ["chatListMain", "chatListArchive"] {
                    while true {
                        do { _ = try await call(client, ["@type": "loadChats", "chat_list": ["@type": list], "limit": 100]) }
                        catch let error as TDError where error.code == 404 { break }
                    }
                    let response = try await call(client, ["@type": "getChats", "chat_list": ["@type": list], "limit": 10000])
                    let ids = response["chat_ids"] as? [NSNumber] ?? []
                    guard ids.count < 10000 else {
                        throw TDError(code: 400, message: "Список слишком большой: полный предпросмотр недоступен.")
                    }
                    for number in ids {
                        let id = number.intValue
                        let chat = try await call(client, ["@type": "getChat", "chat_id": id])
                        let type = chat["type"] as? [String: Any] ?? [:]
                        let raw = type["@type"] as? String ?? ""
                        var kind = ""
                        switch raw {
                        case "chatTypePrivate", "chatTypeSecret": kind = "private"
                        case "chatTypeBasicGroup": kind = "group"
                        case "chatTypeSupergroup": kind = (type["is_channel"] as? Bool == true) ? "channel" : "group"
                        default: continue
                        }
                        let title = chat["title"] as? String ?? String(id)
                        let lastDate = ((chat["last_message"] as? [String: Any])?["date"] as? NSNumber)?.intValue ?? 0
                        if rules.matches(title: title, type: kind, lastDate: lastDate, now: now) {
                            found[id] = ExportChat(id: id, title: title)
                        }
                    }
                }
                try await checkpoint()
                folderDraft = FolderDraft(rules: rules, accountId: accountId,
                    chats: found.values.sorted { $0.title.localizedCompare($1.title) == .orderedAscending }, createdAt: now)
                append("Предпросмотр готов: \(found.count) чатов. Папка пока не создана.")
            } catch is CancellationError { append("Предпросмотр отменён.") }
            catch let error as TDError { append(error.message) }
            catch { append(error.localizedDescription) }
        }
    }

    func createPreviewedFolder(client: TDLibClient, accountId: Int, rules: FolderRules) {
        guard !isRunning, let draft = folderDraft,
              draft.accountId == accountId, draft.rules == rules, !draft.chats.isEmpty else { return }
        // Consume the reviewed snapshot before any await. Never replay a mutation on timeout.
        folderDraft = nil
        isRunning = true
        isPaused = false
        worker = Task {
            defer { isRunning = false; isPaused = false }
            do {
                let option = try await call(client, ["@type": "getOption", "name": "chat_folder_chosen_chat_count_max"])
                let limit = (option["value"] as? NSNumber)?.intValue ?? Int(option["value"] as? String ?? "") ?? 0
                guard limit > 0 else {
                    throw TDError(code: 400, message: "Не удалось получить лимит папки. Обнови предпросмотр.")
                }
                guard draft.chats.count <= limit else {
                    throw TDError(code: 400, message: "В папке максимум \(limit) чатов. Сузь правила и заново открой предпросмотр.")
                }
                try await checkpoint()
                let folder: [String: Any] = [
                    "@type": "chatFolder",
                    "name": ["@type": "chatFolderName", "text": ["@type": "formattedText",
                        "text": rules.name.trimmingCharacters(in: .whitespacesAndNewlines), "entities": []],
                        "animate_custom_emoji": false],
                    "icon": ["@type": "chatFolderIcon", "name": "Custom"],
                    "color_id": -1, "is_shareable": false,
                    "pinned_chat_ids": [], "included_chat_ids": draft.chats.map(\.id), "excluded_chat_ids": [],
                    "exclude_muted": false, "exclude_read": false, "exclude_archived": false,
                    "include_contacts": false, "include_non_contacts": false, "include_bots": false,
                    "include_groups": false, "include_channels": false
                ]
                // Exactly one request: unlike read operations this must not auto-retry.
                let _: [String: Any] = try await withCheckedThrowingContinuation { continuation in
                    client.send(["@type": "createChatFolder", "folder": folder]) { continuation.resume(with: $0) }
                }
                append("Папка создана: \(draft.chats.count) чатов из предпросмотра.")
            } catch let error as TDError where error.code == 408 {
                append("Ответ не получен. Проверь папки в Telegram перед повтором: создание могло завершиться.")
            } catch let error as TDError { append(error.message) }
            catch { append(error.localizedDescription) }
        }
    }
}
