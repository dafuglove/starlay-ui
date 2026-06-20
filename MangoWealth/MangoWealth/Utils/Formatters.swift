import Foundation
import SwiftUI

// MARK: - Number Formatters

private let vndFormatter: NumberFormatter = {
    let f = NumberFormatter()
    f.numberStyle = .decimal
    f.groupingSeparator = "."
    f.decimalSeparator = ","
    f.maximumFractionDigits = 0
    f.minimumFractionDigits = 0
    return f
}()

private let usdFormatter: NumberFormatter = {
    let f = NumberFormatter()
    f.numberStyle = .currency
    f.currencyCode = "USD"
    f.locale = Locale(identifier: "en_US")
    f.maximumFractionDigits = 2
    return f
}()

private let percentFormatter: NumberFormatter = {
    let f = NumberFormatter()
    f.numberStyle = .decimal
    f.maximumFractionDigits = 2
    f.minimumFractionDigits = 2
    f.positivePrefix = "+"
    return f
}()

extension Double {
    var vnd: String {
        (vndFormatter.string(from: NSNumber(value: self)) ?? "0") + " ₫"
    }

    var vndCompact: String {
        switch abs(self) {
        case 1_000_000_000_000...:
            return String(format: "%.1f nghìn tỷ", self / 1_000_000_000_000)
        case 1_000_000_000...:
            return String(format: "%.1f tỷ", self / 1_000_000_000)
        case 1_000_000...:
            return String(format: "%.1f triệu", self / 1_000_000)
        default:
            return vnd
        }
    }

    var usd: String {
        usdFormatter.string(from: NSNumber(value: self)) ?? "$0"
    }

    var pct: String {
        (percentFormatter.string(from: NSNumber(value: self)) ?? "0") + "%"
    }

    var pctColor: Color {
        self >= 0 ? .mangoGreen : .mangoRed
    }

    var healthFactorColor: Color {
        switch self {
        case ..<AppConstants.healthFactorDanger:  return .mangoRed
        case ..<AppConstants.healthFactorWarning: return .mangoYellow
        default:                                  return .mangoGreen
        }
    }
}

// MARK: - Date Formatters

private let shortDateFormatter: DateFormatter = {
    let f = DateFormatter()
    f.dateStyle = .short
    f.timeStyle = .none
    f.locale = Locale(identifier: "vi_VN")
    return f
}()

private let mediumDateFormatter: DateFormatter = {
    let f = DateFormatter()
    f.dateStyle = .medium
    f.timeStyle = .none
    f.locale = Locale(identifier: "vi_VN")
    return f
}()

private let dateTimeFormatter: DateFormatter = {
    let f = DateFormatter()
    f.dateStyle = .short
    f.timeStyle = .short
    f.locale = Locale(identifier: "vi_VN")
    return f
}()

extension Date {
    var shortDate: String { shortDateFormatter.string(from: self) }
    var mediumDate: String { mediumDateFormatter.string(from: self) }
    var shortDateTime: String { dateTimeFormatter.string(from: self) }

    var relativeUpdated: String {
        let diff = Date().timeIntervalSince(self)
        switch diff {
        case 0..<60:       return "vừa xong"
        case 60..<3600:    return "\(Int(diff / 60)) phút trước"
        case 3600..<86400: return "\(Int(diff / 3600)) giờ trước"
        default:           return shortDateTime
        }
    }
}

// MARK: - Crypto Amount

extension Double {
    func cryptoFormatted(symbol: String) -> String {
        let decimals: Int
        switch self {
        case 1000...:    decimals = 2
        case 1...:       decimals = 4
        case 0.001...:   decimals = 6
        default:         decimals = 8
        }
        return String(format: "%.\(decimals)f \(symbol)", self)
    }
}
