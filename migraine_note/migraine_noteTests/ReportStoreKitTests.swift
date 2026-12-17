import StoreKit
import StoreKitTest
import XCTest
@testable import migraine_note

@MainActor
final class ReportStoreKitTests: XCTestCase {
    private var store: StoreKitManager { StoreKitManager.shared }
    private let premium = PremiumManager.shared

    private func makeSession() async throws -> SKTestSession {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "ReportTest", withExtension: "storekit"))
        let session = try SKTestSession(contentsOf: url)
        session.resetToDefaultState()
        session.clearTransactions()
        session.disableDialogs = true
        session.timeRate = .realTime
        session.storefront = "CHN"
        await store.loadProducts()
        guard store.products.count == 3,
              Set(store.products.map(\.displayName)) == ["测试月付", "测试年付", "测试买断"] else {
            throw XCTSkip("未连接到 ReportTest.storekit 本地测试商品，跳过交易")
        }
        store.purchaseState = .idle
        await store.updatePurchaseStatus()
        XCTAssertFalse(premium.isFeatureAvailable(.dataExport))
        return session
    }

    // StoreKit 先完成测试操作，随后异步投递退款或失效的权益变化。
    private func waitUntilLocked() async throws {
        for _ in 0..<70 {
            try await Task.sleep(for: .milliseconds(100))
            await store.updatePurchaseStatus()
            if !premium.isFeatureAvailable(.dataExport) { return }
        }
        XCTFail("等待 StoreKit 确认权益失效超时")
    }

    private func finish(_ session: SKTestSession) async {
        session.resetToDefaultState()
        session.clearTransactions()
        store.purchaseState = .idle
        await store.updatePurchaseStatus()
    }

    func testColdStartCacheAndDefaultPlan() {
        let now = Date()
        XCTAssertEqual(PurchaseType.defaultPlan, .yearly)
        XCTAssertTrue(PremiumManager.canUseCache(type: .monthly, expiration: now.addingTimeInterval(1), now: now))
        XCTAssertFalse(PremiumManager.canUseCache(type: .monthly, expiration: now, now: now))
        XCTAssertFalse(PremiumManager.canUseCache(type: .yearly, expiration: now.addingTimeInterval(-1), now: now))
        XCTAssertFalse(PremiumManager.canUseCache(type: .yearly, expiration: nil))
        XCTAssertFalse(PremiumManager.canUseCache(type: nil, expiration: nil))
        XCTAssertTrue(PremiumManager.canUseCache(type: .lifetime, expiration: nil))
    }

    func testPurchaseConfirmationStopsAfterFirstMatchingEntitlement() async {
        var reads = 0
        let confirmed = await StoreKitManager.confirmEntitlement(for: PurchaseType.lifetime.productId) {
            reads += 1
            return reads == 1 ? nil : .lifetime
        }
        XCTAssertTrue(confirmed)
        XCTAssertEqual(reads, 2)
    }

    func testPurchaseConfirmationDoesNotAcceptMissingOrOtherEntitlement() async {
        var reads = 0
        let confirmed = await StoreKitManager.confirmEntitlement(for: PurchaseType.yearly.productId) {
            reads += 1
            return reads.isMultiple(of: 2) ? .monthly : nil
        }
        XCTAssertFalse(confirmed)
        XCTAssertEqual(reads, 4)
    }

    func testSubscriptionPurchaseRestoreAndExpiration() async throws {
        let session = try await makeSession()
        await store.loadProducts()
        session.timeRate = .oneRenewalEveryTwoSeconds
        for type in [PurchaseType.monthly, .yearly] {
            let product = try XCTUnwrap(store.product(for: type))
            XCTAssertFalse(product.displayPrice.isEmpty)
            XCTAssertEqual(product.subscription?.subscriptionPeriod.unit, type == .monthly ? .month : .year)
            await store.purchase(type: type)
            XCTAssertEqual(store.purchaseState, .purchased)
            XCTAssertTrue(premium.isFeatureAvailable(.dataExport))
            XCTAssertEqual(premium.currentPurchaseType, type)
            XCTAssertNotNil(premium.expirationDate)
            premium.updatePurchaseStatus(isPremium: false, type: nil, expiration: nil)
            await store.restorePurchases()
            XCTAssertEqual(store.purchaseState, .restored)
            XCTAssertEqual(premium.currentPurchaseType, type)
            let transaction = try XCTUnwrap(session.allTransactions().first { $0.productIdentifier == product.id })
            try session.disableAutoRenewForTransaction(identifier: transaction.identifier)
            try await waitUntilLocked()
            XCTAssertNil(premium.currentPurchaseType)
        }
        await finish(session)
    }

    func testLifetimePurchaseAndRefund() async throws {
        let session = try await makeSession()
        await store.loadProducts()
        let product = try XCTUnwrap(store.product(for: .lifetime))
        XCTAssertEqual(product.type, .nonConsumable)
        XCTAssertFalse(product.displayPrice.isEmpty)
        await store.purchase(type: .lifetime)
        XCTAssertEqual(store.purchaseState, .purchased)
        XCTAssertEqual(premium.currentPurchaseType, .lifetime)
        XCTAssertNil(premium.expirationDate)
        try await session.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .loadProducts)
        await store.loadProducts()
        XCTAssertNil(store.product(for: .lifetime))
        await store.updatePurchaseStatus()
        XCTAssertTrue(premium.isFeatureAvailable(.dataExport))
        try await session.setSimulatedError(nil, forAPI: .loadProducts)
        let transaction = try XCTUnwrap(session.allTransactions().first)
        try session.refundTransaction(identifier: transaction.identifier)
        try await waitUntilLocked()
        XCTAssertNil(premium.currentPurchaseType)
        await finish(session)
    }

    func testPendingRequiresApproval() async throws {
        let session = try await makeSession()
        session.askToBuyEnabled = true
        await store.loadProducts()
        await store.purchase(type: .monthly)
        XCTAssertEqual(store.purchaseState, .pending)
        XCTAssertFalse(premium.isFeatureAvailable(.dataExport))
        let transaction = try XCTUnwrap(session.allTransactions().first)
        try session.approveAskToBuyTransaction(identifier: transaction.identifier)
        for _ in 0..<30 where store.purchaseState == .pending {
            try await Task.sleep(for: .milliseconds(100))
        }
        XCTAssertEqual(store.purchaseState, .purchased)
        XCTAssertEqual(premium.currentPurchaseType, .monthly)
        await finish(session)
    }

    func testDeclinedRequestCanBeAcknowledgedWithoutStartingAnotherPurchase() async throws {
        let session = try await makeSession()
        session.askToBuyEnabled = true
        await store.purchase(type: .monthly)
        XCTAssertEqual(store.purchaseState, .pending)
        await store.purchase(type: .lifetime)
        XCTAssertEqual(session.allTransactions().count, 1)
        let request = try XCTUnwrap(session.allTransactions().first)
        try session.declineAskToBuyTransaction(identifier: request.identifier)
        for _ in 0..<10 {
            try await Task.sleep(for: .milliseconds(100))
            await store.updatePurchaseStatus()
            XCTAssertFalse(premium.isFeatureAvailable(.dataExport))
        }
        store.acknowledgeDeclinedRequest()
        XCTAssertEqual(store.purchaseState, .idle)
        XCTAssertTrue(session.allTransactions().allSatisfy { $0.productIdentifier == request.productIdentifier })
        await store.purchase(type: .yearly)
        XCTAssertFalse(premium.isFeatureAvailable(.dataExport))
        switch store.purchaseState {
        case .pending:
            XCTAssertTrue(session.allTransactions().contains {
                $0.productIdentifier == PurchaseType.yearly.productId && $0.pendingAskToBuyConfirmation
            })
        case .failed:
            XCTAssertNotNil(store.errorMessage)
        default:
            XCTFail("再次申请应等待批准或明确显示未完成")
        }
        await store.updatePurchaseStatus()
        XCTAssertNil(premium.currentPurchaseType)
        await finish(session)
    }

    func testOfflineLoadAndRestoreAndPurchaseFailures() async throws {
        let session = try await makeSession()
        try await session.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .loadProducts)
        await store.loadProducts()
        XCTAssertNil(store.product(for: .yearly))
        XCTAssertNotNil(store.errorMessage)
        XCTAssertFalse(store.isLoadingProducts)
        XCTAssertEqual(SampleReport.followUp.summary.attackCount, 4)
        try await session.setSimulatedError(nil, forAPI: .loadProducts)
        await store.loadProducts()
        XCTAssertNotNil(store.product(for: .yearly))
        // 直接传入 StoreKit 的取消结果。通用错误模拟无法生成此枚举分支。
        try await store.handlePurchaseResult(.userCancelled)
        XCTAssertEqual(store.purchaseState, .idle)
        XCTAssertNil(store.errorMessage)
        try await session.setSimulatedError(.generic(.systemError(URLError(.cannotConnectToHost))), forAPI: .purchase)
        await store.purchase(type: .monthly)
        guard case .failed = store.purchaseState else {
            await finish(session)
            return XCTFail("购买失败时不能解锁")
        }
        XCTAssertNotNil(store.errorMessage)
        XCTAssertFalse(premium.isFeatureAvailable(.dataExport))
        try await session.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .appStoreSync)
        await store.restorePurchases()
        XCTAssertEqual(store.purchaseState, .idle)
        XCTAssertEqual(store.errorMessage, Copy.text("premium.restoreError"))
        XCTAssertFalse(premium.isFeatureAvailable(.dataExport))
        try await session.setSimulatedError(nil, forAPI: .appStoreSync)
        await store.restorePurchases()
        XCTAssertEqual(store.purchaseState, .idle)
        XCTAssertEqual(store.errorMessage, Copy.text("premium.noRestore"))
        await finish(session)
    }
}
