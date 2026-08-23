import SwiftUI
import StoreKit

// MARK: - MacPaywallView
//
// Mac freemium upgrade sheet. Mirrors the iOS PaywallView content/copy
// (Lifetime non-consumable + Weekly auto-renewable subscription, Restore
// Purchases, subscription disclosure + legal links), but uses Mac-safe
// styling: `MacBrandBackground` for the surface and `.regularMaterial`
// cards instead of the iOS `.glassEffect`. Prices are read live from
// StoreKit (`displayPrice`) with hard-coded fallbacks so the sheet still
// reads correctly before the products load.

struct MacPaywallView: View {

    @Environment(StoreManager.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                header
                optionCards
                restoreButton
                legalFooter
            }
            .padding(28)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
        }
        .background { MacBrandBackground() }
        .frame(minWidth: 480, idealWidth: 540, minHeight: 560, idealHeight: 640)
        .overlay(alignment: .topTrailing) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.title2)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("Close")
            }
            .buttonStyle(.plain)
            .padding(16)
            .keyboardShortcut(.cancelAction)
        }
        .overlay {
            if store.purchaseInFlight {
                ZStack {
                    Color.black.opacity(0.25).ignoresSafeArea()
                    ProgressView().controlSize(.large)
                }
            }
        }
        .task {
            await store.loadProductsIfNeeded()
        }
        .onChange(of: store.isPremium) { _, premium in
            if premium { dismiss() }
        }
        // The shipped Mac paywall recorded errors into lastErrorMessage and
        // never presented them — a dead click was indistinguishable from a
        // broken app. Same alert wiring as the iOS paywall.
        .alert("Purchase Failed", isPresented: errorAlertBinding) {
            Button("OK", role: .cancel) { store.lastErrorMessage = nil }
        } message: {
            Text(store.lastErrorMessage ?? "")
        }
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
                .shadow(color: .black.opacity(0.22), radius: 12, y: 6)
                .accessibilityHidden(true)

            Text("Unlock 5,500+ Premium Prompts")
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

    @ViewBuilder
    private var optionCards: some View {
        if store.productsUnavailable {
            // The state the live Mac build shipped in while its products sat
            // in review: Apple returned no products, the cards showed
            // hardcoded prices, and clicks died with no visible response.
            productsUnavailableCard
        } else {
            VStack(spacing: 14) {
                MacPurchaseOptionCard(
                    title: "Lifetime Access",
                    price: store.lifetimeProduct?.displayPrice ?? "$1.99",
                    cadence: nil,
                    subtitle: "Pay once, unlock forever.",
                    badge: "BEST VALUE",
                    highlighted: true
                ) {
                    Task { await store.purchase(productID: StoreManager.lifetimeID) }
                }

                MacPurchaseOptionCard(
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
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .tint(.brandAccent)
        }
        .frame(maxWidth: .infinity)
        .padding(20)
        .background(.regularMaterial, in: .rect(cornerRadius: 16))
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
            Text("Weekly Premium is an auto-renewable subscription. Payment is charged to your Apple Account at confirmation. It renews automatically each week unless cancelled at least 24 hours before the period ends. Manage or cancel in System Settings → Apple Account → Subscriptions. Lifetime Access is a one-time purchase.")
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
    }

    private var legalLinks: AttributedString {
        (try? AttributedString(
            markdown: "[Terms of Use](\(AppLinks.termsOfUse.absoluteString)) · [Privacy Policy](\(AppLinks.privacyPolicy.absoluteString))"
        )) ?? AttributedString("Terms of Use · Privacy Policy")
    }
}

// MARK: - Purchase option card

private struct MacPurchaseOptionCard: View {
    let title: LocalizedStringKey
    let price: String
    let cadence: LocalizedStringKey?          // e.g. "/ week"; nil for one-time
    let subtitle: LocalizedStringKey
    let badge: LocalizedStringKey?
    let highlighted: Bool
    let action: () -> Void

    @State private var hovering = false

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
            .background(.regularMaterial, in: .rect(cornerRadius: 20))
            .overlay {
                RoundedRectangle(cornerRadius: 20)
                    .strokeBorder(highlighted ? Color.brandAccent : Color.secondary.opacity(0.25),
                                  lineWidth: highlighted ? 2 : 1)
            }
            .shadow(color: .black.opacity(hovering ? 0.16 : 0), radius: hovering ? 10 : 0, y: hovering ? 4 : 0)
            .animation(.easeOut(duration: 0.15), value: hovering)
            .contentShape(RoundedRectangle(cornerRadius: 20))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - PRO badge

/// Small "PRO" capsule shown on locked prompts and premium surfaces.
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
