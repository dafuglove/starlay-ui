import SwiftData
import Foundation

enum TransactionType: String, Codable, CaseIterable {
    case buy      = "Mua"
    case sell     = "Bán"
    case transfer = "Chuyển"
    case deposit  = "Nạp"
    case withdraw = "Rút"
    case interest = "Lãi"
    case dividend = "Cổ tức"

    var systemImage: String {
        switch self {
        case .buy:      return "arrow.down.circle.fill"
        case .sell:     return "arrow.up.circle.fill"
        case .transfer: return "arrow.left.arrow.right.circle.fill"
        case .deposit:  return "plus.circle.fill"
        case .withdraw: return "minus.circle.fill"
        case .interest: return "percent"
        case .dividend: return "banknote.fill"
        }
    }
}

@Model
final class Transaction {
    var id: UUID               = UUID()
    var assetType: String      = AssetType.crypto.rawValue
    var assetId: String        = ""       // UUID string
    var assetName: String      = ""
    var transactionType: String = TransactionType.buy.rawValue
    var quantity: Double       = 0
    var priceVND: Double       = 0        // per unit at time of tx
    var totalVND: Double       = 0
    var feesVND: Double        = 0
    var date: Date             = Date()
    var notes: String          = ""
    var realizedPnLVND: Double? = nil     // FIFO / avg-cost P&L for sell transactions

    init(assetType: AssetType, assetId: UUID, assetName: String,
         transactionType: TransactionType, quantity: Double, priceVND: Double,
         feesVND: Double = 0, date: Date = Date(), notes: String = "") {
        self.id              = UUID()
        self.assetType       = assetType.rawValue
        self.assetId         = assetId.uuidString
        self.assetName       = assetName
        self.transactionType = transactionType.rawValue
        self.quantity        = quantity
        self.priceVND        = priceVND
        self.totalVND        = quantity * priceVND
        self.feesVND         = feesVND
        self.date            = date
        self.notes           = notes
    }

    var transactionTypeEnum: TransactionType {
        TransactionType(rawValue: transactionType) ?? .buy
    }

    var assetTypeEnum: AssetType {
        AssetType(rawValue: assetType) ?? .crypto
    }

    var netVND: Double { totalVND + feesVND }
}
