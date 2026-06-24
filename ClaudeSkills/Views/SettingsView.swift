import SwiftUI
import SwiftData
import UIKit

struct SettingsView: View {

    @AppStorage(AppStorageKey.appearance)        private var appearanceRaw: String      = AppearanceMode.defaultRaw
    @AppStorage(AppStorageKey.appLanguage)       private var languageRaw: String         = AppLanguage.defaultRaw
    @AppStorage(AppStorageKey.signedInUserID)    private var signedInUserID: String     = ""
    @AppStorage(AppStorageKey.signedInUserName)  private var signedInUserName: String   = ""
    @AppStorage(AppStorageKey.signedInUserEmail) private var signedInUserEmail: String  = ""
    @AppStorage(AppStorageKey.hasSeenWelcomeV3)  private var hasSeenWelcomeV3: Bool     = false
    @AppStorage(AppStorageKey.hasSeenOnboardingV1) private var hasSeenOnboardingV1: Bool = false
    @AppStorage(AppStorageKey.didIndexFullCorpus) private var didIndexFullCorpus: Bool  = false

    @Environment(\.modelContext) private var modelContext
    @Environment(StoreManager.self) private var iap
    @Query private var favorites: [Favorite]
    @Query private var usages: [SkillUsage]

    @State private var showSignOutConfirm = false
    @State private var showDeleteAccountConfirm = false
    @State private var showContactSheet = false
    @State private var showLanguageRestartAlert = false
    @State private var showPaywall = false

    private var appearance: Binding<AppearanceMode> {
        Binding(
            get: { AppearanceMode(rawValue: appearanceRaw) ?? .dark },
            set: { appearanceRaw = $0.rawValue }
        )
    }

    private var language: Binding<AppLanguage> {
        Binding(
            get: { AppLanguage(rawValue: languageRaw) ?? .system },
            set: { newValue in
                let old = AppLanguage(rawValue: languageRaw) ?? .system
                guard old != newValue else { return }
                languageRaw = newValue.rawValue
                applyLanguageOverride(newValue)
                showLanguageRestartAlert = true
            }
        )
    }

    private var isSignedIn: Bool { !signedInUserID.isEmpty }

    private var appVersion: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(v) (\(b))"
    }

    var body: some View {
        NavigationStack {
            Form {
                accountSection
                premiumSection
                appearanceSection
                languageSection
                feedbackSection
                aboutSection
                legalSection
                supportSection
                versionSection
                dangerSection
            }
            .tint(.brandAccent)
            .scrollContentBackground(.hidden)
            .background { BrandBackground() }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.large)
            .frame(maxWidth: 800)
            .frame(maxWidth: .infinity)
            .confirmationDialog(
                "Sign out of Prompts Pro?",
                isPresented: $showSignOutConfirm,
                titleVisibility: .visible
            ) {
                Button("Sign Out", role: .destructive, action: signOut)
                Button("Cancel", role: .cancel) {}
            }
            .confirmationDialog(
                "Delete your account?",
                isPresented: $showDeleteAccountConfirm,
                titleVisibility: .visible
            ) {
                Button("Delete Account", role: .destructive, action: deleteAccount)
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This permanently removes your favorites and history from this device and iCloud. This action cannot be undone.")
            }
            .alert("Restart required", isPresented: $showLanguageRestartAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Quit and reopen Prompts Pro to apply the new language.")
            }
            .sheet(isPresented: $showContactSheet) {
                ContactSupportSheet()
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            }
            .sheet(isPresented: $showPaywall) {
                PaywallView()
            }
        }
    }

    // MARK: - Premium

    @ViewBuilder
    private var premiumSection: some View {
        Section("Premium") {
            if iap.isPremium {
                HStack(spacing: 12) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.body)
                        .frame(width: 26, height: 26)
                        .foregroundStyle(Color.brandAccent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Premium unlocked")
                            .foregroundStyle(.primary)
                        Text("You have full access to all prompts.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Premium unlocked. You have full access to all prompts.")
            } else {
                Button {
                    showPaywall = true
                } label: {
                    SettingsRow(icon: "crown.fill", title: "Upgrade to Premium")
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens the upgrade options")
            }

            Button {
                Task { await iap.restorePurchases() }
            } label: {
                SettingsRow(icon: "arrow.clockwise", title: "Restore Purchases")
            }
            .buttonStyle(.plain)
            .accessibilityHint("Restores a previous Lifetime or subscription purchase")
        }
    }

    // MARK: - Account (read-only)

    @ViewBuilder
    private var accountSection: some View {
        Section("Account") {
            if isSignedIn {
                signedInProfileRow
            } else {
                signedOutProfileRow
            }
        }
    }

    private var signedInProfileRow: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(Color.brandAccent.opacity(0.18))
                    .frame(width: 52, height: 52)
                Image(systemName: "person.crop.circle.fill")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(Color.brandAccent)
            }
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(signedInUserName.isEmpty ? "Signed in with Apple" : signedInUserName)
                    .font(.headline)
                    .foregroundStyle(.primary)
                if !signedInUserEmail.isEmpty {
                    Text(signedInUserEmail)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Signed in as \(signedInUserName.isEmpty ? "Apple user" : signedInUserName).")
    }

    private var signedOutProfileRow: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(Color.brandAccent.opacity(0.12))
                    .frame(width: 52, height: 52)
                Image(systemName: "person.crop.circle")
                    .font(.system(size: 30, weight: .regular))
                    .foregroundStyle(Color.brandAccent)
            }
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text("Not signed in")
                    .font(.headline)
                    .foregroundStyle(.primary)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Not signed in.")
    }

    // MARK: - Appearance

    private var appearanceSection: some View {
        Section("Appearance") {
            HStack {
                SettingsRow(icon: "paintpalette", title: "Theme")
                Spacer()
                Picker("", selection: appearance) {
                    ForEach(AppearanceMode.allCases) { mode in
                        Label(mode.label, systemImage: mode.systemImage)
                            .tag(mode)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .tint(Color.brandAccent)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Theme")
            .accessibilityValue(appearance.wrappedValue.label)
        }
    }

    // MARK: - Language

    private var languageSection: some View {
        Section("Language") {
            HStack {
                SettingsRow(icon: "globe", title: "App Language")
                Spacer()
                Picker("", selection: language) {
                    ForEach(AppLanguage.allCases) { lang in
                        Text(lang.label).tag(lang)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .tint(Color.brandAccent)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("App Language")
            .accessibilityValue(language.wrappedValue.label)
        }
    }

    // MARK: - Feedback (Rate App)

    private var feedbackSection: some View {
        Section("Feedback") {
            Button {
                ReviewPrompter.requestRatingNow()
            } label: {
                SettingsRow(icon: "star", title: "Rate Prompts Pro", trailingExternal: true)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the rating prompt or the App Store page")
        }
    }

    // MARK: - About

    private var aboutSection: some View {
        Section("About") {
            NavigationLink {
                AboutView()
            } label: {
                SettingsRow(icon: "info.circle", title: "About Prompts Pro")
            }
        }
    }

    // MARK: - Legal

    private var legalSection: some View {
        Section("Legal") {
            Button {
                UIApplication.shared.open(AppLinks.privacyPolicy)
            } label: {
                SettingsRow(icon: "hand.raised", title: "Privacy Policy", trailingExternal: true)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the Privacy Policy in your browser")

            Button {
                UIApplication.shared.open(AppLinks.termsOfUse)
            } label: {
                SettingsRow(icon: "doc.text", title: "Terms of Use", trailingExternal: true)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the Terms of Use in your browser")
        }
    }

    // MARK: - Support

    private var supportSection: some View {
        Section("Support") {
            Button {
                showContactSheet = true
            } label: {
                SettingsRow(icon: "envelope", title: "Contact Support")
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens email and other contact options")

            Button {
                UIApplication.shared.open(AppLinks.landing)
            } label: {
                SettingsRow(icon: "safari", title: "Website", trailingExternal: true)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the Prompts Pro website")
        }
    }

    // MARK: - Version

    private var versionSection: some View {
        Section {
            LabeledContent("App Version") {
                Text(appVersion)
                    .foregroundStyle(.primary)
                    .monospacedDigit()
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("App version \(appVersion)")

            LabeledContent("Made by") {
                Text("Prompts Pro")
                    .foregroundStyle(.primary)
            }
        } footer: {
            Text("Prompts Pro is an independent app. Not affiliated with, endorsed by, or sponsored by Anthropic.")
                .font(.footnote)
        }
    }

    // MARK: - Danger zone (bottom)
    //
    // Both destructive actions live at the very bottom of Settings so they
    // are clearly separated from regular configuration. Sign Out is a quick
    // one-tap confirm; Delete Account is a full wipe with explanatory
    // confirmation copy.

    @ViewBuilder
    private var dangerSection: some View {
        Section {
            if isSignedIn {
                Button {
                    showSignOutConfirm = true
                } label: {
                    SettingsRow(
                        icon: "rectangle.portrait.and.arrow.right",
                        title: "Sign Out",
                        tint: Color(.systemRed),
                        titleColor: Color(.systemRed)
                    )
                }
                .buttonStyle(.plain)
                .accessibilityHint("Sign out of your account on this device")
            }

            Button {
                showDeleteAccountConfirm = true
            } label: {
                SettingsRow(
                    icon: "trash",
                    title: "Delete Account",
                    tint: Color(.systemRed),
                    titleColor: Color(.systemRed)
                )
            }
            .buttonStyle(.plain)
            .accessibilityHint("Permanently delete your account and all data from this device and iCloud")
        }
    }

    // MARK: - Language override

    /// Writes the chosen language into `AppleLanguages` so iOS's
    /// localization machinery picks it up on next launch. `nil` removes
    /// the override and falls back to the user's system preferences.
    private func applyLanguageOverride(_ lang: AppLanguage) {
        let defaults = UserDefaults.standard
        if let code = lang.localeCode {
            defaults.set([code], forKey: "AppleLanguages")
        } else {
            defaults.removeObject(forKey: "AppleLanguages")
        }
    }

    // MARK: - Sign out / Delete

    private func signOut() {
        AccountStore.shared.signOut()
        signedInUserID = ""
        signedInUserName = ""
        signedInUserEmail = ""
        // Bounce the user back to the Welcome screen so the next step is
        // an explicit sign-in or "Continue without signing in" — matches
        // the behavior of most iOS apps with optional accounts. Onboarding
        // stays completed since the user has already seen those three pages.
        hasSeenWelcomeV3 = false
    }

    /// Permanent account deletion — Apple Guideline 5.1.1(v).
    /// Wipes all user-generated data (favorites + usage history) from the
    /// local store (which is the CloudKit private DB mirror, so it
    /// propagates), signs the user out, and resets the welcome flag so the
    /// next launch lands on the Welcome screen as a fresh install would.
    private func deleteAccount() {
        // 1. Wipe SwiftData (CloudKit mirrors this delete to the user's iCloud)
        for fav in favorites { modelContext.delete(fav) }
        for use in usages    { modelContext.delete(use) }
        try? modelContext.save()

        // 2. Sign out (Keychain + AppStorage mirrors)
        AccountStore.shared.signOut()
        signedInUserID = ""
        signedInUserName = ""
        signedInUserEmail = ""

        // 3. Reset onboarding so the next launch shows Welcome
        hasSeenWelcomeV3 = false
        hasSeenOnboardingV1 = false

        // 4. Force a fresh Spotlight reindex on next launch
        didIndexFullCorpus = false
    }
}

// MARK: - SettingsRow
//
// Shared row primitive for Settings. Guarantees consistent icon size, icon
// colour (brand accent by default, systemRed for destructive actions), and
// primary text colour regardless of whether the row is inside a Button,
// Link, or NavigationLink (`.buttonStyle(.plain)` on the parent stops
// SwiftUI from tinting the contents).

private struct SettingsRow: View {
    let icon: String
    let title: LocalizedStringKey
    var tint: Color = .brandAccent
    var titleColor: Color = .primary
    var trailingExternal: Bool = false

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.body)
                .frame(width: 26, height: 26)
                .foregroundStyle(tint)

            Text(title)
                .foregroundStyle(titleColor)
                .font(.body)

            Spacer(minLength: 0)

            if trailingExternal {
                Image(systemName: "arrow.up.right.square")
                    .foregroundStyle(.tertiary)
                    .font(.subheadline)
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(title)
    }
}

// MARK: - About

private struct AboutView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                hero
                    .padding(.top, 8)

                paragraph("Prompts Pro is a curated library of more than five thousand ready-to-use AI prompts and workflows, designed for the way you actually work.")

                paragraph("Every prompt is hand-organized into thirty-five categories — Writing, Coding, Marketing, Productivity, Design, and many more — and surfaced through editorial collections like Editor's Picks, Trending, Productivity, Coding, and Content Creation.")

                paragraph("Open any skill, tap Copy, and paste it into the official Claude app. Or use the Open in Claude action to launch directly into a new conversation with the prompt pre-loaded.")

                sectionTitle("What you can do")
                bullet("Browse 5,000+ prompts by category, tag, or full-text search.")
                bullet("Save favorites and pick up where you left off.")
                bullet("Use system Spotlight to find a skill from anywhere on iPhone, iPad, and Mac.")
                bullet("Add Home Screen widgets for your recently used skills and a daily Featured pick.")
                bullet("Sync favorites and history privately through iCloud across all your devices.")

                sectionTitle("Privacy first")
                paragraph("Your account and favorites live in your private iCloud database. Prompts Pro makes no server-side requests of its own. Read the full Privacy Policy in Settings → Legal.")
            }
            .padding(20)
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
        .scrollContentBackground(.hidden)
        .background { BrandBackground() }
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var hero: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(Color.brandAccent.opacity(0.18))
                    .frame(width: 96, height: 96)
                Image(systemName: "sparkles")
                    .font(.system(size: 44, weight: .semibold))
                    .foregroundStyle(Color.brandAccent)
            }
            .accessibilityHidden(true)

            Text("Prompts Pro")
                .font(.title.bold())

            Text("The premium prompt library for Claude")
                .font(.title3)
                .foregroundStyle(.primary)
        }
        .frame(maxWidth: .infinity, alignment: .center)
    }

    @ViewBuilder
    private func sectionTitle(_ s: String) -> some View {
        Text(s)
            .font(.title3.weight(.semibold))
            .padding(.top, 4)
            .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder
    private func paragraph(_ s: String) -> some View {
        Text(s)
            .font(.body)
            .foregroundStyle(.primary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func bullet(_ s: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .font(.body)
                .foregroundStyle(Color.brandAccent)
                .accessibilityHidden(true)
            Text(s)
                .font(.body)
                .foregroundStyle(.primary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Contact sheet

private struct ContactSupportSheet: View {

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Get in touch") {
                    Button {
                        UIApplication.shared.open(AppLinks.supportMailto)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "envelope")
                                .font(.body)
                                .frame(width: 26, height: 26)
                                .foregroundStyle(Color.brandAccent)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Email Support")
                                    .foregroundStyle(.primary)
                                Text(AppLinks.supportEmail)
                                    .font(.caption)
                                    .foregroundStyle(.primary.opacity(0.7))
                            }
                            Spacer(minLength: 0)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Opens Mail to compose a message to support")
                }

                Section("Resources") {
                    Button {
                        UIApplication.shared.open(AppLinks.helpCenter)
                    } label: {
                        SettingsRow(icon: "questionmark.circle", title: "Help Center", trailingExternal: true)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Opens the Prompts Pro help center")

                    Button {
                        UIApplication.shared.open(AppLinks.releaseNotes)
                    } label: {
                        SettingsRow(icon: "sparkles", title: "Release Notes", trailingExternal: true)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Opens the release notes page")

                    Button {
                        UIApplication.shared.open(AppLinks.githubIssues)
                    } label: {
                        SettingsRow(icon: "ladybug", title: "Report a Bug", trailingExternal: true)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Opens the issue tracker on GitHub")
                }
            }
            .scrollContentBackground(.hidden)
            .background { BrandBackground() }
            .navigationTitle("Contact")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
