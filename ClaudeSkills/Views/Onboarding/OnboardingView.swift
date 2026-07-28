import SwiftUI

// MARK: - OnboardingView
//
// Three-page paged onboarding shown on first launch only. Sits in front of
// the Welcome (sign-in) screen — once the user taps "Get Started" we set
// `hasSeenOnboardingV1` and the Welcome cover takes over.
//
// Layout per page:
//   • Top safe area + breathing
//   • Animated SF Symbol hero in a frosted-glass disc
//   • Bold headline + softer subtitle
//   • Bottom: page dots + primary CTA (Next / Get Started) + Skip text button
//
// Animations use SF Symbols' built-in effects (.bounce, .pulse, .variableColor)
// so they're hardware-accelerated and feel native on iOS 17+.

struct OnboardingView: View {

    let onFinish: () -> Void

    @State private var page: Int = 0
    @State private var animateHero = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.horizontalSizeClass) private var hSizeClass

    private let pages: [OnboardingPage] = [
        OnboardingPage(
            symbol: "sparkles",
            headlineKey: "Discover Prompt Mint",
            bodyKey: "Thousands of ready-to-use AI prompts, organized by category and ready when you are."
        ),
        OnboardingPage(
            symbol: "heart.fill",
            headlineKey: "Save & Organize Favorites",
            bodyKey: "Heart the prompts you love. Sync across iPhone, iPad, and Mac with private iCloud."
        ),
        OnboardingPage(
            symbol: "arrow.up.right.square.fill",
            headlineKey: "Copy Prompts & Open in Claude",
            bodyKey: "One tap puts the prompt on your clipboard and sends you straight to the Claude app."
        ),
    ]

    private var maxContentWidth: CGFloat {
        hSizeClass == .regular ? 480 : .infinity
    }

    var body: some View {
        ZStack {
            BrandBackground()

            // Soft brand wash behind the hero so each page has a sense of depth.
            RadialGradient(
                colors: [
                    Color.brandAccent.opacity(0.20),
                    Color.brandAccent.opacity(0.04),
                    .clear,
                ],
                center: UnitPoint(x: 0.5, y: 0.28),
                startRadius: 30,
                endRadius: 520
            )
            .blur(radius: 30)
            .ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer(minLength: 24)

                TabView(selection: $page) {
                    ForEach(Array(pages.enumerated()), id: \.offset) { index, page in
                        OnboardingPageView(page: page, isActive: index == self.page)
                            .tag(index)
                            .padding(.horizontal, 28)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .frame(maxWidth: maxContentWidth)
                .frame(maxWidth: .infinity)

                Spacer(minLength: 12)

                pageIndicator
                    .padding(.bottom, 24)

                ctaButton
                    .padding(.horizontal, 28)
                    .padding(.bottom, 14)

                skipButton
                    .padding(.bottom, 8)
            }
            .frame(maxWidth: maxContentWidth)
            .frame(maxWidth: .infinity)
        }
        .animation(.easeInOut(duration: 0.25), value: page)
    }

    // MARK: - Page indicator

    private var pageIndicator: some View {
        HStack(spacing: 8) {
            ForEach(0..<pages.count, id: \.self) { index in
                Capsule()
                    .fill(index == page ? Color.brandAccent : Color.secondary.opacity(0.3))
                    .frame(width: index == page ? 22 : 8, height: 8)
                    .animation(.spring(response: 0.4, dampingFraction: 0.8), value: page)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Page \(page + 1) of \(pages.count)")
    }

    // MARK: - CTA button

    private var ctaButton: some View {
        Button {
            if page < pages.count - 1 {
                withAnimation(.easeInOut(duration: 0.3)) {
                    page += 1
                }
            } else {
                finish()
            }
        } label: {
            Text(page < pages.count - 1 ? "Next" : "Get Started")
                .font(.body.weight(.semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.brandAccent)
                )
        }
        .buttonStyle(.plain)
        .accessibilityHint(page < pages.count - 1 ? "Go to the next page" : "Finish onboarding")
    }

    // MARK: - Skip

    private var skipButton: some View {
        Button("Skip", action: finish)
            .font(.body.weight(.medium))
            .foregroundStyle(.secondary)
            .frame(height: 36)
            .accessibilityHint("Skip onboarding")
    }

    private func finish() {
        onFinish()
    }
}

// MARK: - Page model

private struct OnboardingPage {
    let symbol: String
    let headlineKey: LocalizedStringKey
    let bodyKey: LocalizedStringKey
}

// MARK: - Single page view
//
// The hero icon uses SF Symbols' .symbolEffect modifiers so each page
// animates naturally as it becomes active. `isActive` lets us restart
// the effect when the user pages forward.

private struct OnboardingPageView: View {

    let page: OnboardingPage
    let isActive: Bool

    @Environment(\.colorScheme) private var scheme
    @State private var pulse = false

    var body: some View {
        VStack(spacing: 32) {
            Spacer(minLength: 12)

            heroIcon

            VStack(spacing: 14) {
                Text(page.headlineKey)
                    .font(.system(.title, design: .default, weight: .bold))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                Text(page.bodyKey)
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 8)
            }

            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private var heroIcon: some View {
        ZStack {
            Circle()
                .fill(.ultraThinMaterial)
                .frame(width: 140, height: 140)
                .overlay(
                    Circle()
                        .stroke(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(scheme == .dark ? 0.20 : 0.08),
                                    Color.white.opacity(0.02),
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 1
                        )
                )

            if page.symbol == "sparkles" {
                // Page 1 shows the Prompt Mint brand mark instead of an SF Symbol.
                Image("BrandLogo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 96, height: 96)
                    .scaleEffect(isActive ? 1.0 : 0.9)
                    .animation(.spring(response: 0.5, dampingFraction: 0.6), value: isActive)
            } else {
                Image(systemName: page.symbol)
                    .font(.system(size: 64, weight: .semibold))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Color.brandAccent, Color.brandAccent.opacity(0.7)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .symbolEffect(.bounce, options: .nonRepeating, value: isActive)
                    .symbolEffect(.pulse.byLayer, options: .repeat(.continuous), isActive: isActive)
            }
        }
        .accessibilityHidden(true)
    }
}
