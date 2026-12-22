import SwiftUI

struct CleanupView: View {
    private let sections: [(String, String, String)] = [
        ("Личные чаты", "bubble.left.and.bubble.right", "Переписки и диалоги"),
        ("Группы", "person.3", "Группы, в которых состоит аккаунт"),
        ("Каналы", "megaphone", "Подписки на каналы"),
        ("Контакты", "person.crop.rectangle.stack", "Сохранённые контакты"),
        ("Заблокированные", "hand.raised", "Список заблокированных"),
        ("Подозрительные боты", "exclamationmark.shield", "Боты со спамом, мошенническими ссылками или навязчивыми рассылками")
    ]

    @AppStorage("cleanup.deleteBotChats") private var deleteBotChats = false
    @AppStorage("cleanup.blockBots") private var blockBots = true
    @AppStorage("cleanup.previewBeforeAction") private var previewBeforeAction = true
    @AppStorage("cleanup.keepExceptions") private var keepExceptions = true
    @State private var selected = Set<String>()
    @State private var showConnectionAlert = false
    @State private var showOptions = false

    private let selectionKey = "telegram.tools.cleanup.selection.v1"

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Очистка ботов", systemImage: "broom.fill")
                        .font(.system(size: 27, weight: .bold))
                    Text("Найди подозрительных ботов и выбери действие")
                        .font(.subheadline).foregroundStyle(.secondary)
                }

                HStack {
                    Button("Выбрать всё") {
                        selected = Set(sections.map(\.0))
                        saveSelection()
                    }
                    Spacer()
                    Button("Сбросить") {
                        selected.removeAll()
                        saveSelection()
                    }
                }
                .font(.caption.weight(.semibold))

                VStack(spacing: 10) {
                    ForEach(sections, id: \.0) { item in
                        Toggle(isOn: Binding(
                            get: { selected.contains(item.0) },
                            set: { enabled in
                                if enabled { selected.insert(item.0) }
                                else { selected.remove(item.0) }
                                saveSelection()
                            }
                        )) {
                            HStack(spacing: 12) {
                                Image(systemName: item.1)
                                    .font(.system(size: 18)).foregroundStyle(.blue)
                                    .frame(width: 40, height: 40)
                                    .background(Color.blue.opacity(0.13))
                                    .clipShape(RoundedRectangle(cornerRadius: 11))
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(item.0).font(.subheadline.weight(.semibold))
                                    Text(item.2).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                        .tint(.blue)
                        .padding(13)
                        .background(Color(red: 0.085, green: 0.105, blue: 0.15))
                        .clipShape(RoundedRectangle(cornerRadius: 15))
                    }
                }

                Button { showOptions = true } label: {
                    Label("Настройки очистки", systemImage: "gearshape")
                        .frame(maxWidth: .infinity).padding(.vertical, 12)
                }
                .buttonStyle(.bordered)

                Button { showConnectionAlert = true } label: {
                    Label("Начать очистку (\(selected.count))", systemImage: "trash")
                        .frame(maxWidth: .infinity).padding(.vertical, 13)
                }
                .buttonStyle(.borderedProminent)
                .disabled(selected.isEmpty)

                Label("Настройки и выбранные категории сохраняются автоматически. Перед удалением будет показан список объектов для проверки.", systemImage: "checkmark.shield")
                    .font(.caption).foregroundStyle(.secondary).padding(12)
                    .background(Color.green.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .padding(20)
        }
        .onAppear { loadSelection() }
        .sheet(isPresented: $showOptions) {
            NavigationStack {
                Form {
                    Section("Действия с ботами") {
                        Toggle("Удалять переписку с ботом", isOn: $deleteBotChats)
                        Toggle("Блокировать найденных ботов", isOn: $blockBots)
                        Toggle("Показывать список перед действием", isOn: $previewBeforeAction)
                        Toggle("Сохранять исключения", isOn: $keepExceptions)
                    }
                    Section {
                        Text("Все параметры сохраняются автоматически на этом устройстве.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }
                .navigationTitle("Настройки очистки")
                .toolbar { Button("Готово") { showOptions = false } }
            }
        }
        .alert("Telegram ещё не подключён", isPresented: $showConnectionAlert) {
            Button("Понятно", role: .cancel) { }
        } message: {
            Text("Выбрано категорий: \(selected.count). Сначала подключи TDLib и авторизуй аккаунт. До этого приложение не выполняет удаление.")
        }
    }

    private func saveSelection() {
        UserDefaults.standard.set(Array(selected), forKey: selectionKey)
    }

    private func loadSelection() {
        selected = Set(UserDefaults.standard.stringArray(forKey: selectionKey) ?? [])
    }
}
