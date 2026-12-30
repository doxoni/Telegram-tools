import SwiftUI

enum DashboardStyle {
    static let background = Color(red: 0.045, green: 0.055, blue: 0.065)
    static let panel = Color(red: 0.09, green: 0.115, blue: 0.13)
    static let accent = Color(red: 0.13, green: 0.78, blue: 0.78)
}

struct DashboardCard: ViewModifier {
    func body(content: Content) -> some View {
        content.padding(14)
            .background(DashboardStyle.panel)
            .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

extension View {
    func dashboardCard() -> some View { modifier(DashboardCard()) }
}

struct DashboardTile: View {
    let title: String
    let icon: String
    var subtitle = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: icon).font(.system(size: 20)).foregroundStyle(DashboardStyle.accent)
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
            if !subtitle.isEmpty { Text(subtitle).font(.caption).foregroundStyle(.secondary) }
        }
        .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
        .dashboardCard()
    }
}
