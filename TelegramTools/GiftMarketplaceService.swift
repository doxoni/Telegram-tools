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
    @Published var collections: [GiftCollection] = []
    @Published var isLoadingCollections = false
    @Published var collectionError = ""
    private var catalogID = UUID()

    @Published var listings: [GiftListing] = []
    @Published var isLoading = false
    @Published var errorMessage = ""
    @Published var isLiveData = false
    @Published var nextOffset = ""
    @Published var scanStatus = ""
    @Published var unknownModels = 0

    private let auth: AuthViewModel
    private var worker: Task<Void, Never>?
    private var searchID = UUID()
    private var plan = GiftSearchPlan(ids: [], limit: 1)
    private var pending: [GiftListing] = []
    private var maxPrice = 1500.0
    private var unit: GiftPriceUnit = .stars
    private var query = ""
    private var backgroundTone: GiftTone = .any
    private var modelTone: GiftTone = .any
    private var thumbnailValues: [Int: Double] = [:]
    private var unavailableThumbnails = Set<Int>()
    init(auth: AuthViewModel) { self.auth = auth }


    func clearCollections() {
        catalogID = UUID()
        collections = []
        collectionError = ""
        isLoadingCollections = false
    }

    func loadCollections() async {
        guard auth.step == .ready, let client = auth.client else { return }
        let token = UUID()
        catalogID = token
        isLoadingCollections = true
        collectionError = ""
        defer { if catalogID == token { isLoadingCollections = false } }
        do {
            let response: [String: Any] = try await withCheckedThrowingContinuation { continuation in
                client.send(["@type": "getAvailableGifts"]) { continuation.resume(with: $0) }
            }
            try Task.checkCancellation()
            guard catalogID == token, auth.client === client, auth.step == .ready else { return }
            collections = GiftCollection.parse(response)
            if collections.isEmpty { collectionError = "Telegram не вернул коллекции в продаже." }
        } catch {
            guard catalogID == token, !Task.isCancelled, auth.client === client else { return }
            collectionError = "Не удалось загрузить коллекции. Попробуй ещё раз."
        }
    }

    func reset() {
        worker?.cancel()
        searchID = UUID()
        isLoading = false
        listings = []
        pending = []
        nextOffset = ""
        errorMessage = ""
        scanStatus = ""
        isLiveData = false
        unknownModels = 0
        thumbnailValues = [:]
        unavailableThumbnails = []
        plan = GiftSearchPlan(ids: [], limit: 1)
    }

    func search(maxPrice: Double, unit: GiftPriceUnit, query: String,
                backgroundTone: GiftTone = .any, modelTone: GiftTone = .any,
                selectedCollectionIDs: Set<String> = []) {
        guard auth.step == .ready, let client = auth.client else {
            errorMessage = "Сначала войди в Telegram во вкладке «Аккаунт»"; return
        }
        reset()
        self.maxPrice = maxPrice
        self.unit = unit
        self.query = query
        self.backgroundTone = backgroundTone
        self.modelTone = modelTone
        let token = searchID
        isLoading = true
        worker = Task {
            defer { if searchID == token { isLoading = false; updateMore() } }
            do {
                let option = try? await request(client, ["@type": "getOption", "name": "gift_resale_search_gift_count_max"], token: token)
                let limit = (option?["value"] as? NSNumber)?.intValue ?? Int(option?["value"] as? String ?? "") ?? 1
                let catalog = try await request(client, ["@type": "getAvailableGifts"], token: token)
                let ids = GiftCollection.parse(catalog).map(\.id)
                plan = GiftSearchPlan(ids: GiftCollection.searchIDs(ids, selected: selectedCollectionIDs), limit: limit)
                guard plan.hasMore else { errorMessage = selectedCollectionIDs.isEmpty ? "Telegram не вернул коллекции в продаже." : "В выбранных коллекциях сейчас нет предложений. Измени выбор."; return }
                try await scan(client, token: token)
            } catch { report(error, token: token) }
        }
    }

    func loadMore(maxPrice: Double, unit: GiftPriceUnit, query: String) {
        guard !isLoading, auth.step == .ready, let client = auth.client,
              plan.hasMore || !pending.isEmpty else { return }
        let token = searchID
        isLoading = true
        errorMessage = ""
        worker = Task {
            defer { if searchID == token { isLoading = false; updateMore() } }
            do { try await scan(client, token: token) }
            catch { report(error, token: token) }
        }
    }

    private func request(_ client: TDLibClient, _ body: [String: Any], token: UUID) async throws -> [String: Any] {
        try Task.checkCancellation()
        guard token == searchID, auth.client === client, auth.step == .ready else { throw CancellationError() }
        let result: [String: Any] = try await withCheckedThrowingContinuation { continuation in
            client.send(body) { continuation.resume(with: $0) }
        }
        try Task.checkCancellation()
        guard token == searchID, auth.client === client, auth.step == .ready else { throw CancellationError() }
        return result
    }

    private func scan(_ client: TDLibClient, token: UUID) async throws {
        var pages = 0, downloads = 0, added = 0
        while added < 20 {
            try Task.checkCancellation()
            if pending.isEmpty {
                guard plan.hasMore, pages < 3 else { break }
                scanStatus = "Просматриваю предложения Telegram…"
                let response = try await request(client, [
                    "@type": "searchGiftsForResale", "gift_ids": plan.currentIDs, "query": query,
                    "order": ["@type": "giftForResaleOrderPrice"], "reverse_order": false,
                    "for_crafting": false, "for_stars": unit == .stars, "for_grams": unit == .grams,
                    "for_fragment": false, "attributes": [], "offset": plan.offset, "limit": 100
                ], token: token)
                guard response["@type"] as? String == "giftsForResale" else {
                    throw TDError(code: 500, message: "Неожиданный ответ Telegram")
                }
                pending = Self.parse(response, maxPrice: maxPrice, unit: unit, query: query, backgroundTone: backgroundTone)
                plan.advance(nextOffset: response["next_offset"] as? String ?? "")
                isLiveData = true
                pages += 1
                try await Task.sleep(nanoseconds: 300_000_000)
                if pending.isEmpty { continue }
            }
            let candidate = pending[0]
            if listings.contains(where: { $0.id == candidate.id }) { pending.removeFirst(); continue }
            if modelTone != .any {
                let model = candidate.raw["model"] as? [String: Any] ?? [:]
                let sticker = model["sticker"] as? [String: Any] ?? [:]
                let thumbnail = sticker["thumbnail"] as? [String: Any] ?? [:]
                let file = thumbnail["file"] as? [String: Any] ?? [:]
                guard let fileID = (file["id"] as? NSNumber)?.intValue, fileID != 0 else {
                    unknownModels += 1; pending.removeFirst(); continue
                }
                if thumbnailValues[fileID] == nil && !unavailableThumbnails.contains(fileID) {
                    guard downloads < 12 else { break }
                    scanStatus = "Проверяю светлоту моделей…"
                    let response = try await request(client, [
                        "@type": "downloadFile", "file_id": fileID, "priority": 1,
                        "offset": 0, "limit": 0, "synchronous": true
                    ], token: token)
                    downloads += 1
                    let local = response["local"] as? [String: Any] ?? [:]
                    if local["is_downloading_completed"] as? Bool == true,
                       let path = local["path"] as? String,
                       let value = GiftThumbnailLuminance.read(path: path) {
                        thumbnailValues[fileID] = value
                    } else { unavailableThumbnails.insert(fileID) }
                    try await Task.sleep(nanoseconds: 300_000_000)
                }
                guard modelTone.matches(thumbnailValues[fileID]) else {
                    if thumbnailValues[fileID] == nil { unknownModels += 1 }
                    pending.removeFirst()
                    continue
                }
            }
            pending.removeFirst()
            listings.append(candidate)
            added += 1
        }
        listings.sort { $0.priceValue == $1.priceValue ? $0.id < $1.id : $0.priceValue < $1.priceValue }
        updateMore()
        scanStatus = ""
        if listings.isEmpty {
            errorMessage = nextOffset.isEmpty
                ? "Подходящих лотов среди проверенных не найдено."
                : "В этой части подходящих лотов нет. Нажми «Проверить ещё»."
        } else { errorMessage = "" }
    }

    private func updateMore() {
        nextOffset = plan.hasMore || !pending.isEmpty ? "more" : ""
    }

    private func report(_ error: Error, token: UUID) {
        guard token == searchID else { return }
        scanStatus = ""
        if error is CancellationError { return }
        if let error = error as? TDError {
            errorMessage = "Telegram: \(error.message) (\(error.code))."
        } else { errorMessage = error.localizedDescription }
    }

    private static func parse(_ response: [String: Any], maxPrice: Double, unit: GiftPriceUnit, query: String, backgroundTone: GiftTone) -> [GiftListing] {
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

            let backdrop = gift["backdrop"] as? [String: Any] ?? [:]
            let colors = backdrop["colors"] as? [String: Any] ?? [:]
            let center = (colors["center_color"] as? NSNumber)?.intValue
            let edge = (colors["edge_color"] as? NSNumber)?.intValue
            let brightness = center.map { c in
                (GiftTone.brightness(rgb: c) + GiftTone.brightness(rgb: edge ?? c)) / 2
            }
            guard backgroundTone.matches(brightness) else { return nil }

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
