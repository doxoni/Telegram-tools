import SwiftUI

struct GiftMarketplaceView: View {
    @StateObject private var store = GiftMarketplaceService()
    @State private var maxStars = "1500"
    @State private var query = ""
    @State private var aiPrompt = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("NFT-маркет").font(.system(size: 27, weight: .bold))
                Text("Показываются только лоты, полученные напрямую от Telegram.")
                    .font(.subheadline).foregroundStyle(.secondary)

                VStack(spacing: 10) {
                    TextField("Максимум звёзд", text: $maxStars).keyboardType(.numberPad).textFieldStyle(.roundedBorder)
                    TextField("Фон, модель или стиль", text: $query).textFieldStyle(.roundedBorder)
                    Button {
                        store.search(maxStars: Int(maxStars) ?? 1500, query: query)
                    } label: {
                        Label(store.isLoading ? "Ищу..." : "Искать в Telegram Marketplace", systemImage: "magnifyingglass")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(store.isLoading)
                }
                .padding(16)
                .background(Color.white.opacity(0.06))
                .clipShape(RoundedRectangle(cornerRadius: 16))

                if store.isLiveData {
                    Label("Данные получены сейчас из Telegram", systemImage: "checkmark.seal.fill")
                        .font(.caption).foregroundStyle(.green)
                }

                if !store.errorMessage.isEmpty {
                    Text(store.errorMessage).font(.caption).foregroundStyle(.orange)
                }

                ForEach(store.listings) { item in
                    VStack(alignment: .leading, spacing: 7) {
                        Text(item.title).font(.headline)
                        Text("Модель: \(item.model.isEmpty ? "—" : item.model)")
                        Text("Фон: \(item.background.isEmpty ? "—" : item.background)")
                        Text("\(item.priceStars) ⭐").font(.headline).foregroundStyle(.yellow)
                    }
                    .font(.subheadline)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.white.opacity(0.06))
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                }
            }
            .padding(20)
        }
    }
}
