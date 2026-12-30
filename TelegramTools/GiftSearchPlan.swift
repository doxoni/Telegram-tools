import Foundation

struct GiftSearchPlan {
    let batches: [[String]]
    private(set) var index = 0
    private(set) var offset = ""
    var hasMore: Bool { index < batches.count }
    var currentIDs: [String] { hasMore ? batches[index] : [] }

    init(ids: [String], limit: Int) {
        var seen = Set<String>()
        let unique = ids.filter { $0 != "0" && !$0.isEmpty && seen.insert($0).inserted }
        let size = max(1, min(limit, 50))
        batches = stride(from: 0, to: unique.count, by: size).map {
            Array(unique[$0..<min($0 + size, unique.count)])
        }
    }

    mutating func advance(nextOffset: String) {
        if !nextOffset.isEmpty && nextOffset != offset { offset = nextOffset }
        else { index += 1; offset = "" }
    }
}

enum GiftTone: String, CaseIterable, Identifiable {
    case any, light, dark
    var id: String { rawValue }
    var title: String {
        switch self {
        case .any: return "Любая"
        case .light: return "Светлая"
        case .dark: return "Тёмная"
        }
    }
    func matches(_ brightness: Double?) -> Bool {
        if self == .any { return true }
        guard let brightness, brightness.isFinite else { return false }
        return self == .dark ? brightness <= 0.35 : brightness >= 0.65
    }
    static func brightness(rgb: Int) -> Double {
        let r = Double((rgb >> 16) & 255) / 255
        let g = Double((rgb >> 8) & 255) / 255
        let b = Double(rgb & 255) / 255
        return 0.2126 * r + 0.7152 * g + 0.0722 * b
    }

    static func inferred(from text: String, subject: String) -> GiftTone {
        let text = text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "ru"))
        let noun = subject == "background" ? #"(?:фон[а-я]*|background)"# : #"(?:подар[а-я]*|модел[а-я]*|model|gift)"#
        let tone = #"(темн[а-я]*|светл[а-я]*|dark|light)"#
        for pattern in [noun + #"\s+(?:очень\s+)?"# + tone, tone + #"\s+"# + noun] {
            guard let regex = try? NSRegularExpression(pattern: pattern),
                  let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
                  let range = Range(match.range(at: 1), in: text) else { continue }
            let value = String(text[range])
            return value.hasPrefix("темн") || value == "dark" ? .dark : .light
        }
        return .any
    }
}
