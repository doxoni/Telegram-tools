import SwiftUI

struct CleanupView: View {
    @ObservedObject private var auth: AuthViewModel
    @StateObject private var store: BotCleanupService
    @AppStorage("cleanup.searchAlphabets") private var savedAlphabets = "latin,russian,ukrainian,arabic,persian"
    @AppStorage("cleanup.includePublicSearch") private var includePublic = true
    @AppStorage("cleanup.deleteBotChats") private var deleteChats = false
    @State private var selected = Set<Int>()
    @State private var showConfirmation = false
    @State private var confirmedIDs = Set<Int>()
    @State private var confirmedDelete = false

    init(auth: AuthViewModel) {
        self.auth = auth
        _store = StateObject(wrappedValue: BotCleanupService(auth: auth))
    }

    private var alphabets: Set<String> { Set(savedAlphabets.split(separator: ",").map(String.init)) }
    private var selectable: Set<Int> { Set(store.bots.map(\.id)).subtracting(store.processed) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Label("Боты из поиска", systemImage: "broom.fill").font(.title2.bold())
                Text("Ищет ботов по буквам, даже когда переписки уже удалены из списка чатов.")
                    .font(.subheadline).foregroundStyle(.secondary)
                settings
                if auth.step != .ready {
                    Text("Сначала войди в Telegram во вкладке «Аккаунт».")
                        .font(.caption).foregroundStyle(.orange)
                }
                HStack {
                    Button("Найти ботов") {
                        selected = []
                        store.scan(alphabets: alphabets, includePublic: includePublic)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(store.isRunning || auth.step != .ready || alphabets.isEmpty)
                    if store.isRunning {
                        ProgressView()
                        Button("Остановить") { store.stop() }.buttonStyle(.bordered)
                    }
                }
                if !store.status.isEmpty { Text(store.status).font(.caption) }
                if !store.errorMessage.isEmpty {
                    Text(store.errorMessage).font(.caption).foregroundStyle(.orange)
                }
                if !store.bots.isEmpty { results }
            }.padding(18)
        }
        .background(DashboardStyle.background)
        .onDisappear { store.stop() }
        .onChange(of: auth.activeId) { _ in clear() }
        .onChange(of: auth.step) { if $0 != .ready { clear() } }
        .alert(confirmedDelete ? "Заблокировать и удалить переписки?" : "Заблокировать ботов?", isPresented: $showConfirmation) {
            Button("Отмена", role: .cancel) { confirmedIDs = [] }
            Button(confirmedDelete ? "Заблокировать и удалить" : "Заблокировать", role: .destructive) {
                store.block(ids: confirmedIDs, deleteChats: confirmedDelete)
                selected = []
                confirmedIDs = []
            }
        } message: {
            Text("Выбрано ботов: \(confirmedIDs.count). " +
                 (confirmedDelete ? "История переписок будет удалена у тебя без возможности восстановления. " : "") +
                 "Публичные боты могут остаться в глобальном поиске после блокировки.")
        }
    }

    private var settings: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Буквы для поиска").font(.headline)
            ForEach(BotSearchAlphabet.allCases) { alphabet in
                Toggle(alphabet.title, isOn: Binding(
                    get: { alphabets.contains(alphabet.rawValue) },
                    set: { enabled in
                        var ids = alphabets
                        if enabled { ids.insert(alphabet.rawValue) } else { ids.remove(alphabet.rawValue) }
                        savedAlphabets = ids.sorted().joined(separator: ",")
                    }
                ))
            }
            Toggle("Включать глобальный поиск", isOn: $includePublic)
            Text("Проверяются локальный и серверный поиск аккаунта, а также публичная выдача, если включена. Повторы удаляются.")
                .font(.caption2).foregroundStyle(.secondary)
            Text("Telegram ограничивает выдачу: перебор букв не гарантирует нахождение всех ботов. Появление в поиске само по себе не означает спам.")
                .font(.caption2).foregroundStyle(.secondary)
        }.font(.subheadline).dashboardCard().disabled(store.isRunning)
    }

    private var results: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Найдено: \(store.bots.count), выбрано: \(selected.intersection(selectable).count)")
                .font(.subheadline.weight(.semibold))
            HStack {
                Button("Выбрать всех") { selected = selectable }
                Spacer()
                Button("Снять выбор") { selected = [] }
            }.font(.caption).disabled(store.isRunning)
            Toggle("Также удалять переписку у меня", isOn: $deleteChats)
                .font(.subheadline).disabled(store.isRunning)
            Text("Отметь ненужных ботов. Блокировка запретит им писать тебе; из публичного каталога Telegram они не исчезнут.")
                .font(.caption).foregroundStyle(.secondary)
            Button {
                confirmedIDs = selected.intersection(selectable)
                confirmedDelete = deleteChats
                showConfirmation = true
            } label: {
                Label("Заблокировать выбранных", systemImage: "hand.raised.fill")
                    .frame(maxWidth: .infinity, minHeight: 40)
            }
            .buttonStyle(.borderedProminent)
            .disabled(store.isRunning || selected.intersection(selectable).isEmpty || auth.step != .ready)
            LazyVStack(spacing: 10) {
                ForEach(store.bots) { bot in
                    botRow(bot)
                }
            }
        }
    }

    private func botRow(_ bot: CleanupBot) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Toggle(isOn: Binding(
                get: { selected.contains(bot.id) },
                set: { enabled in
                    if enabled { selected.insert(bot.id) } else { selected.remove(bot.id) }
                }
            )) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(bot.title).font(.subheadline.weight(.semibold))
                    if !bot.username.isEmpty {
                        Text("@\(bot.username)").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }.disabled(store.isRunning || store.processed.contains(bot.id))
            Text(bot.source).font(.caption2).foregroundStyle(.secondary)
            if !bot.preview.isEmpty {
                Text(bot.preview).font(.caption).lineLimit(4)
            }
            if let result = store.outcomes[bot.id] {
                Text(result).font(.caption).foregroundStyle(DashboardStyle.accent)
            }
            if !bot.username.isEmpty, let url = URL(string: "https://t.me/\(bot.username)") {
                Link("Открыть профиль", destination: url).font(.caption)
            }
        }.dashboardCard()
    }

    private func clear() {
        showConfirmation = false
        confirmedIDs = []
        selected = []
        store.reset()
    }
}
