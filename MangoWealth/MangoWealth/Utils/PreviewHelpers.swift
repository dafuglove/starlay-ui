import SwiftData
import Foundation

// MARK: - In-memory SwiftData container với sample data cho Preview

@MainActor
func makePreviewContainer() -> ModelContainer {
    let schema = Schema([
        GoldAsset.self, CashAsset.self, SavingsAsset.self,
        StockVNAsset.self, BondAsset.self, MutualFundAsset.self,
        CryptoAsset.self, CEXAccount.self, EVMWallet.self,
        SVMWallet.self, DeFiPosition.self, Transaction.self, PriceSnapshot.self,
    ])
    let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: schema, configurations: config)
    let ctx = container.mainContext

    // Vàng
    let gold = GoldAsset(name: "SJC Nhẫn", goldType: .sjc, weightInChi: 2.5, costPriceVND: 8_500_000)
    gold.currentPriceVND = 9_200_000
    ctx.insert(gold)

    let pnj = GoldAsset(name: "PNJ Miếng", goldType: .pnj, weightInChi: 1.0, costPriceVND: 8_400_000)
    pnj.currentPriceVND = 9_100_000
    ctx.insert(pnj)

    // Tiền mặt
    let vnd = CashAsset(name: "Tiền mặt tại nhà", currency: .vnd, amount: 50_000_000)
    ctx.insert(vnd)
    let usd = CashAsset(name: "USD dự phòng", currency: .usd, amount: 2_000, exchangeRateToVND: 25_400)
    ctx.insert(usd)

    // Tiết kiệm
    let sav1 = SavingsAsset(name: "12T lãi suất cao", bankName: "Vietcombank",
                             principalVND: 200_000_000, interestRate: 6.5, termMonths: 12,
                             startDate: Calendar.current.date(byAdding: .month, value: -10, to: Date())!)
    ctx.insert(sav1)
    let sav2 = SavingsAsset(name: "6T ngắn hạn", bankName: "Techcombank",
                             principalVND: 100_000_000, interestRate: 5.8, termMonths: 6,
                             startDate: Calendar.current.date(byAdding: .day, value: -170, to: Date())!)
    ctx.insert(sav2)

    // Cổ phiếu
    let vnm = StockVNAsset(ticker: "VNM", exchange: .hose, shares: 1_000, avgCostVND: 78_000)
    vnm.currentPriceVND = 82_000
    ctx.insert(vnm)
    let fpt = StockVNAsset(ticker: "FPT", exchange: .hose, shares: 500, avgCostVND: 125_000)
    fpt.currentPriceVND = 148_000
    ctx.insert(fpt)

    // Trái phiếu
    let bond = BondAsset(name: "TP Chính phủ 5Y", issuer: "Bộ Tài chính",
                          faceValueVND: 500_000_000, couponRate: 7.5,
                          maturityDate: Calendar.current.date(byAdding: .day, value: 25, to: Date())!)
    ctx.insert(bond)

    // CCQ
    let mf = MutualFundAsset(fundName: "VFMVSF", units: 2_500, buyNAV: 22_000)
    mf.currentNAV = 27_500
    ctx.insert(mf)

    // Crypto
    let btc = CryptoAsset(symbol: "BTC", coinGeckoId: "bitcoin", amount: 0.15, avgCostVND: 1_500_000_000)
    btc.currentPriceVND = 1_820_000_000
    ctx.insert(btc)
    let eth = CryptoAsset(symbol: "ETH", coinGeckoId: "ethereum", amount: 2.0, avgCostVND: 55_000_000)
    eth.currentPriceVND = 68_000_000
    ctx.insert(eth)
    let sol = CryptoAsset(symbol: "SOL", coinGeckoId: "solana", amount: 10.0, avgCostVND: 3_200_000)
    sol.currentPriceVND = 4_100_000
    ctx.insert(sol)

    // CEX
    let binance = CEXAccount(name: "Binance chính", cexType: .binance)
    binance.totalValueVND = 320_000_000
    ctx.insert(binance)

    // EVM Wallet
    let evm = EVMWallet(label: "MetaMask chính", address: "0xd8da6bf26964af9d7eed9e03e53415d37aa96045")
    evm.totalValueVND = 180_000_000
    ctx.insert(evm)

    // DeFi positions
    let aave = DeFiPosition(protocolName: "Aave v3", chain: "ethereum",
                             positionType: .lending, walletAddress: "0xd8da6bf26964af9d7eed9e03e53415d37aa96045",
                             netValueVND: 150_000_000)
    aave.healthFactor = 1.38
    aave.netAPY = 3.8
    aave.supplied = [
        TokenAmount(symbol: "USDC", name: "USD Coin", amount: 5000, priceUSD: 1, priceVND: 25_400, valueVND: 127_000_000),
        TokenAmount(symbol: "ETH",  name: "Ethereum", amount: 0.5,  priceUSD: 2680, priceVND: 68_000_000, valueVND: 34_000_000),
    ]
    aave.borrowed = [
        TokenAmount(symbol: "USDT", name: "Tether", amount: 2000, priceUSD: 1, priceVND: 25_400, valueVND: 50_800_000),
    ]
    ctx.insert(aave)

    let morpho = DeFiPosition(protocolName: "Morpho Blue", chain: "base",
                               positionType: .borrowing, walletAddress: "0xd8da6bf26964af9d7eed9e03e53415d37aa96045",
                               netValueVND: 80_000_000)
    morpho.healthFactor = 1.15  // nguy hiểm
    morpho.netAPY = -2.1
    ctx.insert(morpho)

    // Price snapshots cho analytics chart (30 ngày)
    var base = 2_400_000_000.0
    for i in stride(from: -30, through: 0, by: 1) {
        base += Double.random(in: -30_000_000...50_000_000)
        let snap = PriceSnapshot(netWorthVND: base, netWorthUSD: base / 25_400)
        snap.date = Calendar.current.date(byAdding: .day, value: i, to: Date())!
        ctx.insert(snap)
    }

    // Giao dịch
    ctx.insert(Transaction(assetType: .crypto, assetId: btc.id, assetName: "BTC",
                            transactionType: .buy, quantity: 0.15, priceVND: 1_500_000_000,
                            date: Calendar.current.date(byAdding: .month, value: -3, to: Date())!))
    let sellTx = Transaction(assetType: .stockVN, assetId: vnm.id, assetName: "VNM",
                              transactionType: .sell, quantity: 500, priceVND: 85_000,
                              date: Calendar.current.date(byAdding: .day, value: -7, to: Date())!)
    sellTx.realizedPnLVND = 3_500_000
    ctx.insert(sellTx)
    ctx.insert(Transaction(assetType: .savings, assetId: sav1.id, assetName: "Vietcombank",
                            transactionType: .deposit, quantity: 1, priceVND: 200_000_000))

    return container
}
