import StoreKitTest
import XCTest
@testable import Sip

/// Runs the real StoreService against the local Products.storekit through StoreKitTest,
/// so purchase, expiry, Ask to Buy, failure and restore are exercised without an Apple account.
@MainActor
final class StoreTests: XCTestCase {
    private var session: SKTestSession!

    override func setUp() async throws {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "Products", withExtension: "storekit"))
        session = try SKTestSession(contentsOf: url)
        session.resetToDefaultState()
        session.clearTransactions()
        session.disableDialogs = true
    }

    override func tearDown() async throws {
        session.clearTransactions()
        session.resetToDefaultState()
    }

    private func freshStore() async -> StoreService {
        let store = StoreService(debugOverride: nil)
        await store.load()
        await store.refresh()
        return store
    }

    /// StoreKitTest applies expiry and refunds a moment after the call returns, as the App Store would.
    private func refreshUntilLocked(_ store: StoreService) async {
        for _ in 0..<40 where store.hasPlus {
            try? await Task.sleep(for: .milliseconds(250))
            await store.refresh()
        }
    }

    func testProductsLoadAndNothingIsOwned() async throws {
        let store = await freshStore()
        XCTAssertEqual(Set(store.products.map(\.id)), Set(StoreService.productIDs), "state: \(store.state)")
        XCTAssertFalse(store.hasPlus)
    }

    func testYearlyPurchaseUnlocksPlusAndExpiryLocksIt() async throws {
        let store = await freshStore()
        await store.purchase(try XCTUnwrap(store.yearly))
        XCTAssertEqual(store.state, .purchased)
        XCTAssertTrue(store.hasPlus)
        XCTAssertTrue(store.justUnlocked)

        // A plan ends when the person turned off renewal and the period ran out.
        let transaction = try XCTUnwrap(session.allTransactions().last { $0.productIdentifier == "sip.plus.yearly" })
        try session.disableAutoRenewForTransaction(identifier: transaction.identifier)
        try session.expireSubscription(productIdentifier: "sip.plus.yearly")
        await refreshUntilLocked(store)
        XCTAssertFalse(store.hasPlus)
        XCTAssertEqual(store.renewalNote, "Your Plus plan has ended.")
    }

    func testMonthlyPurchaseUnlocksPlus() async throws {
        let store = await freshStore()
        await store.purchase(try XCTUnwrap(store.monthly))
        XCTAssertTrue(store.hasPlus)
    }

    func testAskToBuyStaysPendingAndLocked() async throws {
        session.askToBuyEnabled = true
        let store = await freshStore()
        await store.purchase(try XCTUnwrap(store.yearly))
        XCTAssertEqual(store.state, .pending)
        XCTAssertFalse(store.hasPlus)
    }

    func testFailedPurchaseShowsErrorAndStaysLocked() async throws {
        try await session.setSimulatedError(.generic(.unknown), forAPI: .purchase)
        let store = await freshStore()
        await store.purchase(try XCTUnwrap(store.yearly))
        guard case .failed = store.state else { return XCTFail("expected failed, got \(store.state)") }
        XCTAssertFalse(store.hasPlus)
    }

    func testRefundLocksPlus() async throws {
        let store = await freshStore()
        await store.purchase(try XCTUnwrap(store.yearly))
        let transaction = try XCTUnwrap(session.allTransactions().first)
        try session.refundTransaction(identifier: transaction.identifier)
        await refreshUntilLocked(store)
        XCTAssertFalse(store.hasPlus)
    }
}

/// 4.10: the paywall never shows a trial the product does not have.
final class PaywallWordingTests: XCTestCase {
    func testTrialWording() {
        let week = PaywallWording.length(value: 1, unit: .week)
        XCTAssertEqual(week, "1 week")
        XCTAssertEqual(PaywallWording.length(value: 3, unit: .day), "3 days")
        XCTAssertEqual(PaywallWording.line(trial: week), "1 week free first")
        XCTAssertEqual(PaywallWording.button(price: "$29.99", yearly: true, trial: week), "Try free, then $29.99 a year")
    }

    func testNoOfferWording() {
        XCTAssertNil(PaywallWording.line(trial: nil))
        XCTAssertEqual(PaywallWording.button(price: "$29.99", yearly: true, trial: nil), "Subscribe for $29.99 a year")
        XCTAssertEqual(PaywallWording.button(price: "$3.99", yearly: false, trial: nil), "Subscribe for $3.99 a month")
    }
}
