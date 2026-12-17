import SwiftUI

struct FolderToolsView: View {
    @ObservedObject var auth: AuthViewModel
    @ObservedObject var report: ReportRunner
    @State private var rules = FolderRules()
    @State private var confirm = false

    var body: some View {
        Section("Папки по правилам") {
            TextField("Название папки (до 12 символов)", text: $rules.name)
            TextField("Слово в названии чата", text: $rules.keyword)
            Picker("Тип чата", selection: $rules.kind) {
                Text("Любой").tag("all")
                Text("Личные и боты").tag("private")
                Text("Группы").tag("group")
                Text("Каналы").tag("channel")
            }
            Stepper("Нет сообщений \(rules.inactiveDays) дней (0 — без фильтра)",
                    value: $rules.inactiveDays, in: 0...365, step: 5)
            Text("Папка будет создана в Telegram с конкретным списком чатов из предпросмотра. Автоматически добавлять новые чаты она не будет. Статус прочтения не используется.")
                .font(.caption)
            Button("Предпросмотр") {
                if let client = auth.client {
                    report.previewFolder(client: client, accountId: auth.myId, rules: rules)
                }
            }.disabled(report.isRunning || !rules.validName || auth.myId == 0)

            if let draft = report.folderDraft, draft.rules == rules, draft.accountId == auth.myId {
                Text("Предпросмотр: \(draft.chats.count) чатов").font(.headline)
                Text(draft.createdAt, style: .time).font(.caption)
                ForEach(draft.chats) { chat in
                    VStack(alignment: .leading) {
                        Text(chat.title)
                        Text("ID: \(chat.id)").font(.caption2).foregroundStyle(.secondary)
                    }
                }
                if draft.chats.isEmpty { Text("Совпадений нет. Измени правила.") }
                Button("Создать папку с этими чатами") { confirm = true }
                    .disabled(report.isRunning || draft.chats.isEmpty)
            }
        }
        .disabled(report.isRunning)
        .onChange(of: rules) { _ in report.folderDraft = nil; confirm = false }
        .confirmationDialog("Создать папку «\(rules.name)» в Telegram?", isPresented: $confirm, titleVisibility: .visible) {
            Button("Создать после предпросмотра") {
                if let client = auth.client {
                    report.createPreviewedFolder(client: client, accountId: auth.myId, rules: rules)
                }
            }
            Button("Отмена", role: .cancel) {}
        } message: {
            Text("Будут включены только чаты из показанного списка. Переписки и существующие папки не удаляются.")
        }
    }
}
