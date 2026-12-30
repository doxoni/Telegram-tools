import SwiftUI

struct RootView: View {
    @EnvironmentObject private var appState: AppState
    @State private var selectedTab = 0
    @StateObject private var dataAuth = AuthViewModel()
    @StateObject private var dataReport = ReportRunner()
    @StateObject private var archiveStore = OfflineArchiveStore()

    var body: some View {
        ZStack {
            Color(red: 0.035, green: 0.045, blue: 0.065).ignoresSafeArea()
            VStack(spacing: 0) {
                header
                Group {
                    switch selectedTab {
                    case 0: UsernameFinderView()
                    case 1: CleanupView()
                    case 3: DataToolsView(auth: dataAuth, report: dataReport)
                    case 4: OfflineArchiveView(store: archiveStore)
                    case 5: AISettingsView()
                    case 6: GiftMarketplaceView(auth: dataAuth)
                    default: AccountView()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                bottomBar
            }
        }
        .task { dataAuth.restoreSessionIfNeeded() }
        .tint(Color(red: 0.28, green: 0.62, blue: 0.98))
    }

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 13).fill(Color.blue.opacity(0.2)).frame(width: 42, height: 42)
                Image(systemName: "paperplane.fill").foregroundStyle(.blue).font(.system(size: 19))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("Telegram Tools").font(.system(size: 20, weight: .bold))
                Text("Утилиты для Telegram").font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Circle().fill(dataAuth.step == .ready ? .green : .orange).frame(width: 8, height: 8)
            Text(dataAuth.step == .ready ? "Подключено" : "Не подключено").font(.caption2).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 20).padding(.top, 12).padding(.bottom, 16)
    }

    private var bottomBar: some View {
        HStack(spacing: 0) {
            tab("at", "Username", 0)
            tab("broom.fill", "Боты", 1)
            tab("person.crop.circle", "Аккаунт", 2)
            tab("doc.text", "Данные", 3)
            tab("calendar", "Архив", 4)
            tab("sparkles", "ИИ", 5)
            tab("gift.fill", "NFT", 6)
        }
        .padding(.top, 10).padding(.bottom, 6)
        .background(Color(red: 0.07, green: 0.085, blue: 0.12))
    }

    private func tab(_ icon: String, _ title: String, _ index: Int) -> some View {
        Button { selectedTab = index } label: {
            VStack(spacing: 5) {
                Image(systemName: icon).font(.system(size: 18, weight: .semibold))
                Text(title).font(.system(size: 10, weight: .medium))
            }
            .foregroundStyle(selectedTab == index ? Color.blue : Color.gray)
            .frame(maxWidth: .infinity)
        }
    }
}
