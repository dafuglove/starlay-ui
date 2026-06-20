import SwiftUI
import SwiftData
import Charts

struct DashboardView: View {
    @EnvironmentObject var priceService: PriceService
    @Environment(\.modelContext) private var context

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
    @Query private var defiPositions:    [DeFiPosition]
    @Query(sort: \PriceSnapshot.date, order: .reverse) private var snapshots: [PriceSnapshot]

    var netWorthVND: Double {
        goldAssets.reduce(0)       { $0 + $1.totalValueVND }
        + cashAssets.reduce(0)     { $0 + $1.totalValueVND }
        + savingsAssets.reduce(0)  { $0 + $1.currentValueVND }
        + stockAssets.reduce(0)    { $0 + $1.totalValueVND }
        + bondAssets.reduce(0)     { $0 + $1.currentValueVND }
        + mutualFundAssets.reduce(0) { $0 + $1.totalValueVND }
        + cryptoAssets.reduce(0)   { $0 + $1.totalValueVND }
        + cexAccounts.reduce(0)    { $0 + $1.totalValueVND }
        + evmWallets.reduce(0)     { $0 + $1.totalValueVND }
        + svmWallets.reduce(0)     { $0 + $1.totalValueVND }
    }

    var netWorthUSD: Double { netWorthVND / priceService.usdToVND }

    var dailyPnL: Double {
        guard snapshots.count >= 2 else { return 0 }
        let yesterday = snapshots.first(where: {
            Calendar.current.isDateInYesterday($0.date)
        }) ?? snapshots.last!
        return netWorthVND - yesterday.netWorthVND
    }

    var dailyPnLPct: Double {
        guard snapshots.count >= 2 else { return 0 }
        let yesterday = snapshots.first(where: {
            Calendar.current.isDateInYesterday($0.date)
        }) ?? snapshots.last!
        return yesterday.netWorthVND > 0 ? (dailyPnL / yesterday.netWorthVND) * 100 : 0
    }

    var allocationData: [(label: String, value: Double)] {
        let alloc = priceService.computeAllocation(context: context)
        return alloc.sorted { $0.value > $1.value }.map { (label: $0.key, value: $0.value) }
    }

    var highRiskPositions: [DeFiPosition] { defiPositions.filter { $0.isHighRisk } }
    var atRiskPositions:   [DeFiPosition] { defiPositions.filter { $0.isAtRisk && !$0.isHighRisk } }

    var urgentMaturities: [String] {
        var items: [String] = []
        savingsAssets.filter { $0.isUrgentMaturity }.forEach { items.append("💰 \($0.bankName) - \($0.daysUntilMaturity)d") }
        bondAssets.filter    { $0.isUrgentMaturity }.forEach { items.append("📄 \($0.issuer) - \($0.daysUntilMaturity)d") }
        return items
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // Health factor banners
                    if !highRiskPositions.isEmpty {
                        alertBanner(
                            text: "⚠️ \(highRiskPositions.count) vị thế DeFi nguy hiểm (HF < 1.2)",
                            color: .mangoRed
                        )
                    }
                    if !atRiskPositions.isEmpty {
                        alertBanner(
                            text: "⚠️ \(atRiskPositions.count) vị thế DeFi cần chú ý (HF < 1.5)",
                            color: .mangoYellow
                        )
                    }
                    if !urgentMaturities.isEmpty {
                        alertBanner(
                            text: "🔔 Đến hạn trong 7 ngày: \(urgentMaturities.joined(separator: ", "))",
                            color: .mangoYellow
                        )
                    }

                    // Net worth card
                    netWorthCard

                    // Allocation donut
                    if !allocationData.isEmpty {
                        allocationChart
                    }

                    // Quick stats
                    quickStatsRow
                }
                .padding(.horizontal)
                .padding(.top, 8)
            }
            .navigationTitle("Tổng quan")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    refreshButton
                }
            }
            .background(Color.black.ignoresSafeArea())
        }
    }

    // MARK: - Subviews

    private var netWorthCard: some View {
        VStack(spacing: 8) {
            Text("Tổng tài sản ròng")
                .font(.subheadline)
                .foregroundColor(.secondary)

            Text(netWorthVND.vndCompact)
                .font(.system(size: 36, weight: .bold, design: .rounded))
                .foregroundColor(.white)

            Text(netWorthUSD.usd)
                .font(.subheadline)
                .foregroundColor(.secondary)

            Divider().background(Color.white.opacity(0.1)).padding(.vertical, 4)

            HStack(spacing: 4) {
                Image(systemName: dailyPnL >= 0 ? "arrow.up.right" : "arrow.down.right")
                Text(dailyPnL.vndCompact)
                Text("(\(dailyPnLPct.pct))")
                Text("hôm nay")
                    .foregroundColor(.secondary)
            }
            .font(.subheadline.weight(.medium))
            .foregroundColor(dailyPnL >= 0 ? .mangoGreen : .mangoRed)

            if let updated = priceService.lastUpdated {
                Text("Cập nhật \(updated.relativeUpdated)")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .padding(.top, 2)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .background(Color.mangoCard)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var allocationChart: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Phân bổ tài sản")
                .font(.headline)
                .foregroundColor(.white)

            Chart(allocationData, id: \.label) { item in
                SectorMark(
                    angle: .value("Giá trị", item.value),
                    innerRadius: .ratio(0.58),
                    angularInset: 1.5
                )
                .foregroundStyle(allocationColors[item.label] ?? .mangoOrange)
                .cornerRadius(4)
            }
            .frame(height: 200)
            .chartLegend(position: .trailing, alignment: .center)

            // Legend
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                ForEach(allocationData, id: \.label) { item in
                    HStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 3)
                            .fill(allocationColors[item.label] ?? .mangoOrange)
                            .frame(width: 10, height: 10)
                        Text(item.label)
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Spacer()
                        Text(item.value.vndCompact)
                            .font(.caption.weight(.medium))
                            .foregroundColor(.white)
                    }
                }
            }
        }
        .padding(16)
        .background(Color.mangoCard)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var quickStatsRow: some View {
        HStack(spacing: 12) {
            statCard(
                title:  "Đầu tư",
                value:  (goldAssets.reduce(0) { $0 + $1.totalValueVND }
                       + stockAssets.reduce(0) { $0 + $1.totalValueVND }
                       + mutualFundAssets.reduce(0) { $0 + $1.totalValueVND }).vndCompact,
                icon:   "chart.bar.fill",
                color:  .mangoOrange
            )
            statCard(
                title:  "Tiền gửi",
                value:  (cashAssets.reduce(0) { $0 + $1.totalValueVND }
                       + savingsAssets.reduce(0) { $0 + $1.currentValueVND }).vndCompact,
                icon:   "building.columns.fill",
                color:  .mangoGreen
            )
            statCard(
                title:  "Crypto",
                value:  (cryptoAssets.reduce(0) { $0 + $1.totalValueVND }
                       + cexAccounts.reduce(0) { $0 + $1.totalValueVND }
                       + evmWallets.reduce(0) { $0 + $1.totalValueVND }
                       + svmWallets.reduce(0) { $0 + $1.totalValueVND }).vndCompact,
                icon:   "bitcoinsign.circle.fill",
                color:  .mangoYellow
            )
        }
    }

    private func statCard(title: String, value: String, icon: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: icon).foregroundStyle(color)
                Text(title).font(.caption).foregroundColor(.secondary)
            }
            Text(value)
                .font(.caption.weight(.semibold))
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.mangoCard)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var refreshButton: some View {
        Button {
            Task { await priceService.refreshAll(context: context) }
        } label: {
            if priceService.isLoading {
                ProgressView()
                    .tint(.mangoOrange)
            } else {
                Label("Cập nhật giá", systemImage: "arrow.clockwise")
                    .font(.subheadline.weight(.medium))
                    .foregroundColor(.mangoOrange)
            }
        }
        .disabled(priceService.isLoading)
    }

    private func alertBanner(text: String, color: Color) -> some View {
        HStack {
            Text(text)
                .font(.caption.weight(.medium))
                .foregroundColor(.white)
                .multilineTextAlignment(.leading)
            Spacer()
        }
        .padding(12)
        .background(color.opacity(0.2))
        .overlay(Rectangle().frame(width: 3).foregroundColor(color), alignment: .leading)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

// MARK: - Previews

#Preview("Dashboard — có dữ liệu") {
    let container = makePreviewContainer()
    let ps = PriceService()
    return DashboardView()
        .environmentObject(ps)
        .modelContainer(container)
        .preferredColorScheme(.dark)
}

#Preview("Dashboard — trống") {
    DashboardView()
        .environmentObject(PriceService())
        .modelContainer(for: [GoldAsset.self, CashAsset.self, SavingsAsset.self,
                               StockVNAsset.self, BondAsset.self, MutualFundAsset.self,
                               CryptoAsset.self, CEXAccount.self, EVMWallet.self,
                               SVMWallet.self, DeFiPosition.self, Transaction.self,
                               PriceSnapshot.self], inMemory: true)
        .preferredColorScheme(.dark)
}
