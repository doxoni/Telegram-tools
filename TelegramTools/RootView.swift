import SwiftUI

struct RootView: View {
    @EnvironmentObject private var appState: AppState
    @State private var selectedTab = 0
    @StateObject private var dataAuth = AuthViewModel()
    @StateObject private var dataReport = ReportRunner()
    @StateObject private var archiveStore = OfflineArchiveStore()

    var body: some View {
        ZStack {
            DashboardStyle.background.ignoresSafeArea()
            VStack(spacing: 0) {
                HStack {
                    Label("Telegram Tools", systemImage: "paperplane.fill")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Circle().fill(dataAuth.step == .ready ? .green : .orange).frame(width: 6, height: 6)
                    Text(dataAuth.step == .ready ? "Подключён" : dataAuth.step == .connecting ? "Подключение…" : "Нет подключения")
                        .font(.caption2).foregroundStyle(.secondary)
                }.padding(.horizontal, 18).padding(.vertical, 10)
                Group {
                    switch selectedTab {
                    case 0: home
                    case 1: GiftMarketplaceView(auth: dataAuth, openAccount: { selectedTab = 4 })
                    case 2: AISettingsView()
                    case 3: DataToolsView(auth: dataAuth, report: dataReport, openAccount: { selectedTab = 4 }, archiveStore: archiveStore)
                    default: AccountView(auth: dataAuth, report: dataReport)
                    }
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
                HStack(spacing: 0) {
                    tab("square.grid.2x2", "Главная", 0)
                    tab("gift", "Подарки", 1)
                    tab("sparkles", "ИИ", 2)
                    tab("doc.text", "Данные", 3)
                    tab("person.crop.circle", "Аккаунт", 4)
                }
                .padding(.top, 8).padding(.bottom, 6)
                .background(DashboardStyle.panel)
            }
        }
        .tint(DashboardStyle.accent)
        .controlSize(.small)
        .task { dataAuth.restoreSessionIfNeeded() }
        .onChange(of: dataAuth.step) { step in
            appState.isConnected = step == .ready
            if step != .ready {
                dataReport.stop()
                dataReport.folderDraft = nil
                dataReport.chats = []
                dataReport.exportURL = nil
                dataReport.yearReport = nil
            } else if !dataAuth.phone.isEmpty {
                appState.addAccount(phone: dataAuth.phone)
            }
        }
    }

    private var home: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Инструменты").font(.title2.bold())
                    Button { selectedTab = 4 } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "person.crop.circle.fill").font(.largeTitle)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(dataAuth.myName.isEmpty ? "Telegram-аккаунт" : dataAuth.myName).font(.headline)
                                Text(dataAuth.step == .ready ? "Подключён" : "Открыть аккаунт").font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").font(.caption)
                        }.dashboardCard()
                    }.buttonStyle(.plain)
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        NavigationLink { UsernameFinderView() } label: {
                            DashboardTile(title: "Username", icon: "at", subtitle: "Генератор имён")
                        }
                        NavigationLink { CleanupView(auth: dataAuth) } label: {
                            DashboardTile(title: "Очистка", icon: "broom", subtitle: "Боты из поиска")
                        }
                        Button { selectedTab = 1 } label: {
                            DashboardTile(title: "Подарки", icon: "gift", subtitle: "Telegram Marketplace")
                        }
                        Button { selectedTab = 3 } label: {
                            DashboardTile(title: "Данные", icon: "doc.text", subtitle: "Папки и экспорт")
                        }
                    }.buttonStyle(.plain)
                }.padding(18)
            }
            .background(DashboardStyle.background)
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private func tab(_ icon: String, _ title: String, _ index: Int) -> some View {
        Button { selectedTab = index } label: {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 18))
                Text(title).font(.system(size: 10, weight: .medium))
            }
            .frame(maxWidth: .infinity, minHeight: 42)
            .foregroundStyle(selectedTab == index ? DashboardStyle.accent : .gray)
        }.buttonStyle(.plain)
    }
}
