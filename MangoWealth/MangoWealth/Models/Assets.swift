import SwiftData
import Foundation

// MARK: - Enums

enum AssetType: String, Codable, CaseIterable {
    case gold       = "Vàng"
    case cash       = "Tiền mặt"
    case savings    = "Tiết kiệm"
    case stockVN    = "Cổ phiếu"
    case bond       = "Trái phiếu"
    case mutualFund = "CCQ"
    case crypto     = "Crypto"
    case cex        = "Sàn CEX"
    case evmWallet  = "Ví EVM"
    case svmWallet  = "Ví SVM"

    var systemImage: String {
        switch self {
        case .gold:       return "seal.fill"
        case .cash:       return "banknote.fill"
        case .savings:    return "building.columns.fill"
        case .stockVN:    return "chart.bar.fill"
        case .bond:       return "doc.text.fill"
        case .mutualFund: return "arrow.triangle.2.circlepath"
        case .crypto:     return "bitcoinsign.circle.fill"
        case .cex:        return "server.rack"
        case .evmWallet:  return "cube.fill"
        case .svmWallet:  return "s.circle.fill"
        }
    }
}

enum GoldType: String, Codable, CaseIterable {
    case sjc   = "SJC"
    case pnj   = "PNJ"
    case other = "Khác"
}

enum Currency: String, Codable, CaseIterable {
    case vnd   = "VND"
    case usd   = "USD"
    case krw   = "KRW"
    case eur   = "EUR"
    case other = "Khác"
}

enum StockExchange: String, Codable, CaseIterable {
    case hose  = "HOSE"
    case hnx   = "HNX"
    case upcom = "UPCOM"
}

enum CEXType: String, Codable, CaseIterable {
    case binance = "Binance"
    case bybit   = "Bybit"
}

// MARK: - CEX Balance (non-model, JSON-serialized)

struct CEXBalance: Codable, Identifiable {
    var id: UUID     = UUID()
    var symbol: String
    var free: Double
    var locked: Double
    var priceVND: Double
    var total: Double { free + locked }
    var valueVND: Double { total * priceVND }
}

// MARK: - Wallet Token (non-model, JSON-serialized)

struct WalletToken: Codable, Identifiable {
    var id: UUID    = UUID()
    var symbol: String
    var name: String
    var amount: Double
    var priceVND: Double
    var valueVND: Double
    var contractAddress: String?
    var logoURL: String?
}

// MARK: - SwiftData Models

@Model
final class GoldAsset {
    var id: UUID           = UUID()
    var name: String       = ""
    var goldType: String   = GoldType.sjc.rawValue
    var weightInChi: Double = 0
    var costPriceVND: Double  = 0
    var currentPriceVND: Double = 0
    var notes: String      = ""
    var createdAt: Date    = Date()
    var updatedAt: Date    = Date()

    init(name: String, goldType: GoldType = .sjc, weightInChi: Double, costPriceVND: Double) {
        self.id             = UUID()
        self.name           = name
        self.goldType       = goldType.rawValue
        self.weightInChi    = weightInChi
        self.costPriceVND   = costPriceVND
        self.currentPriceVND = costPriceVND
        self.createdAt      = Date()
        self.updatedAt      = Date()
    }

    var totalValueVND: Double { weightInChi * currentPriceVND }
    var totalCostVND:  Double { weightInChi * costPriceVND }
    var unrealizedPnL: Double { totalValueVND - totalCostVND }
    var pnlPercent:    Double { totalCostVND > 0 ? (unrealizedPnL / totalCostVND) * 100 : 0 }
}

@Model
final class CashAsset {
    var id: UUID             = UUID()
    var name: String         = ""
    var currency: String     = Currency.vnd.rawValue
    var amount: Double       = 0
    var exchangeRateToVND: Double = 1
    var notes: String        = ""
    var createdAt: Date      = Date()
    var updatedAt: Date      = Date()

    init(name: String, currency: Currency = .vnd, amount: Double, exchangeRateToVND: Double = 1) {
        self.id               = UUID()
        self.name             = name
        self.currency         = currency.rawValue
        self.amount           = amount
        self.exchangeRateToVND = exchangeRateToVND
        self.createdAt        = Date()
        self.updatedAt        = Date()
    }

    var totalValueVND: Double { amount * exchangeRateToVND }
}

@Model
final class SavingsAsset {
    var id: UUID           = UUID()
    var name: String       = ""
    var bankName: String   = ""
    var principalVND: Double = 0
    var interestRate: Double = 0
    var termMonths: Int    = 12
    var startDate: Date    = Date()
    var autoRenew: Bool    = false
    var notes: String      = ""
    var createdAt: Date    = Date()
    var updatedAt: Date    = Date()

    init(name: String, bankName: String, principalVND: Double, interestRate: Double,
         termMonths: Int, startDate: Date, autoRenew: Bool = false) {
        self.id           = UUID()
        self.name         = name
        self.bankName     = bankName
        self.principalVND = principalVND
        self.interestRate = interestRate
        self.termMonths   = termMonths
        self.startDate    = startDate
        self.autoRenew    = autoRenew
        self.createdAt    = Date()
        self.updatedAt    = Date()
    }

    var maturityDate: Date {
        Calendar.current.date(byAdding: .month, value: termMonths, to: startDate) ?? startDate
    }

    var daysUntilMaturity: Int {
        max(0, Calendar.current.dateComponents([.day], from: Date(), to: maturityDate).day ?? 0)
    }

    var accrualRatio: Double {
        let totalDays = Double(termMonths) * 30.44
        let elapsed   = Double(Calendar.current.dateComponents([.day], from: startDate, to: Date()).day ?? 0)
        return min(max(elapsed / totalDays, 0), 1)
    }

    var interestEarnedVND: Double {
        principalVND * (interestRate / 100) * (Double(termMonths) / 12) * accrualRatio
    }

    var currentValueVND: Double { principalVND + interestEarnedVND }

    var isNearMaturity: Bool    { daysUntilMaturity <= AppConstants.maturityWarningDays }
    var isUrgentMaturity: Bool  { daysUntilMaturity <= AppConstants.maturityUrgentDays }
}

@Model
final class StockVNAsset {
    var id: UUID              = UUID()
    var ticker: String        = ""
    var exchange: String      = StockExchange.hose.rawValue
    var shares: Double        = 0
    var avgCostVND: Double    = 0
    var currentPriceVND: Double = 0
    var notes: String         = ""
    var createdAt: Date       = Date()
    var updatedAt: Date       = Date()

    init(ticker: String, exchange: StockExchange = .hose, shares: Double, avgCostVND: Double) {
        self.id              = UUID()
        self.ticker          = ticker.uppercased()
        self.exchange        = exchange.rawValue
        self.shares          = shares
        self.avgCostVND      = avgCostVND
        self.currentPriceVND = avgCostVND
        self.createdAt       = Date()
        self.updatedAt       = Date()
    }

    var totalValueVND: Double { shares * currentPriceVND }
    var totalCostVND:  Double { shares * avgCostVND }
    var unrealizedPnL: Double { totalValueVND - totalCostVND }
    var pnlPercent:    Double { totalCostVND > 0 ? (unrealizedPnL / totalCostVND) * 100 : 0 }
}

@Model
final class BondAsset {
    var id: UUID             = UUID()
    var name: String         = ""
    var issuer: String       = ""
    var faceValueVND: Double = 0
    var couponRate: Double   = 0
    var maturityDate: Date   = Date()
    var currentValueVND: Double = 0
    var notes: String        = ""
    var createdAt: Date      = Date()
    var updatedAt: Date      = Date()

    init(name: String, issuer: String, faceValueVND: Double, couponRate: Double, maturityDate: Date) {
        self.id             = UUID()
        self.name           = name
        self.issuer         = issuer
        self.faceValueVND   = faceValueVND
        self.couponRate     = couponRate
        self.maturityDate   = maturityDate
        self.currentValueVND = faceValueVND
        self.createdAt      = Date()
        self.updatedAt      = Date()
    }

    var daysUntilMaturity: Int {
        max(0, Calendar.current.dateComponents([.day], from: Date(), to: maturityDate).day ?? 0)
    }

    var annualInterestVND: Double { faceValueVND * (couponRate / 100) }
    var isNearMaturity:    Bool   { daysUntilMaturity <= AppConstants.maturityWarningDays }
    var isUrgentMaturity:  Bool   { daysUntilMaturity <= AppConstants.maturityUrgentDays }
}

@Model
final class MutualFundAsset {
    var id: UUID          = UUID()
    var fundName: String  = ""
    var units: Double     = 0
    var buyNAV: Double    = 0
    var currentNAV: Double = 0
    var notes: String     = ""
    var createdAt: Date   = Date()
    var updatedAt: Date   = Date()

    init(fundName: String, units: Double, buyNAV: Double) {
        self.id         = UUID()
        self.fundName   = fundName
        self.units      = units
        self.buyNAV     = buyNAV
        self.currentNAV = buyNAV
        self.createdAt  = Date()
        self.updatedAt  = Date()
    }

    var totalValueVND: Double { units * currentNAV }
    var totalCostVND:  Double { units * buyNAV }
    var unrealizedPnL: Double { totalValueVND - totalCostVND }
    var pnlPercent:    Double { totalCostVND > 0 ? (unrealizedPnL / totalCostVND) * 100 : 0 }
}

@Model
final class CryptoAsset {
    var id: UUID             = UUID()
    var symbol: String       = ""
    var coinGeckoId: String  = ""
    var amount: Double       = 0
    var avgCostVND: Double   = 0
    var currentPriceVND: Double = 0
    var notes: String        = ""
    var createdAt: Date      = Date()
    var updatedAt: Date      = Date()

    init(symbol: String, coinGeckoId: String, amount: Double, avgCostVND: Double) {
        self.id             = UUID()
        self.symbol         = symbol.uppercased()
        self.coinGeckoId    = coinGeckoId
        self.amount         = amount
        self.avgCostVND     = avgCostVND
        self.currentPriceVND = avgCostVND
        self.createdAt      = Date()
        self.updatedAt      = Date()
    }

    var totalValueVND: Double { amount * currentPriceVND }
    var totalCostVND:  Double { amount * avgCostVND }
    var unrealizedPnL: Double { totalValueVND - totalCostVND }
    var pnlPercent:    Double { totalCostVND > 0 ? (unrealizedPnL / totalCostVND) * 100 : 0 }
}

@Model
final class CEXAccount {
    var id: UUID           = UUID()
    var name: String       = ""
    var cexType: String    = CEXType.binance.rawValue
    var balancesJSON: String = "[]"
    var totalValueVND: Double = 0
    var lastUpdated: Date? = nil
    var createdAt: Date    = Date()

    init(name: String, cexType: CEXType) {
        self.id       = UUID()
        self.name     = name
        self.cexType  = cexType.rawValue
        self.createdAt = Date()
    }

    var balances: [CEXBalance] {
        get {
            guard let data = balancesJSON.data(using: .utf8),
                  let items = try? JSONDecoder().decode([CEXBalance].self, from: data)
            else { return [] }
            return items
        }
        set {
            balancesJSON = (try? String(data: JSONEncoder().encode(newValue), encoding: .utf8)) ?? "[]"
        }
    }
}

@Model
final class EVMWallet {
    var id: UUID           = UUID()
    var label: String      = ""
    var address: String    = ""         // public — iCloud sync OK
    var tokensJSON: String = "[]"
    var defiJSON: String   = "[]"
    var totalValueVND: Double = 0
    var lastUpdated: Date? = nil
    var createdAt: Date    = Date()

    init(label: String, address: String) {
        self.id       = UUID()
        self.label    = label
        self.address  = address.lowercased()
        self.createdAt = Date()
    }

    var tokens: [WalletToken] {
        get {
            guard let data = tokensJSON.data(using: .utf8),
                  let items = try? JSONDecoder().decode([WalletToken].self, from: data)
            else { return [] }
            return items
        }
        set { tokensJSON = (try? String(data: JSONEncoder().encode(newValue), encoding: .utf8)) ?? "[]" }
    }
}

@Model
final class SVMWallet {
    var id: UUID           = UUID()
    var label: String      = ""
    var address: String    = ""         // public — iCloud sync OK
    var tokensJSON: String = "[]"
    var totalValueVND: Double = 0
    var lastUpdated: Date? = nil
    var createdAt: Date    = Date()

    init(label: String, address: String) {
        self.id       = UUID()
        self.label    = label
        self.address  = address
        self.createdAt = Date()
    }

    var tokens: [WalletToken] {
        get {
            guard let data = tokensJSON.data(using: .utf8),
                  let items = try? JSONDecoder().decode([WalletToken].self, from: data)
            else { return [] }
            return items
        }
        set { tokensJSON = (try? String(data: JSONEncoder().encode(newValue), encoding: .utf8)) ?? "[]" }
    }
}

// MARK: - Net Worth Snapshot (for analytics charting)

@Model
final class PriceSnapshot {
    var id: UUID         = UUID()
    var date: Date       = Date()
    var netWorthVND: Double = 0
    var netWorthUSD: Double = 0
    var allocationJSON: String = "{}"   // {assetType.rawValue: valueVND}

    init(netWorthVND: Double, netWorthUSD: Double, allocationJSON: String = "{}") {
        self.id           = UUID()
        self.date         = Date()
        self.netWorthVND  = netWorthVND
        self.netWorthUSD  = netWorthUSD
        self.allocationJSON = allocationJSON
    }

    var allocation: [String: Double] {
        guard let data = allocationJSON.data(using: .utf8),
              let dict = try? JSONDecoder().decode([String: Double].self, from: data)
        else { return [:] }
        return dict
    }
}
