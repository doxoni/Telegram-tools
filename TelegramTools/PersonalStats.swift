import Foundation

struct PersonalStats {
    var hours = Array(repeating: 0, count: 24)
    var weekdays = Array(repeating: 0, count: 7)
    var activeDays = Set<Date>()
    var initiatedByChat: [String: Int] = [:]
    var longestStreak = 0

    mutating func addChat(title: String, messages: [(date: Int, outgoing: Bool)], calendar: Calendar) {
        var previous: Int?
        var days = Set<Date>()
        for message in messages.sorted(by: { $0.date < $1.date }) {
            let date = Date(timeIntervalSince1970: TimeInterval(message.date))
            let day = calendar.startOfDay(for: date)
            days.insert(day)
            if message.outgoing {
                hours[calendar.component(.hour, from: date)] += 1
                weekdays[calendar.component(.weekday, from: date) - 1] += 1
                activeDays.insert(day)
                // Do not infer who started from an incomplete first day of the period.
                if let last = previous, message.date - last >= 86400 {
                    initiatedByChat[title, default: 0] += 1
                }
            }
            previous = message.date
        }
        var lastDay: Date?
        var streak = 0
        for day in days.sorted() {
            if let last = lastDay, calendar.dateComponents([.day], from: last, to: day).day == 1 {
                streak += 1
            } else { streak = 1 }
            longestStreak = max(longestStreak, streak)
            lastDay = day
        }
    }
    func lines(calendar: Calendar) -> [String] {
        var result = ["Дней, когда ты писал: \(activeDays.count)",
                      "Самая длинная серия общения в одном чате: \(longestStreak) дн."]
        if let peak = hours.indices.max(by: { hours[$0] < hours[$1] }), hours[peak] > 0 {
            result.append("Чаще пишешь с \(peak):00 до \(peak + 1):00 — \(hours[peak]) сообщений")
        }
        if let peak = weekdays.indices.max(by: { weekdays[$0] < weekdays[$1] }), weekdays[peak] > 0 {
            let names = ["воскресенье", "понедельник", "вторник", "среда", "четверг", "пятница", "суббота"]
            result.append("Самый активный день недели: \(names[peak]) — \(weekdays[peak]) сообщений")
        }
        for (title, count) in initiatedByChat.sorted(by: {
            $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value
        }).prefix(5) {
            result.append("Ты возобновлял разговор после паузы ≥24 ч: \(title) — \(count) раз")
        }
        return result
    }
}
