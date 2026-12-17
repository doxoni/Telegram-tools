import SwiftUI

struct DataToolsView: View {
    @ObservedObject var auth: AuthViewModel
    @ObservedObject var report: ReportRunner
    var body: some View {
        NavigationStack {
            Form {
                if auth.step != .ready {
                    Section("Вход для экспорта и итогов") {
                        TextField("API ID", text: $auth.apiId).keyboardType(.numberPad)
                        SecureField("API Hash", text: $auth.apiHash)
                        TextField("Телефон с кодом страны", text: $auth.phone).keyboardType(.phonePad)
                        Link("Получить API ID и API Hash", destination: URL(string: "https://my.telegram.org")!)
                        if auth.step == .settings {
                            Button("Войти по номеру") { auth.connect() }
                            Button("Войти через .session / tdata на ПК") { auth.connectQR() }
                            ForEach(auth.accounts) { account in
                                Button(account.phone.isEmpty ? "Сохранённый вход \(account.id.prefix(8))" : account.phone) {
                                    auth.select(account.id)
                                }
                            }
                        }
                        if auth.step == .connecting { ProgressView("Подключение…") }
                        if auth.step == .code {
                            TextField("Код из Telegram", text: $auth.code).keyboardType(.numberPad)
                            Button("Подтвердить код") { auth.submitCode() }
                        }
                        if auth.step == .password {
                            SecureField("Пароль 2FA", text: $auth.password)
                            Button("Подтвердить пароль") { auth.submitPassword() }
                        }
                        if auth.step == .qr, !auth.qrLink.isEmpty {
                            Text("Запусти pc/login_bridge.py на своём компьютере и вставь туда эту ссылку. Сессия остаётся на ПК.")
                            ShareLink("Передать ссылку входа на свой ПК", item: auth.qrLink)
                            Text(auth.qrLink).font(.caption).textSelection(.enabled)
                        }
                        if auth.step != .settings {
                            Button("Отмена") { auth.startNewAccount() }
                        }
                        Text(auth.log).font(.caption)
                    }
                } else {
                    Section("Аккаунт") {
                        Text(auth.myName.isEmpty ? "Получаем профиль…" : auth.myName)
                        Button("Другой аккаунт") {
                            report.folderDraft = nil
                            report.chats = []
                            report.yearReport = nil
                            report.exportURL = nil
                            auth.startNewAccount()
                        }.disabled(report.isRunning)
                    }
                    Section("Личная статистика и итоги года") {
                        Button("Посчитать итоги года") {
                            if let client = auth.client {
                                report.startYearReport(client: client, myId: auth.myId, speed: .normal)
                            }
                        }.disabled(report.isRunning || auth.myId == 0)
                        Text("По доступным личным чатам основной папки за текущий год, включая ботов. Часы и дни — по твоим сообщениям; серия общения — дни с сообщениями в одном чате. Прочтения не учитываются.")
                            .font(.caption)
                        if let lines = report.yearReport {
                            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in Text(line) }
                        }
                    }
                    FolderToolsView(auth: auth, report: report)
                    Section("Экспорт переписки в JSON") {
                        Button("Загрузить список чатов") {
                            if let client = auth.client { report.loadChats(client: client) }
                        }.disabled(report.isRunning)
                        Text("Выбери чат. Сохраняются доступные сообщения и сведения о вложениях, без самих медиафайлов. Формат Telegram Tools, не файл для обратного импорта в Telegram.")
                            .font(.caption)
                        ForEach(report.chats) { chat in
                            Button(chat.title) {
                                if let client = auth.client {
                                    report.export(client: client, chat: chat, accountId: auth.myId)
                                }
                            }.disabled(report.isRunning || auth.myId == 0)
                        }
                        if let url = report.exportURL {
                            ShareLink("Сохранить JSON", item: url)
                        }
                    }
                    if report.isRunning {
                        Section("Выполнение") {
                            Text("Экспортировано: \(report.exportedCount)")
                            Button(report.isPaused ? "Продолжить" : "Пауза") { report.isPaused.toggle() }
                            Button("Отменить", role: .destructive) { report.stop() }
                        }
                    }
                    Section("Состояние") { Text(report.log).font(.caption) }
                }
            }.navigationTitle("Данные Telegram")
        }
    }
}
