import SwiftUI

struct CleanupView: View {
    private let sections: [(String, String, String)] = [
        ("Личные чаты", "bubble.left.and.bubble.right", "Переписки и диалоги"),
        ("Группы", "person.3", "Группы, в которых состоит аккаунт"),
        ("Каналы", "megaphone", "Подписки на каналы"),
        ("Контакты", "person.crop.rectangle.stack", "Сохранённые контакты"),
        ("Заблокированные", "hand.raised", "Список заблокированных"),
        ("Подозрительные боты", "exclamationmark.shield", "Боты с признаками спама, мошенничества или навязчивых рассылок")
    ]

    @State private var selected = Set<String>()
    @State private var showConnectionAlert = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Telegram Cleanup").font(.system(size: 27, weight: .bold))
                    Text("Выбери, какие данные нужно обработать").font(.subheadline).foregroundStyle(.secondary)
                }

                HStack {
                    Button("Выбрать всё") { selected = Set(sections.map(\.0)) }
                    Spacer()
                    Button("Сбросить") { selected.removeAll() }
                }
                .font(.caption.weight(.semibold))

                VStack(spacing: 10) {
                    ForEach(sections, id: \.0) { item in
                        Toggle(isOn: Binding(
                            get: { selected.contains(item.0) },
                            set: { enabled in
                                if enabled { selected.insert(item.0) }
                                else { selected.remove(item.0) }
                            }
                        )) {
                            HStack(spacing: 12) {
                                Image(systemName: item.1).font(.system(size: 18)).foregroundStyle(.blue)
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

                Button {
                    showConnectionAlert = true
                } label: {
                    Label("Подготовить очистку (\(selected.count))", systemImage: "trash")
                        .frame(maxWidth: .infinity).padding(.vertical, 13)
                }
                .buttonStyle(.borderedProminent)
                .disabled(selected.isEmpty)

                Label("Выбор категорий уже работает. Реальное получение списков и удаление пока заблокированы: в текущей сборке нет подключённой TDLib/авторизации. Ничего не удаляется без предварительного просмотра и отдельного подтверждения.", systemImage: "info.circle")
                    .font(.caption).foregroundStyle(.secondary).padding(12)
                    .background(Color.orange.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }.padding(20)
        }
        .alert("Telegram ещё не подключён", isPresented: $showConnectionAlert) {
            Button("Понятно", role: .cancel) { }
        } message: {
            Text("Выбрано категорий: \(selected.count). Сначала нужно подключить TDLib и авторизовать аккаунт. До этого приложение не будет выполнять удаление.")
        }
    }
}
