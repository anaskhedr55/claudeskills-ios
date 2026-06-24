import SwiftUI
import AuthenticationServices

// MARK: - WelcomeView
//
// Single-screen auth gate shown on first launch and any subsequent launch
// where `hasSeenWelcomeV3 == false`. Strict Apple HIG: centered hero,
// quiet typography, two CTAs + a soft skip, small legal footer with
// linked Terms / Privacy.

struct WelcomeView: View {

    let onFinish: () -> Void

    @AppStorage(AppStorageKey.signedInUserName)  private var signedInUserName: String  = ""
    @AppStorage(AppStorageKey.signedInUserEmail) private var signedInUserEmail: String = ""
    @AppStorage(AppStorageKey.signedInUserID)    private var signedInUserID: String    = ""
    @AppStorage(AppStorageKey.hasSeenWelcomeV3)  private var hasSeenWelcomeV3 = false

    @Environment(\.colorScheme) private var scheme
    @Environment(\.horizontalSizeClass) private var hSizeClass


    private var maxContentWidth: CGFloat {
        hSizeClass == .regular ? 460 : .infinity
    }

    var body: some View {
        NavigationStack {
            content
        }
    }

    @ViewBuilder
    private var content: some View {
        ZStack {
            BrandBackground()

            // Soft brand wash behind the hero so it never feels flat,
            // even when the user's appearance switches to Light.
            RadialGradient(
                colors: [
                    Color.brandAccent.opacity(0.20),
                    Color.brandAccent.opacity(0.04),
                    .clear
                ],
                center: UnitPoint(x: 0.5, y: 0.28),
                startRadius: 30,
                endRadius: 520
            )
            .blur(radius: 30)
            .ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer(minLength: 32)

                hero
                    .padding(.bottom, 32)

                titleBlock
                    .padding(.bottom, 36)

                Spacer(minLength: 8)

                ctaStack
                    .padding(.bottom, 14)

                legalFooter
                    .padding(.bottom, 4)
            }
            .frame(maxWidth: maxContentWidth)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 28)
            .safeAreaPadding(.top, 12)
        }
    }

    // MARK: - Hero

    private var hero: some View {
        ZStack {
            Circle()
                .fill(.ultraThinMaterial)
                .frame(width: 116, height: 116)
                .overlay(
                    Circle()
                        .stroke(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(scheme == .dark ? 0.20 : 0.08),
                                    Color.white.opacity(0.02)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 1
                        )
                )

            Image(systemName: "sparkles")
                .font(.system(size: 52, weight: .semibold))
                .foregroundStyle(
                    LinearGradient(
                        colors: [Color.brandAccent, Color.brandAccent.opacity(0.7)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
        }
        .accessibilityHidden(true)
    }

    // MARK: - Title block

    private var titleBlock: some View {
        VStack(spacing: 6) {
            Text("Welcome to")
                .font(.system(.title, design: .default, weight: .semibold))
                .foregroundStyle(.secondary)

            Text("Prompts Pro")
                .font(.system(.largeTitle, design: .default, weight: .bold))
                .foregroundStyle(.primary)

            Text("Discover thousands of high-quality AI prompts for writing, coding, business, marketing, productivity, design, education, and more.")
                .font(.title3)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.top, 10)
                .padding(.horizontal, 12)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Welcome to Prompts Pro. Discover thousands of high-quality AI prompts for writing, coding, business, marketing, productivity, design, education, and more.")
        .accessibilityAddTraits(.isHeader)
    }

    // MARK: - CTA stack
    //
    // Sign in with Apple is the single sign-in path — covers both email
    // (via "Share My Email") and private relay (via "Hide My Email")
    // through Apple's official flow. No backend, no password.

    private var ctaStack: some View {
        VStack(spacing: 12) {
            SignInWithAppleButton(.continue, onRequest: { request in
                request.requestedScopes = [.fullName, .email]
            }, onCompletion: handleSignIn)
            .signInWithAppleButtonStyle(scheme == .dark ? .white : .black)
            .frame(height: 52)
            .clipShape(.rect(cornerRadius: 14))
            .accessibilityLabel("Continue with Apple")
            .accessibilityHint("Sign in with your Apple ID, with the option to share or hide your email")

            Button("Continue without signing in", action: skipSignIn)
                .font(.body.weight(.medium))
                .foregroundStyle(.secondary)
                .frame(height: 38)
                .padding(.top, 4)
                .accessibilityHint("Use Prompts Pro without an account")
        }
    }

    // MARK: - Legal footer
    //
    // Single Markdown Text with brand-tinted Links that open in Safari.
    // `Text` wraps naturally; SwiftUI's `Link` opens externally by default
    // on iOS/macOS, so no openURL routing needed.

    private var legalFooter: some View {
        VStack(spacing: 8) {
            // Anthropic disclaimer — visible on first launch so reviewers
            // and users see the non-affiliation immediately. Reduces 5.2
            // trademark risk at App Review time.
            Text("Independent app — not affiliated with Anthropic.")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .accessibilityLabel("Prompts Pro is an independent app. It is not affiliated with, endorsed by, or sponsored by Anthropic.")

            // Terms / Privacy links — open externally in Safari
            Text(try! AttributedString(
                markdown: "By continuing, you agree to our [Terms of Use](\(AppLinks.termsOfUse.absoluteString)) and [Privacy Policy](\(AppLinks.privacyPolicy.absoluteString))."
            ))
            .font(.footnote)
            .foregroundStyle(.secondary)
            .tint(.brandAccent)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("By continuing, you agree to our Terms of Use and Privacy Policy. Tap the links to read each, in Safari.")
        }
    }

    // MARK: - Actions

    private func handleSignIn(_ result: Result<ASAuthorization, Error>) {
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
            finish()
        case .failure:
            break // user cancelled or error — stay on Welcome
        }
    }

    private func skipSignIn() {
        finish()
    }

    private func finish() {
        hasSeenWelcomeV3 = true
        onFinish()
    }
}
