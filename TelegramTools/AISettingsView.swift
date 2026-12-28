import SwiftUI

struct AISettingsView: View {
    @StateObject private var settings = AISettings()
    @State private var status = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("ИИ для поиска").font(.system(size: 27, weight: .bold))
                Text("Выбери провайдера и модель. Ключи хранятся в Keychain на устройстве.")
                    .font(.subheadline).foregroundStyle(.secondary)

                GroupBox {
                    VStack(alignment: .leading, spacing: 12) {
                        Picker("Провайдер", selection: Binding(
                            get: { settings.provider },
                            set: { settings.setProvider($0) }
                        )) {
                            ForEach(AIProviderKind.allCases) { Text($0.rawValue).tag($0) }
                        }
                        .pickerStyle(.segmented)

                        Picker("Модель", selection: $settings.model) {
                            ForEach(settings.provider.models, id: \.self) { Text($0).tag($0) }
                        }
                        .pickerStyle(.menu)

                        SecureField("API-ключ OpenRouter", text: $settings.openRouterKey)
                            .textFieldStyle(.roundedBorder)
                        SecureField("API-ключ Nixory", text: $settings.nixoryKey)
                            .textFieldStyle(.roundedBorder)

                        Text("Nixory подключается через OpenAI-compatible endpoint: \(settings.provider.baseURL)")
                            .font(.caption).foregroundStyle(.secondary)

                        Button("Проверить подключение") {
                            Task {
                                do {
                                    _ = try await AIClient(settings: settings).complete("Ответь одним словом: ок")
                                    status = "Подключение работает"
                                } catch { status = error.localizedDescription }
                            }
                        }
                        .buttonStyle(.borderedProminent)

                        if !status.isEmpty {
                            Text(status).font(.caption).foregroundStyle(status == "Подключение работает" ? .green : .red)
                        }
                    }
                }
            }
            .padding(20)
        }
    }
}
