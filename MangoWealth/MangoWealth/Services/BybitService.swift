import Foundation
import CryptoKit

struct BybitService {

    // MARK: - Fetch Unified Account Balances

    static func fetchBalances(apiKey: String, secretKey: String) async throws -> [CEXBalance] {
        let timestamp  = String(Int64(Date().timeIntervalSince1970 * 1000))
        let recvWindow = "5000"
        let params     = "accountType=UNIFIED"
        let rawSign    = timestamp + apiKey + recvWindow + params
        let signature  = hmacSHA256(message: rawSign, key: secretKey)

        let urlString  = "\(APIEndpoints.bybit)/v5/account/wallet-balance?accountType=UNIFIED"
        guard let url  = URL(string: urlString) else { throw ServiceError.invalidURL }
        var request    = URLRequest(url: url)
        request.setValue(apiKey,     forHTTPHeaderField: "X-BAPI-API-KEY")
        request.setValue(timestamp,  forHTTPHeaderField: "X-BAPI-TIMESTAMP")
        request.setValue(signature,  forHTTPHeaderField: "X-BAPI-SIGN")
        request.setValue(recvWindow, forHTTPHeaderField: "X-BAPI-RECV-WINDOW")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw ServiceError.httpError((response as? HTTPURLResponse)?.statusCode ?? 0)
        }

        let resp = try JSONDecoder().decode(BybitWalletResponse.self, from: data)
        guard resp.retCode == 0 else { throw ServiceError.apiError(resp.retMsg) }

        var balances: [CEXBalance] = []
        for account in resp.result.list {
            for coin in account.coin where (Double(coin.walletBalance) ?? 0) > 0.000001 {
                balances.append(CEXBalance(
                    symbol:   coin.coin,
                    free:     Double(coin.availableToWithdraw) ?? 0,
                    locked:   (Double(coin.walletBalance) ?? 0) - (Double(coin.availableToWithdraw) ?? 0),
                    priceVND: 0
                ))
            }
        }
        return balances
    }

    // MARK: - HMAC-SHA256

    private static func hmacSHA256(message: String, key: String) -> String {
        let symKey = SymmetricKey(data: Data(key.utf8))
        let sig    = HMAC<SHA256>.authenticationCode(for: Data(message.utf8), using: symKey)
        return sig.map { String(format: "%02x", $0) }.joined()
    }
}

// MARK: - Response Models

private struct BybitWalletResponse: Decodable {
    let retCode: Int
    let retMsg:  String
    let result:  BybitWalletResult
}

private struct BybitWalletResult: Decodable {
    let list: [BybitAccount]
}

private struct BybitAccount: Decodable {
    let coin: [BybitCoin]
}

private struct BybitCoin: Decodable {
    let coin:                 String
    let walletBalance:        String
    let availableToWithdraw:  String
}
