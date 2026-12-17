import SwiftUI

struct UsernameFinderView: View {
    @State private var length = 5
    @State private var targetCount = 10
    @State private var candidates: [String] = []
    @State private var isSearching = false
    @State private var notice = "Сначала добавь и отметь аккаунты в разделе «Аккаунт»."\n    @EnvironmentObject private var appState: AppState

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                titleBlock
                VStack(alignment: .leading, spacing: 14) {
                    Text("Параметры поиска").font(.headline)\n                    Label("\(appState.selectedAccounts.count) выбранных аккаунтов", systemImage: "person.2")\n                        .font(.caption).foregroundStyle(appState.selectedAccounts.isEmpty ? .orange : .green)
                    Picker("Длина имени", selection: $length) {
                        Text("5 символов").tag(5)
                        Text("6 символов").tag(6)
                    }.pickerStyle(.segmented)
                    HStack {
                        Text("Количество результатов")
                        Spacer()
                        Stepper("\(targetCount)", value: $targetCount, in: 1...50).fixedSize()
                    }
                    Button(action: generate) {
                        Label("Сгенерировать имена", systemImage: "sparkles")
                            .frame(maxWidth: .infinity).padding(.vertical, 13)
                    }.buttonStyle(.borderedProminent).disabled(appState.selectedAccounts.isEmpty)
                }.padding(16).background(panel).clipShape(RoundedRectangle(cornerRadius: 18))

                HStack {
                    Text("Результаты").font(.headline)
                    Spacer()
                    Text("\(candidates.count)").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
                if candidates.isEmpty {
                    emptyState
                } else {
                    VStack(spacing: 8) {
                        ForEach(candidates, id: \.self) { name in
                            HStack {
                                Text("@\(name)").font(.system(.body, design: .monospaced).weight(.semibold))
                                Spacer()
                                Label("Ожидает проверки", systemImage: "clock")
                                    .font(.caption2).foregroundStyle(.orange)
                            }.padding(13).background(panel).clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                    }
                }
                Text(notice).font(.caption).foregroundStyle(.secondary).padding(.horizontal, 2)
                Text("Статус «свободно» или «занято» будет показан только после ответа Telegram. Ошибка или FloodWait не будут ошибочно считаться занятым именем.")
                    .font(.caption2).foregroundStyle(.secondary).padding(12)
                    .background(Color.orange.opacity(0.08)).clipShape(RoundedRectangle(cornerRadius: 12))
            }.padding(20)
        }
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Username Finder").font(.system(size: 27, weight: .bold))
            Text("Генерация коротких имён и проверка доступности").font(.subheadline).foregroundStyle(.secondary)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "at.circle").font(.system(size: 34)).foregroundStyle(.blue.opacity(0.8))
            Text("Пока нет имён").font(.subheadline.weight(.semibold))
            Text("Выбери длину и сгенерируй варианты").font(.caption).foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity).padding(.vertical, 30).background(panel).clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var panel: Color { Color(red: 0.085, green: 0.105, blue: 0.15) }

    private func generate() {
        let consonants = Array("bcdfghjklmnpqrstvwxyz")
        let vowels = Array("aeiou")
        var result = Set<String>()
        while result.count < targetCount {
            var value = ""
            for i in 0..<length { value.append((i % 2 == 0 ? consonants : vowels).randomElement()!) }
            result.insert(value)
        }
        candidates = result.sorted()
        notice = "Сгенерировано для пула из \(appState.selectedAccounts.count) выбранных аккаунтов. Проверка занятости заработает после подключения TDLib и авторизации."
    }
}
