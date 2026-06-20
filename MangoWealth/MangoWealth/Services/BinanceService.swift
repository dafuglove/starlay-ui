import Foundation
import CryptoKit

struct BinanceService {

    // MARK: - Fetch Spot Balances

    static func fetchBalances(apiKey: String, secretKey: String) async throws -> [CEXBalance] {
        let timestamp = Int64(Date().timeIntervalSince1970 * 1000)
        let queryString = "timestamp=\(timestamp)"
        let signature = hmacSHA256(message: queryString, key: secretKey)
        let urlString = "\(APIEndpoints.binance)/api/v3/account?timestamp=\(timestamp)&signature=\(signature)"

        guard let url = URL(string: urlString) else { throw ServiceError.invalidURL }
        var request = URLRequest(url: url)
        request.setValue(apiKey, forHTTPHeaderField: "X-MBX-APIKEY")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw ServiceError.httpError((response as? HTTPURLResponse)?.statusCode ?? 0)
        }

        let account = try JSONDecoder().decode(BinanceAccountResponse.self, from: data)
        let nonZero = account.balances.filter { Double($0.free)! + Double($0.locked)! > 0.000001 }
        return nonZero.map {
            CEXBalance(
                symbol: $0.asset,
                free:   Double($0.free)   ?? 0,
                locked: Double($0.locked) ?? 0,
                priceVND: 0   // filled in by PriceService
            )
        }
    }

    // MARK: - Fetch 24hr Price for Symbols

    static func fetchPrices(symbols: [String]) async throws -> [String: Double] {
        let joined = symbols.map { "\"\($0)USDT\"" }.joined(separator: ",")
        let urlStr = "\(APIEndpoints.binance)/api/v3/ticker/price?symbols=[\(joined)]"
        guard let encoded = urlStr.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: encoded)
        else { throw ServiceError.invalidURL }

        let (data, _) = try await URLSession.shared.data(from: url)
        let prices = try JSONDecoder().decode([BinancePriceTicker].self, from: data)
        return Dictionary(uniqueKeysWithValues: prices.compactMap { ticker -> (String, Double)? in
            guard let price = Double(ticker.price) else { return nil }
            let sym = ticker.symbol.hasSuffix("USDT") ? String(ticker.symbol.dropLast(4)) : ticker.symbol
            return (sym, price)
        })
    }

    // MARK: - HMAC-SHA256

    private static func hmacSHA256(message: String, key: String) -> String {
        let keyData   = Data(key.utf8)
        let msgData   = Data(message.utf8)
        let symKey    = SymmetricKey(data: keyData)
        let signature = HMAC<SHA256>.authenticationCode(for: msgData, using: symKey)
        return signature.map { String(format: "%02x", $0) }.joined()
    }
}

// MARK: - Response Models

private struct BinanceAccountResponse: Decodable {
    let balances: [BinanceBalance]
}

private struct BinanceBalance: Decodable {
    let asset:  String
    let free:   String
    let locked: String
}

private struct BinancePriceTicker: Decodable {
    let symbol: String
    let price:  String
}
