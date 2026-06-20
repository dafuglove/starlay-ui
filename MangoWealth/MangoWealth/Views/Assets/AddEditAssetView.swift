import SwiftUI
import SwiftData

enum AssetFormMode { case add, edit }

struct AddEditAssetView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss)      private var dismiss

    let assetType: AssetType
    let mode: AssetFormMode

    @State private var showDeleteAlert = false

    // Gold
    @State private var goldName      = ""
    @State private var goldType      = GoldType.sjc
    @State private var goldWeight    = ""
    @State private var goldCostPrice = ""
    @State private var goldCurrentPx = ""

    // Cash
    @State private var cashName     = ""
    @State private var cashCurrency = Currency.vnd
    @State private var cashAmount   = ""
    @State private var cashRate     = "1"

    // Savings
    @State private var savName       = ""
    @State private var savBank       = ""
    @State private var savPrincipal  = ""
    @State private var savRate       = ""
    @State private var savTerm       = ""
    @State private var savStartDate  = Date()
    @State private var savAutoRenew  = false

    // Stock VN
    @State private var stTicker   = ""
    @State private var stExchange = StockExchange.hose
    @State private var stShares   = ""
    @State private var stAvgCost  = ""
    @State private var stCurrent  = ""

    // Bond
    @State private var bndName     = ""
    @State private var bndIssuer   = ""
    @State private var bndFace     = ""
    @State private var bndCoupon   = ""
    @State private var bndMaturity = Date().addingTimeInterval(365*24*3600)
    @State private var bndCurrent  = ""

    // Mutual Fund
    @State private var mfFund    = ""
    @State private var mfUnits   = ""
    @State private var mfBuyNAV  = ""
    @State private var mfCurrent = ""

    // Crypto
    @State private var crSymbol  = ""
    @State private var crCgId    = ""
    @State private var crAmount  = ""
    @State private var crAvgCost = ""
    @State private var crCurrent = ""

    // CEX
    @State private var cexName = ""
    @State private var cexType = CEXType.binance

    // EVM Wallet
    @State private var evmLabel   = ""
    @State private var evmAddress = ""

    // SVM Wallet
    @State private var svmLabel   = ""
    @State private var svmAddress = ""

    @State private var validationError: String?

    var title: String { mode == .add ? "Thêm \(assetType.rawValue)" : "Sửa \(assetType.rawValue)" }

    var body: some View {
        NavigationStack {
            Form {
                formContent
                if validationError != nil {
                    Section {
                        Text(validationError!)
                            .foregroundColor(.mangoRed)
                            .font(.caption)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.black)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Huỷ") { dismiss() }
                        .foregroundColor(.secondary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") { save() }
                        .foregroundColor(.mangoOrange)
                        .fontWeight(.semibold)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    @ViewBuilder
    private var formContent: some View {
        switch assetType {
        case .gold:       goldForm
        case .cash:       cashForm
        case .savings:    savingsForm
        case .stockVN:    stockForm
        case .bond:       bondForm
        case .mutualFund: mutualFundForm
        case .crypto:     cryptoForm
        case .cex:        cexForm
        case .evmWallet:  evmForm
        case .svmWallet:  svmForm
        }
    }

    // MARK: - Forms

    private var goldForm: some View {
        Group {
            Section("Thông tin") {
                field("Tên", binding: $goldName, placeholder: "VD: Vàng SJC nhẫn")
                Picker("Loại", selection: $goldType) {
                    ForEach(GoldType.allCases, id: \.self) { Text($0.rawValue) }
                }
            }
            Section("Số lượng & Giá") {
                field("Trọng lượng (chỉ)", binding: $goldWeight, placeholder: "VD: 2.5", keyboard: .decimalPad)
                field("Giá mua (VND/chỉ)", binding: $goldCostPrice, placeholder: "VD: 8500000", keyboard: .numberPad)
                field("Giá hiện tại (VND/chỉ)", binding: $goldCurrentPx, placeholder: "VD: 9000000", keyboard: .numberPad)
            }
        }
    }

    private var cashForm: some View {
        Group {
            Section("Thông tin") {
                field("Tên", binding: $cashName, placeholder: "VD: Tiền mặt tại nhà")
                Picker("Loại tiền", selection: $cashCurrency) {
                    ForEach(Currency.allCases, id: \.self) { Text($0.rawValue) }
                }
            }
            Section("Số dư") {
                field("Số tiền", binding: $cashAmount, placeholder: "VD: 1000000", keyboard: .decimalPad)
                if cashCurrency != .vnd {
                    field("Tỷ giá VND", binding: $cashRate, placeholder: "VD: 25000", keyboard: .decimalPad)
                }
            }
        }
    }

    private var savingsForm: some View {
        Group {
            Section("Thông tin ngân hàng") {
                field("Tên sổ tiết kiệm", binding: $savName, placeholder: "VD: Tiết kiệm 12T")
                field("Tên ngân hàng", binding: $savBank, placeholder: "VD: Vietcombank")
            }
            Section("Chi tiết") {
                field("Vốn gốc (VND)", binding: $savPrincipal, placeholder: "VD: 100000000", keyboard: .numberPad)
                field("Lãi suất (%/năm)", binding: $savRate, placeholder: "VD: 6.5", keyboard: .decimalPad)
                field("Kỳ hạn (tháng)", binding: $savTerm, placeholder: "VD: 12", keyboard: .numberPad)
                DatePicker("Ngày gửi", selection: $savStartDate, displayedComponents: .date)
                Toggle("Tự động tái tục", isOn: $savAutoRenew)
            }
        }
    }

    private var stockForm: some View {
        Group {
            Section("Mã cổ phiếu") {
                field("Mã CK", binding: $stTicker, placeholder: "VD: VNM")
                    .textInputAutocapitalization(.characters)
                Picker("Sàn", selection: $stExchange) {
                    ForEach(StockExchange.allCases, id: \.self) { Text($0.rawValue) }
                }
            }
            Section("Giao dịch") {
                field("Số cổ phần", binding: $stShares, placeholder: "VD: 1000", keyboard: .decimalPad)
                field("Giá vốn TB (VND/CP)", binding: $stAvgCost, placeholder: "VD: 50000", keyboard: .numberPad)
                field("Giá hiện tại (VND/CP)", binding: $stCurrent, placeholder: "VD: 55000", keyboard: .numberPad)
            }
        }
    }

    private var bondForm: some View {
        Group {
            Section("Thông tin trái phiếu") {
                field("Tên", binding: $bndName, placeholder: "VD: TP Chính phủ 5Y")
                field("Tổ chức phát hành", binding: $bndIssuer, placeholder: "VD: Chính phủ VN")
            }
            Section("Chi tiết") {
                field("Mệnh giá (VND)", binding: $bndFace, placeholder: "VD: 100000000", keyboard: .numberPad)
                field("Lãi suất coupon (%)", binding: $bndCoupon, placeholder: "VD: 7.5", keyboard: .decimalPad)
                DatePicker("Ngày đáo hạn", selection: $bndMaturity, displayedComponents: .date)
                field("Giá trị hiện tại (VND)", binding: $bndCurrent, placeholder: "VD: 102000000", keyboard: .numberPad)
            }
        }
    }

    private var mutualFundForm: some View {
        Group {
            Section("Thông tin quỹ") {
                field("Tên quỹ", binding: $mfFund, placeholder: "VD: VFMVSF")
            }
            Section("Giao dịch") {
                field("Số đơn vị", binding: $mfUnits, placeholder: "VD: 1500.5", keyboard: .decimalPad)
                field("NAV mua (VND/đơn vị)", binding: $mfBuyNAV, placeholder: "VD: 25000", keyboard: .numberPad)
                field("NAV hiện tại (VND/đơn vị)", binding: $mfCurrent, placeholder: "VD: 28000", keyboard: .numberPad)
            }
        }
    }

    private var cryptoForm: some View {
        Group {
            Section("Token") {
                field("Symbol", binding: $crSymbol, placeholder: "VD: BTC")
                    .textInputAutocapitalization(.characters)
                field("CoinGecko ID", binding: $crCgId, placeholder: "VD: bitcoin")
                    .textInputAutocapitalization(.never)
            }
            Section("Số lượng & Giá") {
                field("Số lượng", binding: $crAmount, placeholder: "VD: 0.5", keyboard: .decimalPad)
                field("Giá vốn TB (VND)", binding: $crAvgCost, placeholder: "VD: 500000000", keyboard: .numberPad)
                field("Giá hiện tại (VND)", binding: $crCurrent, placeholder: "Tự động cập nhật", keyboard: .numberPad)
            }
        }
    }

    private var cexForm: some View {
        Group {
            Section("Sàn giao dịch") {
                field("Tên tài khoản", binding: $cexName, placeholder: "VD: Binance chính")
                Picker("Sàn", selection: $cexType) {
                    ForEach(CEXType.allCases, id: \.self) { Text($0.rawValue) }
                }
            }
            Section(footer: Text("API key được lưu an toàn trong Keychain. Vào Cài đặt → Kết nối để cấu hình API keys.")) {
                EmptyView()
            }
        }
    }

    private var evmForm: some View {
        Group {
            Section("Ví EVM") {
                field("Nhãn", binding: $evmLabel, placeholder: "VD: Ví chính ETH")
                field("Địa chỉ ví (0x...)", binding: $evmAddress, placeholder: "0x...")
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
            Section(footer: Text("Địa chỉ ví công khai được đồng bộ qua iCloud. API keys (Nansen/Zerion) trong Cài đặt.")) {
                EmptyView()
            }
        }
    }

    private var svmForm: some View {
        Group {
            Section("Ví Solana") {
                field("Nhãn", binding: $svmLabel, placeholder: "VD: Phantom chính")
                field("Địa chỉ ví", binding: $svmAddress, placeholder: "VD: AbCd1234...")
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
            Section(footer: Text("Địa chỉ ví công khai được đồng bộ qua iCloud. Helius API key trong Cài đặt.")) {
                EmptyView()
            }
        }
    }

    // MARK: - Save

    private func save() {
        validationError = nil
        switch assetType {
        case .gold:       saveGold()
        case .cash:       saveCash()
        case .savings:    saveSavings()
        case .stockVN:    saveStock()
        case .bond:       saveBond()
        case .mutualFund: saveMutualFund()
        case .crypto:     saveCrypto()
        case .cex:        saveCEX()
        case .evmWallet:  saveEVM()
        case .svmWallet:  saveSVM()
        }
    }

    private func saveGold() {
        guard !goldName.isEmpty,
              let weight = Double(goldWeight), weight > 0,
              let cost   = Double(goldCostPrice), cost > 0
        else { validationError = "Vui lòng điền đầy đủ thông tin hợp lệ"; return }
        let asset = GoldAsset(name: goldName, goldType: goldType, weightInChi: weight, costPriceVND: cost)
        asset.currentPriceVND = Double(goldCurrentPx) ?? cost
        context.insert(asset)
        try? context.save()
        dismiss()
    }

    private func saveCash() {
        guard !cashName.isEmpty, let amount = Double(cashAmount), amount >= 0
        else { validationError = "Vui lòng điền đầy đủ thông tin hợp lệ"; return }
        let rate = Double(cashRate) ?? 1
        let asset = CashAsset(name: cashName, currency: cashCurrency, amount: amount, exchangeRateToVND: rate)
        context.insert(asset)
        try? context.save()
        dismiss()
    }

    private func saveSavings() {
        guard !savName.isEmpty, !savBank.isEmpty,
              let principal = Double(savPrincipal), principal > 0,
              let rate      = Double(savRate),
              let term      = Int(savTerm), term > 0
        else { validationError = "Vui lòng điền đầy đủ thông tin hợp lệ"; return }
        let asset = SavingsAsset(name: savName, bankName: savBank, principalVND: principal,
                                 interestRate: rate, termMonths: term, startDate: savStartDate,
                                 autoRenew: savAutoRenew)
        context.insert(asset)
        try? context.save()
        dismiss()
    }

    private func saveStock() {
        guard !stTicker.isEmpty,
              let shares = Double(stShares), shares > 0,
              let cost   = Double(stAvgCost), cost > 0
        else { validationError = "Vui lòng điền đầy đủ thông tin hợp lệ"; return }
        let asset = StockVNAsset(ticker: stTicker, exchange: stExchange, shares: shares, avgCostVND: cost)
        asset.currentPriceVND = Double(stCurrent) ?? cost
        context.insert(asset)
        try? context.save()
        dismiss()
    }

    private func saveBond() {
        guard !bndName.isEmpty, !bndIssuer.isEmpty,
              let face   = Double(bndFace), face > 0,
              let coupon = Double(bndCoupon)
        else { validationError = "Vui lòng điền đầy đủ thông tin hợp lệ"; return }
        let asset = BondAsset(name: bndName, issuer: bndIssuer, faceValueVND: face,
                              couponRate: coupon, maturityDate: bndMaturity)
        asset.currentValueVND = Double(bndCurrent) ?? face
        context.insert(asset)
        try? context.save()
        dismiss()
    }

    private func saveMutualFund() {
        guard !mfFund.isEmpty,
              let units = Double(mfUnits), units > 0,
              let nav   = Double(mfBuyNAV), nav > 0
        else { validationError = "Vui lòng điền đầy đủ thông tin hợp lệ"; return }
        let asset = MutualFundAsset(fundName: mfFund, units: units, buyNAV: nav)
        asset.currentNAV = Double(mfCurrent) ?? nav
        context.insert(asset)
        try? context.save()
        dismiss()
    }

    private func saveCrypto() {
        guard !crSymbol.isEmpty, !crCgId.isEmpty,
              let amount = Double(crAmount), amount > 0,
              let cost   = Double(crAvgCost), cost >= 0
        else { validationError = "Vui lòng điền đầy đủ thông tin hợp lệ"; return }
        let asset = CryptoAsset(symbol: crSymbol, coinGeckoId: crCgId, amount: amount, avgCostVND: cost)
        asset.currentPriceVND = Double(crCurrent) ?? cost
        context.insert(asset)
        try? context.save()
        dismiss()
    }

    private func saveCEX() {
        guard !cexName.isEmpty else { validationError = "Vui lòng nhập tên tài khoản"; return }
        let account = CEXAccount(name: cexName, cexType: cexType)
        context.insert(account)
        try? context.save()
        dismiss()
    }

    private func saveEVM() {
        guard !evmLabel.isEmpty, evmAddress.hasPrefix("0x"), evmAddress.count >= 40
        else { validationError = "Địa chỉ ví EVM không hợp lệ (phải bắt đầu bằng 0x)"; return }
        let wallet = EVMWallet(label: evmLabel, address: evmAddress)
        context.insert(wallet)
        try? context.save()
        dismiss()
    }

    private func saveSVM() {
        guard !svmLabel.isEmpty, svmAddress.count >= 32
        else { validationError = "Địa chỉ ví Solana không hợp lệ"; return }
        let wallet = SVMWallet(label: svmLabel, address: svmAddress)
        context.insert(wallet)
        try? context.save()
        dismiss()
    }

    // MARK: - Helper

    private func field(_ label: String, binding: Binding<String>, placeholder: String,
                       keyboard: UIKeyboardType = .default) -> some View {
        HStack {
            Text(label)
                .foregroundColor(.white)
                .frame(minWidth: 140, alignment: .leading)
            TextField(placeholder, text: binding)
                .keyboardType(keyboard)
                .multilineTextAlignment(.trailing)
                .foregroundColor(.mangoOrange)
        }
        .listRowBackground(Color.mangoCard)
    }
}

// MARK: - Previews

#Preview("Thêm Vàng") {
    AddEditAssetView(assetType: .gold, mode: .add)
        .modelContainer(makePreviewContainer())
        .preferredColorScheme(.dark)
}

#Preview("Thêm Crypto") {
    AddEditAssetView(assetType: .crypto, mode: .add)
        .modelContainer(makePreviewContainer())
        .preferredColorScheme(.dark)
}

#Preview("Thêm Tiết kiệm") {
    AddEditAssetView(assetType: .savings, mode: .add)
        .modelContainer(makePreviewContainer())
        .preferredColorScheme(.dark)
}

#Preview("Thêm Ví EVM") {
    AddEditAssetView(assetType: .evmWallet, mode: .add)
        .modelContainer(makePreviewContainer())
        .preferredColorScheme(.dark)
}
