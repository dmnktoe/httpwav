#if os(iOS)
import Observation
import OSLog
import StoreKit
import yl33lyMusicCore

@Observable
final class TipJar {
    enum Outcome {
        case paid
        case pending
        case failed
    }

    static let shared = TipJar()

    private(set) var products: [Product] = []
    private(set) var outcome: Outcome?

    @ObservationIgnored private var updates: Task<Void, Never>?

    private static let productIDs = ["small", "medium", "large"].map { "dev.yl33ly.Music.tip.\($0)" }
    private static let log = Logger(subsystem: AppProfile.bundleID, category: "Tips")

    func observeTransactions() {
        guard updates == nil else { return }
        updates = Task { [weak self] in
            for await transaction in Transaction.updates {
                await self?.finish(transaction)
            }
        }
    }

    func load() async {
        guard products.isEmpty else { return }
        do {
            products = try await Product.products(for: Self.productIDs).sorted { $0.price < $1.price }
        } catch {
            Self.log.error("Loading tips failed: \(String(describing: error), privacy: .public)")
        }
    }

    func purchaseStarted() {
        outcome = nil
    }

    func purchaseEnded(_ result: Result<Product.PurchaseResult, any Error>) async {
        switch result {
        case .success(.success(let transaction)): await finish(transaction)
        case .success(.pending): outcome = .pending
        case .success: outcome = nil
        case .failure(let error):
            Self.log.error("Tip failed: \(String(describing: error), privacy: .public)")
            outcome = .failed
        }
    }

    private func finish(_ result: VerificationResult<Transaction>) async {
        guard case .verified(let transaction) = result else {
            outcome = .failed
            return
        }
        await transaction.finish()
        guard transaction.revocationDate == nil else { return }
        outcome = .paid
    }
}
#endif
