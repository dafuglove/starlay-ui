import SwiftUI
import SwiftData
import Charts

enum ChartPeriod: String, CaseIterable {
    case week  = "1T"
    case month = "1M"
    case threeMonths = "3M"
    case ytd   = "YTD"

    var days: Int {
        switch self {
        case .week:        return 7
        case .month:       return 30
        case .threeMonths: return 90
        case .ytd:
            let cal = Calendar.current
            let now = Date()
            let start = cal.date(from: cal.dateComponents([.year], from: now)) ?? now
            return cal.dateComponents([.day], from: start, to: now).day ?? 365
        }
    }
}

struct AnalyticsView: View {
    @Query(sort: \PriceSnapshot.date) private var snapshots: [PriceSnapshot]
    @Query private var savingsAssets: [SavingsAsset]
    @Query private var bondAssets:    [BondAsset]
    @EnvironmentObject var priceService: PriceService
    @Environment(\.modelContext) private var context

    @State private var selectedPeriod: ChartPeriod = .month
    @State private var selectedSnapshot: PriceSnapshot?

    var filteredSnapshots: [PriceSnapshot] {
        let cutoff = Calendar.current.date(byAdding: .day, value: -selectedPeriod.days, to: Date()) ?? Date()
        return snapshots.filter { $0.date >= cutoff }
    }

    var netWorthNow: Double {
        priceService.computeNetWorth(context: context).vnd
    }

    var netWorthStart: Double { filteredSnapshots.first?.netWorthVND ?? netWorthNow }
    var netWorthChange: Double { netWorthNow - netWorthStart }
    var netWorthChangePct: Double { netWorthStart > 0 ? (netWorthChange / netWorthStart) * 100 : 0 }

    var upcomingMaturities: [(name: String, date: Date, type: String)] {
        var items: [(name: String, date: Date, type: String)] = []
        let cutoff = Calendar.current.date(byAdding: .day, value: 90, to: Date()) ?? Date()
        savingsAssets.filter { $0.maturityDate <= cutoff }.forEach {
            items.append((name: $0.bankName + " - " + $0.name, date: $0.maturityDate, type: "Tiết kiệm"))
        }
        bondAssets.filter { $0.maturityDate <= cutoff }.forEach {
            items.append((name: $0.issuer + " - " + $0.name, date: $0.maturityDate, type: "Trái phiếu"))
        }
        return items.sorted { $0.date < $1.date }
    }

    var currentAllocation: [(label: String, value: Double)] {
        priceService.computeAllocation(context: context)
            .sorted { $0.value > $1.value }
            .map { (label: $0.key, value: $0.value) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // Period selector
                    periodPicker

                    // Net worth change summary
                    changeSummaryCard

                    // Net worth line chart
                    if !filteredSnapshots.isEmpty {
                        netWorthChart
                    }

                    // Allocation donut
                    if !currentAllocation.isEmpty {
                        allocationSection
                    }

                    // Maturity calendar
                    if !upcomingMaturities.isEmpty {
                        maturitySection
                    }
                }
                .padding(.horizontal)
                .padding(.top, 8)
            }
            .background(Color.black.ignoresSafeArea())
            .navigationTitle("Phân tích")
            .navigationBarTitleDisplayMode(.large)
        }
    }

    // MARK: - Subviews

    private var periodPicker: some View {
        Picker("Kỳ", selection: $selectedPeriod) {
            ForEach(ChartPeriod.allCases, id: \.self) { period in
                Text(period.rawValue).tag(period)
            }
        }
        .pickerStyle(.segmented)
    }

    private var changeSummaryCard: some View {
        HStack(spacing: 0) {
            VStack(spacing: 4) {
                Text("Tài sản hiện tại")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Text(netWorthNow.vndCompact)
                    .font(.headline.weight(.bold))
                    .foregroundColor(.white)
            }
            .frame(maxWidth: .infinity)

            Divider().background(Color.white.opacity(0.1)).frame(height: 40)

            VStack(spacing: 4) {
                Text("Thay đổi (\(selectedPeriod.rawValue))")
                    .font(.caption)
                    .foregroundColor(.secondary)
                HStack(spacing: 2) {
                    Image(systemName: netWorthChange >= 0 ? "arrow.up.right" : "arrow.down.right")
                    Text(netWorthChange.vndCompact)
                }
                .font(.subheadline.weight(.semibold))
                .foregroundColor(netWorthChange >= 0 ? .mangoGreen : .mangoRed)
                Text(netWorthChangePct.pct)
                    .font(.caption)
                    .foregroundColor(netWorthChange >= 0 ? .mangoGreen : .mangoRed)
            }
            .frame(maxWidth: .infinity)
        }
        .padding(16)
        .background(Color.mangoCard)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var netWorthChart: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Giá trị tài sản ròng")
                .font(.headline)
                .foregroundColor(.white)

            Chart(filteredSnapshots) { snap in
                LineMark(
                    x: .value("Ngày", snap.date),
                    y: .value("VND", snap.netWorthVND)
                )
                .foregroundStyle(Color.mangoOrange)
                .lineStyle(StrokeStyle(lineWidth: 2))

                AreaMark(
                    x: .value("Ngày", snap.date),
                    y: .value("VND", snap.netWorthVND)
                )
                .foregroundStyle(
                    LinearGradient(
                        colors: [Color.mangoOrange.opacity(0.3), Color.mangoOrange.opacity(0)],
                        startPoint: .top, endPoint: .bottom
                    )
                )

                if let sel = selectedSnapshot, sel.id == snap.id {
                    PointMark(
                        x: .value("Ngày", snap.date),
                        y: .value("VND", snap.netWorthVND)
                    )
                    .foregroundStyle(Color.mangoOrange)
                }
            }
            .frame(height: 200)
            .chartXAxis {
                AxisMarks(values: .stride(by: selectedPeriod.days <= 7 ? .day : .weekOfYear)) { _ in
                    AxisGridLine(stroke: StrokeStyle(dash: [2]))
                        .foregroundStyle(Color.white.opacity(0.1))
                    AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                        .foregroundStyle(Color.secondary)
                }
            }
            .chartYAxis {
                AxisMarks { value in
                    AxisGridLine(stroke: StrokeStyle(dash: [2]))
                        .foregroundStyle(Color.white.opacity(0.1))
                    AxisValueLabel {
                        if let d = value.as(Double.self) {
                            Text(d.vndCompact)
                                .font(.caption2)
                                .foregroundStyle(Color.secondary)
                        }
                    }
                }
            }
            .chartOverlay { proxy in
                GeometryReader { geo in
                    Rectangle().fill(.clear).contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { drag in
                                    let x = drag.location.x - geo[proxy.plotAreaFrame].origin.x
                                    if let date: Date = proxy.value(atX: x) {
                                        selectedSnapshot = filteredSnapshots.min(by: {
                                            abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date))
                                        })
                                    }
                                }
                                .onEnded { _ in selectedSnapshot = nil }
                        )
                }
            }
        }
        .padding(16)
        .background(Color.mangoCard)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var allocationSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Phân bổ hiện tại")
                .font(.headline)
                .foregroundColor(.white)

            Chart(currentAllocation, id: \.label) { item in
                SectorMark(
                    angle: .value("Giá trị", item.value),
                    innerRadius: .ratio(0.55),
                    angularInset: 1.5
                )
                .foregroundStyle(allocationColors[item.label] ?? .mangoOrange)
                .cornerRadius(3)
            }
            .frame(height: 180)

            ForEach(currentAllocation, id: \.label) { item in
                HStack {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(allocationColors[item.label] ?? .mangoOrange)
                        .frame(width: 10, height: 10)
                    Text(item.label)
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Spacer()
                    let total = currentAllocation.reduce(0) { $0 + $1.value }
                    Text(total > 0 ? String(format: "%.1f%%", (item.value / total) * 100) : "--")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text(item.value.vndCompact)
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.white)
                        .frame(width: 90, alignment: .trailing)
                }
            }
        }
        .padding(16)
        .background(Color.mangoCard)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var maturitySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Lịch đáo hạn (90 ngày tới)")
                .font(.headline)
                .foregroundColor(.white)

            ForEach(upcomingMaturities, id: \.date) { item in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.name)
                            .font(.caption.weight(.medium))
                            .foregroundColor(.white)
                        Text(item.type)
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(item.date.shortDate)
                            .font(.caption.weight(.semibold))
                            .foregroundColor(.white)
                        let days = Calendar.current.dateComponents([.day], from: Date(), to: item.date).day ?? 0
                        Text("\(days) ngày")
                            .font(.caption2)
                            .foregroundColor(days <= 7 ? .mangoRed : days <= 30 ? .mangoYellow : .secondary)
                    }
                }
                .padding(.vertical, 4)
                if item.date != upcomingMaturities.last?.date {
                    Divider().background(Color.white.opacity(0.1))
                }
            }
        }
        .padding(16)
        .background(Color.mangoCard)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}

// MARK: - Previews

#Preview("Phân tích — 1 tháng") {
    AnalyticsView()
        .environmentObject(PriceService())
        .modelContainer(makePreviewContainer())
        .preferredColorScheme(.dark)
}
