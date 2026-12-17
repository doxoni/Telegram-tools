import Foundation

struct ArchiveMessage: Identifiable {
    let id: Int
    let date: Date
    let sender: String
    let text: String
    let outgoing: Bool
    let attachment: String?
}
struct ArchiveChat: Identifiable {
    let id: String
    let title: String
    let messages: [ArchiveMessage]
}
struct OfflineArchive {
    let chats: [ArchiveChat]
    let skipped: Int
    var messageCount: Int { chats.reduce(0) { $0 + $1.messages.count } }
    var latestDate: Date? { chats.compactMap { $0.messages.last?.date }.max() }
    func messages(on day: Date, calendar: Calendar = .current) -> [(chat: ArchiveChat, messages: [ArchiveMessage])] {
        chats.compactMap { chat in
            let messages = chat.messages.filter { calendar.isDate($0.date, inSameDayAs: day) }
            return messages.isEmpty ? nil : (chat, messages)
        }
    }
}
enum ArchiveReadError: LocalizedError {
    case invalid, tooLarge, incomplete, empty
    var errorDescription: String? {
        switch self {
        case .invalid: return "Неизвестный формат JSON. Нужен экспорт чата Telegram Tools или Telegram Desktop."
        case .tooLarge: return "Файл слишком большой. Максимум 50 МБ и 100 000 сообщений; экспортируй меньший период."
        case .incomplete: return "Этот экспорт не завершён. Открой полностью сохранённый JSON."
        case .empty: return "В файле нет сообщений с корректными датами."
        }
    }
}
enum ArchiveReader {
    static let byteLimit = 50 * 1024 * 1024
    static func read(url: URL) throws -> OfflineArchive {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        // Bound reads even if file size metadata is absent or the file grows.
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        let data = try handle.read(upToCount: byteLimit + 1) ?? Data()
        return try parse(data)
    }
    static func parse(_ data: Data) throws -> OfflineArchive {
        guard data.count <= byteLimit else { throw ArchiveReadError.tooLarge }
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw ArchiveReadError.invalid }
        let tools = root["format"] as? String == "telegram-tools"
        if tools && (root["schema_version"] as? Int != 1 || root["complete"] as? Bool != true) {
            throw ArchiveReadError.incomplete
        }
        let inputs: [[String: Any]]
        if tools { inputs = [root] }
        else if let all = root["chats"] as? [String: Any], let list = all["list"] as? [[String: Any]] {
            inputs = list
        } else if root["messages"] is [[String: Any]], root["name"] is String {
            inputs = [root]
        } else { throw ArchiveReadError.invalid }
        let iso = ISO8601DateFormatter()
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let local = DateFormatter()
        local.locale = Locale(identifier: "en_US_POSIX")
        local.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        local.timeZone = .current
        local.isLenient = false
        var total = 0
        var skipped = 0
        var chats: [ArchiveChat] = []
        for (chatIndex, source) in inputs.enumerated() {
            guard let rows = source["messages"] as? [[String: Any]] else { throw ArchiveReadError.invalid }
            total += rows.count
            guard total <= 100000 else { throw ArchiveReadError.tooLarge }
            var messages: [ArchiveMessage] = []
            for (index, row) in rows.enumerated() {
                let unix = row[tools ? "date_unix" : "date_unixtime"]
                let seconds = (unix as? NSNumber)?.doubleValue ?? Double(unix as? String ?? "")
                let date: Date?
                if let seconds, seconds.isFinite, seconds >= 0, seconds < 4102444800 {
                    date = Date(timeIntervalSince1970: seconds)
                } else if let value = row["date"] as? String {
                    date = fractional.date(from: value) ?? iso.date(from: value) ?? local.date(from: value)
                } else { date = nil }
                guard let date else { skipped += 1; continue }
                let content = row["content"] as? [String: Any] ?? [:]
                let formatted = (content["text"] ?? content["caption"]) as? [String: Any]
                let body = text(row["text"]) ?? formatted?["text"] as? String ?? ""
                let outgoing = row["is_outgoing"] as? Bool ?? false
                let sender: String
                if let name = row["from"] as? String { sender = name }
                else if let object = row["sender"] as? [String: Any] {
                    let value = object["user_id"] ?? object["chat_id"]
                    sender = outgoing ? "Ты" : "ID \(value.map { String(describing: $0) } ?? "?")"
                } else { sender = row["actor"] as? String ?? row["from_id"] as? String ?? "Неизвестный отправитель" }
                var attachment: String?
                if let type = content["@type"] as? String, type != "messageText" { attachment = type }
                else if row["photo"] != nil { attachment = "Фото" }
                else if row["file"] != nil { attachment = row["media_type"] as? String ?? "Файл" }
                else if let action = row["action"] as? String { attachment = "Событие: \(action)" }
                messages.append(ArchiveMessage(id: index, date: date, sender: sender,
                    text: body, outgoing: outgoing, attachment: attachment))
            }
            messages.sort { $0.date == $1.date ? $0.id < $1.id : $0.date < $1.date }
            chats.append(ArchiveChat(id: String(chatIndex), title: source[tools ? "chat_title" : "name"] as? String ?? "Чат", messages: messages))
        }
        guard chats.contains(where: { !$0.messages.isEmpty }) else { throw ArchiveReadError.empty }
        return OfflineArchive(chats: chats, skipped: skipped)
    }
    private static func text(_ value: Any?) -> String? {
        if let value = value as? String { return value }
        if let parts = value as? [Any] {
            return parts.map { ($0 as? String) ?? (($0 as? [String: Any])?["text"] as? String ?? "") }.joined()
        }
        return nil
    }
}
