import Foundation
import StoreKit
import Observation

// MARK: - StoreManager
//
// Freemium entitlement + StoreKit 2 purchasing for Prompt Mint.
//
// Business model:
//   • The app is FREE to download.
//   • Free users may open up to `freeLimit` (3) distinct prompts. Those become
//     permanently unlocked on the device.
//   • Beyond that, prompts are locked behind a paywall offering:
//       – Lifetime Access  (non-consumable, one-time)   productID = lifetimeID
//       – Weekly Premium   (auto-renewable subscription) productID = weeklyID
//   • Any owned product (lifetime OR an active weekly subscription) grants
//     `isPremium == true`, which unlocks everything.
//
// The two product IDs below MUST exactly match the In-App Purchase products
// created in App Store Connect, or `Product.products(for:)` returns an empty
// array and the paywall falls back to placeholder pricing.

@MainActor
@Observable
final class StoreManager {

    static let shared = StoreManager()

    // MARK: Product identifiers (must match App Store Connect)
    static let lifetimeID = "com.ClaudeSkills.app.lifetime"   // Non-Consumable
    static let weeklyID   = "com.ClaudeSkills.app.weekly"     // Auto-Renewable Subscription
    static let productIDs  = [lifetimeID, weeklyID]

    /// Number of prompts a free user may open before the paywall appears.
    static let freeLimit = 3

    // MARK: Observable state
    private(set) var products: [Product] = []
    private(set) var purchasedProductIDs: Set<String> = []
    private(set) var unlockedSkillIDs: Set<String> = []
    private(set) var isLoadingProducts = false
    var purchaseInFlight = false
    var lastErrorMessage: String?

    private let unlockedDefaultsKey = "freeUnlockedSkillIDs"
    private var updatesTask: Task<Void, Never>?

    // MARK: Derived

    /// True when the user owns the lifetime unlock or an active subscription.
    var isPremium: Bool { !purchasedProductIDs.isEmpty }

    var lifetimeProduct: Product? { products.first { $0.id == Self.lifetimeID } }
    var weeklyProduct:   Product? { products.first { $0.id == Self.weeklyID } }

    /// Free prompt opens still available (0 once the user is capped or premium).
    var remainingFree: Int {
        isPremium ? .max : max(0, Self.freeLimit - unlockedSkillIDs.count)
    }

    private init() {
        if let saved = UserDefaults.standard.array(forKey: unlockedDefaultsKey) as? [String] {
            unlockedSkillIDs = Set(saved)
        }
        // Listen for transactions that arrive outside an explicit purchase
        // (Ask to Buy approvals, subscription renewals, restores on other devices).
        updatesTask = listenForTransactions()
        // At launch only check entitlements (silent — no account prompt). Product
        // metadata is fetched lazily the first time the paywall appears, so app
        // launch never touches the StoreKit product API.
        Task { await updateEntitlements() }
    }

    // MARK: - Loading

    /// Fetch product metadata once, on demand (call from the paywall).
    func loadProductsIfNeeded() async {
        guard products.isEmpty, !isLoadingProducts else { return }
        await loadProducts()
    }

    func loadProducts() async {
        isLoadingProducts = true
        defer { isLoadingProducts = false }
        do {
            let fetched = try await Product.products(for: Self.productIDs)
            products = fetched.sorted { $0.price < $1.price }
        } catch {
            lastErrorMessage = error.localizedDescription
        }
    }

    /// Recompute `isPremium` from the user's current StoreKit entitlements.
    func updateEntitlements() async {
        var owned: Set<String> = []
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result else { continue }
            if transaction.revocationDate == nil {
                owned.insert(transaction.productID)
            }
        }
        purchasedProductIDs = owned
    }

    // MARK: - Purchasing

    @discardableResult
    func purchase(_ product: Product) async -> Bool {
        purchaseInFlight = true
        defer { purchaseInFlight = false }
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                guard case .verified(let transaction) = verification else {
                    lastErrorMessage = "Purchase could not be verified."
                    return false
                }
                await transaction.finish()
                await updateEntitlements()
                return isPremium
            case .userCancelled:
                return false
            case .pending:
                // Deferred (e.g. Ask to Buy). Entitlement arrives later via
                // the transaction listener.
                return false
            @unknown default:
                return false
            }
        } catch {
            lastErrorMessage = error.localizedDescription
            return false
        }
    }

    /// Restore Purchases — required by App Review for paid unlocks.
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
            }
        }
    }

    // MARK: - Free-tier gating

    /// True when the given prompt is behind the paywall for this user.
    func isLocked(_ skillID: String) -> Bool {
        if isPremium { return false }
        if unlockedSkillIDs.contains(skillID) { return false }
        return unlockedSkillIDs.count >= Self.freeLimit
    }

    /// Call when the user actually opens an *unlocked* prompt. Consumes one of
    /// the free slots the first time a given prompt is opened. No-op for premium
    /// users or prompts that were already opened.
    func registerOpen(_ skillID: String) {
        guard !isPremium else { return }
        guard !unlockedSkillIDs.contains(skillID) else { return }
        guard unlockedSkillIDs.count < Self.freeLimit else { return }
        unlockedSkillIDs.insert(skillID)
        UserDefaults.standard.set(Array(unlockedSkillIDs), forKey: unlockedDefaultsKey)
    }
}
