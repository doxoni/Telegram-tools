import SwiftUI

struct AccountView: View {
    @EnvironmentObject private var appState: AppState
    @State private var apiID = ""
    @State private var apiHash = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Аккаунт Telegram").font(.system(size: 27, weight: .bold))
                Text("Одна авторизация для разделов приложения").font(.subheadline).foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: 12) {
                    Label("Подключение TDLib", systemImage: "lock.shield").font(.headline)
                    TextField("API ID", text: $apiID).keyboardType(.numberPad).textFieldStyle(.roundedBorder)
                    SecureField("API Hash", text: $apiHash).textFieldStyle(.roundedBorder)
                    TextField("Номер телефона (после подключения TDLib)", text: $appState.phoneNumber).keyboardType(.phonePad).textFieldStyle(.roundedBorder)
                    Button("Сохранить настройки") {
                        // TODO: Store credentials in iOS Keychain and initialize TDLibKit.
                    }.buttonStyle(.borderedProminent).disabled(apiID.isEmpty || apiHash.isEmpty)
                }.padding(16).background(Color(red: 0.085, green: 0.105, blue: 0.15)).clipShape(RoundedRectangle(cornerRadius: 18))
                Text("API ID и API Hash вводятся пользователем и должны храниться в Keychain. Не отправляй их в чат и не добавляй в GitHub.")
                    .font(.caption).foregroundStyle(.secondary)
            }.padding(20)
        }
    }
}
