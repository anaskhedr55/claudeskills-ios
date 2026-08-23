import SwiftUI
import StoreKit

// MARK: - PaywallView
//
// Freemium upgrade sheet for iOS/iPadOS.
// Apple Guideline 3.1.2(c): shows subscription title, length, price,
// and functional links to Privacy Policy + Terms of Use (EULA).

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
                .padding(.horizontal, 20)
                .padding(.vertical, 24)
                .frame(maxWidth: 540)
                .frame(maxWidth: .infinity)
            }
            .scrollContentBackground(.hidden)
            .background { BrandBackground() }
            .navigationTitle("Unlock Prompt Mint")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
            .overlay {
                if store.purchaseInFlight {
                    ZStack {
                        Color.black.opacity(0.3).ignoresSafeArea()
                        ProgressView().tint(.white).controlSize(.large)
                    }
                }
            }
        }
        .task { await store.loadProductsIfNeeded() }
        .onChange(of: store.isPremium) { _, premium in
            if premium { dismiss() }
        }
        // StoreManager records failures in `lastErrorMessage`; without this the
        // user taps Buy, nothing happens, and there is no way to tell why.
        .alert("Purchase Failed", isPresented: errorAlertBinding) {
            Button("OK", role: .cancel) { store.lastErrorMessage = nil }
        } message: {
            Text(store.lastErrorMessage ?? "")
        }
        // Outcomes that are not failures — a pending Ask to Buy, or a restore
        // that found nothing — used to surface under "Purchase Failed", which
        // contradicted the message beneath it.
        .alert("Purchase Status", isPresented: infoAlertBinding) {
            Button("OK", role: .cancel) { store.lastInfoMessage = nil }
        } message: {
            Text(store.lastInfoMessage ?? "")
        }
        .tint(.brandAccent)
    }

    /// Presents whenever the store records an error, and clears it on dismiss
    /// so the same message can't reappear.
    private var errorAlertBinding: Binding<Bool> {
        Binding(
            get: { store.lastErrorMessage != nil },
            set: { if !$0 { store.lastErrorMessage = nil } }
        )
    }

    private var infoAlertBinding: Binding<Bool> {
        Binding(
            get: { store.lastInfoMessage != nil },
            set: { if !$0 { store.lastInfoMessage = nil } }
        )
    }

    // MARK: - Header

    private var header: some View {
        VStack(spacing: 14) {
            Image("AppLogo")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 92, height: 92)
                .clipShape(.rect(cornerRadius: 21, style: .continuous))
                .shadow(color: .black.opacity(0.2), radius: 12, y: 6)
                .accessibilityHidden(true)

            Text("Unlock 5,500+ Prompts")
                .font(.title.bold())
                .multilineTextAlignment(.center)

            Text("Get unlimited access to our complete prompt library for every task.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 8)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Purchase options

    @ViewBuilder
    private var optionCards: some View {
        if store.productsUnavailable {
            // Honest state for "Apple returned no products" — approval still
            // pending, region gap, or no network. Enabled buttons wearing
            // hardcoded prices here are indistinguishable from a broken app.
            productsUnavailableCard
        } else {
            VStack(spacing: 14) {
                PurchaseOptionCard(
                    title: "Lifetime Access",
                    price: store.lifetimeProduct?.displayPrice ?? "$1.99",
                    cadence: nil,
                    subtitle: "Pay once, unlock forever.",
                    badge: "BEST VALUE",
                    highlighted: true
                ) {
                    Task { await store.purchase(productID: StoreManager.lifetimeID) }
                }

                PurchaseOptionCard(
                    title: "Weekly Premium",
                    price: store.weeklyProduct?.displayPrice ?? "$0.99",
                    cadence: "/ week",
                    subtitle: "Unlimited access while subscribed.",
                    badge: nil,
                    highlighted: false
                ) {
                    Task { await store.purchase(productID: StoreManager.weeklyID) }
                }
            }
        }
    }

    private var productsUnavailableCard: some View {
        VStack(spacing: 12) {
            Image(systemName: "wifi.exclamationmark")
                .font(.title2)
                .foregroundStyle(.secondary)
            Text("Prices couldn't be loaded right now.")
                .font(.subheadline.weight(.semibold))
                .multilineTextAlignment(.center)
            Text("Check your connection and try again.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button {
                Task { await store.loadProducts() }
            } label: {
                Text("Try Again")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 18)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .tint(.brandAccent)
        }
        .frame(maxWidth: .infinity)
        .padding(20)
        .compatGlass(in: .rect(cornerRadius: 20))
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
        .tint(.brandAccent)
        .accessibilityHint("Restores a previous Lifetime or subscription purchase")
    }

    // MARK: - Legal / subscription disclosure (Apple 3.1.2(c))
    //
    // Must include: subscription name, length, price, privacy + EULA links.

    private var legalFooter: some View {
        VStack(spacing: 10) {
            Text("Weekly Premium is an auto-renewable subscription billed at \(store.weeklyProduct?.displayPrice ?? "$0.99") per week. Payment is charged to your Apple Account at confirmation. It renews automatically each week unless cancelled at least 24 hours before the period ends. Manage or cancel in Settings → Apple Account → Subscriptions. Lifetime Access is a one-time purchase.")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Text(legalLinks)
                .font(.caption2.weight(.semibold))
                .tint(.brandAccent)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
        .padding(.bottom, 8)
    }

    private var legalLinks: AttributedString {
        (try? AttributedString(
            markdown: "[Terms of Use](\(AppLinks.termsOfUse.absoluteString)) · [Privacy Policy](\(AppLinks.privacyPolicy.absoluteString))"
        )) ?? AttributedString("Terms of Use · Privacy Policy")
    }
}

// MARK: - Purchase option card

private struct PurchaseOptionCard: View {
    // LocalizedStringKey, not String: Text(String) renders verbatim and skips
    // the catalogue, which left these English on an Arabic paywall even though
    // every one of them already had an Arabic entry.
    let title: LocalizedStringKey
    let price: String                     // StoreKit displayPrice — never localized by us
    let cadence: LocalizedStringKey?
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
                            Text(cadence)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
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
            .compatGlass(in: .rect(cornerRadius: 20))
            .overlay {
                RoundedRectangle(cornerRadius: 20)
                    .strokeBorder(
                        highlighted ? Color.brandAccent : Color.secondary.opacity(0.25),
                        lineWidth: highlighted ? 2 : 1
                    )
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - PRO badge (shared within iOS target)

struct PROBadge: View {
    var body: some View {
        Text("PRO")
            .font(.caption2.weight(.heavy))
            .ltrTracking(0.5)
            .foregroundStyle(.white)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Color.brandAccent, in: .capsule)
            .accessibilityLabel("Premium")
    }
}
