import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class OfflineArchiveStore: ObservableObject {
    @Published var archive: OfflineArchive?
    @Published var filename = ""
    @Published var error: String?
    @Published var loading = false
    @Published var selectedDay = Date()

    func open(_ url: URL) {
        guard !loading else { return }
        loading = true
        error = nil
        Task {
            do {
                let parsed = try await Task.detached(priority: .userInitiated) {
                    try ArchiveReader.read(url: url)
                }.value
                archive = parsed
                filename = url.lastPathComponent
                selectedDay = parsed.latestDate ?? Date()
            } catch { self.error = error.localizedDescription }
            loading = false
        }
    }
}
struct OfflineArchiveView: View {
    @ObservedObject var store: OfflineArchiveStore
    @State private var importing = false
    @State private var mode = 0

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button("Открыть JSON из Файлов") { importing = true }.disabled(store.loading)
                    Text("Работает без входа и интернета. Экспорт Telegram Tools или Telegram Desktop, до 50 МБ / 100 000 сообщений. Для облачного файла сначала скачай его в «Файлы».")
                        .font(.caption)
                    if store.loading { ProgressView("Открываем переписку…") }
                    if let error = store.error { Text(error).foregroundStyle(.red) }
                }
                if let archive = store.archive {
                    Section(store.filename) {
                        Text("\(archive.chats.count) чатов · \(archive.messageCount) сообщений")
                        if archive.skipped > 0 {
                            Text("Пропущено сообщений без корректной даты: \(archive.skipped)").foregroundStyle(.orange)
                        }
                        Picker("Просмотр", selection: $mode) {
                            Text("Переписки").tag(0)
                            Text("Календарь").tag(1)
                        }.pickerStyle(.segmented)
                    }
                    if mode == 0 {
                        Section("Переписки") {
                            ForEach(archive.chats) { chat in
                                NavigationLink {
                                    ArchiveChatView(title: chat.title, messages: chat.messages)
                                } label: {
                                    VStack(alignment: .leading) {
                                        Text(chat.title)
                                        Text("\(chat.messages.count) сообщений").font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    } else {
                        Section("Календарь переписок") {
                            DatePicker("День", selection: $store.selectedDay, displayedComponents: .date)
                                .datePickerStyle(.graphical)
                            Text("Даты показаны в часовом поясе устройства. Только сообщения из открытого JSON.")
                                .font(.caption)
                            let groups = archive.messages(on: store.selectedDay)
                            if groups.isEmpty { Text("За этот день сообщений нет.") }
                            ForEach(groups, id: \.chat.id) { group in
                                NavigationLink {
                                    ArchiveChatView(title: group.chat.title, messages: group.messages)
                                } label: {
                                    Text("\(group.chat.title) · \(group.messages.count) сообщений")
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Архив и календарь")
            .fileImporter(isPresented: $importing, allowedContentTypes: [.json], allowsMultipleSelection: false) { result in
                switch result {
                case .success(let urls): if let url = urls.first { store.open(url) }
                case .failure(let error): store.error = error.localizedDescription
                }
            }
        }
    }
}
private struct ArchiveChatView: View {
    let title: String
    let messages: [ArchiveMessage]
    @State private var query = ""
    @State private var visible = 200
    private var filtered: [ArchiveMessage] {
        query.isEmpty ? messages : messages.filter {
            $0.text.localizedCaseInsensitiveContains(query) || $0.sender.localizedCaseInsensitiveContains(query)
        }
    }
    var body: some View {
        List {
            Text("Вложения показаны описанием. Сам JSON не содержит фото и видео.").font(.caption)
            ForEach(filtered.prefix(visible)) { message in
                HStack {
                    if message.outgoing { Spacer(minLength: 30) }
                    VStack(alignment: .leading, spacing: 6) {
                        Text(message.sender).font(.caption.weight(.semibold))
                        if !message.text.isEmpty { Text(message.text).textSelection(.enabled) }
                        if let attachment = message.attachment {
                            Label(attachment, systemImage: "paperclip").font(.caption).foregroundStyle(.secondary)
                        }
                        Text(message.date.formatted(date: .abbreviated, time: .shortened))
                            .font(.caption2).foregroundStyle(.secondary)
                    }
                    .padding(10)
                    .background(message.outgoing ? Color.blue.opacity(0.15) : Color.gray.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    if !message.outgoing { Spacer(minLength: 30) }
                }
            }
            if filtered.count > visible {
                Button("Показать ещё 200 сообщений") { visible += 200 }
            }
            if filtered.isEmpty { Text("Сообщений не найдено.") }
        }
        .navigationTitle(title)
        .searchable(text: $query, prompt: "Текст или отправитель")
        .onChange(of: query) { _ in visible = 200 }
    }
}
