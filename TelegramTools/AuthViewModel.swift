import Foundation
import SwiftUI

/// Аккаунт в приложении. Идентификатор = номер телефона в международном формате.
struct Account: Codable, Identifiable, Equatable {
    var id: String
    var apiId: Int
    var apiHash: String
    var phone: String
}

@MainActor
final class AuthViewModel: ObservableObject {
    enum Step {
        case settings, connecting, code, password, ready, qr
    }

    @Published var qrLink = ""
    private var useQR = false
    @Published var step: Step = .settings
    @Published var accounts: [Account] = []
    @Published var activeId: String?
    @Published var apiId = ""
    @Published var apiHash = ""
    @Published var phone = ""
    @Published var code = ""
    @Published var password = ""
    @Published var log = ""
    @Published var myName = ""
    @Published var errorMessage = ""
    @Published var isSubmitting = false
    @Published var loginHint = ""

    @Published private(set) var myId = 0
    private var pendingCodeHint: String?
    private var tg: TDLibClient?

    var client: TDLibClient? { tg }

    private let accountsKey = "accountsList"
    private let activeKey = "activeAccountId"

    init() {
        apiId = UserDefaults.standard.string(forKey: "login.defaultApiId") ?? ""
        apiHash = UserDefaults.standard.string(forKey: "login.defaultApiHash") ?? ""
        loadAccounts()
        if let acc = accounts.first(where: { $0.id == activeId }) ?? accounts.first {
            activeId = acc.id
            fillFields(acc)
        }
    }

    private var didRestoreSession = false

    /// Starts the saved session once when the root screen appears.
    func restoreSessionIfNeeded() {
        guard !didRestoreSession else { return }
        didRestoreSession = true
        guard tg == nil,
              let account = accounts.first(where: { $0.id == activeId }) else { return }
        useQR = account.phone.isEmpty
        startClient(account)
    }

    // MARK: - Аккаунты

    /// Подключает введённый аккаунт: добавляет его или обновляет.
    func connectQR() {
        guard let id = Int(apiId), id > 0, !apiHash.isEmpty else {
            append("Введи API ID и API Hash."); return
        }
        useQR = true
        qrLink = ""
        let account = Account(id: UUID().uuidString, apiId: id, apiHash: apiHash, phone: "")
        accounts.append(account)
        activeId = account.id
        saveAccounts()
        startClient(account)
    }

    func connect() {
        errorMessage = ""
        useQR = false
        guard let id = Int(apiId.trimmingCharacters(in: .whitespaces)), id > 0,
              !apiHash.trimmingCharacters(in: .whitespaces).isEmpty,
              let normalized = normalizedPhone(phone) else {
            errorMessage = "Проверь API ID, API Hash и номер с кодом страны."
            append(errorMessage)
            return
        }
        let account = Account(id: normalized,
                              apiId: id,
                              apiHash: apiHash.trimmingCharacters(in: .whitespaces),
                              phone: normalized)
        if let index = accounts.firstIndex(where: { $0.id == normalized }) {
            accounts[index] = account
        } else {
            accounts.append(account)
        }
        activeId = account.id
        saveAccounts()
        phone = normalized
        saveAPISettings()
        startClient(account)
    }

    /// Переключает на сохранённый аккаунт.
    func select(_ id: String) {
        guard let account = accounts.first(where: { $0.id == id }) else { return }
        if activeId == id && step == .ready { return }
        useQR = account.phone.isEmpty
        activeId = id
        saveAccounts()
        fillFields(account)
        startClient(account)
    }

    /// Очищает поля, чтобы добавить новый аккаунт.
    func startNewAccount() {
        closeCurrent()
        activeId = nil
        saveAccounts()
        apiId = ""
        apiHash = ""
        phone = ""
        code = ""
        password = ""
        myName = ""
        myId = 0
        step = .settings
    }

    /// Запрашивает код ещё раз (Telegram ограничивает частоту, не чаще раза в минуту).
    func resendCode() {
        sendLogin(["@type": "resendAuthenticationCode", "reason": ["@type": "resendCodeReasonUserRequest"]])
        append("Запросили код повторно.")
    }

    /// Говорит, куда ушёл код: в приложение Telegram на другом устройстве или SMS.
    private func codeHint(_ state: [String: Any]) -> String {
        let info = state["code_info"] as? [String: Any]
        let kind = ((info?["type"] as? [String: Any])?["@type"] as? String) ?? ""
        switch kind {
        case "authenticationCodeTypeTelegramMessage":
            return "Код отправлен в приложение Telegram на твоём другом устройстве."
        case "authenticationCodeTypeSms":
            return "Код отправлен SMS на номер."
        case "authenticationCodeTypeCall", "authenticationCodeTypeFlashCall":
            return "Код придёт звонком."
        default:
            return "Код отправлен."
        }
    }

    func saveAPISettings() {
        UserDefaults.standard.set(apiId, forKey: "login.defaultApiId")
        UserDefaults.standard.set(apiHash, forKey: "login.defaultApiHash")
    }

    func submitCode() {
        sendLogin(["@type": "checkAuthenticationCode", "code": code.trimmingCharacters(in: .whitespacesAndNewlines)])
    }

    func submitPassword() {
        sendLogin(["@type": "checkAuthenticationPassword", "password": password])
    }

    private func sendLogin(_ request: [String: Any]) {
        guard !isSubmitting, let client = tg else { return }
        errorMessage = ""
        isSubmitting = true
        client.send(request) { [weak self, weak client] result in
            Task { @MainActor in
                guard let self, let client, self.tg === client else { return }
                self.isSubmitting = false
                if case .failure(let error) = result {
                    self.errorMessage = (error as? TDError)?.message ?? error.localizedDescription
                }
            }
        }
    }

    // MARK: - Клиент TDLib

    private func startClient(_ account: Account) {
        closeCurrent()
        errorMessage = ""
        isSubmitting = false
        loginHint = ""
        myId = 0
        myName = ""
        code = ""
        password = ""

        let client = TDLibClient()
        client.onUpdate = { [weak self, weak client] update in
            Task { @MainActor in
                guard let self, let client, self.tg === client else { return }
                self.handle(update, account: account)
            }
        }
        tg = client
        step = .connecting
        client.startReceiving()
        client.send(["@type": "setLogVerbosityLevel", "new_verbosity_level": 1])
    }

    private func closeCurrent() {
        if let old = tg {
            old.send(["@type": "close"])
            old.stop()
        }
        tg = nil
    }

    private func handle(_ update: [String: Any], account: Account) {
        switch update["@type"] as? String {
        case "updateAuthorizationState":
            guard let state = update["authorization_state"] as? [String: Any],
                  let type = state["@type"] as? String else { return }
            if type == "authorizationStateWaitCode" {
                pendingCodeHint = codeHint(state)
                loginHint = pendingCodeHint ?? ""
            }
            if type == "authorizationStateWaitOtherDeviceConfirmation" {
                qrLink = state["link"] as? String ?? ""
                step = .qr
            }
            authorizationChanged(type, account: account)
        case "user":
            myName = (update["first_name"] as? String) ?? ""
            myId = (update["id"] as? NSNumber)?.intValue ?? 0
            append("Вошли как \(myName).")
        case "error":
            errorMessage = update["message"] as? String ?? "Ошибка Telegram"
            isSubmitting = false
            append("Ошибка: \(update["message"] as? String ?? "неизвестная")")
        default:
            break
        }
    }

    private func authorizationChanged(_ type: String, account: Account) {
        switch type {
        case "authorizationStateWaitTdlibParameters":
            tg?.send(tdlibParameters(for: account))
        case "authorizationStateWaitPhoneNumber":
            if useQR {
                tg?.send(["@type": "requestQrCodeAuthentication", "other_user_ids": []])
            } else {
                tg?.send(["@type": "setAuthenticationPhoneNumber", "phone_number": account.phone])
            }
        case "authorizationStateWaitCode":
            isSubmitting = false
            step = .code
            append(pendingCodeHint ?? "Код отправлен.")
        case "authorizationStateWaitPassword":
            isSubmitting = false
            step = .password
            append("Нужен пароль двухэтапной проверки.")
        case "authorizationStateReady":
            qrLink = ""
            code = ""
            password = ""
            step = .ready
            isSubmitting = false
            errorMessage = ""
            tg?.send(["@type": "getMe"])
        case "authorizationStateLoggingOut", "authorizationStateClosed":
            step = .settings
            myId = 0
            myName = ""
            isSubmitting = false
            errorMessage = "Подключение завершено. Проверь сессию в Telegram."
        default:
            break
        }
    }

    private func tdlibParameters(for account: Account) -> [String: Any] {
        // У каждого аккаунта своя папка с данными TDLib
        let dir = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("tdlib", isDirectory: true)
            .appendingPathComponent(account.id, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return [
            "@type": "setTdlibParameters",
            "use_test_dc": false,
            "database_directory": dir.path,
            "files_directory": dir.path,
            "use_file_database": false,
            "use_chat_info_database": true,
            "use_message_database": false,
            "use_secret_chats": false,
            "api_id": account.apiId,
            "api_hash": account.apiHash,
            "system_language_code": "ru",
            "device_model": "iPhone",
            "system_version": "iOS",
            "application_version": "1.0",
            "enable_storage_optimizer": true,
        ]
    }

    // MARK: - Хранение

    private func saveAccounts() {
        if let data = try? JSONEncoder().encode(accounts) {
            UserDefaults.standard.set(data, forKey: accountsKey)
        }
        UserDefaults.standard.set(activeId, forKey: activeKey)
    }

    private func loadAccounts() {
        if let data = UserDefaults.standard.data(forKey: accountsKey),
           let list = try? JSONDecoder().decode([Account].self, from: data) {
            accounts = list
        } else if let rawPhone = UserDefaults.standard.string(forKey: "phone"),
                  let normalized = normalizedPhone(rawPhone),
                  let hash = UserDefaults.standard.string(forKey: "apiHash"),
                  let idText = UserDefaults.standard.string(forKey: "apiId"),
                  let id = Int(idText) {
            // Миграция со старой версии, где был один аккаунт
            accounts = [Account(id: normalized, apiId: id, apiHash: hash, phone: normalized)]
            saveAccounts()
        }
        activeId = UserDefaults.standard.string(forKey: activeKey) ?? activeId
    }

    private func fillFields(_ acc: Account) {
        apiId = String(acc.apiId)
        apiHash = acc.apiHash
        phone = acc.phone
    }

    /// Принимает номер с пробелами, скобками, дефисами и точками.
    /// Возвращает вид "+380671234567" или nil, если номер не похож на настоящий.
    private func normalizedPhone(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let digits = trimmed.filter { $0.isASCII && $0.isNumber }
        guard (7...15).contains(digits.count) else { return nil }
        return "+" + String(digits)
    }

    private func append(_ text: String) {
        log += text + "\n"
    }
}
