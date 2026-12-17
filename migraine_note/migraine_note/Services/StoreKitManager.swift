//
//  StoreKitManager.swift
//  migraine_note
//
//  StoreKit 2 内购管理
//

import Foundation
import StoreKit

/// StoreKit 2 内购管理器
@Observable
class StoreKitManager {
    static let shared = StoreKitManager()
    
    /// 可用产品列表
    var products: [Product] = []
    
    /// 购买状态
    var purchaseState: PurchaseState = .idle
    
    /// 是否正在加载产品
    var isLoadingProducts: Bool = false
    
    /// 错误信息
    var errorMessage: String?
    
    /// 购买状态枚举
    enum PurchaseState: Equatable {
        case idle
        case purchasing
        case pending
        case purchased
        case failed(String)
        case restored
    }
    
    // MARK: - 产品 ID
    
    static let allProductIds: Set<String> = [
        PurchaseType.monthly.productId,
        PurchaseType.yearly.productId,
        PurchaseType.lifetime.productId
    ]
    
    private var updateListenerTask: Task<Void, Error>?
    
    private init() {
        // 监听交易更新（用于处理外部购买、恢复、退款等）
        updateListenerTask = listenForTransactions()
    }

    deinit {
        updateListenerTask?.cancel()
    }
    
    // MARK: - 加载产品
    
    @MainActor
    func loadProducts() async {
        guard !isLoadingProducts, purchaseState != .purchasing else { return }
        isLoadingProducts = true
        defer { isLoadingProducts = false }
        errorMessage = nil
        
        do {
            #if DEBUG && targetEnvironment(simulator)
            let arguments = ProcessInfo.processInfo.arguments
            if arguments.contains("-inMemoryTesting") && arguments.contains("-simulateStoreOffline") {
                throw URLError(.notConnectedToInternet)
            }
            #endif
            products = try await Product.products(for: StoreKitManager.allProductIds)
        } catch {
            products = []
            errorMessage = Copy.text("premium.loadError")
        }
    }

    // MARK: - 购买产品
    
    @MainActor
    private func purchase(_ product: Product) async {
        purchaseState = .purchasing
        errorMessage = nil
        
        do {
            let result = try await product.purchase()
            
            try await handlePurchaseResult(result)
        } catch StoreKitError.userCancelled {
            purchaseState = .idle
        } catch {
            purchaseState = .failed(error.localizedDescription)
            errorMessage = Copy.text("premium.purchaseError")
        }
    }

    @MainActor
    func handlePurchaseResult(_ result: Product.PurchaseResult) async throws {
        switch result {
        case .success(let verification):
            let transaction = try checkVerified(verification)

            await transaction.finish()

            let confirmed = await Self.confirmEntitlement(for: transaction.productID) {
                await self.updatePurchaseStatus()
                let premium = PremiumManager.shared
                return premium.isPremium ? premium.currentPurchaseType : nil
            }
            if confirmed {
                purchaseState = .purchased
            } else {
                purchaseState = .idle
                errorMessage = Copy.text("premium.verifyError")
            }

        case .userCancelled:
            purchaseState = .idle
            errorMessage = nil

        case .pending:
            purchaseState = .pending

        @unknown default:
            purchaseState = .idle
        }
    }

    // StoreKit 可能先返回已验证的交易，随后才更新 currentEntitlements。
    // 等待期间保持购买按钮禁用，只重读权益，不重复发起交易或主动同步。
    @MainActor
    static func confirmEntitlement(for productID: String, refresh: () async -> PurchaseType?) async -> Bool {
        if await refresh()?.productId == productID { return true }
        for delay in [100, 200, 400] {
            do {
                try await Task.sleep(for: .milliseconds(delay))
            } catch {
                return false
            }
            if await refresh()?.productId == productID { return true }
        }
        return false
    }

    // Ask to Buy 被拒绝时不会收到新交易。仅在用户明确确认后恢复选择，不自动购买。
    @MainActor
    func acknowledgeDeclinedRequest() {
        guard purchaseState == .pending else { return }
        purchaseState = .idle
        errorMessage = nil
    }

    // MARK: - 通过 PurchaseType 购买
    
    @MainActor
    func purchase(type: PurchaseType) async {
        guard purchaseState != .purchasing, purchaseState != .pending,
              !isLoadingProducts, !PremiumManager.shared.isPremium else { return }
        guard let product = product(for: type) else {
            purchaseState = .idle
            errorMessage = Copy.text("premium.notFound")
            return
        }
        await purchase(product)
    }
    
    // MARK: - 恢复购买
    
    @MainActor
    func restorePurchases() async {
        guard purchaseState != .purchasing else { return }
        let awaitingApproval = purchaseState == .pending
        purchaseState = .purchasing
        errorMessage = nil
        defer {
            if awaitingApproval && purchaseState == .idle {
                purchaseState = .pending
            }
        }
        
        do {
            try await AppStore.sync()
            await updatePurchaseStatus()
            
            if PremiumManager.shared.isPremium {
                purchaseState = .restored
            } else {
                purchaseState = .idle
                errorMessage = Copy.text("premium.noRestore")
            }
        } catch StoreKitError.userCancelled {
            purchaseState = .idle
        } catch {
            purchaseState = .idle
            errorMessage = Copy.text("premium.restoreError")
        }
    }
    
    // MARK: - 更新购买状态
    
    @MainActor
    func updatePurchaseStatus() async {
        var hasActiveSubscription = false
        var activePurchaseType: PurchaseType?
        var activeExpiration: Date?
        
        // 检查所有当前的已验证交易
        for await result in Transaction.currentEntitlements {
            do {
                let transaction = try checkVerified(result)
                
                if transaction.revocationDate != nil || transaction.isUpgraded {
                    continue
                }

                if transaction.productType == .autoRenewable,
                   let status = await transaction.subscriptionStatus,
                   status.state != .subscribed && status.state != .inGracePeriod {
                    continue
                }
                
                switch transaction.productID {
                case PurchaseType.lifetime.productId:
                    // 终身买断
                    hasActiveSubscription = true
                    activePurchaseType = .lifetime
                    activeExpiration = nil
                    
                case PurchaseType.monthly.productId:
                    if !hasActiveSubscription || activePurchaseType != .lifetime {
                        hasActiveSubscription = true
                        activePurchaseType = .monthly
                        activeExpiration = transaction.expirationDate
                    }
                    
                case PurchaseType.yearly.productId:
                    if !hasActiveSubscription || activePurchaseType != .lifetime {
                        hasActiveSubscription = true
                        activePurchaseType = .yearly
                        activeExpiration = transaction.expirationDate
                    }
                    
                default:
                    break
                }
            } catch {
                // 验证失败，跳过
                continue
            }
        }
        
        PremiumManager.shared.updatePurchaseStatus(
            isPremium: hasActiveSubscription,
            type: activePurchaseType,
            expiration: activeExpiration
        )
        if hasActiveSubscription && purchaseState == .pending {
            purchaseState = .purchased
        }
    }
    
    // MARK: - 监听交易更新
    
    private func listenForTransactions() -> Task<Void, Error> {
        return Task.detached {
            for await result in Transaction.updates {
                do {
                    let transaction = try await MainActor.run {
                        try self.checkVerified(result)
                    }
                    
                    await self.updatePurchaseStatus()
                    
                    await transaction.finish()
                } catch {
                    // 交易验证失败
                }
            }
        }
    }
    
    // MARK: - 验证交易
    
    @MainActor
    private func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified:
            throw StoreError.failedVerification
        case .verified(let safe):
            return safe
        }
    }
    
    // MARK: - 获取产品
    
    func product(for type: PurchaseType) -> Product? {
        guard let product = products.first(where: { $0.id == type.productId }) else { return nil }

        // 只有实际商品类型、周期与页面说明一致时才展示价格并允许购买。
        if type == .lifetime {
            return product.type == .nonConsumable ? product : nil
        }
        guard product.type == .autoRenewable, let period = product.subscription?.subscriptionPeriod,
              period.value == 1, period.unit == (type == .monthly ? .month : .year) else { return nil }
        return product
    }
}

// MARK: - 错误类型

enum StoreError: LocalizedError {
    case failedVerification
    
    var errorDescription: String? {
        switch self {
        case .failedVerification:
            return Copy.text("premium.transactionError")
        }
    }
}
