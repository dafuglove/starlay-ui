import SwiftUI
import SwiftData

struct DeFiPositionsView: View {
    @Query(sort: \DeFiPosition.netValueVND, order: .reverse) private var positions: [DeFiPosition]
    @Environment(\.modelContext) private var context
    @EnvironmentObject var priceService: PriceService

    var totalValueVND: Double { positions.reduce(0) { $0 + $1.netValueVND } }
    var totalBorrowedVND: Double { positions.reduce(0) { $0 + $1.totalBorrowedVND } }
    var minHealthFactor: Double? { positions.compactMap { $0.healthFactor }.min() }

    // Grouped by protocol name
    var groupedPositions: [String: [DeFiPosition]] {
        Dictionary(grouping: positions) { $0.protocolName }
    }

    var body: some View {
        NavigationStack {
            Group {
                if positions.isEmpty {
                    emptyState
                } else {
                    List {
                        summarySection
                        ForEach(groupedPositions.keys.sorted(), id: \.self) { proto in
                            if let group = groupedPositions[proto] {
                                Section(header: protocolHeader(proto, positions: group)) {
                                    ForEach(group) { pos in
                                        PositionRow(position: pos)
                                    }
                                }
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                    .scrollContentBackground(.hidden)
                }
            }
            .background(Color.black)
            .navigationTitle("DeFi")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        Task { await priceService.refreshAll(context: context) }
                    } label: {
                        if priceService.isLoading {
                            ProgressView().tint(.mangoOrange)
                        } else {
                            Image(systemName: "arrow.clockwise").foregroundColor(.mangoOrange)
                        }
                    }
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "arrow.triangle.2.circlepath.circle")
                .font(.system(size: 60))
                .foregroundColor(.mangoOrange.opacity(0.5))
            Text("Chưa có vị thế DeFi")
                .font(.headline)
                .foregroundColor(.secondary)
            Text("Thêm ví EVM/SVM trong tab Tài sản để tự động phát hiện vị thế DeFi.")
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var summarySection: some View {
        Section {
            HStack {
                summaryCard(title: "Tổng ký quỹ", value: totalValueVND.vndCompact, color: .mangoGreen)
                summaryCard(title: "Tổng vay",    value: totalBorrowedVND.vndCompact, color: .mangoRed)
                if let hf = minHealthFactor {
                    summaryCard(
                        title: "Health Factor (min)",
                        value: String(format: "%.2f", hf),
                        color: hf.healthFactorColor
                    )
                }
            }
        }
        .listRowBackground(Color.clear)
        .listRowInsets(.init(top: 0, leading: 0, bottom: 0, trailing: 0))
    }

    private func summaryCard(title: String, value: String, color: Color) -> some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.caption2)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            Text(value)
                .font(.subheadline.weight(.bold))
                .foregroundColor(color)
        }
        .frame(maxWidth: .infinity)
        .padding(12)
        .background(Color.mangoCard)
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private func protocolHeader(_ name: String, positions: [DeFiPosition]) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.white)
                if let chain = positions.first?.chainDisplayName {
                    Text(chain)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            Spacer()
            Text(positions.reduce(0) { $0 + $1.netValueVND }.vndCompact)
                .font(.caption.weight(.semibold))
                .foregroundColor(.mangoOrange)
        }
    }
}

// MARK: - Position Row

struct PositionRow: View {
    let position: DeFiPosition

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Header
            HStack {
                Label(position.positionTypeEnum.rawValue, systemImage: position.positionTypeEnum.systemImage)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.white)
                Spacer()
                Text(position.netValueVND.vndCompact)
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(.white)
            }

            // Health factor
            if let hf = position.healthFactor {
                HStack {
                    Text("Health Factor:")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text(String(format: "%.3f", hf))
                        .font(.caption.weight(.bold))
                        .foregroundColor(hf.healthFactorColor)
                    Spacer()
                    if hf < AppConstants.healthFactorDanger {
                        Label("Nguy hiểm", systemImage: "exclamationmark.triangle.fill")
                            .font(.caption2.weight(.semibold))
                            .foregroundColor(.mangoRed)
                    } else if hf < AppConstants.healthFactorWarning {
                        Label("Cần chú ý", systemImage: "exclamationmark.circle.fill")
                            .font(.caption2.weight(.semibold))
                            .foregroundColor(.mangoYellow)
                    }
                }
            }

            // APY
            if let apy = position.netAPY {
                HStack {
                    Text("APY ròng:")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text(String(format: "%.2f%%", apy))
                        .font(.caption.weight(.semibold))
                        .foregroundColor(apy >= 0 ? .mangoGreen : .mangoRed)
                }
            }

            // Supplied tokens
            if !position.supplied.isEmpty {
                Divider().background(Color.white.opacity(0.1))
                Text("Ký quỹ:")
                    .font(.caption)
                    .foregroundColor(.secondary)
                ForEach(position.supplied) { token in
                    TokenAmountRow(token: token, isSupplied: true)
                }
            }

            // Borrowed tokens
            if !position.borrowed.isEmpty {
                Text("Vay:")
                    .font(.caption)
                    .foregroundColor(.secondary)
                ForEach(position.borrowed) { token in
                    TokenAmountRow(token: token, isSupplied: false)
                }
            }

            // Wallet address
            Text(String(position.walletAddress.prefix(10)) + "..." + String(position.walletAddress.suffix(6)))
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .padding(.vertical, 6)
        .listRowBackground(Color.mangoCard)
    }
}

struct TokenAmountRow: View {
    let token: TokenAmount
    let isSupplied: Bool

    var body: some View {
        HStack {
            Text(token.symbol)
                .font(.caption.weight(.medium))
                .foregroundColor(.white)
            Text(String(format: "%.4f", token.amount))
                .font(.caption)
                .foregroundColor(.secondary)
            Spacer()
            Text(token.valueVND.vndCompact)
                .font(.caption.weight(.semibold))
                .foregroundColor(isSupplied ? .mangoGreen : .mangoRed)
        }
    }
}

// MARK: - Previews

#Preview("Vị thế DeFi") {
    DeFiPositionsView()
        .environmentObject(PriceService())
        .modelContainer(makePreviewContainer())
        .preferredColorScheme(.dark)
}

#Preview("DeFi — trống") {
    DeFiPositionsView()
        .environmentObject(PriceService())
        .modelContainer(for: [DeFiPosition.self, EVMWallet.self, SVMWallet.self,
                               GoldAsset.self, CashAsset.self, SavingsAsset.self,
                               StockVNAsset.self, BondAsset.self, MutualFundAsset.self,
                               CryptoAsset.self, CEXAccount.self, Transaction.self,
                               PriceSnapshot.self], inMemory: true)
        .preferredColorScheme(.dark)
}
