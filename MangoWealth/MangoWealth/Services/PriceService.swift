import Foundation
import SwiftData

// MARK: - Shared Error Type

enum ServiceError: Error, LocalizedError {
    case invalidURL
    case httpError(Int)
    case apiError(String)
    case missingKey(String)
    case decodingError

    var errorDescription: String? {
        switch self {
        case .invalidURL:        return "URL không hợp lệ"
        case .httpError(let c):  return "Lỗi HTTP \(c)"
        case .apiError(let m):   return "Lỗi API: \(m)"
        case .missingKey(let k): return "Thiếu API key: \(k)"
        case .decodingError:     return "Lỗi phân tích dữ liệu"
        }
    }
}

// MARK: - Price Service

@MainActor
final class PriceService: ObservableObject {
    @Published var isLoading = false
    @Published var lastUpdated: Date?
    @Published var errorMessage: String?

    // Live exchange rates
    @Published var usdToVND: Double = 25_400
    @Published var krwToVND: Double = 18.5
    @Published var eurToVND: Double = 27_200

    // MARK: - Main refresh entry point

    func refreshAll(context: ModelContext) async {
        isLoading    = true
        errorMessage = nil

        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.updateExchangeRates() }
            group.addTask { await self.updateCryptoPrices(context: context) }
            group.addTask { await self.updateCEXBalances(context: context) }
            group.addTask { await self.updateEVMWallets(context: context) }
            group.addTask { await self.updateSVMWallet(context: context) }
        }

        saveSnapshot(context: context)
        lastUpdated = Date()
        isLoading   = false
    }

    // MARK: - Exchange Rates (ExchangeRate-API)

    private func updateExchangeRates() async {
        // Uses free tier — no key needed for common pairs
        guard let url = URL(string: "https://open.er-api.com/v6/latest/USD") else { return }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            let resp = try JSONDecoder().decode(ExchangeRateResponse.self, from: data)
            if let vnd = resp.rates["VND"] { usdToVND = vnd }
            if let krw = resp.rates["KRW"], let vnd = resp.rates["VND"] {
                krwToVND = vnd / krw
            }
            if let eur = resp.rates["EUR"], let vnd = resp.rates["VND"] {
                eurToVND = vnd / eur
            }
        } catch {
            // keep last known rates
        }
    }

    // MARK: - Crypto Prices (CoinGecko free)

    private func updateCryptoPrices(context: ModelContext) async {
        let descriptor = FetchDescriptor<CryptoAsset>()
        guard let assets = try? context.fetch(descriptor), !assets.isEmpty else { return }

        let ids = assets.map { $0.coinGeckoId }.filter { !$0.isEmpty }.joined(separator: ",")
        guard !ids.isEmpty else { return }
        let urlStr = "\(APIEndpoints.coinGecko)/simple/price?ids=\(ids)&vs_currencies=usd&precision=full"
        guard let url = URL(string: urlStr) else { return }

        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            let prices = try JSONDecoder().decode([String: [String: Double]].self, from: data)
            for asset in assets {
                if let priceUSD = prices[asset.coinGeckoId]?["usd"] {
                    asset.currentPriceVND = priceUSD * usdToVND
                    asset.updatedAt       = Date()
                }
            }
            try? context.save()
        } catch {}
    }

    // MARK: - CEX Balances

    private func updateCEXBalances(context: ModelContext) async {
        let descriptor = FetchDescriptor<CEXAccount>()
        guard let accounts = try? context.fetch(descriptor), !accounts.isEmpty else { return }

        await withTaskGroup(of: Void.self) { group in
            for account in accounts {
                group.addTask { await self.refreshCEXAccount(account, context: context) }
            }
        }
    }

    private func refreshCEXAccount(_ account: CEXAccount, context: ModelContext) async {
        let keychain = KeychainService.shared
        do {
            switch CEXType(rawValue: account.cexType) {
            case .binance:
                guard let ak = keychain.binanceApiKey, let sk = keychain.binanceSecretKey else { return }
                var balances = try await BinanceService.fetchBalances(apiKey: ak, secretKey: sk)
                let symbols  = balances.map { $0.symbol }.filter { $0 != "USDT" && $0 != "BUSD" }
                if !symbols.isEmpty {
                    let prices = try await BinanceService.fetchPrices(symbols: symbols)
                    for i in balances.indices {
                        let sym = balances[i].symbol
                        if sym == "USDT" || sym == "BUSD" || sym == "USDC" {
                            balances[i].priceVND = usdToVND
                        } else {
                            balances[i].priceVND = (prices[sym] ?? 0) * usdToVND
                        }
                    }
                }
                account.balances      = balances
                account.totalValueVND = balances.reduce(0) { $0 + $1.valueVND }
                account.lastUpdated   = Date()

            case .bybit:
                guard let ak = keychain.bybitApiKey, let sk = keychain.bybitSecretKey else { return }
                var balances = try await BybitService.fetchBalances(apiKey: ak, secretKey: sk)
                for i in balances.indices {
                    let sym = balances[i].symbol
                    if ["USDT","USDC","BUSD"].contains(sym) {
                        balances[i].priceVND = usdToVND
                    }
                }
                account.balances      = balances
                account.totalValueVND = balances.reduce(0) { $0 + $1.valueVND }
                account.lastUpdated   = Date()

            case .none:
                break
            }
            try? context.save()
        } catch {}
    }

    // MARK: - EVM Wallets (Nansen + Zerion)

    private func updateEVMWallets(context: ModelContext) async {
        guard let nansenKey = KeychainService.shared.nansenApiKey,
              let zerionKey = KeychainService.shared.zerionApiKey else { return }
        let descriptor = FetchDescriptor<EVMWallet>()
        guard let wallets = try? context.fetch(descriptor), !wallets.isEmpty else { return }

        await withTaskGroup(of: Void.self) { group in
            for wallet in wallets {
                group.addTask {
                    await self.refreshEVMWallet(wallet, nansenKey: nansenKey, zerionKey: zerionKey, context: context)
                }
            }
        }
    }

    private func refreshEVMWallet(_ wallet: EVMWallet, nansenKey: String, zerionKey: String, context: ModelContext) async {
        do {
            // Fetch tokens from Nansen
            var tokens = try await NansenService.fetchPortfolio(address: wallet.address, apiKey: nansenKey)
            // Convert USD → VND
            for i in tokens.indices {
                tokens[i].priceVND = tokens[i].priceVND  // Nansen returns USD; PriceService converts
                tokens[i].valueVND = tokens[i].valueVND * usdToVND
            }
            wallet.tokens      = tokens
            wallet.totalValueVND = tokens.reduce(0) { $0 + $1.valueVND }
            wallet.lastUpdated   = Date()
            try? context.save()

            // Fetch DeFi positions from Zerion → stored as DeFiPosition models
            await updateDeFiPositions(wallet: wallet, zerionKey: zerionKey, context: context)
        } catch {}
    }

    private func updateDeFiPositions(wallet: EVMWallet, zerionKey: String, context: ModelContext) async {
        do {
            let positions = try await ZerionService.fetchAllPositions(address: wallet.address, apiKey: zerionKey)

            // Remove stale positions for this wallet
            let stale = FetchDescriptor<DeFiPosition>(predicate: #Predicate { $0.walletAddress == wallet.address })
            if let old = try? context.fetch(stale) { old.forEach { context.delete($0) } }

            for pos in positions where pos.attributes.positionType != nil {
                let type: DeFiPositionType = switch pos.attributes.positionType {
                    case "loan":      .borrowing
                    case "deposit":   .lending
                    case "liquidity": .lp
                    default:          .lending
                }
                let defi = DeFiPosition(
                    protocolName: pos.attributes.name ?? pos.relationships?.dapp?.data?.id ?? "Unknown",
                    chain:        pos.relationships?.chain?.data?.id ?? "ethereum",
                    positionType: type,
                    walletAddress: wallet.address,
                    netValueVND:  (pos.attributes.value ?? 0) * usdToVND
                )
                context.insert(defi)
            }
            try? context.save()
        } catch {}
    }

    // MARK: - SVM Wallet (Helius)

    private func updateSVMWallet(context: ModelContext) async {
        guard let heliusKey = KeychainService.shared.heliusApiKey else { return }
        let descriptor = FetchDescriptor<SVMWallet>()
        guard let wallets = try? context.fetch(descriptor), !wallets.isEmpty else { return }

        for wallet in wallets {
            do {
                var tokens = try await HeliusService.fetchBalances(address: wallet.address, apiKey: heliusKey)
                // Fetch SOL price from CoinGecko
                if let solPriceUSD = try? await fetchSinglePrice(id: "solana") {
                    for i in tokens.indices where tokens[i].symbol == "SOL" {
                        tokens[i].priceVND = solPriceUSD * usdToVND
                        tokens[i].valueVND = tokens[i].amount * tokens[i].priceVND
                    }
                }
                wallet.tokens       = tokens
                wallet.totalValueVND = tokens.reduce(0) { $0 + $1.valueVND }
                wallet.lastUpdated   = Date()
                try? context.save()
            } catch {}
        }
    }

    // MARK: - Single CoinGecko price fetch

    private func fetchSinglePrice(id: String) async throws -> Double? {
        let urlStr = "\(APIEndpoints.coinGecko)/simple/price?ids=\(id)&vs_currencies=usd"
        guard let url = URL(string: urlStr) else { return nil }
        let (data, _) = try await URLSession.shared.data(from: url)
        let resp      = try JSONDecoder().decode([String: [String: Double]].self, from: data)
        return resp[id]?["usd"]
    }

    // MARK: - Snapshot for Analytics

    private func saveSnapshot(context: ModelContext) {
        let netWorth = computeNetWorth(context: context)
        let snapshot = PriceSnapshot(
            netWorthVND: netWorth.vnd,
            netWorthUSD: netWorth.usd,
            allocationJSON: encodeAllocation(context: context)
        )
        context.insert(snapshot)
        try? context.save()
    }

    func computeNetWorth(context: ModelContext) -> (vnd: Double, usd: Double) {
        var total: Double = 0
        if let g  = try? context.fetch(FetchDescriptor<GoldAsset>())       { total += g.reduce(0)  { $0 + $1.totalValueVND } }
        if let c  = try? context.fetch(FetchDescriptor<CashAsset>())       { total += c.reduce(0)  { $0 + $1.totalValueVND } }
        if let s  = try? context.fetch(FetchDescriptor<SavingsAsset>())    { total += s.reduce(0)  { $0 + $1.currentValueVND } }
        if let st = try? context.fetch(FetchDescriptor<StockVNAsset>())    { total += st.reduce(0) { $0 + $1.totalValueVND } }
        if let b  = try? context.fetch(FetchDescriptor<BondAsset>())       { total += b.reduce(0)  { $0 + $1.currentValueVND } }
        if let mf = try? context.fetch(FetchDescriptor<MutualFundAsset>()) { total += mf.reduce(0) { $0 + $1.totalValueVND } }
        if let cr = try? context.fetch(FetchDescriptor<CryptoAsset>())     { total += cr.reduce(0) { $0 + $1.totalValueVND } }
        if let cx = try? context.fetch(FetchDescriptor<CEXAccount>())      { total += cx.reduce(0) { $0 + $1.totalValueVND } }
        if let ev = try? context.fetch(FetchDescriptor<EVMWallet>())       { total += ev.reduce(0) { $0 + $1.totalValueVND } }
        if let sv = try? context.fetch(FetchDescriptor<SVMWallet>())       { total += sv.reduce(0) { $0 + $1.totalValueVND } }
        return (total, total / usdToVND)
    }

    func computeAllocation(context: ModelContext) -> [String: Double] {
        var alloc: [String: Double] = [:]
        if let g  = try? context.fetch(FetchDescriptor<GoldAsset>())       { alloc[AssetType.gold.rawValue]       = g.reduce(0)  { $0 + $1.totalValueVND } }
        if let c  = try? context.fetch(FetchDescriptor<CashAsset>())       { alloc[AssetType.cash.rawValue]       = c.reduce(0)  { $0 + $1.totalValueVND } }
        if let s  = try? context.fetch(FetchDescriptor<SavingsAsset>())    { alloc[AssetType.savings.rawValue]    = s.reduce(0)  { $0 + $1.currentValueVND } }
        if let st = try? context.fetch(FetchDescriptor<StockVNAsset>())    { alloc[AssetType.stockVN.rawValue]    = st.reduce(0) { $0 + $1.totalValueVND } }
        if let b  = try? context.fetch(FetchDescriptor<BondAsset>())       { alloc[AssetType.bond.rawValue]       = b.reduce(0)  { $0 + $1.currentValueVND } }
        if let mf = try? context.fetch(FetchDescriptor<MutualFundAsset>()) { alloc[AssetType.mutualFund.rawValue] = mf.reduce(0) { $0 + $1.totalValueVND } }
        if let cr = try? context.fetch(FetchDescriptor<CryptoAsset>())     { alloc[AssetType.crypto.rawValue]     = cr.reduce(0) { $0 + $1.totalValueVND } }
        if let cx = try? context.fetch(FetchDescriptor<CEXAccount>())      { alloc[AssetType.cex.rawValue]        = cx.reduce(0) { $0 + $1.totalValueVND } }
        if let ev = try? context.fetch(FetchDescriptor<EVMWallet>())       { alloc[AssetType.evmWallet.rawValue]  = ev.reduce(0) { $0 + $1.totalValueVND } }
        if let sv = try? context.fetch(FetchDescriptor<SVMWallet>())       { alloc[AssetType.svmWallet.rawValue]  = sv.reduce(0) { $0 + $1.totalValueVND } }
        return alloc.filter { $0.value > 0 }
    }

    private func encodeAllocation(context: ModelContext) -> String {
        let alloc = computeAllocation(context: context)
        return (try? String(data: JSONEncoder().encode(alloc), encoding: .utf8)) ?? "{}"
    }
}

// MARK: - Exchange Rate Response

private struct ExchangeRateResponse: Decodable {
    let rates: [String: Double]
}
