import Foundation

enum BotSearchAlphabet: String, CaseIterable, Identifiable {
    case latin, russian, ukrainian, arabic, persian
    var id: String { rawValue }
    var title: String {
        switch self {
        case .latin: return "Латиница"
        case .russian: return "Русский"
        case .ukrainian: return "Украинский"
        case .arabic: return "Арабский"
        case .persian: return "Персидский"
        }
    }
    var letters: String {
        switch self {
        case .latin: return "abcdefghijklmnopqrstuvwxyz"
        case .russian: return "абвгдеёжзийклмнопрстуфхцчшщъыьэюя"
        case .ukrainian: return "абвгґдеєжзиіїйклмнопрстуфхцчшщьюя"
        case .arabic: return "ابتثجحخدذرزسشصضطظعغفقكلمنهويءأإآؤئىة"
        case .persian: return "ابپتثجچحخدذرزژسشصضطظعغفقکگلمنوهی"
        }
    }
    static func queries(for selected: Set<String>) -> [String] {
        var seen = Set<String>()
        return allCases.filter { selected.contains($0.rawValue) }
            .flatMap { $0.letters.map(String.init) }
            .filter { seen.insert($0).inserted }
    }
}

struct CleanupBot: Identifiable {
    let id: Int
    let userID: Int
    let title: String
    let username: String
    let preview: String
    let source: String

    static func parse(chat: [String: Any], user: [String: Any], source: String) -> CleanupBot? {
        guard let chatID = (chat["id"] as? NSNumber)?.intValue,
              let type = chat["type"] as? [String: Any],
              type["@type"] as? String == "chatTypePrivate",
              let userID = (type["user_id"] as? NSNumber)?.intValue,
              (user["id"] as? NSNumber)?.intValue == userID,
              (user["type"] as? [String: Any])?["@type"] as? String == "userTypeBot",
              userID > 0 else { return nil }
        let block = chat["block_list"] as? [String: Any]
        guard block?["@type"] as? String != "blockListMain" else { return nil }
        let usernames = user["usernames"] as? [String: Any] ?? [:]
        let username = (usernames["active_usernames"] as? [String])?.first ?? ""
        let last = chat["last_message"] as? [String: Any] ?? [:]
        let content = last["content"] as? [String: Any] ?? [:]
        let text = (content["text"] ?? content["caption"]) as? [String: Any] ?? [:]
        return CleanupBot(id: chatID, userID: userID,
                          title: chat["title"] as? String ?? "Бот",
                          username: username,
                          preview: String((text["text"] as? String ?? "").prefix(250)),
                          source: source)
    }
}

enum BotCleanupRequests {
    static func block(userID: Int) -> [String: Any] {
        ["@type": "setMessageSenderBlockList",
         "sender_id": ["@type": "messageSenderUser", "user_id": userID],
         "block_list": ["@type": "blockListMain"]]
    }
    static func deleteHistory(chatID: Int) -> [String: Any] {
        ["@type": "deleteChatHistory", "chat_id": chatID,
         "remove_from_chat_list": true, "revoke": false]
    }
}
