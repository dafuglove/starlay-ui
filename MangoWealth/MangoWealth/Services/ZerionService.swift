import Foundation

struct ZerionService {

    // MARK: - Fetch DeFi Positions

    static func fetchPositions(address: String, apiKey: String) async throws -> [ZerionPosition] {
        let urlString = "\(APIEndpoints.zerion)/wallets/\(address)/positions/?filter[position_types]=loan&currency=usd"
        guard let url = URL(string: urlString) else { throw ServiceError.invalidURL }

        let credential = Data("\(apiKey):".utf8).base64EncodedString()
        var request    = URLRequest(url: url)
        request.setValue("Basic \(credential)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw ServiceError.httpError((response as? HTTPURLResponse)?.statusCode ?? 0)
        }

        let resp = try JSONDecoder().decode(ZerionPositionsResponse.self, from: data)
        return resp.data
    }

    // MARK: - Fetch All Positions (tokens + DeFi)

    static func fetchAllPositions(address: String, apiKey: String) async throws -> [ZerionPosition] {
        let urlString = "\(APIEndpoints.zerion)/wallets/\(address)/positions/?currency=usd&sort=value"
        guard let url = URL(string: urlString) else { throw ServiceError.invalidURL }

        let credential = Data("\(apiKey):".utf8).base64EncodedString()
        var request    = URLRequest(url: url)
        request.setValue("Basic \(credential)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw ServiceError.httpError((response as? HTTPURLResponse)?.statusCode ?? 0)
        }

        return try JSONDecoder().decode(ZerionPositionsResponse.self, from: data).data
    }
}

// MARK: - Response Models

struct ZerionPositionsResponse: Decodable {
    let data: [ZerionPosition]
}

struct ZerionPosition: Decodable, Identifiable {
    var id: String
    var type: String
    var attributes: ZerionPositionAttributes
    var relationships: ZerionRelationships?
}

struct ZerionPositionAttributes: Decodable {
    var positionType: String?       // "loan", "deposit", "liquidity"
    var value: Double?
    var quantity: ZerionQuantity?
    var apy: Double?
    var name: String?

    enum CodingKeys: String, CodingKey {
        case positionType = "position_type"
        case value, quantity, apy, name
    }
}

struct ZerionQuantity: Decodable {
    var float: Double
    var decimals: Int
}

struct ZerionRelationships: Decodable {
    var chain: ZerionRelData?
    var dapp: ZerionRelData?
    var fungible: ZerionRelData?
}

struct ZerionRelData: Decodable {
    var data: ZerionRelRef?
}

struct ZerionRelRef: Decodable {
    var id: String
    var type: String
}
