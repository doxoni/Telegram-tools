import Foundation

struct GiftListing: Identifiable {
    let id: String
    let title: String
    let model: String
    let symbol: String
    let background: String
    let priceText: String
    let priceValue: Double
    let priceUnit: GiftPriceUnit
    let url: URL?
    let raw: [String: Any]
}

enum GiftPriceUnit: String, CaseIterable, Identifiable {
    case stars = "Звёзды"
    case grams = "TON / граммы"
    var id: String { rawValue }
}

@MainActor
final class GiftMarketplaceService: ObservableObject {
    @Published var listings: [GiftListing] = []
    @Published var isLoading = false
    @Published var errorMessage = ""
    @Published var isLiveData = false
    @Published var nextOffset = ""

    private var giftIDs: [String] = []
    private var searchID = UUID()
    private var searchMaxPrice = 1500.0
    private var searchUnit: GiftPriceUnit = .stars
    private var searchQuery = ""

    private let auth: AuthViewModel
    init(auth: AuthViewModel) { self.auth = auth }

    func reset() {
        searchID = UUID()
        isLoading = false
        isLiveData = false
        listings = []
        nextOffset = ""
        errorMessage = ""
        giftIDs = []
    }

    func search(maxPrice: Double, unit: GiftPriceUnit, query: String) {
        guard auth.step == .ready, let client = auth.client else {
            errorMessage = "Сначала войди в Telegram во вкладке «Аккаунт»"
            isLiveData = false
            return
        }
        isLoading = true
        errorMessage = ""
        isLiveData = false
        listings = []
        nextOffset = ""
        giftIDs = []
        searchID = UUID()
        let requestID = searchID
        searchMaxPrice = maxPrice
        searchUnit = unit
        searchQuery = query
        client.send(["@type": "getAvailableGifts"]) { [weak self] result in
            Task { @MainActor in
                guard let self, self.searchID == requestID, self.auth.client === client else { return }
                switch result {
                case .failure(let error):
                    self.isLoading = false
                    self.errorMessage = error.localizedDescription
                case .success(let response):
                    let available = response["gifts"] as? [[String: Any]] ?? []
                    self.giftIDs = available.compactMap { entry in
                        guard let gift = entry["gift"] as? [String: Any] else { return nil }
                        if let id = gift["id"] as? String, id != "0" { return id }
                        if let id = gift["id"] as? NSNumber, id.int64Value != 0 { return id.stringValue }
                        return nil
                    }
                    guard !self.giftIDs.isEmpty else {
                        self.isLoading = false
                        self.errorMessage = "Telegram не вернул коллекции для поиска."
                        return
                    }
                    self.requestPage(client: client, maxPrice: maxPrice, unit: unit, query: query, offset: "")
                }
            }
        }
    }

    private func requestPage(client: TDLibClient, maxPrice: Double, unit: GiftPriceUnit, query: String, offset: String) {
        let requestID = searchID
        client.send([
            "@type": "searchGiftsForResale",
            "gift_ids": giftIDs,
            "query": query.trimmingCharacters(in: .whitespacesAndNewlines),
            "reverse_order": false,
            "for_stars": unit == .stars,
            "for_grams": unit == .grams,
            "for_fragment": false,
            "order": ["@type": "giftForResaleOrderPrice"],
            "for_crafting": false,
            "attributes": [],
            "offset": offset,
            "limit": 100
        ]) { [weak self] result in
            Task { @MainActor in
                guard let self, self.searchID == requestID, self.auth.client === client else { return }
                self.isLoading = false
                switch result {
                case .failure(let error):
                    if let telegramError = error as? TDError {
                        self.errorMessage = "Telegram: \(telegramError.message) (\(telegramError.code))"
                    } else {
                        self.errorMessage = error.localizedDescription
                    }
                case .success(let response):
                    guard response["@type"] as? String == "giftsForResale" else {
                        self.errorMessage = "Telegram вернул неожиданный ответ: \(response["@type"] as? String ?? "неизвестный тип")"
                        return
                    }
                    let page = Self.parse(response, maxPrice: maxPrice, unit: unit, query: query)
                    let known = Set(self.listings.map(\.id))
                    self.listings.append(contentsOf: page.filter { !known.contains($0.id) })
                    self.nextOffset = response["next_offset"] as? String ?? ""
                    self.isLiveData = true
                    if self.listings.isEmpty && self.nextOffset.isEmpty {
                        self.errorMessage = "По этим фильтрам подарков в продаже нет"
                    } else if !self.nextOffset.isEmpty {
                        self.errorMessage = "Показана первая страница. Нажми «Ещё» для следующих лотов."
                    } else {
                        self.errorMessage = ""
                    }
                }
            }
        }
    }

    func loadMore(maxPrice: Double, unit: GiftPriceUnit, query: String) {
        guard auth.step == .ready, !isLoading, !nextOffset.isEmpty, let client = auth.client else { return }
        isLoading = true
        errorMessage = ""
        requestPage(client: client, maxPrice: searchMaxPrice, unit: searchUnit, query: searchQuery, offset: nextOffset)
    }

    private static func parse(_ response: [String: Any], maxPrice: Double, unit: GiftPriceUnit, query: String) -> [GiftListing] {
        let items = response["gifts"] as? [[String: Any]] ?? []
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return items.compactMap { wrapper in
            guard let gift = wrapper["gift"] as? [String: Any] else { return nil }
            let resale = gift["resale_parameters"] as? [String: Any] ?? [:]
            let stars = (resale["star_count"] as? NSNumber)?.doubleValue ?? 0
            guard gift["uses_on_chain_resale"] as? Bool != true else { return nil }
            let grams = ((resale["gram_cent_count"] as? NSNumber)?.doubleValue ?? 0) / 100.0
            let tonOnly = resale["gram_only"] as? Bool ?? false
            let priceUnit = unit
            guard unit != .stars || !tonOnly else { return nil }
            let price = unit == .stars ? stars : grams
            guard price > 0, price <= maxPrice, priceUnit == unit else { return nil }

            let modelObject = gift["model"] as? [String: Any] ?? [:]
            let symbolObject = gift["symbol"] as? [String: Any] ?? [:]
            let backdropObject = gift["backdrop"] as? [String: Any] ?? [:]
            let model = modelObject["name"] as? String ?? ""
            let symbol = symbolObject["name"] as? String ?? ""
            let background = backdropObject["name"] as? String ?? ""
            let giftName = gift["name"] as? String ?? ""
            let number = (gift["number"] as? NSNumber)?.intValue
            let title = gift["title"] as? String ?? "Подарок"
            let composedTitle = number.map { "\(title) #\($0)" } ?? title
            let searchable = "\(title) \(model) \(symbol) \(background)".lowercased()
            guard needle.isEmpty || searchable.contains(needle) else { return nil }

            return GiftListing(
                id: giftName.isEmpty ? String(describing: gift["id"] ?? UUID().uuidString) : giftName,
                title: composedTitle,
                model: model,
                symbol: symbol,
                background: background,
                priceText: priceUnit == .stars ? "\(Int(price)) ⭐" : String(format: "%.2f TON", price),
                priceValue: price,
                priceUnit: priceUnit,
                url: giftName.isEmpty ? nil : URL(string: "https://t.me/nft/\(giftName)"),
                raw: gift
            )
        }
    }
}
