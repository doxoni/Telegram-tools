import Foundation

struct FolderRules: Equatable {
    var name = ""
    var keyword = ""
    var kind = "all"
    var inactiveDays = 0
    var validName: Bool {
        let value = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return !value.isEmpty && value.count <= 12 && !value.contains("\n") && !value.contains("\r")
    }
    func matches(title: String, type: String, lastDate: Int, now: Date) -> Bool {
        let word = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        if !word.isEmpty && !title.localizedCaseInsensitiveContains(word) { return false }
        if kind != "all" && type != kind { return false }
        // Unknown dates do not establish inactivity.
        if inactiveDays > 0 {
            guard lastDate > 0 else { return false }
            return Double(lastDate) <= now.timeIntervalSince1970 - Double(inactiveDays) * 86400
        }
        return true
    }
}
struct FolderDraft {
    let rules: FolderRules
    let accountId: Int
    let chats: [ExportChat]
    let createdAt: Date
}
