import SwiftData
import Foundation

// MARK: - Token Amount (JSON-serialized)

struct TokenAmount: Codable, Identifiable {
    var id: UUID     = UUID()
    var symbol: String
    var name: String
    var amount: Double
    var priceUSD: Double
    var priceVND: Double
    var valueVND: Double
    var logoURL: String?
}

// MARK: - DeFi Position Type

enum DeFiPositionType: String, Codable, CaseIterable {
    case lending    = "Cho vay"
    case borrowing  = "Vay"
    case lp         = "LP"
    case staking    = "Staking"
    case farming    = "Farming"

    var systemImage: String {
        switch self {
        case .lending:   return "arrow.up.right.circle.fill"
        case .borrowing: return "arrow.down.left.circle.fill"
        case .lp:        return "arrow.triangle.2.circlepath.circle.fill"
        case .staking:   return "lock.circle.fill"
        case .farming:   return "leaf.circle.fill"
        }
    }
}

// MARK: - DeFi Position (SwiftData model)

@Model
final class DeFiPosition {
    var id: UUID            = UUID()
    var protocolName: String  = ""        // "Aave v3", "Morpho Blue", "Uniswap v3"
    var chain: String         = ""        // "ethereum", "arbitrum", "base"
    var positionType: String  = DeFiPositionType.lending.rawValue
    var walletAddress: String = ""
    var suppliedJSON: String  = "[]"      // [TokenAmount]
    var borrowedJSON: String  = "[]"      // [TokenAmount]
    var healthFactor: Double? = nil
    var netAPY: Double?       = nil
    var netValueVND: Double   = 0
    var lastUpdated: Date     = Date()

    init(protocolName: String, chain: String, positionType: DeFiPositionType,
         walletAddress: String, netValueVND: Double = 0) {
        self.id            = UUID()
        self.protocolName  = protocolName
        self.chain         = chain
        self.positionType  = positionType.rawValue
        self.walletAddress = walletAddress
        self.netValueVND   = netValueVND
        self.lastUpdated   = Date()
    }

    // MARK: Computed

    var supplied: [TokenAmount] {
        get {
            guard let data = suppliedJSON.data(using: .utf8),
                  let items = try? JSONDecoder().decode([TokenAmount].self, from: data)
            else { return [] }
            return items
        }
        set { suppliedJSON = (try? String(data: JSONEncoder().encode(newValue), encoding: .utf8)) ?? "[]" }
    }

    var borrowed: [TokenAmount] {
        get {
            guard let data = borrowedJSON.data(using: .utf8),
                  let items = try? JSONDecoder().decode([TokenAmount].self, from: data)
            else { return [] }
            return items
        }
        set { borrowedJSON = (try? String(data: JSONEncoder().encode(newValue), encoding: .utf8)) ?? "[]" }
    }

    var totalSuppliedVND: Double { supplied.reduce(0) { $0 + $1.valueVND } }
    var totalBorrowedVND: Double { borrowed.reduce(0) { $0 + $1.valueVND } }

    var isHighRisk: Bool    { healthFactor.map { $0 < AppConstants.healthFactorDanger  } ?? false }
    var isAtRisk: Bool      { healthFactor.map { $0 < AppConstants.healthFactorWarning } ?? false }

    var positionTypeEnum: DeFiPositionType {
        DeFiPositionType(rawValue: positionType) ?? .lending
    }

    var chainDisplayName: String {
        switch chain.lowercased() {
        case "ethereum": return "Ethereum"
        case "arbitrum": return "Arbitrum"
        case "base":     return "Base"
        case "optimism": return "Optimism"
        case "polygon":  return "Polygon"
        case "bsc":      return "BNB Chain"
        default:         return chain.capitalized
        }
    }
}
