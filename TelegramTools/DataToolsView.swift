import SwiftUI

struct DataToolsView: View {
    @ObservedObject var auth: AuthViewModel
    @ObservedObject var report: ReportRunner
    let openAccount: () -> Void
    @ObservedObject var archiveStore: OfflineArchiveStore
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    NavigationLink {
                        OfflineArchiveView(store: archiveStore)
                    } label: {
                        Label("Локальный архив", systemImage: "calendar")
                    }
                }
                if auth.step != .ready {
                    Section {
                        Label("Для работы с Telegram нужен вход", systemImage: "person.crop.circle")
                        Button("Открыть аккаунт", action: openAccount)
                    }
                } else {
                    Section {
                        HStack {
                            Text(auth.myName.isEmpty ? "Telegram" : auth.myName)
                            Spacer()
                            Label("Подключён", systemImage: "checkmark.circle.fill").font(.caption).foregroundStyle(.green)
                        }
                    }
                    Section("Итоги года") {
                        Label("Временно недоступны", systemImage: "pause.circle")
                        Text("Проверяем проблему с сессиями. Расчёт отключён.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    FolderToolsView(auth: auth, report: report)
                    Section("Экспорт переписки") {
                        Button("Загрузить чаты") {
                            if let client = auth.client { report.loadChats(client: client) }
                        }.disabled(report.isRunning)
                        DisclosureGroup("Что сохраняется") {
                            Text("Доступные сообщения и сведения о вложениях в JSON. Медиафайлы не скачиваются.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        ForEach(report.chats) { chat in
                            Button(chat.title) {
                                if let client = auth.client {
                                    report.export(client: client, chat: chat, accountId: auth.myId)
                                }
                            }.disabled(report.isRunning || auth.myId == 0)
                        }
                        if let url = report.exportURL { ShareLink("Сохранить JSON", item: url) }
                    }
                    if report.isRunning {
                        Section("Выполнение") {
                            Text("Сообщений: \(report.exportedCount)")
                            HStack {
                                Button(report.isPaused ? "Продолжить" : "Пауза") { report.isPaused.toggle() }
                                Spacer()
                                Button("Остановить", role: .destructive) { report.stop() }
                            }
                        }
                    }
                    if !report.log.isEmpty {
                        Section {
                            DisclosureGroup("Журнал") {
                                Text(report.log).font(.caption).textSelection(.enabled)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Данные")
            .navigationBarTitleDisplayMode(.inline)
            .scrollContentBackground(.hidden)
            .background(DashboardStyle.background)
        }
    }
}
