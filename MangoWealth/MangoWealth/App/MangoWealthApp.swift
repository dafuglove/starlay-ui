import SwiftUI
import SwiftData

@main
struct MangoWealthApp: App {
    let modelContainer: ModelContainer
    @StateObject private var authManager  = AuthenticationManager()
    @StateObject private var priceService = PriceService()

    init() {
        let schema = Schema([
            GoldAsset.self,
            CashAsset.self,
            SavingsAsset.self,
            StockVNAsset.self,
            BondAsset.self,
            MutualFundAsset.self,
            CryptoAsset.self,
            CEXAccount.self,
            EVMWallet.self,
            SVMWallet.self,
            DeFiPosition.self,
            Transaction.self,
            PriceSnapshot.self,
        ])
        do {
            let config = ModelConfiguration(
                schema: schema,
                isStoredInMemoryOnly: false,
                cloudKitDatabase: .private(AppConstants.iCloudContainer)
            )
            modelContainer = try ModelContainer(for: schema, configurations: config)
        } catch {
            fatalError("ModelContainer failed: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(authManager)
                .environmentObject(priceService)
                .modelContainer(modelContainer)
                .preferredColorScheme(.dark)
        }
    }
}

struct RootView: View {
    @EnvironmentObject var authManager: AuthenticationManager

    var body: some View {
        Group {
            if authManager.isUnlocked {
                MainTabView()
            } else {
                LockView()
            }
        }
        .animation(.easeInOut(duration: 0.25), value: authManager.isUnlocked)
    }
}
