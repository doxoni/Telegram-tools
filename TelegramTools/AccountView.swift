import SwiftUI

struct AccountView: View {
    @EnvironmentObject private var appState: AppState
    @ObservedObject var auth: AuthViewModel
    @ObservedObject var report: ReportRunner
    @State private var sheet: AccountSheet?
    private enum AccountSheet: String, Identifiable {
        case login, accounts, api, sessions
        var id: String { rawValue }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Аккаунт").font(.title2.bold())
                HStack(spacing: 12) {
                    Text(auth.myName.isEmpty ? "TG" : String(auth.myName.prefix(1)))
                        .font(.headline).frame(width: 46, height: 46)
                        .background(DashboardStyle.accent.opacity(0.2))
                        .clipShape(Circle())
                    VStack(alignment: .leading, spacing: 4) {
                        Text(auth.myName.isEmpty ? "Telegram" : auth.myName).font(.headline)
                        if !auth.phone.isEmpty { Text(auth.phone).font(.caption).foregroundStyle(.secondary) }
                        Label(auth.step == .ready ? "Подключён" : auth.step == .connecting ? "Подключение…" : "Требуется вход",
                              systemImage: auth.step == .ready ? "checkmark.circle.fill" : "circle")
                            .font(.caption).foregroundStyle(auth.step == .ready ? .green : .orange)
                    }
                    Spacer()
                    if auth.step == .connecting { ProgressView() }
                }.dashboardCard()
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    Button { sheet = .accounts } label: { DashboardTile(title: "Сменить", icon: "arrow.left.arrow.right") }
                    Button { sheet = .login } label: { DashboardTile(title: "Добавить", icon: "plus") }
                    Button { sheet = .sessions } label: { DashboardTile(title: "Сессии", icon: "laptopcomputer.and.iphone") }
                        .disabled(auth.step != .ready)
                    Button { sheet = .api } label: { DashboardTile(title: "API", icon: "chevron.left.forwardslash.chevron.right") }
                }
                .buttonStyle(.plain)
                .disabled(report.isRunning)
                if auth.step != .ready {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Вход в аккаунт").font(.headline)
                        Text(auth.step == .connecting ? "Восстанавливаем сохранённую сессию." : "Номер, код и пароль — по шагам.")
                            .font(.caption).foregroundStyle(.secondary)
                        Button(auth.step == .code || auth.step == .password || auth.step == .qr ? "Продолжить вход" : "Войти") { sheet = .login }
                            .buttonStyle(.borderedProminent).disabled(auth.step == .connecting)
                    }.frame(maxWidth: .infinity, alignment: .leading).dashboardCard()
                }
                if !auth.errorMessage.isEmpty { Text(auth.errorMessage).font(.caption).foregroundStyle(.orange) }
                DisclosureGroup("Аккаунты для Username") {
                    if appState.accounts.isEmpty {
                        Text("После входа аккаунт появится здесь.").font(.caption).foregroundStyle(.secondary)
                    }
                    ForEach(appState.accounts) { account in
                        HStack {
                            Toggle(account.title, isOn: Binding(
                                get: { appState.accounts.first(where: { $0.id == account.id })?.isSelected ?? false },
                                set: { appState.toggleAccount(account.id, selected: $0) }
                            )).font(.subheadline)
                            Button(role: .destructive) { appState.removeAccount(account.id) } label: {
                                Image(systemName: "minus.circle")
                            }.buttonStyle(.plain).accessibilityLabel("Убрать из пула")
                        }.padding(.vertical, 4)
                    }
                }.dashboardCard()
                if report.isRunning {
                    Text("Дождись завершения текущей задачи, чтобы сменить аккаунт.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }.padding(18)
        }
        .sheet(item: $sheet) { item in
            NavigationStack {
                Group {
                    switch item {
                    case .login: LoginFlowView(auth: auth)
                    case .api: TelegramAPISettingsView(auth: auth)
                    case .accounts: savedAccounts
                    case .sessions: TelegramSessionsView(auth: auth)
                    }
                }
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Закрыть") { sheet = nil } } }
            }
            .tint(DashboardStyle.accent)
            .presentationDetents([.medium, .large])
        }
    }

    private var savedAccounts: some View {
        List {
            if auth.accounts.isEmpty {
                Text("Сохранённых аккаунтов пока нет.").foregroundStyle(.secondary)
            }
            ForEach(auth.accounts) { account in
                Button {
                    if auth.activeId == account.id && auth.step == .ready {
                        sheet = nil
                    } else {
                        auth.select(account.id)
                        sheet = .login
                    }
                } label: {
                    HStack {
                        Label(account.phone.isEmpty ? "Вход через QR" : account.phone, systemImage: "person.crop.circle")
                        Spacer()
                        if auth.activeId == account.id { Image(systemName: "checkmark") }
                    }.frame(minHeight: 36)
                }
            }
        }.navigationTitle("Сохранённые аккаунты")
    }
}

struct TelegramAPISettingsView: View {
    @ObservedObject var auth: AuthViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var apiID = ""
    @State private var apiHash = ""
    var body: some View {
        Form {
            Section("Telegram API") {
                TextField("API ID", text: $apiID).keyboardType(.numberPad)
                SecureField("API Hash", text: $apiHash).textInputAutocapitalization(.never).autocorrectionDisabled()
                Link("Получить API ID и Hash", destination: URL(string: "https://my.telegram.org/apps")!)
            }
            Section {
                Button("Сохранить") {
                    auth.apiId = apiID.trimmingCharacters(in: .whitespacesAndNewlines)
                    auth.apiHash = apiHash.trimmingCharacters(in: .whitespacesAndNewlines)
                    auth.saveAPISettings()
                    dismiss()
                }.disabled((Int(apiID) ?? 0) <= 0 || apiHash.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .navigationTitle("Настройки API")
        .onAppear { apiID = auth.apiId; apiHash = auth.apiHash }
    }
}

struct LoginFlowView: View {
    @ObservedObject var auth: AuthViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var phone = ""
    @State private var apiID = ""
    @State private var apiHash = ""
    @State private var showAPI = false
    @State private var started = false
    @State private var cooldown = 0

    private var validAPI: Bool {
        (Int(apiID.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0) > 0 && !apiHash.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        Form {
            if auth.step == .ready && started {
                Section { Label("Вход выполнен", systemImage: "checkmark.circle.fill").foregroundStyle(.green) }
            } else if [.connecting, .code, .password, .qr].contains(auth.step) {
                Section {
                    switch auth.step {
                    case .connecting: ProgressView("Подключение…")
                    case .code:
                        Text("Код подтверждения").font(.headline)
                        if !auth.loginHint.isEmpty { Text(auth.loginHint).font(.caption).foregroundStyle(.secondary) }
                        TextField("Код", text: $auth.code)
                            .keyboardType(.numberPad).textContentType(.oneTimeCode)
                        Button("Подтвердить") { auth.submitCode() }
                            .disabled(auth.code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || auth.isSubmitting)
                        Button(cooldown > 0 ? "Повторить через \(cooldown) с" : "Запросить код повторно") {
                            auth.resendCode()
                            cooldown = 60
                        }.disabled(cooldown > 0 || auth.isSubmitting)
                    case .password:
                        Text("Двухэтапная проверка").font(.headline)
                        SecureField("Пароль Telegram", text: $auth.password).textContentType(.password)
                        Button("Войти") { auth.submitPassword() }.disabled(auth.password.isEmpty || auth.isSubmitting)
                    case .qr:
                        Text("Подтверждение на другом устройстве").font(.headline)
                        if let url = URL(string: auth.qrLink) {
                            Link("Открыть подтверждение в Telegram", destination: url)
                            ShareLink("Передать ссылку на своё устройство", item: url)
                        }
                        Text("Для .session / tdata используй помощник pc/login_bridge.py на своём ПК.")
                            .font(.caption).foregroundStyle(.secondary)
                    default: EmptyView()
                    }
                    if auth.isSubmitting { ProgressView() }
                }
            } else {
                Section("Номер телефона") {
                    TextField("+380…", text: $phone).keyboardType(.phonePad).textContentType(.telephoneNumber)
                    DisclosureGroup("API ID и Hash", isExpanded: $showAPI) {
                        TextField("API ID", text: $apiID).keyboardType(.numberPad)
                        SecureField("API Hash", text: $apiHash).textInputAutocapitalization(.never).autocorrectionDisabled()
                        Link("Получить API", destination: URL(string: "https://my.telegram.org/apps")!)
                    }
                    Button("Продолжить") {
                        started = true
                        auth.apiId = apiID
                        auth.apiHash = apiHash
                        auth.phone = phone
                        auth.connect()
                    }.disabled(!validAPI || phone.filter(\.isNumber).count < 7)
                    Button("Подтвердить на другом устройстве") {
                        started = true
                        auth.apiId = apiID
                        auth.apiHash = apiHash
                        auth.saveAPISettings()
                        auth.connectQR()
                    }.disabled(!validAPI)
                }
            }
            if !auth.errorMessage.isEmpty {
                Section { Text(auth.errorMessage).font(.caption).foregroundStyle(.red) }
            }
        }
        .navigationTitle("Вход в Telegram")
        .onAppear {
            apiID = auth.apiId
            apiHash = auth.apiHash
            showAPI = !validAPI
            if auth.step != .ready && auth.step != .settings { started = true }
        }
        .onChange(of: auth.step) { step in
            if step == .ready && started { dismiss() }
            if step == .code { cooldown = 60 }
        }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                if cooldown > 0 { cooldown -= 1 }
            }
        }
    }
}

struct TelegramSessionsView: View {
    @ObservedObject var auth: AuthViewModel
    @State private var rows: [SessionRow] = []
    @State private var error = ""
    @State private var loading = false
    struct SessionRow: Identifiable {
        let id: String
        let title: String
        let device: String
        let current: Bool
    }
    var body: some View {
        List {
            if loading { ProgressView("Загрузка…") }
            if !error.isEmpty { Text(error).foregroundStyle(.orange) }
            ForEach(rows) { row in
                VStack(alignment: .leading, spacing: 4) {
                    Text(row.title).font(.subheadline.weight(.semibold))
                    Text(row.device).font(.caption).foregroundStyle(.secondary)
                    if row.current { Text("Это приложение").font(.caption).foregroundStyle(.green) }
                }.padding(.vertical, 4)
            }
        }
        .navigationTitle("Сессии Telegram")
        .task { load() }
    }
    private func load() {
        guard auth.step == .ready, let client = auth.client else {
            error = "Сначала войди в аккаунт."; return
        }
        loading = true
        client.send(["@type": "getActiveSessions"]) { result in
            Task { @MainActor in
                loading = false
                guard auth.client === client, auth.step == .ready else { error = "Аккаунт изменён."; return }
                switch result {
                case .failure(let failure):
                    error = (failure as? TDError)?.message ?? failure.localizedDescription
                case .success(let response):
                    rows = (response["sessions"] as? [[String: Any]] ?? []).enumerated().map { index, row in
                        SessionRow(id: String(index), title: row["application_name"] as? String ?? "Telegram",
                                   device: row["device_model"] as? String ?? "",
                                   current: row["is_current"] as? Bool ?? false)
                    }
                }
            }
        }
    }
}
