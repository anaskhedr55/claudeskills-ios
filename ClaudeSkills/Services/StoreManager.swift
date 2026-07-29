import Foundation
import StoreKit
import Observation

// MARK: - StoreManager
//
// Freemium entitlement + StoreKit 2 purchasing for Prompt Mint (iOS).
//
// Business model:
//   • Free users may open up to `freeLimit` (3) distinct prompts.
//   • Beyond that, prompts are gated behind:
//       – Lifetime Access  (non-consumable)          productID = lifetimeID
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
        Task { await updateEntitlements() }
    }

    func loadProductsIfNeeded() async {
        guard products.isEmpty, !isLoadingProducts else { return }
        await loadProducts()
    }

    /// IDs that App Store Connect did not return. A product stuck in
    /// "Prepare for Submission" / "Missing Metadata" is simply absent from the
    /// response — no error is thrown — so without recording this the UI shows a
    /// price fallback and a dead button with nothing to explain it.
    private(set) var unavailableProductIDs: Set<String> = []

    func loadProducts() async {
        isLoadingProducts = true
        defer { isLoadingProducts = false }
        do {
            let fetched = try await Product.products(for: Self.productIDs)
            products = fetched.sorted { $0.price < $1.price }
            unavailableProductIDs = Set(Self.productIDs).subtracting(fetched.map(\.id))
        } catch {
            lastErrorMessage = error.localizedDescription
        }
    }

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

    /// A one-line record of what the last purchase attempt actually did.
    /// Shipped rather than logged because a purchase that silently does nothing
    /// is otherwise indistinguishable from a broken app — this is what turns a
    /// "it doesn't work" report into a diagnosable one. Surfaced in the support
    /// email body, not as visible chrome.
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

    @discardableResult
    func purchase(_ product: Product) async -> Bool {
        purchaseInFlight = true
        defer { purchaseInFlight = false }
        do {
            let result = try await product.purchase()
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
                // far more often than one-time purchases, and returning silently
                // left the sheet closing with the paywall still up and nothing
                // said — indistinguishable from a broken purchase.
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

    func restorePurchases() async {
        purchaseInFlight = true
        defer { purchaseInFlight = false }
        try? await AppStore.sync()
        await updateEntitlements()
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
