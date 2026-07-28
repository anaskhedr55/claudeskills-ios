import SwiftUI

// MARK: - OnboardingPagerView
//
// Multi-page onboarding shown on first launch. 4 pages:
//   1. Value prop — 5,500+ prompts (dark bg)
//   2. How it works — copy or open in Claude (light bg)
//   3. Pricing / paywall CTA (orange bg)
//   4. Sign in with Apple / skip (dark bg)
//
// Style: alternating black/white/orange backgrounds, bold typography,
// SF Symbol hero icons, progress dots, SKIP + FINISH controls.
// Fully localized; layout mirrors in RTL.

struct OnboardingPagerView: View {

    let onFinish: () -> Void

    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(StoreManager.self) private var store
    @State private var currentPage: Int = 0
    @State private var showPaywall = false

    private let pageCount = 4

    /// Live App Store price, falling back to the shipping price if StoreKit
    /// hasn't answered yet (or the product isn't approved).
    private var lifetimePrice: String {
        store.lifetimeProduct?.displayPrice ?? "$1.99"
    }

    var body: some View {
        ZStack {
            backgroundForCurrentPage
                .ignoresSafeArea()
                .animation(.easeInOut(duration: 0.35), value: currentPage)

            VStack(spacing: 0) {
                // Top bar: SKIP button
                topBar

                // Paged content
                TabView(selection: $currentPage) {
                    valuePage.tag(0)
                    featurePage.tag(1)
                    paywallPage.tag(2)
                    signInPage.tag(3)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .animation(.easeInOut, value: currentPage)

                // Bottom bar: dots + nav
                bottomBar
            }
        }
        .preferredColorScheme(currentPage == 1 ? .light : .dark)
        .task { await store.loadProductsIfNeeded() }
        .sheet(isPresented: $showPaywall) {
            PaywallView()
        }
        // A purchase completed anywhere (paywall sheet, or a restore) ends
        // onboarding — there is nothing left to upsell.
        .onChange(of: store.isPremium) { _, premium in
            if premium { finish() }
        }
    }

    // MARK: - Background

    @ViewBuilder
    private var backgroundForCurrentPage: some View {
        switch currentPage {
        case 0: Color.black
        case 1: Color(white: 0.97)
        case 2: Color.brandAccent
        case 3: Color.black
        default: Color.black
        }
    }

    // MARK: - Top bar

    private var topBar: some View {
        HStack {
            if currentPage < pageCount - 1 {
                Button {
                    finish()
                } label: {
                    Text("Skip")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(currentPage == 1 ? .black : .white)
                        .opacity(0.75)
                }
                .accessibilityLabel(LocalizedStringKey("Skip"))
            } else {
                Text("").frame(width: 0)
            }
            Spacer()
        }
        .padding(.horizontal, 24)
        .padding(.top, 12)
        .frame(height: 44)
    }

    // MARK: - Page 1: Value prop

    private var valuePage: some View {
        OnboardingPage(
            hero: PromptConstellation(),
            title: "5,500+ AI Prompts",
            subtitle: "Expert-crafted, ready to use.",
            titleColor: .brandAccent,
            subtitleColor: .white.opacity(0.72)
        )
    }

    // MARK: - Page 2: Features

    private var featurePage: some View {
        OnboardingPage(
            hero: heroIcon("bolt.circle.fill", tint: .brandAccent, bg: .black.opacity(0.06)),
            title: "Copy or open in Claude.",
            subtitle: "One tap. Prompt in hand.\nWorks with the Claude app.",
            titleColor: .brandAccent,
            subtitleColor: .black.opacity(0.7)
        )
    }

    // MARK: - Page 3: Paywall CTA

    private var paywallPage: some View {
        VStack(spacing: 24) {
            Spacer(minLength: 20)

            heroIcon("crown.fill", tint: .white, bg: .white.opacity(0.15))

            VStack(spacing: 10) {
                Text("Unlock Everything")
                    .font(.system(size: 34, weight: .heavy))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)

                Text("Get all 5,500+ prompts, all categories,\nunlimited copies. No ads. Forever.")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(.white.opacity(0.9))
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 28)

            // Pricing options — highlight lifetime as best value
            VStack(spacing: 10) {
                priceCard(
                    title: "Lifetime",
                    price: lifetimePrice,
                    subtitle: "One-time. Best value.",
                    highlighted: true
                )
                priceCard(
                    title: "Weekly",
                    price: store.weeklyProduct?.displayPrice ?? "$0.99",
                    subtitle: "Auto-renews. Cancel anytime.",
                    highlighted: false
                )
            }
            .padding(.horizontal, 28)

            Text("Free users can open 3 prompts.")
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.85))
                .multilineTextAlignment(.center)
                .padding(.top, 4)

            Spacer()
        }
    }

    private func priceCard(title: LocalizedStringKey, price: String, subtitle: LocalizedStringKey, highlighted: Bool) -> some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(highlighted ? .black : .white)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle((highlighted ? Color.black : Color.white).opacity(0.7))
            }
            Spacer()
            Text(price)
                .font(.title3.weight(.bold))
                .foregroundStyle(highlighted ? .black : .white)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .background {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(highlighted ? Color.white : Color.white.opacity(0.12))
        }
        .overlay {
            if highlighted {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.white, lineWidth: 2)
            }
        }
    }

    // MARK: - Page 4: Sign in

    private var signInPage: some View {
        VStack(spacing: 22) {
            Spacer(minLength: 30)

            // Logo + brand
            Image("AppLogo")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 108, height: 108)
                .clipShape(.rect(cornerRadius: 24, style: .continuous))
                .shadow(color: .brandAccent.opacity(0.25), radius: 20, y: 10)
                .accessibilityHidden(true)

            VStack(spacing: 6) {
                Text("Prompt Mint")
                    .font(.system(size: 32, weight: .heavy))
                    .foregroundStyle(.white)

                Text("Sign in to sync your favorites\nacross all your devices.")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(.white.opacity(0.75))
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 32)

            Spacer()
        }
    }

    // MARK: - Bottom bar

    private var bottomBar: some View {
        VStack(spacing: 14) {
            // Progress dots
            HStack(spacing: 8) {
                ForEach(0..<pageCount, id: \.self) { i in
                    Circle()
                        .fill(currentPage == i
                              ? (currentPage == 1 ? Color.black : Color.white)
                              : (currentPage == 1 ? Color.black.opacity(0.25) : Color.white.opacity(0.35)))
                        .frame(width: 8, height: 8)
                        .animation(.easeInOut(duration: 0.2), value: currentPage)
                }
            }
            .padding(.bottom, 4)

            // Primary CTA
            HStack(spacing: 12) {
                if currentPage == 2 {
                    // Opens the real paywall rather than purchasing inline, so
                    // there is exactly one place that runs StoreKit and carries
                    // the 3.1.2(c) disclosure, restore, and legal links.
                    Button {
                        showPaywall = true
                    } label: {
                        Text("Get Lifetime — \(lifetimePrice)")
                            .font(.body.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.white)
                    .foregroundStyle(.black)

                } else if currentPage == pageCount - 1 {
                    // Last page — actions provided in signInPage
                    signInActions

                } else {
                    // Regular next button
                    Button {
                        advance()
                    } label: {
                        HStack(spacing: 8) {
                            Text("Next")
                                .font(.body.weight(.semibold))
                            Image(systemName: layoutDirection == .rightToLeft ? "chevron.left" : "chevron.right")
                                .font(.body.weight(.bold))
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.brandAccent)
                    .foregroundStyle(.white)
                }
            }
            .padding(.horizontal, 28)

            // Secondary link (paywall only)
            if currentPage == 2 {
                Button {
                    advance()
                } label: {
                    Text("Continue with free version")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white.opacity(0.85))
                        .underline()
                }
                .padding(.bottom, 4)
            }
        }
        .padding(.bottom, 20)
    }

    // MARK: - Sign-in actions on last page

    @ViewBuilder
    private var signInActions: some View {
        VStack(spacing: 12) {
            // Use existing Sign in with Apple flow.
            // We reuse WelcomeAuthBridge, defined below.
            WelcomeAuthBridge(onFinish: finish)
                .frame(height: 52)

            Button {
                finish()
            } label: {
                Text("Continue without signing in")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white.opacity(0.75))
            }
        }
    }

    // MARK: - Hero icon

    @ViewBuilder
    private func heroIcon(_ symbol: String, tint: Color, bg: Color) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 88, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: 168, height: 168)
            .background {
                Circle().fill(bg)
            }
            .accessibilityHidden(true)
    }

    // MARK: - Actions

    private func advance() {
        withAnimation(.easeInOut) {
            currentPage = min(currentPage + 1, pageCount - 1)
        }
    }

    private func finish() {
        // Ask for local-notification permission as the user leaves onboarding,
        // and enable the daily reminder if they grant it.
        Task {
            let granted = await NotificationManager.shared.requestAuthorizationIfNeeded()
            if granted {
                NotificationManager.shared.isDailyReminderEnabled = true
            }
        }
        UserDefaults.standard.set(true, forKey: AppStorageKey.hasSeenWelcomeV2)
        onFinish()
    }
}

// MARK: - Prompt constellation (page 1 hero)
//
// The library rendered as a system: a glowing core with real category
// icons orbiting it on two counter-rotating rings. Uses the app's own
// `SkillCategory.iconMap` symbols, so the hero is literally made of the
// content it's advertising. Pure SwiftUI — no bundled artwork.

private struct PromptConstellation: View {

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var spin = false

    // Drawn from the real category icon map.
    private let inner = ["pencil.and.outline", "chevron.left.forwardslash.chevron.right",
                         "megaphone", "briefcase"]
    private let outer = ["paintbrush", "heart", "airplane", "checklist",
                         "graduationcap", "dollarsign.circle"]

    private let size: CGFloat = 230

    var body: some View {
        ZStack {
            glow
            ring(radius: size * 0.30, opacity: 0.16)
            ring(radius: size * 0.46, opacity: 0.11)

            orbit(inner, radius: size * 0.30, badge: 34, icon: 14, clockwise: true,  period: 34)
            orbit(outer, radius: size * 0.46, badge: 30, icon: 12, clockwise: false, period: 46)

            core
        }
        .frame(width: size, height: size)
        .onAppear { if !reduceMotion { spin = true } }
        .accessibilityElement()
        .accessibilityLabel("A library of prompts across every category")
    }

    // MARK: Core

    private var core: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color.brandAccent, Color.brandAccent.opacity(0.72)],
                        center: .topLeading, startRadius: 2, endRadius: 88
                    )
                )
                .frame(width: 84, height: 84)
                .shadow(color: .brandAccent.opacity(0.55), radius: 22, y: 6)

            Image(systemName: "sparkles")
                .font(.system(size: 36, weight: .semibold))
                .foregroundStyle(.white)
        }
    }

    private var glow: some View {
        Circle()
            .fill(Color.brandAccent.opacity(0.22))
            .frame(width: size * 0.78, height: size * 0.78)
            .blur(radius: 46)
    }

    private func ring(radius: CGFloat, opacity: Double) -> some View {
        Circle()
            .strokeBorder(Color.white.opacity(opacity), lineWidth: 1)
            .frame(width: radius * 2, height: radius * 2)
    }

    // MARK: Orbit

    private func orbit(_ symbols: [String], radius: CGFloat, badge: CGFloat,
                       icon: CGFloat, clockwise: Bool, period: Double) -> some View {
        let dir: Double = clockwise ? 1 : -1
        let turn: Animation? = reduceMotion ? nil
            : .linear(duration: period).repeatForever(autoreverses: false)

        return ZStack {
            ForEach(Array(symbols.enumerated()), id: \.offset) { i, name in
                let angle = Double(i) / Double(symbols.count) * 360
                // Order matters (innermost first): cancel the ring's spin so
                // the glyph never tilts, cancel its placement angle, push out
                // to the radius, then rotate into its slot on the ring.
                chip(name, badge: badge, icon: icon)
                    .rotationEffect(.degrees(spin ? -dir * 360 : 0))
                    .animation(turn, value: spin)
                    .rotationEffect(.degrees(-angle))
                    .offset(y: -radius)
                    .rotationEffect(.degrees(angle))
            }
        }
        .rotationEffect(.degrees(spin ? dir * 360 : 0))
        .animation(turn, value: spin)
    }

    private func chip(_ name: String, badge: CGFloat, icon: CGFloat) -> some View {
        ZStack {
            Circle()
                .fill(Color(white: 0.13))
                .overlay(Circle().strokeBorder(Color.white.opacity(0.10), lineWidth: 1))
                .frame(width: badge, height: badge)
            Image(systemName: name)
                .font(.system(size: icon, weight: .semibold))
                .foregroundStyle(Color.brandAccent)
        }
        .shadow(color: .black.opacity(0.35), radius: 6, y: 3)
    }
}

// MARK: - Reusable page layout

private struct OnboardingPage: View {

    let hero: AnyView
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey
    let titleColor: Color
    let subtitleColor: Color

    init<Hero: View>(
        hero: Hero,
        title: LocalizedStringKey,
        subtitle: LocalizedStringKey,
        titleColor: Color,
        subtitleColor: Color
    ) {
        self.hero = AnyView(hero)
        self.title = title
        self.subtitle = subtitle
        self.titleColor = titleColor
        self.subtitleColor = subtitleColor
    }

    var body: some View {
        VStack(spacing: 28) {
            Spacer(minLength: 20)

            hero

            VStack(spacing: 10) {
                Text(title)
                    .font(.system(size: 36, weight: .heavy))
                    .foregroundStyle(titleColor)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                Text(subtitle)
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(subtitleColor)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 32)

            Spacer()
        }
    }
}

// MARK: - Auth bridge

// Wraps SignInWithAppleButton so both WelcomeView and OnboardingPagerView
// can share the same auth handling code without duplication.
import AuthenticationServices

private struct WelcomeAuthBridge: View {

    let onFinish: () -> Void

    @AppStorage(AppStorageKey.signedInUserName)  private var signedInUserName: String  = ""
    @AppStorage(AppStorageKey.signedInUserEmail) private var signedInUserEmail: String = ""
    @AppStorage(AppStorageKey.signedInUserID)    private var signedInUserID: String    = ""

    var body: some View {
        SignInWithAppleButton(.continue) { request in
            request.requestedScopes = [.fullName, .email]
        } onCompletion: { result in
            switch result {
            case .success(let auth):
                if let credential = auth.credential as? ASAuthorizationAppleIDCredential {
                    AccountStore.shared.setUserID(credential.user)
                    signedInUserID = credential.user
                    if let fullName = credential.fullName {
                        let parts = [fullName.givenName, fullName.familyName].compactMap { $0 }
                        if !parts.isEmpty { signedInUserName = parts.joined(separator: " ") }
                    }
                    if let email = credential.email { signedInUserEmail = email }
                }
                onFinish()
            case .failure:
                break
            }
        }
        .signInWithAppleButtonStyle(.white)
        .clipShape(.rect(cornerRadius: 14))
    }
}
