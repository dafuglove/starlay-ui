import SwiftUI
import SwiftData

struct TransactionLogView: View {
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]
    @Environment(\.modelContext) private var context

    @State private var filterType: AssetType? = nil
    @State private var showAddTransaction = false
    @State private var searchText = ""

    var filtered: [Transaction] {
        var list = transactions
        if let ft = filterType { list = list.filter { $0.assetType == ft.rawValue } }
        if !searchText.isEmpty {
            list = list.filter {
                $0.assetName.localizedCaseInsensitiveContains(searchText) ||
                $0.notes.localizedCaseInsensitiveContains(searchText)
            }
        }
        return list
    }

    var totalRealizedPnL: Double {
        transactions
            .filter { $0.transactionType == TransactionType.sell.rawValue }
            .compactMap { $0.realizedPnLVND }
            .reduce(0, +)
    }

    var body: some View {
        NavigationStack {
            Group {
                if transactions.isEmpty {
                    emptyState
                } else {
                    List {
                        // Realized P&L summary
                        Section {
                            HStack {
                                Text("Tổng P&L đã thực hiện")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                                Spacer()
                                Text(totalRealizedPnL.vndCompact)
                                    .font(.subheadline.weight(.bold))
                                    .foregroundColor(totalRealizedPnL >= 0 ? .mangoGreen : .mangoRed)
                            }
                            .listRowBackground(Color.mangoCard)
                        }

                        ForEach(filtered) { tx in
                            TransactionRow(transaction: tx)
                                .swipeActions(edge: .trailing) {
                                    Button(role: .destructive) {
                                        context.delete(tx)
                                        try? context.save()
                                    } label: {
                                        Label("Xoá", systemImage: "trash")
                                    }
                                }
                        }
                    }
                    .listStyle(.insetGrouped)
                    .scrollContentBackground(.hidden)
                }
            }
            .background(Color.black)
            .navigationTitle("Giao dịch")
            .navigationBarTitleDisplayMode(.large)
            .searchable(text: $searchText, prompt: "Tìm giao dịch...")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    filterMenu
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.system(size: 60))
                .foregroundColor(.mangoOrange.opacity(0.5))
            Text("Chưa có giao dịch")
                .font(.headline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var filterMenu: some View {
        Menu {
            Button("Tất cả") { filterType = nil }
            Divider()
            ForEach(AssetType.allCases, id: \.self) { type in
                Button {
                    filterType = type
                } label: {
                    Label(type.rawValue, systemImage: type.systemImage)
                }
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "line.3.horizontal.decrease.circle")
                if let ft = filterType { Text(ft.rawValue).font(.caption) }
            }
            .foregroundColor(.mangoOrange)
        }
    }
}

struct TransactionRow: View {
    let transaction: Transaction

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            ZStack {
                Circle()
                    .fill(typeColor.opacity(0.15))
                    .frame(width: 40, height: 40)
                Image(systemName: transaction.transactionTypeEnum.systemImage)
                    .font(.body)
                    .foregroundColor(typeColor)
            }

            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(transaction.assetName)
                        .font(.body.weight(.medium))
                        .foregroundColor(.white)
                    Text(transaction.transactionTypeEnum.rawValue)
                        .font(.caption)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(typeColor.opacity(0.15))
                        .foregroundColor(typeColor)
                        .clipShape(Capsule())
                }
                HStack(spacing: 4) {
                    Text(transaction.date.shortDateTime)
                        .font(.caption)
                        .foregroundColor(.secondary)
                    if !transaction.notes.isEmpty {
                        Text("·")
                            .foregroundColor(.secondary)
                        Text(transaction.notes)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 3) {
                Text(transaction.totalVND.vndCompact)
                    .font(.body.weight(.semibold))
                    .foregroundColor(.white)
                Text("\(String(format: "%.4f", transaction.quantity)) × \(transaction.priceVND.vndCompact)")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                if let pnl = transaction.realizedPnLVND {
                    Text((pnl >= 0 ? "+" : "") + pnl.vndCompact)
                        .font(.caption.weight(.semibold))
                        .foregroundColor(pnl >= 0 ? .mangoGreen : .mangoRed)
                }
            }
        }
        .padding(.vertical, 4)
        .listRowBackground(Color.mangoCard)
    }

    private var typeColor: Color {
        switch transaction.transactionTypeEnum {
        case .buy:      return .mangoGreen
        case .sell:     return .mangoRed
        case .deposit:  return .mangoGreen
        case .withdraw: return .mangoRed
        default:        return .mangoOrange
        }
    }
}

// MARK: - Previews

#Preview("Lịch sử giao dịch") {
    TransactionLogView()
        .modelContainer(makePreviewContainer())
        .preferredColorScheme(.dark)
}
