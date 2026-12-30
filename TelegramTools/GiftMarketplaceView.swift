import SwiftUI

struct GiftMarketplaceView: View {
    private let openAccount: () -> Void
    @ObservedObject private var auth: AuthViewModel
    @StateObject private var store: GiftMarketplaceService
    @StateObject private var aiSettings = AISettings()
    @State private var maxPrice = "1500"
    @State private var unit: GiftPriceUnit = .stars
    @State private var query = ""
    @State private var preference = ""
    @State private var aiResult = ""
    @State private var isRanking = false

    init(auth: AuthViewModel, openAccount: @escaping () -> Void = {}) {
        self.openAccount = openAccount
        self.auth = auth
        _store = StateObject(wrappedValue: GiftMarketplaceService(auth: auth))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("NFT-маркет").font(.title2.bold())
                Text("Лоты загружаются из Telegram через авторизованный аккаунт.")
                    .font(.subheadline).foregroundStyle(.secondary)

                if auth.step != .ready {
                    Button("Открыть аккаунт", action: openAccount).buttonStyle(.bordered)
                }

                VStack(spacing: 10) {
                    Picker("Валюта", selection: $unit) {
                        ForEach(GiftPriceUnit.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    TextField(unit == .stars ? "Максимум звёзд" : "Максимум TON", text: $maxPrice)
                        .keyboardType(.decimalPad).textFieldStyle(.roundedBorder)
                    TextField("Фон, модель, символ или стиль", text: $query).textFieldStyle(.roundedBorder)
                    Button {
                        store.search(maxPrice: Double(maxPrice.replacingOccurrences(of: ",", with: ".")) ?? 1500, unit: unit, query: query)
                        aiResult = ""
                    } label: {
                        Label(store.isLoading ? "Ищу..." : "Искать в Telegram Marketplace", systemImage: "magnifyingglass")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(store.isLoading || auth.step != .ready)
                }
                .padding(16)
                .background(Color.white.opacity(0.06))
                .clipShape(RoundedRectangle(cornerRadius: 16))

                if store.isLiveData {
                    Label("Получено сейчас из Telegram · \(store.listings.count) лотов", systemImage: "checkmark.seal.fill")
                        .font(.caption).foregroundStyle(.green)
                }
                if !store.errorMessage.isEmpty {
                    Text(store.errorMessage).font(.caption).foregroundStyle(.orange)
                }

                if !store.listings.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("ИИ-подбор").font(.headline)
                        TextField("Например: мрачное, брутальное, цвета подходят друг к другу", text: $preference, axis: .vertical)
                            .lineLimit(2...4).textFieldStyle(.roundedBorder)
                        Button {
                            rankGifts()
                        } label: {
                            Label(isRanking ? "Подбираю..." : "Подобрать с ИИ", systemImage: "sparkles")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .disabled(isRanking || preference.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        if !aiResult.isEmpty {
                            Text(aiResult).font(.subheadline).textSelection(.enabled)
                                .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color.white.opacity(0.05))
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                    }
                    .padding(14)
                    .background(Color.white.opacity(0.04))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                }

                ForEach(store.listings) { item in
                    VStack(alignment: .leading, spacing: 7) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(item.title).font(.headline)
                            Spacer()
                            Text(item.priceText).font(.headline).foregroundStyle(.yellow)
                        }
                        Text("Модель: \(item.model.isEmpty ? "—" : item.model)")
                        Text("Символ: \(item.symbol.isEmpty ? "—" : item.symbol)")
                        Text("Фон: \(item.background.isEmpty ? "—" : item.background)")
                        if let url = item.url {
                            Link("Открыть подарок в Telegram", destination: url).font(.caption)
                        }
                    }
                    .font(.subheadline)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.white.opacity(0.06))
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                }

                if !store.nextOffset.isEmpty {
                    Button("Загрузить ещё") {
                        store.loadMore(maxPrice: Double(maxPrice.replacingOccurrences(of: ",", with: ".")) ?? 1500, unit: unit, query: query)
                    }
                    .buttonStyle(.bordered)
                    .frame(maxWidth: .infinity)
                    .disabled(store.isLoading)
                }
            }
            .padding(20)
        }
    }

    private func rankGifts() {
        guard !aiSettings.apiKey.isEmpty else {
            aiResult = "Добавь ключ OpenRouter или Nixory во вкладке «ИИ»."
            return
        }
        isRanking = true
        aiResult = ""
        let rows = store.listings.map {
            "- \($0.title); модель: \($0.model); символ: \($0.symbol); фон: \($0.background); цена: \($0.priceText)"
        }.joined(separator: "\n")
        let prompt = """
        Подбери подходящие Telegram-подарки по предпочтению пользователя: \(preference)
        Сравни только переданные лоты, ничего не выдумывай. Выведи до 5 лучших, укажи точное имя, модель, символ, фон и цену, затем коротко объясни сходство цветов.
        Лоты:
        \(rows)
        """
        Task {
            defer { isRanking = false }
            do {
                aiResult = try await AIClient(settings: aiSettings).complete(prompt)
            } catch {
                aiResult = error.localizedDescription
            }
        }
    }
}
