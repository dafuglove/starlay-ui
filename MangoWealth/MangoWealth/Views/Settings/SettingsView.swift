import SwiftUI
import SwiftData

struct SettingsView: View {
    @EnvironmentObject var authManager: AuthenticationManager
    @Environment(\.modelContext) private var context

    @Query private var evmWallets: [EVMWallet]
    @Query private var svmWallets: [SVMWallet]
    @Query private var cexAccounts: [CEXAccount]

    @State private var selectedTab = 0

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("", selection: $selectedTab) {
                    Text("Kết nối").tag(0)
                    Text("Bảo mật").tag(1)
                    Text("iCloud").tag(2)
                }
                .pickerStyle(.segmented)
                .padding()

                TabView(selection: $selectedTab) {
                    ConnectionsTab()
                        .tag(0)
                    SecurityTab()
                        .tag(1)
                    iCloudTab()
                        .tag(2)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
            }
            .background(Color.black.ignoresSafeArea())
            .navigationTitle("Cài đặt")
            .navigationBarTitleDisplayMode(.large)
        }
    }
}

// MARK: - Connections Tab

struct ConnectionsTab: View {
    @State private var binanceKey    = ""
    @State private var binanceSecret = ""
    @State private var bybitKey      = ""
    @State private var bybitSecret   = ""
    @State private var nansenKey     = ""
    @State private var zerionKey     = ""
    @State private var heliusKey     = ""
    @State private var saved         = false

    var body: some View {
        Form {
            Section("Binance") {
                apiKeyField("API Key", binding: $binanceKey,    actual: KeychainService.shared.binanceApiKey)
                apiKeyField("Secret Key", binding: $binanceSecret, actual: KeychainService.shared.binanceSecretKey, isSecret: true)
            }

            Section("Bybit") {
                apiKeyField("API Key", binding: $bybitKey,    actual: KeychainService.shared.bybitApiKey)
                apiKeyField("Secret Key", binding: $bybitSecret, actual: KeychainService.shared.bybitSecretKey, isSecret: true)
            }

            Section("Nansen (EVM tokens)") {
                apiKeyField("API Key", binding: $nansenKey, actual: KeychainService.shared.nansenApiKey)
            }

            Section("Zerion (DeFi positions)") {
                apiKeyField("API Key", binding: $zerionKey, actual: KeychainService.shared.zerionApiKey)
            }

            Section(header: Text("Helius (Solana)"),
                    footer: Text("Tất cả API keys được lưu trong iOS Keychain — không đồng bộ iCloud.")) {
                apiKeyField("API Key", binding: $heliusKey, actual: KeychainService.shared.heliusApiKey)
            }

            Section {
                Button {
                    saveKeys()
                } label: {
                    HStack {
                        Spacer()
                        Text(saved ? "✓ Đã lưu" : "Lưu API Keys")
                            .font(.body.weight(.semibold))
                            .foregroundColor(saved ? .mangoGreen : .mangoOrange)
                        Spacer()
                    }
                }
            }
            .listRowBackground(Color.mangoCard)
        }
        .scrollContentBackground(.hidden)
        .background(Color.black)
    }

    private func apiKeyField(_ label: String, binding: Binding<String>, actual: String?, isSecret: Bool = false) -> some View {
        HStack {
            Text(label)
                .foregroundColor(.white)
                .frame(minWidth: 80, alignment: .leading)
            if isSecret {
                SecureField(actual.map { String(repeating: "•", count: min($0.count, 16)) } ?? "Chưa cấu hình",
                           text: binding)
                    .foregroundColor(.mangoOrange)
                    .multilineTextAlignment(.trailing)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
            } else {
                TextField(actual.map { String($0.prefix(8)) + "..." } ?? "Chưa cấu hình",
                         text: binding)
                    .foregroundColor(.mangoOrange)
                    .multilineTextAlignment(.trailing)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
            }
        }
        .listRowBackground(Color.mangoCard)
    }

    private func saveKeys() {
        let ks = KeychainService.shared
        if !binanceKey.isEmpty    { ks.binanceApiKey    = binanceKey }
        if !binanceSecret.isEmpty { ks.binanceSecretKey = binanceSecret }
        if !bybitKey.isEmpty      { ks.bybitApiKey      = bybitKey }
        if !bybitSecret.isEmpty   { ks.bybitSecretKey   = bybitSecret }
        if !nansenKey.isEmpty     { ks.nansenApiKey     = nansenKey }
        if !zerionKey.isEmpty     { ks.zerionApiKey     = zerionKey }
        if !heliusKey.isEmpty     { ks.heliusApiKey     = heliusKey }

        binanceKey    = ""
        binanceSecret = ""
        bybitKey      = ""
        bybitSecret   = ""
        nansenKey     = ""
        zerionKey     = ""
        heliusKey     = ""

        withAnimation { saved = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            withAnimation { saved = false }
        }
    }
}

// MARK: - Security Tab

struct SecurityTab: View {
    @EnvironmentObject var authManager: AuthenticationManager
    @State private var oldPin    = ""
    @State private var newPin    = ""
    @State private var confirmPin = ""
    @State private var pinMessage: String?
    @State private var pinSuccess = false

    var body: some View {
        Form {
            Section("Face ID") {
                Toggle("Kích hoạt Face ID", isOn: Binding(
                    get: { authManager.isFaceIDEnabled },
                    set: { authManager.isFaceIDEnabled = $0 }
                ))
                .tint(.mangoOrange)
                .disabled(!authManager.canUseBiometrics)
                .listRowBackground(Color.mangoCard)

                if !authManager.canUseBiometrics {
                    Text("Thiết bị không hỗ trợ Face ID hoặc chưa được cấu hình.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .listRowBackground(Color.mangoCard)
                }
            }

            Section("Đổi mã PIN") {
                secureRow("Mã PIN hiện tại", binding: $oldPin)
                secureRow("Mã PIN mới (6 số)", binding: $newPin)
                secureRow("Nhập lại mã PIN mới", binding: $confirmPin)

                Button {
                    changePIN()
                } label: {
                    HStack {
                        Spacer()
                        Text("Đổi mã PIN")
                            .font(.body.weight(.semibold))
                            .foregroundColor(.mangoOrange)
                        Spacer()
                    }
                }

                if let msg = pinMessage {
                    Text(msg)
                        .font(.caption)
                        .foregroundColor(pinSuccess ? .mangoGreen : .mangoRed)
                }
            }

            Section(footer: Text("Khoá tự động sau 30 giây ở background. Sai PIN 5 lần → khoá 60 giây.")) {
                HStack {
                    Text("Khoá tự động")
                    Spacer()
                    Text("30 giây")
                        .foregroundColor(.secondary)
                }
                .listRowBackground(Color.mangoCard)

                Button {
                    authManager.lock()
                } label: {
                    HStack {
                        Spacer()
                        Label("Khoá ngay", systemImage: "lock.fill")
                            .foregroundColor(.mangoRed)
                        Spacer()
                    }
                }
                .listRowBackground(Color.mangoCard)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.black)
    }

    private func secureRow(_ label: String, binding: Binding<String>) -> some View {
        HStack {
            Text(label)
                .foregroundColor(.white)
            Spacer()
            SecureField("", text: binding)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .foregroundColor(.mangoOrange)
                .frame(width: 120)
        }
        .listRowBackground(Color.mangoCard)
    }

    private func changePIN() {
        pinMessage = nil
        guard oldPin.count == 6, newPin.count == 6, confirmPin == newPin else {
            pinSuccess = false
            pinMessage = newPin.count < 6 ? "Mã PIN phải đủ 6 số" : "Mã PIN xác nhận không khớp"
            return
        }
        if authManager.changePasscode(old: oldPin, new: newPin) {
            pinSuccess = true
            pinMessage = "Đổi mã PIN thành công"
            oldPin = ""; newPin = ""; confirmPin = ""
        } else {
            pinSuccess = false
            pinMessage = "Mã PIN hiện tại không đúng"
        }
    }
}

// MARK: - iCloud Tab

struct iCloudTab: View {
    @Query private var goldAssets: [GoldAsset]
    @Query private var cashAssets: [CashAsset]
    @Query private var evmWallets: [EVMWallet]
    @Query private var snapshots:  [PriceSnapshot]

    var body: some View {
        Form {
            Section("Trạng thái đồng bộ iCloud") {
                infoRow("Tài khoản iCloud", value: "Đang đồng bộ", icon: "icloud.fill", color: .mangoGreen)
                infoRow("Container", value: AppConstants.iCloudContainer, icon: "cylinder.split.1x2")
            }

            Section("Dữ liệu được đồng bộ") {
                syncRow("Tài sản", count: goldAssets.count + cashAssets.count, icon: "chart.pie")
                syncRow("Ví EVM/SVM", count: evmWallets.count, icon: "cube")
                syncRow("Lịch sử giá", count: snapshots.count, icon: "clock")
            }

            Section("Không đồng bộ (bảo mật)") {
                noSyncRow("API Keys CEX/DeFi", note: "iOS Keychain")
                noSyncRow("Mã PIN", note: "iOS Keychain")
            }

            Section(footer: Text("iCloud đồng bộ tự động khi có kết nối mạng. API keys và mã PIN được lưu cục bộ trong Keychain để đảm bảo bảo mật.")) {
                EmptyView()
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.black)
    }

    private func infoRow(_ label: String, value: String, icon: String, color: Color = .mangoOrange) -> some View {
        HStack {
            Label(label, systemImage: icon)
                .foregroundColor(.white)
            Spacer()
            Text(value)
                .font(.caption)
                .foregroundColor(color)
        }
        .listRowBackground(Color.mangoCard)
    }

    private func syncRow(_ label: String, count: Int, icon: String) -> some View {
        HStack {
            Label(label, systemImage: icon)
                .foregroundColor(.white)
            Spacer()
            HStack(spacing: 4) {
                Circle().fill(Color.mangoGreen).frame(width: 6, height: 6)
                Text("\(count) mục")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .listRowBackground(Color.mangoCard)
    }

    private func noSyncRow(_ label: String, note: String) -> some View {
        HStack {
            Label(label, systemImage: "lock.shield.fill")
                .foregroundColor(.secondary)
            Spacer()
            Text(note)
                .font(.caption)
                .foregroundColor(.mangoOrange)
        }
        .listRowBackground(Color.mangoCard)
    }
}

// MARK: - Previews

#Preview("Cài đặt — Kết nối") {
    SettingsView()
        .environmentObject(AuthenticationManager())
        .modelContainer(makePreviewContainer())
        .preferredColorScheme(.dark)
}

#Preview("Tab Bảo mật") {
    NavigationStack {
        SecurityTab()
            .environmentObject(AuthenticationManager())
    }
    .preferredColorScheme(.dark)
}

#Preview("Tab iCloud") {
    NavigationStack {
        iCloudTab()
            .modelContainer(makePreviewContainer())
    }
    .preferredColorScheme(.dark)
}
