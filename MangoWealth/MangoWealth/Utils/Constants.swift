import SwiftUI

// MARK: - Colors
extension Color {
    static let mangoOrange   = Color(red: 1.0,  green: 0.42, blue: 0.21)  // #FF6B35
    static let mangoCard     = Color(red: 0.11, green: 0.11, blue: 0.12)  // #1C1C1E
    static let mangoDark     = Color(red: 0.05, green: 0.05, blue: 0.05)
    static let mangoGreen    = Color(red: 0.18, green: 0.80, blue: 0.44)  // gain
    static let mangoRed      = Color(red: 1.00, green: 0.27, blue: 0.27)  // loss / danger
    static let mangoYellow   = Color(red: 1.00, green: 0.80, blue: 0.00)  // warning
    static let mangoSecondary = Color(red: 0.56, green: 0.56, blue: 0.58) // #8E8E93
}

// MARK: - Keychain Keys
enum KeychainKeys {
    static let passcode         = "mango_passcode"
    static let binanceApiKey    = "binance_api_key"
    static let binanceSecretKey = "binance_secret_key"
    static let bybitApiKey      = "bybit_api_key"
    static let bybitSecretKey   = "bybit_secret_key"
    static let nansenApiKey     = "nansen_api_key"
    static let zerionApiKey     = "zerion_api_key"
    static let heliusApiKey     = "helius_api_key"
}

// MARK: - UserDefault Keys
enum UDKeys {
    static let faceIDEnabled   = "mango_faceIDEnabled"
    static let lastLockTime    = "mango_lastLockTime"
}

// MARK: - App Constants
enum AppConstants {
    static let bundleID        = "com.mangowealth.app"
    static let iCloudContainer = "iCloud.com.mangowealth.app"
    static let backgroundLockDelay: TimeInterval = 30
    static let maxFailedAttempts = 5
    static let lockoutDuration: TimeInterval = 60
    static let healthFactorDanger: Double = 1.2
    static let healthFactorWarning: Double = 1.5
    static let maturityWarningDays = 30
    static let maturityUrgentDays  = 7
}

// MARK: - API Endpoints
enum APIEndpoints {
    static let coinGecko     = "https://api.coingecko.com/api/v3"
    static let exchangeRate  = "https://v6.exchangerate-api.com/v6"
    static let binance       = "https://api.binance.com"
    static let bybit         = "https://api.bybit.com"
    static let helius        = "https://mainnet.helius-rpc.com"
    static let zerion        = "https://api.zerion.io/v1"
    static let nansen        = "https://api.nansen.ai/v1"
}

// MARK: - Allocation Colors
let allocationColors: [String: Color] = [
    "Vàng":       Color(red: 1.00, green: 0.84, blue: 0.00),
    "Tiền mặt":   Color(red: 0.00, green: 0.48, blue: 1.00),
    "Tiết kiệm":  Color(red: 0.20, green: 0.78, blue: 0.35),
    "Cổ phiếu":   Color(red: 1.00, green: 0.42, blue: 0.21),
    "Trái phiếu": Color(red: 0.69, green: 0.32, blue: 0.87),
    "CCQ":         Color(red: 0.00, green: 0.73, blue: 0.87),
    "Crypto":      Color(red: 0.98, green: 0.75, blue: 0.18),
    "Sàn CEX":    Color(red: 1.00, green: 0.58, blue: 0.00),
    "Ví EVM":     Color(red: 0.63, green: 0.44, blue: 1.00),
    "Ví SVM":     Color(red: 0.00, green: 0.88, blue: 0.66),
]
