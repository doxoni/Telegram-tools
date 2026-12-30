import Foundation

struct GiftAIFilters: Equatable {
    enum Currency: String { case stars, ton }
    let maxPrice: Double
    let currency: Currency
    let query: String
    let preference: String

    enum ParseError: LocalizedError {
        case format, price, currency, text
        var errorDescription: String? {
            switch self {
            case .format: return "ИИ вернул непонятные фильтры. Попробуй описать запрос короче."
            case .price: return "ИИ не указал корректный бюджет."
            case .currency: return "Выбери звёзды или TON."
            case .text: return "ИИ вернул слишком длинный фильтр."
            }
        }
    }

    static func parse(_ response: String) throws -> GiftAIFilters {
        var text = response.trimmingCharacters(in: .whitespacesAndNewlines)
        let fence = String(repeating: "\u{0060}", count: 3)
        if text.hasPrefix(fence), let newline = text.firstIndex(of: "\n"), text.hasSuffix(fence) {
            text = String(text[text.index(after: newline)...].dropLast(3))
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        struct Payload: Decodable {
            let max_price: Double
            let currency: String
            let query: String?
            let preference: String?
        }
        guard let payload = try? JSONDecoder().decode(Payload.self, from: Data(text.utf8)) else {
            throw ParseError.format
        }
        guard payload.max_price.isFinite, payload.max_price > 0, payload.max_price <= 1_000_000_000 else {
            throw ParseError.price
        }
        guard let currency = Currency(rawValue: payload.currency.lowercased()) else {
            throw ParseError.currency
        }
        let query = (payload.query ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let preference = (payload.preference ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard query.count <= 100, preference.count <= 2000 else { throw ParseError.text }
        return GiftAIFilters(maxPrice: payload.max_price, currency: currency, query: query, preference: preference)
    }
}
