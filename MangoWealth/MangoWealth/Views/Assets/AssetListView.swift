import SwiftUI
import SwiftData

struct AssetListView: View {
    @Environment(\.modelContext) private var context
    @EnvironmentObject var priceService: PriceService

    @Query private var goldAssets:       [GoldAsset]
    @Query private var cashAssets:       [CashAsset]
    @Query private var savingsAssets:    [SavingsAsset]
    @Query private var stockAssets:      [StockVNAsset]
    @Query private var bondAssets:       [BondAsset]
    @Query private var mutualFundAssets: [MutualFundAsset]
    @Query private var cryptoAssets:     [CryptoAsset]
    @Query private var cexAccounts:      [CEXAccount]
    @Query private var evmWallets:       [EVMWallet]
    @Query private var svmWallets:       [SVMWallet]

    @State private var showAddAsset  = false
    @State private var addAssetType: AssetType = .crypto

    var body: some View {
        NavigationStack {
            List {
                assetSection(type: .gold,       items: goldAssets)       { GoldRow($0) }
                assetSection(type: .cash,       items: cashAssets)       { CashRow($0) }
                assetSection(type: .savings,    items: savingsAssets)    { SavingsRow($0) }
                assetSection(type: .stockVN,    items: stockAssets)      { StockRow($0) }
                assetSection(type: .bond,       items: bondAssets)       { BondRow($0) }
                assetSection(type: .mutualFund, items: mutualFundAssets) { MutualFundRow($0) }
                assetSection(type: .crypto,     items: cryptoAssets)     { CryptoRow($0) }
                assetSection(type: .cex,        items: cexAccounts)      { CEXRow($0) }
                assetSection(type: .evmWallet,  items: evmWallets)       { EVMRow($0) }
                assetSection(type: .svmWallet,  items: svmWallets)       { SVMRow($0) }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Color.black)
            .navigationTitle("Tài sản")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        ForEach(AssetType.allCases, id: \.self) { type in
                            Button {
                                addAssetType = type
                                showAddAsset = true
                            } label: {
                                Label(type.rawValue, systemImage: type.systemImage)
                            }
                        }
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                            .foregroundColor(.mangoOrange)
                    }
                }
            }
            .sheet(isPresented: $showAddAsset) {
                AddEditAssetView(assetType: addAssetType, mode: .add)
            }
        }
    }

    @ViewBuilder
    private func assetSection<T, Row: View>(
        type: AssetType,
        items: [T],
        @ViewBuilder row: @escaping (T) -> Row
    ) -> some View {
        if !items.isEmpty {
            Section {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    row(item)
                }
            } header: {
                HStack {
                    Label(type.rawValue, systemImage: type.systemImage)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(allocationColors[type.rawValue] ?? .mangoOrange)
                    Spacer()
                    Text(sectionSubtotal(type: type))
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.secondary)
                }
            }
        }
    }

    private func sectionSubtotal(type: AssetType) -> String {
        let total: Double = switch type {
        case .gold:       goldAssets.reduce(0)       { $0 + $1.totalValueVND }
        case .cash:       cashAssets.reduce(0)       { $0 + $1.totalValueVND }
        case .savings:    savingsAssets.reduce(0)    { $0 + $1.currentValueVND }
        case .stockVN:    stockAssets.reduce(0)      { $0 + $1.totalValueVND }
        case .bond:       bondAssets.reduce(0)       { $0 + $1.currentValueVND }
        case .mutualFund: mutualFundAssets.reduce(0) { $0 + $1.totalValueVND }
        case .crypto:     cryptoAssets.reduce(0)     { $0 + $1.totalValueVND }
        case .cex:        cexAccounts.reduce(0)      { $0 + $1.totalValueVND }
        case .evmWallet:  evmWallets.reduce(0)       { $0 + $1.totalValueVND }
        case .svmWallet:  svmWallets.reduce(0)       { $0 + $1.totalValueVND }
        }
        return total.vndCompact
    }
}

// MARK: - Row Views

private struct GoldRow: View {
    let asset: GoldAsset
    init(_ asset: GoldAsset) { self.asset = asset }
    var body: some View {
        AssetRow(
            title:    "\(asset.name) (\(asset.goldType))",
            subtitle: "\(String(format: "%.2f", asset.weightInChi)) chỉ",
            value:    asset.totalValueVND,
            pnl:      asset.unrealizedPnL,
            pnlPct:   asset.pnlPercent
        )
    }
}

private struct CashRow: View {
    let asset: CashAsset
    init(_ asset: CashAsset) { self.asset = asset }
    var body: some View {
        AssetRow(
            title:    asset.name,
            subtitle: "\(String(format: "%.0f", asset.amount)) \(asset.currency)",
            value:    asset.totalValueVND,
            pnl:      nil,
            pnlPct:   nil
        )
    }
}

private struct SavingsRow: View {
    let asset: SavingsAsset
    init(_ asset: SavingsAsset) { self.asset = asset }
    var body: some View {
        AssetRow(
            title:    asset.bankName,
            subtitle: "\(String(format: "%.1f", asset.interestRate))% · \(asset.termMonths)T · đến \(asset.maturityDate.shortDate)",
            value:    asset.currentValueVND,
            pnl:      asset.interestEarnedVND,
            pnlPct:   nil,
            badge:    asset.isUrgentMaturity ? "Sắp đến hạn" : nil,
            badgeColor: .mangoYellow
        )
    }
}

private struct StockRow: View {
    let asset: StockVNAsset
    init(_ asset: StockVNAsset) { self.asset = asset }
    var body: some View {
        AssetRow(
            title:    asset.ticker,
            subtitle: "\(String(format: "%.0f", asset.shares)) CP · \(asset.exchange) · \(asset.currentPriceVND.vndCompact)/CP",
            value:    asset.totalValueVND,
            pnl:      asset.unrealizedPnL,
            pnlPct:   asset.pnlPercent
        )
    }
}

private struct BondRow: View {
    let asset: BondAsset
    init(_ asset: BondAsset) { self.asset = asset }
    var body: some View {
        AssetRow(
            title:    asset.name,
            subtitle: "\(asset.issuer) · \(String(format: "%.1f", asset.couponRate))% · \(asset.maturityDate.shortDate)",
            value:    asset.currentValueVND,
            pnl:      nil,
            pnlPct:   nil,
            badge:    asset.isUrgentMaturity ? "Sắp đến hạn" : nil,
            badgeColor: .mangoYellow
        )
    }
}

private struct MutualFundRow: View {
    let asset: MutualFundAsset
    init(_ asset: MutualFundAsset) { self.asset = asset }
    var body: some View {
        AssetRow(
            title:    asset.fundName,
            subtitle: "\(String(format: "%.2f", asset.units)) đơn vị · NAV \(asset.currentNAV.vndCompact)",
            value:    asset.totalValueVND,
            pnl:      asset.unrealizedPnL,
            pnlPct:   asset.pnlPercent
        )
    }
}

private struct CryptoRow: View {
    let asset: CryptoAsset
    init(_ asset: CryptoAsset) { self.asset = asset }
    var body: some View {
        AssetRow(
            title:    asset.symbol,
            subtitle: asset.amount.cryptoFormatted(symbol: asset.symbol),
            value:    asset.totalValueVND,
            pnl:      asset.unrealizedPnL,
            pnlPct:   asset.pnlPercent
        )
    }
}

private struct CEXRow: View {
    let account: CEXAccount
    init(_ account: CEXAccount) { self.account = account }
    var body: some View {
        AssetRow(
            title:    account.name,
            subtitle: account.cexType,
            value:    account.totalValueVND,
            pnl:      nil,
            pnlPct:   nil,
            badge:    account.lastUpdated != nil ? nil : "Chưa kết nối",
            badgeColor: .mangoRed
        )
    }
}

private struct EVMRow: View {
    let wallet: EVMWallet
    init(_ wallet: EVMWallet) { self.wallet = wallet }
    var body: some View {
        AssetRow(
            title:    wallet.label,
            subtitle: String(wallet.address.prefix(8)) + "..." + String(wallet.address.suffix(6)),
            value:    wallet.totalValueVND,
            pnl:      nil,
            pnlPct:   nil
        )
    }
}

private struct SVMRow: View {
    let wallet: SVMWallet
    init(_ wallet: SVMWallet) { self.wallet = wallet }
    var body: some View {
        AssetRow(
            title:    wallet.label,
            subtitle: String(wallet.address.prefix(8)) + "...",
            value:    wallet.totalValueVND,
            pnl:      nil,
            pnlPct:   nil
        )
    }
}

// MARK: - Previews

#Preview("Danh sách tài sản") {
    AssetListView()
        .environmentObject(PriceService())
        .modelContainer(makePreviewContainer())
        .preferredColorScheme(.dark)
}

// MARK: - Generic Asset Row

private struct AssetRow: View {
    let title:      String
    let subtitle:   String
    let value:      Double
    let pnl:        Double?
    let pnlPct:     Double?
    var badge:      String?    = nil
    var badgeColor: Color      = .mangoYellow

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(title)
                        .font(.body.weight(.medium))
                        .foregroundColor(.white)
                    if let b = badge {
                        Text(b)
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(badgeColor.opacity(0.2))
                            .foregroundColor(badgeColor)
                            .clipShape(Capsule())
                    }
                }
                Text(subtitle)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 3) {
                Text(value.vndCompact)
                    .font(.body.weight(.semibold))
                    .foregroundColor(.white)
                if let pnl, let pct = pnlPct {
                    HStack(spacing: 2) {
                        Text(pnl >= 0 ? "+" : "")
                        Text(pnl.vndCompact)
                        Text("(\(pct.pct))")
                    }
                    .font(.caption)
                    .foregroundColor(pnl >= 0 ? .mangoGreen : .mangoRed)
                } else if let pnl {
                    Text((pnl >= 0 ? "+" : "") + pnl.vndCompact)
                        .font(.caption)
                        .foregroundColor(.mangoGreen)
                }
            }
        }
        .padding(.vertical, 4)
        .listRowBackground(Color.mangoCard)
    }
}
