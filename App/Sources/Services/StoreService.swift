import Foundation
import OSLog
import StoreKit
import WidgetKit

/// Sip Plus with StoreKit 2 (13.3). Prices always come from `Product.displayPrice`, never literals.
@MainActor @Observable
final class StoreService {
    static let productIDs = ["sip.plus.yearly", "sip.plus.monthly"]

    enum PurchaseState: Equatable {
        case idle, loading, purchasing, pending, cancelled, restoring
        case purchased
        case failed(String)
    }

    private(set) var products: [Product] = []
    private(set) var hasPlus: Bool
    private(set) var state: PurchaseState = .idle
    private(set) var introEligible = false
    private(set) var renewalNote: String?
    /// Set when a purchase or restore newly unlocks Plus, so 54 shows once.
    var justUnlocked = false
    private var updates: Task<Void, Never>?
    private let debugOverride: Bool?
    private let log = Logger(subsystem: "com.example.sip", category: "store")

    init(debugOverride: Bool?) {
        self.debugOverride = debugOverride
        hasPlus = debugOverride ?? SharedStore.hasPlus
    }

    var yearly: Product? { products.first { $0.id == "sip.plus.yearly" } }
    var monthly: Product? { products.first { $0.id == "sip.plus.monthly" } }

    func start() {
        guard updates == nil else { return }
        updates = Task { [weak self] in
            for await update in Transaction.updates {
                if case .verified(let transaction) = update { await transaction.finish() }
                await self?.refresh()
            }
        }
        Task { await load() }
    }

    func load() async {
        state = .loading
        do {
            products = try await Product.products(for: Self.productIDs).sorted { $0.price > $1.price }
            if let group = yearly?.subscription { introEligible = await group.isEligibleForIntroOffer }
            state = .idle
        } catch {
            log.error("Products failed: \(error.localizedDescription, privacy: .public)")
            state = .failed("The App Store did not answer. Try again in a moment.")
        }
        await refresh()
    }

    func refresh() async {
        if let debugOverride { hasPlus = debugOverride; return }
        var active = false
        var expiry: Date?
        for await result in Transaction.currentEntitlements {
            guard case .verified(let t) = result, Self.productIDs.contains(t.productID), t.revocationDate == nil else { continue }
            active = true
            expiry = t.expirationDate
        }
        renewalNote = nil
        var found = try? await yearly?.subscription?.status.first
        if found == nil { found = try? await monthly?.subscription?.status.first }
        if let status = found ?? nil {
            switch status.state {
            case .inGracePeriod: renewalNote = "Payment issue. Plus stays on while Apple retries."
            case .inBillingRetryPeriod: renewalNote = "Payment issue. Update your payment method to keep Plus."
            case .expired: renewalNote = "Your Plus plan has ended."
            case .revoked: renewalNote = "This purchase was refunded."
            default: break
            }
        }
        let wasPlus = hasPlus
        hasPlus = active
        if active, !wasPlus { justUnlocked = true }
        SharedStore.hasPlus = active
        SharedStore.defaults.set(expiry, forKey: SharedStore.Keys.plusExpiry)
        if active != wasPlus { WidgetCenter.shared.reloadAllTimelines() }
    }

    func purchase(_ product: Product) async {
        state = .purchasing
        do {
            switch try await product.purchase() {
            case .success(let verification):
                if case .verified(let t) = verification {
                    await t.finish()
                    await refresh()
                    state = .purchased
                } else {
                    state = .failed("Apple could not verify the purchase. You were not charged twice; try Restore.")
                }
            case .pending: state = .pending
            case .userCancelled: state = .cancelled
            @unknown default: state = .idle
            }
        } catch {
            state = .failed(error.localizedDescription)
        }
    }

    func restore() async {
        state = .restoring
        do {
            try await AppStore.sync()
            await refresh()
            state = hasPlus ? .purchased : .failed("No Sip Plus purchase found for this Apple Account.")
        } catch {
            state = .failed("Restore did not finish. Check your connection and try again.")
        }
    }
}
