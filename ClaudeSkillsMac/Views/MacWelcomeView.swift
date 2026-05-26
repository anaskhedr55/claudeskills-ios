import SwiftUI
import AuthenticationServices

// MARK: - MacWelcomeView
//
// First-launch welcome sheet for Mac. Same hero / messaging as the iOS
// Welcome screen but laid out for a desktop sheet rather than a full-
// screen iPhone canvas. Sign-in-with-Apple is supported on macOS via
// AuthenticationServices, with a skip path for local-only mode.

struct MacWelcomeView: View {

    let onFinish: () -> Void

    @AppStorage(AppStorageKey.signedInUserName)  private var signedInUserName: String  = ""
    @AppStorage(AppStorageKey.signedInUserEmail) private var signedInUserEmail: String = ""
    @AppStorage(AppStorageKey.signedInUserID)    private var signedInUserID: String    = ""
    @AppStorage(AppStorageKey.hasSeenWelcomeV2)  private var hasSeenWelcomeV2 = false

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack {
            Color(nsColor: .windowBackgroundColor)
                .ignoresSafeArea()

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
                Spacer(minLength: 12)

                hero.padding(.bottom, 28)
                titleBlock.padding(.bottom, 28)

                Spacer(minLength: 8)

                ctaStack.padding(.bottom, 16)
                legalFooter.padding(.bottom, 12)
            }
            .frame(maxWidth: 460)
            .padding(.horizontal, 28)
        }
    }

    private var hero: some View {
        ZStack {
            Circle()
                .fill(.ultraThinMaterial)
                .frame(width: 116, height: 116)
                .overlay(
                    Circle().stroke(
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

    private var titleBlock: some View {
        VStack(spacing: 6) {
            Text("Welcome to")
                .font(.system(.title, design: .default, weight: .semibold))
                .foregroundStyle(.secondary)

            Text("Claude Skills")
                .font(.system(.largeTitle, design: .default, weight: .bold))
                .foregroundStyle(.primary)

            Text("Discover, save, and use powerful Claude workflows — now on your Mac.")
                .font(.title3)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.top, 8)
                .padding(.horizontal, 12)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private var ctaStack: some View {
        VStack(spacing: 12) {
            SignInWithAppleButton(.continue, onRequest: { request in
                request.requestedScopes = [.fullName, .email]
            }, onCompletion: handleSignIn)
            .signInWithAppleButtonStyle(scheme == .dark ? .white : .black)
            .frame(height: 44)
            .clipShape(.rect(cornerRadius: 10))
            .accessibilityLabel("Continue with Apple")

            Button("Continue without signing in", action: skipSignIn)
                .buttonStyle(.plain)
                .font(.body.weight(.medium))
                .foregroundStyle(.secondary)
                .padding(.top, 4)
        }
    }

    private var legalFooter: some View {
        VStack(spacing: 8) {
            Text("Independent app — not affiliated with Anthropic.")
                .font(.caption2)
                .foregroundStyle(.tertiary)

            Text(try! AttributedString(
                markdown: "By continuing, you agree to our [Terms of Use](\(AppLinks.termsOfUse.absoluteString)) and [Privacy Policy](\(AppLinks.privacyPolicy.absoluteString))."
            ))
            .font(.footnote)
            .foregroundStyle(.secondary)
            .tint(.brandAccent)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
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
            break
        }
    }

    private func skipSignIn() {
        finish()
    }

    private func finish() {
        hasSeenWelcomeV2 = true
        onFinish()
    }
}
