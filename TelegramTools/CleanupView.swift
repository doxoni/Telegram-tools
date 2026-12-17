import SwiftUI

struct CleanupView: View {
    private let sections: [(String, String, String)] = [
        ("Личные чаты", "bubble.left.and.bubble.right", "Удаление переписок и выход из диалогов"),
        ("Группы", "person.3", "Просмотр групп и управление участием"),
        ("Каналы", "megaphone", "Просмотр подписок на каналы"),
        ("Контакты", "person.crop.rectangle.stack", "Управление сохранёнными контактами"),
        ("Заблокированные", "hand.raised", "Просмотр списка заблокированных пользователей")
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Telegram Cleanup").font(.system(size: 27, weight: .bold))
                    Text("Управление данными аккаунта").font(.subheadline).foregroundStyle(.secondary)
                }
                VStack(spacing: 10) {
                    ForEach(sections, id: \.0) { item in
                        HStack(spacing: 13) {
                            Image(systemName: item.1).font(.system(size: 19)).foregroundStyle(.blue)
                                .frame(width: 42, height: 42).background(Color.blue.opacity(0.13)).clipShape(RoundedRectangle(cornerRadius: 12))
                            VStack(alignment: .leading, spacing: 4) {
                                Text(item.0).font(.subheadline.weight(.semibold))
                                Text(item.2).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(.tertiary)
                        }.padding(13).background(Color(red: 0.085, green: 0.105, blue: 0.15)).clipShape(RoundedRectangle(cornerRadius: 15))
                    }
                }
                Label("Раздел очистки пока является интерфейсной заготовкой. Перед удалением данных будут добавлены предварительный просмотр и подтверждение.", systemImage: "info.circle")
                    .font(.caption).foregroundStyle(.secondary).padding(12)
                    .background(Color.orange.opacity(0.08)).clipShape(RoundedRectangle(cornerRadius: 12))
            }.padding(20)
        }
    }
}
