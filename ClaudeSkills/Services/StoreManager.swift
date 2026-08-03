import Foundation
import StoreKit
import Observation
#if canImport(UIKit)
import UIKit
#endif

// MARK: - StoreManager
//
// Freemium entitlement + StoreKit 2 purchasing for Prompt Mint.
// ONE implementation compiled into BOTH the iOS and macOS app targets — the
// platforms previously had diverging copies, and every purchase bug fixed on
// iOS silently survived in the shipped Mac build.
//
// Business model:
//   • Free users may open up to `freeLimit` (3) distinct prompts.
//   • Beyond that, prompts are gated behind:
//       – Lifetime Access  (non-consumable)           productID = lifetimeID
//       – Weekly Premium   (auto-renewable sub)       productID = weeklyID
//   • Either owned product sets `isPremium = true`.

@MainActor
@Observable
final class StoreManager {

    static let shared = StoreManager()

    static let lifetimeID = "com.ClaudeSkills.app.lifetime"
    static let weeklyID   = "com.ClaudeSkills.app.weekly"
    static let productIDs  = [lifetimeID, weeklyID]
    static let freeLimit   = 3

    private(set) var products: [Product] = []
    private(set) var purchasedProductIDs: Set<String> = []
    private(set) var unlockedSkillIDs: Set<String> = []
    private(set) var isLoadingProducts = false
    var purchaseInFlight = false
    var lastErrorMessage: String?

    /// True after a completed load that returned nothing — the state the LIVE
    /// Mac app shipped in while the products sat in review. Distinct from "not
    /// loaded yet" so the paywall can show an honest retry state instead of
    /// enabled buttons wearing hardcoded prices.
    var productsUnavailable: Bool {
        !isLoadingProducts && products.isEmpty && didCompleteInitialLoad
    }
    private var didCompleteInitialLoad = false

    private let unlockedDefaultsKey = "freeUnlockedSkillIDs"
    private var updatesTask: Task<Void, Never>?

    var isPremium: Bool { !purchasedProductIDs.isEmpty }
    var lifetimeProduct: Product? { products.first { $0.id == Self.lifetimeID } }
    var weeklyProduct:   Product? { products.first { $0.id == Self.weeklyID } }
    var remainingFree: Int {
        isPremium ? .max : max(0, Self.freeLimit - unlockedSkillIDs.count)
    }

    private init() {
        if let saved = UserDefaults.standard.array(forKey: unlockedDefaultsKey) as? [String] {
            unlockedSkillIDs = Set(saved)
        }
        updatesTask = listenForTransactions()
        Task {
            // Drain first: a half-finished transaction left by a cancelled or
            // interrupted purchase makes the *next* purchase() silently no-op
            // in sandbox — observed in the field as "tap does nothing".
            await drainUnfinishedTransactions()
            await updateEntitlements()
        }
    }

    // No deinit: this is a process-lifetime singleton, so the updates listener
    // must run for as long as the app does. (A deinit cancel is also not
    // expressible here — deinit is nonisolated and cannot touch MainActor
    // state under strict concurrency.)

    // MARK: - Product loading

    func loadProductsIfNeeded() async {
        guard products.isEmpty, !isLoadingProducts else { return }
        await loadProducts()
    }

    /// IDs that App Store Connect did not return. A product that is not yet
    /// approved (e.g. "Waiting for Review") is simply absent from the response
    /// — no error is thrown — so without recording this the UI has no way to
    /// distinguish "still loading" from "Apple will not sell this yet".
    private(set) var unavailableProductIDs: Set<String> = []

    func loadProducts() async {
        isLoadingProducts = true
        defer {
            isLoadingProducts = false
            didCompleteInitialLoad = true
        }
        do {
            let fetched = try await Product.products(for: Self.productIDs)
            products = fetched.sorted { $0.price < $1.price }
            unavailableProductIDs = Set(Self.productIDs).subtracting(fetched.map(\.id))
        } catch {
            lastErrorMessage = error.localizedDescription
        }
    }

    // MARK: - Entitlements

    func updateEntitlements() async {
        var owned: Set<String> = []
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result else { continue }
            guard transaction.revocationDate == nil else { continue }
            // An auto-renewable can still be listed after it lapses; the
            // expiry date is what decides, not mere presence.
            if let expiry = transaction.expirationDate, expiry <= .now { continue }
            owned.insert(transaction.productID)
        }
        purchasedProductIDs = owned

        // Product.SubscriptionInfo.Status is authoritative for auto-renewables
        // and reports `subscribed` before currentEntitlements catches up, which
        // is the window where a fresh subscription looked like no purchase at
        // all. Grace period counts as entitled — the user has paid and Apple is
        // retrying billing.
        await reconcileSubscriptionStatus()
    }

    /// Folds the live subscription status into `purchasedProductIDs`.
    private func reconcileSubscriptionStatus() async {
        guard let subscription = weeklyProduct?.subscription else { return }
        guard let statuses = try? await subscription.status else { return }

        let entitled = statuses.contains { status in
            switch status.state {
            case .subscribed, .inGracePeriod: true
            default: false
            }
        }
        if entitled {
            purchasedProductIDs.insert(Self.weeklyID)
        } else {
            purchasedProductIDs.remove(Self.weeklyID)
        }
    }

    // MARK: - Diagnostics

    /// A one-line record of what the last purchase attempt actually did.
    /// Shipped rather than logged because a purchase that silently does nothing
    /// is otherwise indistinguishable from a broken app. Surfaced in the
    /// support email body, not as visible chrome.
    private(set) var lastPurchaseDiagnostic: String = "no purchase attempted"

    /// Snapshot of store state for support requests.
    var diagnosticSummary: String {
        let loaded = products.map(\.id).joined(separator: ", ")
        let missing = unavailableProductIDs.sorted().joined(separator: ", ")
        return """
        premium: \(isPremium)
        entitlements: \(purchasedProductIDs.sorted().joined(separator: ", ").ifEmpty("none"))
        loaded: \(loaded.ifEmpty("none"))
        missing: \(missing.ifEmpty("none"))
        last attempt: \(lastPurchaseDiagnostic)
        """
    }

    // MARK: - Purchasing

    /// Purchase by product ID. The paywalls call this rather than passing a
    /// `Product?`, because the nil-product path is exactly where the shipped
    /// Mac build died silently: products unavailable → card shows a fallback
    /// price → tap resolves nil → nothing visible happens. Resolving the ID
    /// here lets the manager retry the metadata fetch once and then FAIL
    /// LOUDLY when Apple genuinely will not sell the product yet.
    @discardableResult
    func purchase(productID: String) async -> Bool {
        guard !purchaseInFlight else { return false }

        var product = products.first { $0.id == productID }
        if product == nil {
            // One inline reload, mirroring the reference implementation: the
            // launch-time fetch may have failed on a dead network long before
            // the user reached the paywall.
            await loadProducts()
            product = products.first { $0.id == productID }
        }
        guard let product else {
            lastPurchaseDiagnostic = "unavailable \(productID)"
            lastErrorMessage = String(localized: "This purchase isn't available yet. Please try again.")
            return false
        }
        return await purchase(product)
    }

    @discardableResult
    func purchase(_ product: Product) async -> Bool {
        guard !purchaseInFlight else { return false }
        purchaseInFlight = true
        defer { purchaseInFlight = false }

        // A stale half-finished transaction silently swallows the next
        // purchase request in sandbox. Draining immediately before purchasing
        // is what the working reference app ships to prevent exactly that.
        await drainUnfinishedTransactions()

        do {
            let result = try await purchaseRequest(product)
            switch result {
            case .success(let verification):
                guard case .verified(let transaction) = verification else {
                    lastPurchaseDiagnostic = "unverified \(product.id)"
                    lastErrorMessage = String(localized: "Purchase could not be verified.")
                    return false
                }
                await transaction.finish()
                await updateEntitlements()
                lastPurchaseDiagnostic = "success \(transaction.productID) exp=\(transaction.expirationDate.map { "\($0)" } ?? "none")"
                // Trust the verified transaction over the entitlement query.
                // Transaction.currentEntitlements often has not caught up this
                // soon after a purchase — particularly in sandbox — and
                // updateEntitlements() *replaces* the set, so relying on it
                // alone wiped the entitlement, left isPremium false, and kept
                // the paywall on screen after the user had already paid.
                purchasedProductIDs.insert(transaction.productID)
                return isPremium
            case .userCancelled:
                lastPurchaseDiagnostic = "userCancelled \(product.id)"
                return false
            case .pending:
                // Ask to Buy, SCA, or a sandbox hold. Subscriptions land here
                // far more often than one-time purchases, and returning
                // silently left the sheet closing with the paywall still up
                // and nothing said.
                lastPurchaseDiagnostic = "pending \(product.id)"
                lastErrorMessage = String(localized: "This purchase is pending approval. It will unlock automatically once it is approved.")
                return false
            @unknown default:
                lastErrorMessage = String(localized: "This purchase could not be completed.")
                return false
            }
        } catch {
            lastPurchaseDiagnostic = "threw \(product.id): \(error.localizedDescription)"
            lastErrorMessage = error.localizedDescription
            return false
        }
    }

    /// Platform-correct purchase call.
    ///
    /// This app opts into multiple scenes (`UIApplicationSupportsMultipleScenes`),
    /// and the parameterless `purchase()` is deprecated for exactly that
    /// configuration: StoreKit cannot pick a scene for the confirmation sheet,
    /// which on iPad manifests as a purchase that never presents anything.
    /// Passing the active scene removes the ambiguity. macOS has no equivalent
    /// problem, so it keeps the plain call.
    private func purchaseRequest(_ product: Product) async throws -> Product.PurchaseResult {
        #if canImport(UIKit)
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
        if let scene {
            return try await product.purchase(confirmIn: scene)
        }
        return try await product.purchase()
        #else
        return try await product.purchase()
        #endif
    }

    func restorePurchases() async {
        guard !purchaseInFlight else { return }
        purchaseInFlight = true
        defer { purchaseInFlight = false }
        try? await AppStore.sync()
        await updateEntitlements()
    }

    // MARK: - Transaction lifecycle

    /// Finish anything StoreKit still holds. A transaction that was verified
    /// but never finished (crash, kill, cancelled sheet at the wrong moment)
    /// blocks subsequent purchases of the same product without any error.
    private func drainUnfinishedTransactions() async {
        for await result in Transaction.unfinished {
            if case .verified(let transaction) = result {
                await transaction.finish()
            }
        }
    }

    private func listenForTransactions() -> Task<Void, Never> {
        Task(priority: .background) { [weak self] in
            for await result in Transaction.updates {
                guard case .verified(let transaction) = result else { continue }
                await transaction.finish()
                await self?.updateEntitlements()
                // Same reasoning as in purchase(): don't let a lagging
                // entitlement query drop a transaction we just verified.
                await self?.markOwned(transaction.productID)
            }
        }
    }

    private func markOwned(_ productID: String) {
        purchasedProductIDs.insert(productID)
    }

    // MARK: - Free-tier gating

    func isLocked(_ skillID: String) -> Bool {
        if isPremium { return false }
        if unlockedSkillIDs.contains(skillID) { return false }
        return unlockedSkillIDs.count >= Self.freeLimit
    }

    func registerOpen(_ skillID: String) {
        guard !isPremium else { return }
        guard !unlockedSkillIDs.contains(skillID) else { return }
        guard unlockedSkillIDs.count < Self.freeLimit else { return }
        unlockedSkillIDs.insert(skillID)
        UserDefaults.standard.set(Array(unlockedSkillIDs), forKey: unlockedDefaultsKey)
    }
}

private extension String {
    /// Placeholder for empty diagnostic fields, so a blank line never reads as
    /// a missing value.
    func ifEmpty(_ fallback: String) -> String { isEmpty ? fallback : self }
}
