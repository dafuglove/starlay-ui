import Foundation

struct NansenService {

    // MARK: - Fetch EVM Wallet Portfolio

    static func fetchPortfolio(address: String, apiKey: String) async throws -> [WalletToken] {
        let urlString = "\(APIEndpoints.nansen)/portfolio/\(address)?currency=USD"
        guard let url = URL(string: urlString) else { throw ServiceError.invalidURL }
        var request = URLRequest(url: url)
        request.setValue("Token \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw ServiceError.httpError((response as? HTTPURLResponse)?.statusCode ?? 0)
        }

        let resp = try JSONDecoder().decode(NansenPortfolioResponse.self, from: data)
        return resp.data.tokens.map { token in
            WalletToken(
                symbol:          token.symbol,
                name:            token.name,
                amount:          token.balance,
                priceVND:        0,               // converted by PriceService
                valueVND:        0,
                contractAddress: token.contractAddress,
                logoURL:         token.logoURL
            )
        }
    }
}

// MARK: - Response Models

private struct NansenPortfolioResponse: Decodable {
    let data: NansenPortfolioData
}

private struct NansenPortfolioData: Decodable {
    let tokens: [NansenToken]
}

private struct NansenToken: Decodable {
    let symbol:          String
    let name:            String
    let balance:         Double
    let contractAddress: String?
    let logoURL:         String?

    enum CodingKeys: String, CodingKey {
        case symbol, name, balance
        case contractAddress = "contract_address"
        case logoURL         = "logo_url"
    }
}
