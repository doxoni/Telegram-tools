import Foundation

struct GiftListing: Identifiable {
    let id: String
    let title: String
    let model: String
    let background: String
    let priceStars: Int
    let url: URL?
    let raw: [String: Any]
}

final class GiftMarketplaceService: ObservableObject {
    @Published var listings: [GiftListing] = []
    @Published var isLoading = false
    @Published var errorMessage = ""
    @Published var isLiveData = false

    private let client: TDLibClient?
    init(client: TDLibClient? = nil) { self.client = client }

    func search(maxStars: Int, query: String) {
        guard let client else {
            errorMessage = "Сначала подключи Telegram-аккаунт"
            return
        }
        isLoading = true
        errorMessage = ""
        isLiveData = false

        // Telegram Marketplace method. TDLib versions without this method will return
        // an error instead of silently showing stale listings.
        client.send([
            "@type": "getResaleStarGifts",
            "limit": 50,
            "offset": "",
            "sort_by_price": true,
            "sort_by_num": false
        ]) { [weak self] result in
            guard let self else { return }
            self.isLoading = false
            switch result {
            case .failure(let error):
                self.errorMessage = error.localizedDescription
            case .success(let response):
                self.listings = Self.parse(response, maxStars: maxStars, query: query)
                self.isLiveData = true
                if self.listings.isEmpty { self.errorMessage = "Сейчас подходящих подарков в продаже не найдено" }
            }
        }
    }

    private static func parse(_ response: [String: Any], maxStars: Int, query: String) -> [GiftListing] {
        let items = (response["gifts"] as? [[String: Any]]) ?? (response["items"] as? [[String: Any]]) ?? []
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return items.compactMap { item in
            let price = (item["price"] as? Int) ?? (item["stars"] as? Int) ?? 0
            let title = (item["title"] as? String) ?? (item["name"] as? String) ?? "Подарок"
            let model = (item["model"] as? String) ?? ""
            let background = (item["background"] as? String) ?? ""
            guard price <= maxStars, needle.isEmpty || "\(title) \(model) \(background)".lowercased().contains(needle) else { return nil }
            return GiftListing(id: String(describing: item["id"] ?? UUID().uuidString), title: title, model: model, background: background, priceStars: price, url: nil, raw: item)
        }
    }
}
