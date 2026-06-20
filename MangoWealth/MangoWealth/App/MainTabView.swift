import SwiftUI

struct MainTabView: View {
    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            DashboardView()
                .tabItem { Label("Tổng quan", systemImage: "chart.pie.fill") }
                .tag(0)

            AssetListView()
                .tabItem { Label("Tài sản", systemImage: "list.bullet.rectangle.fill") }
                .tag(1)

            DeFiPositionsView()
                .tabItem { Label("DeFi", systemImage: "arrow.triangle.2.circlepath.circle.fill") }
                .tag(2)

            TransactionLogView()
                .tabItem { Label("Giao dịch", systemImage: "clock.arrow.circlepath") }
                .tag(3)

            AnalyticsView()
                .tabItem { Label("Phân tích", systemImage: "chart.line.uptrend.xyaxis") }
                .tag(4)

            SettingsView()
                .tabItem { Label("Cài đặt", systemImage: "gearshape.fill") }
                .tag(5)
        }
        .tint(.mangoOrange)
    }
}
