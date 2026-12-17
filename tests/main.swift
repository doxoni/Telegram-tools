import Foundation

struct ExportChat: Identifiable { let id: Int; let title: String }
func check(_ condition: @autoclosure () -> Bool, _ message: String) {
    if !condition() { fatalError(message) }
}
var rules = FolderRules()
check(!rules.validName, "Empty folder name")
rules.name = "Учёба"
rules.keyword = "курс"
rules.kind = "group"
let now = Date(timeIntervalSince1970: 2000000000)
check(rules.matches(title: "КУРС Swift", type: "group", lastDate: 0, now: now), "Case insensitive match")
check(!rules.matches(title: "Курс", type: "channel", lastDate: 0, now: now), "Type filter")
rules.inactiveDays = 5
check(!rules.matches(title: "Курс", type: "group", lastDate: 0, now: now), "Unknown date isn't inactivity")
check(rules.matches(title: "Курс", type: "group", lastDate: 1999000000, now: now), "Old activity")
let draft = FolderDraft(rules: rules, accountId: 1, chats: [], createdAt: now)
rules.keyword = "новый"
check(draft.rules != rules, "Changed rules invalidate snapshot")

var calendar = Calendar(identifier: .gregorian)
calendar.timeZone = TimeZone(secondsFromGMT: 0)!
let start = Int(calendar.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: 10))!.timeIntervalSince1970)
var stats = PersonalStats()
stats.addChat(title: "A", messages: [(start, true), (start + 86400, true), (start + 2*86400, false)], calendar: calendar)
check(stats.hours[10] == 2, "Only outgoing hourly activity")
check(stats.activeDays.count == 2, "Days with outgoing messages")
check(stats.longestStreak == 3, "Consecutive conversation days")
check(stats.initiatedByChat["A"] == 1, "First boundary message not guessed")
stats.addChat(title: "B", messages: [(start, true), (start + 3*86400, true)], calendar: calendar)
check(stats.longestStreak == 3, "Streak is per chat")
print("Folder rules and personal statistics checks passed")
