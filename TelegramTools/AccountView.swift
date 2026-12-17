import SwiftUI

struct AccountView: View {
    @EnvironmentObject private var appState: AppState
    @State private var apiID = ""
    @State private var apiHash = ""
    @State private var newPhone = ""

    private var normalizedPhone: String {
        let digits = newPhone.filter(\.isNumber)
        if digits.count == 10, digits.first == "0" { return "38" + digits }
        return digits
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Аккаунты").font(.system(size: 27, weight: .bold))
                Text("Отметь аккаунты, которые должны участвовать в поиске. Выбор сохраняется на устройстве.")
                    .font(.subheadline).foregroundStyle(.secondary)

                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Label("Пул аккаунтов", systemImage: "person.3").font(.headline)
                        Spacer()
                        Text("\(appState.selectedAccounts.count) выбрано")
                            .font(.caption.monospacedDigit()).foregroundStyle(.blue)
                    }

                    HStack(spacing: 8) {
                        TextField("Номер телефона", text: $newPhone)
                            .keyboardType(.phonePad).textFieldStyle(.roundedBorder)
                        Button("Добавить") {
                            appState.addAccount(phone: normalizedPhone)
                            newPhone = ""
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(normalizedPhone.isEmpty)
                    }

                    if appState.accounts.isEmpty {
                        Text("Пока нет аккаунтов. Добавь номер, чтобы создать запись в пуле.")
                            .font(.caption).foregroundStyle(.secondary).padding(.vertical, 8)
                    } else {
                        ForEach(appState.accounts) { account in
                            HStack(spacing: 10) {
                                Toggle(isOn: Binding(
                                    get: { appState.accounts.first(where: { $0.id == account.id })?.isSelected ?? false },
                                    set: { appState.toggleAccount(account.id, selected: $0) }
                                )) {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(account.title).font(.subheadline.weight(.semibold))
                                        Text("Участвует в Username Finder").font(.caption2).foregroundStyle(.secondary)
                                    }
                                }
                                .tint(.blue)
                                Button(role: .destructive) {
                                    appState.removeAccount(account.id)
                                } label: {
                                    Image(systemName: "trash").foregroundStyle(.red)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(11)
                            .background(Color.white.opacity(0.045))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                    }
                }
                .padding(16)
                .background(Color(red: 0.085, green: 0.105, blue: 0.15))
                .clipShape(RoundedRectangle(cornerRadius: 18))

                VStack(alignment: .leading, spacing: 12) {
                    Label("Telegram API", systemImage: "lock.shield").font(.headline)
                    TextField("API ID", text: $apiID).keyboardType(.numberPad).textFieldStyle(.roundedBorder)
                    SecureField("API Hash", text: $apiHash).textFieldStyle(.roundedBorder)
                    Link(destination: URL(string: "https://my.telegram.org/apps")!) {
                        Label("Получить API ID и API Hash", systemImage: "arrow.up.right.square")
                            .frame(maxWidth: .infinity).padding(.vertical, 12)
                    }
                    .buttonStyle(.borderedProminent)
                    Text("Для реального подключения потребуется авторизация Telegram. Не отправляй API Hash или коды входа посторонним.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                .padding(16)
                .background(Color(red: 0.085, green: 0.105, blue: 0.15))
                .clipShape(RoundedRectangle(cornerRadius: 18))
            }.padding(20)
        }
    }
}
