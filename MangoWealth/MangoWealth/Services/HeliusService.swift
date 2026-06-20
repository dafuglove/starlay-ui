import Foundation

struct HeliusService {

    // MARK: - Fetch SOL + SPL Token Balances

    static func fetchBalances(address: String, apiKey: String) async throws -> [WalletToken] {
        let urlString = "\(APIEndpoints.helius)/?api-key=\(apiKey)"
        guard let url = URL(string: urlString) else { throw ServiceError.invalidURL }

        var tokens: [WalletToken] = []

        // 1. SOL balance
        let solBalance = try await fetchSOLBalance(address: address, url: url)
        tokens.append(solBalance)

        // 2. SPL tokens
        let splTokens = try await fetchSPLTokens(address: address, url: url)
        tokens.append(contentsOf: splTokens)

        return tokens.filter { $0.amount > 0.000001 }
    }

    // MARK: - SOL native balance

    private static func fetchSOLBalance(address: String, url: URL) async throws -> WalletToken {
        let body: [String: Any] = [
            "jsonrpc": "2.0",
            "id":      1,
            "method":  "getBalance",
            "params":  [address]
        ]
        let data = try await rpcCall(url: url, body: body)
        let resp = try JSONDecoder().decode(HeliusBalanceResponse.self, from: data)
        let sol  = Double(resp.result.value) / 1_000_000_000  // lamports → SOL
        return WalletToken(symbol: "SOL", name: "Solana", amount: sol, priceVND: 0, valueVND: 0)
    }

    // MARK: - SPL token balances

    private static func fetchSPLTokens(address: String, url: URL) async throws -> [WalletToken] {
        let body: [String: Any] = [
            "jsonrpc": "2.0",
            "id":      1,
            "method":  "getTokenAccountsByOwner",
            "params": [
                address,
                ["programId": "TokenkegQfeZyiNwAJbNbGKPFXCWuBvf9Ss623VQ5DA"],
                ["encoding": "jsonParsed"]
            ]
        ]
        let data = try await rpcCall(url: url, body: body)
        let resp = try JSONDecoder().decode(HeliusTokenAccountsResponse.self, from: data)

        return resp.result.value.compactMap { account -> WalletToken? in
            let info    = account.account.data.parsed.info
            let amount  = Double(info.tokenAmount.uiAmountString ?? "0") ?? 0
            guard amount > 0.000001 else { return nil }
            return WalletToken(
                symbol:          info.mint.prefix(4).uppercased(),
                name:            info.mint,
                amount:          amount,
                priceVND:        0,
                valueVND:        0,
                contractAddress: info.mint
            )
        }
    }

    // MARK: - RPC helper

    private static func rpcCall(url: URL, body: [String: Any]) async throws -> Data {
        var request       = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody  = try JSONSerialization.data(withJSONObject: body)
        let (data, _)     = try await URLSession.shared.data(for: request)
        return data
    }
}

// MARK: - Response Models

private struct HeliusBalanceResponse: Decodable {
    let result: HeliusBalanceResult
}

private struct HeliusBalanceResult: Decodable {
    let value: Int
}

private struct HeliusTokenAccountsResponse: Decodable {
    let result: HeliusTokenResult
}

private struct HeliusTokenResult: Decodable {
    let value: [HeliusTokenAccount]
}

private struct HeliusTokenAccount: Decodable {
    let account: HeliusAccountData
}

private struct HeliusAccountData: Decodable {
    let data: HeliusParsedData
}

private struct HeliusParsedData: Decodable {
    let parsed: HeliusParsed
}

private struct HeliusParsed: Decodable {
    let info: HeliusTokenInfo
}

private struct HeliusTokenInfo: Decodable {
    let mint:        String
    let tokenAmount: HeliusTokenAmount
}

private struct HeliusTokenAmount: Decodable {
    let uiAmountString: String?
    let decimals:       Int
}
