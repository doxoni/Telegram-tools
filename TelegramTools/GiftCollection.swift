import Foundation

struct GiftCollection: Identifiable {
    let id: String
    let title: String

    static func parse(_ response: [String: Any]) -> [GiftCollection] {
        var seen = Set<String>()
        return (response["gifts"] as? [[String: Any]] ?? []).compactMap { entry -> GiftCollection? in
            guard let gift = entry["gift"] as? [String: Any],
                  ((entry["resale_count"] as? NSNumber)?.intValue ?? 0) > 0 else { return nil }
            let id = (gift["id"] as? String) ?? (gift["id"] as? NSNumber)?.stringValue ?? ""
            guard !id.isEmpty, id != "0", seen.insert(id).inserted else { return nil }
            let title = (entry["title"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            return GiftCollection(id: id, title: title.isEmpty ? "Подарок \(id)" : title)
        }.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
    }

    static func searchIDs(_ available: [String], selected: Set<String>) -> [String] {
        available.filter { selected.isEmpty || selected.contains($0) }
    }
}
