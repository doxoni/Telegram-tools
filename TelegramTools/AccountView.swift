import SwiftUI

struct AccountView: View {
    @EnvironmentObject private var appState: AppState
    @State private var apiID = ""
    @State private var apiHash = ""

    private var normalizedPhone: String {
        let digits = appState.phoneNumber.filter(\.isNumber)
        if digits.count == 10, digits.first == "0" { return "38" + digits }
        return digits
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Аккаунт Telegram").font(.system(size: 27, weight: .bold))
                Text("Настройка API и номера телефона").font(.subheadline).foregroundStyle(.secondary)

                VStack(alignment: .leading, spacing: 12) {
                    Label("Telegram API", systemImage: "lock.shield").font(.headline)
                    TextField("API ID", text: $apiID).keyboardType(.numberPad).textFieldStyle(.roundedBorder)
                    SecureField("API Hash", text: $apiHash).textFieldStyle(.roundedBorder)
                    Link(destination: URL(string: "https://my.telegram.org/apps")!) {
                        Label("Получить API ID и API Hash", systemImage: "arrow.up.right.square")
                            .frame(maxWidth: .infinity).padding(.vertical, 12)
                    }
                    .buttonStyle(.borderedProminent)

                    TextField("Номер телефона", text: $appState.phoneNumber)
                        .keyboardType(.phonePad).textFieldStyle(.roundedBorder)
                    Text("Можно вводить с +, пробелами, скобками и дефисами. Для украинского номера 0XXXXXXXXX добавляется код 38.")
                        .font(.caption).foregroundStyle(.secondary)
                    if !normalizedPhone.isEmpty {
                        Text("Нормализованный номер: +\(normalizedPhone)")
                            .font(.caption.monospaced()).foregroundStyle(.blue)
                    }
                }
                .padding(16)
                .background(Color(red: 0.085, green: 0.105, blue: 0.15))
                .clipShape(RoundedRectangle(cornerRadius: 18))

                Text("API ID и API Hash получай только на официальном сайте Telegram. Пока TDLib не подключена, поля не запускают авторизацию и не сохраняют секреты.")
                    .font(.caption).foregroundStyle(.secondary)
            }.padding(20)
        }
    }
}
