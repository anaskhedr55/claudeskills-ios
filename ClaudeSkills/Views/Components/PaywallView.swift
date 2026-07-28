import SwiftUI
import StoreKit

// MARK: - PaywallView
//
// Freemium upgrade sheet. Offers the two App Store Connect products surfaced by
// `StoreManager` (Lifetime non-consumable + Weekly auto-renewable subscription),
// a Restore Purchases action, and the subscription disclosure + legal links
// App Review requires. Prices are read live from StoreKit (`displayPrice`),
// with hard-coded fallbacks so the sheet still reads correctly if products
// haven't loaded yet (e.g. before the IAPs exist in App Store Connect).

struct PaywallView: View {

    @Environment(StoreManager.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    header
                    optionCards
                    restoreButton
                    legalFooter
                }
                .padding(24)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            .scrollContentBackground(.hidden)
            .background { BrandBackground() }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                            .accessibilityLabel("Close")
                    }
                }
            }
            .overlay {
                if store.purchaseInFlight {
                    ZStack {
                        Color.black.opacity(0.25).ignoresSafeArea()
                        ProgressView().controlSize(.large).tint(.white)
                    }
                }
            }
            .task {
                await store.loadProductsIfNeeded()
            }
            .onChange(of: store.isPremium) { _, premium in
                if premium { dismiss() }
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(Color.brandAccent.opacity(0.18))
                    .frame(width: 88, height: 88)
                Image(systemName: "crown.fill")
                    .font(.system(size: 40, weight: .semibold))
                    .foregroundStyle(Color.brandAccent)
            }
            .accessibilityHidden(true)

            Text("Unlock 5,000+ Premium Prompts")
                .font(.title.bold())
                .multilineTextAlignment(.center)

            Text("Get unlimited access to our complete prompt library and discover powerful prompts for every task.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 8)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Purchase options

    private var optionCards: some View {
        VStack(spacing: 14) {
            PurchaseOptionCard(
                title: "Lifetime Access",
                price: store.lifetimeProduct?.displayPrice ?? "$1.99",
                cadence: nil,
                subtitle: "Pay once, unlock forever.",
                badge: "BEST VALUE",
                highlighted: true
            ) {
                Task { await buy(store.lifetimeProduct) }
            }

            PurchaseOptionCard(
                title: "Weekly Premium",
                price: store.weeklyProduct?.displayPrice ?? "$0.99",
                cadence: "week",
                subtitle: "Unlimited access while subscribed.",
                badge: nil,
                highlighted: false
            ) {
                Task { await buy(store.weeklyProduct) }
            }
        }
    }

    private func buy(_ product: Product?) async {
        guard let product else {
            store.lastErrorMessage = "This purchase isn't available yet. Please try again later."
            return
        }
        await store.purchase(product)
    }

    // MARK: - Restore

    private var restoreButton: some View {
        Button {
            Task { await store.restorePurchases() }
        } label: {
            Text("Restore Purchases")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.tint)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Restores a previous Lifetime or subscription purchase")
    }

    // MARK: - Legal / subscription disclosure

    private var legalFooter: some View {
        VStack(spacing: 10) {
            Text("Weekly Premium is an auto-renewable subscription. Payment is charged to your Apple Account at confirmation. It renews automatically each week unless cancelled at least 24 hours before the period ends. Manage or cancel in Settings → Apple Account → Subscriptions. Lifetime Access is a one-time purchase.")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Text(try! AttributedString(
                markdown: "[Terms of Use](\(AppLinks.termsOfUse.absoluteString)) · [Privacy Policy](\(AppLinks.privacyPolicy.absoluteString))"
            ))
            .font(.caption2.weight(.semibold))
            .tint(.brandAccent)
            .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
    }
}

// MARK: - Purchase option card

private struct PurchaseOptionCard: View {
    let title: LocalizedStringKey
    let price: String
    let cadence: String?          // e.g. "week"; nil for one-time
    let subtitle: LocalizedStringKey
    let badge: LocalizedStringKey?
    let highlighted: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Spacer()
                    HStack(spacing: 2) {
                        Text(price)
                            .font(.headline)
                            .foregroundStyle(.primary)
                        if let cadence {
                            Text("/ \(cadence)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if let badge {
                    Text(badge)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(Color.brandAccent)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.brandAccent.opacity(0.16), in: .capsule)
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: 20)
                    .strokeBorder(highlighted ? Color.brandAccent : Color.secondary.opacity(0.25),
                                  lineWidth: highlighted ? 2 : 1)
            }
            .glassEffect(in: .rect(cornerRadius: 20))
            .contentShape(RoundedRectangle(cornerRadius: 20))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - PRO badge

/// Small "PRO" capsule shown on locked prompts and premium surfaces.
struct PROBadge: View {
    var body: some View {
        Text("PRO")
            .font(.caption2.weight(.heavy))
            .tracking(0.5)
            .foregroundStyle(.white)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Color.brandAccent, in: .capsule)
            .accessibilityLabel("Premium")
    }
}

extension View {
    /// Overlays a PRO badge in the top-trailing corner when `locked` is true.
    @ViewBuilder
    func proBadge(_ locked: Bool) -> some View {
        overlay(alignment: .topTrailing) {
            if locked {
                PROBadge()
                    .padding(8)
            }
        }
    }
}
