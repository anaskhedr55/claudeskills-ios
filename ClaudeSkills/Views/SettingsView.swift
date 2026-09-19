import SwiftUI
import SwiftData
import UIKit

struct SettingsView: View {

    @AppStorage(AppStorageKey.appearance)        private var appearanceRaw: String      = AppearanceMode.defaultRaw
    @AppStorage(AppStorageKey.signedInUserID)    private var signedInUserID: String     = ""
    @AppStorage(AppStorageKey.signedInUserName)  private var signedInUserName: String   = ""
    @AppStorage(AppStorageKey.signedInUserEmail) private var signedInUserEmail: String  = ""
    @AppStorage(AppStorageKey.hasSeenWelcomeV2)  private var hasSeenWelcomeV2: Bool     = false
    @AppStorage(AppStorageKey.didIndexFullCorpus) private var didIndexFullCorpus: Bool  = false
    @AppStorage(AppStorageKey.appLanguage)       private var languageRaw: String       = AppLanguage.system.rawValue

    @State private var showRestartNotice = false

    @Environment(\.modelContext) private var modelContext
    @Query private var favorites: [Favorite]
    @Query private var usages: [SkillUsage]

    @Environment(StoreManager.self) private var storeManager

    @State private var showSignOutConfirm = false
    @State private var showDeleteAccountConfirm = false
    @State private var showContactSheet = false
    @State private var showPaywall = false

    private var appearance: Binding<AppearanceMode> {
        Binding(
            get: { AppearanceMode(rawValue: appearanceRaw) ?? .dark },
            set: { appearanceRaw = $0.rawValue }
        )
    }

    /// Changing this writes `AppleLanguages`, which only takes effect on the
    /// next cold start — hence the restart prompt.
    private var language: Binding<AppLanguage> {
        Binding(
            get: { AppLanguage(rawValue: languageRaw) ?? .system },
            set: {
                languageRaw = $0.rawValue
                $0.apply()
                showRestartNotice = true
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
                upgradeSection
                appearanceSection
                notificationsSection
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
            .alert("Restart required", isPresented: $showRestartNotice) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Quit and reopen Prompt Mint to apply the new language.")
            }
            .confirmationDialog(
                "Sign out of Prompt Mint?",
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
            .sheet(isPresented: $showContactSheet) {
                ContactSupportSheet()
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            }
            .sheet(isPresented: $showPaywall) {
                PaywallView()
                    .environment(storeManager)
                    .presentationDetents([.large])
            }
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
                        .foregroundStyle(.primary)
                }
                HStack(spacing: 4) {
                    Image(systemName: "icloud.fill")
                        .font(.caption2)
                    Text("iCloud sync active")
                        .font(.caption)
                }
                .foregroundStyle(Color.brandAccent)
                .padding(.top, 2)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Signed in as \(signedInUserName.isEmpty ? "Apple user" : signedInUserName). iCloud sync active.")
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
                Text("Local-only mode")
                    .font(.subheadline)
                    .foregroundStyle(.primary)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Not signed in. Local-only mode.")
    }

    // MARK: - Premium upgrade

    @ViewBuilder
    private var upgradeSection: some View {
        if !storeManager.isPremium {
            Section {
                Button {
                    showPaywall = true
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "crown.fill")
                            .font(.body)
                            .frame(width: 26, height: 26)
                            .foregroundStyle(Color.brandAccent)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Unlock All Prompts")
                                .foregroundStyle(.primary)
                                .font(.body)
                            Text("Lifetime $1.99 · Weekly $0.99/wk")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .foregroundStyle(.tertiary)
                            .font(.subheadline)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens upgrade options for full access to all 5,500+ prompts")
            } footer: {
                Text("Free users can open 3 prompts. Upgrade for unlimited access.")
                    .font(.footnote)
            }
        }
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

            HStack {
                SettingsRow(icon: "globe", title: "App Language")
                Spacer()
                Picker("", selection: language) {
                    ForEach(AppLanguage.allCases) { lang in
                        Text(lang.title).tag(lang)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .tint(Color.brandAccent)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("App Language")
            .accessibilityValue(language.wrappedValue.title)
        }
    }

    // MARK: - Notifications

    private var notificationsSection: some View {
        Section("Notifications") {
            Toggle(isOn: Binding(
                get: { NotificationManager.shared.isDailyReminderEnabled },
                set: { NotificationManager.shared.isDailyReminderEnabled = $0 }
            )) {
                SettingsRow(icon: "bell.badge", title: "Daily prompt reminder")
            }
            .tint(Color.brandAccent)
            .accessibilityLabel("Daily prompt reminder")
        }
    }

    // MARK: - About

    private var aboutSection: some View {
        Section("About") {
            NavigationLink {
                AboutView()
            } label: {
                SettingsRow(icon: "info.circle", title: "About Prompt Mint")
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
                UIApplication.shared.open(AppLinks.rateApp)
            } label: {
                SettingsRow(icon: "star", title: "Rate Prompt Mint", trailingExternal: true)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the App Store to rate Prompt Mint")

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
            .accessibilityHint("Opens the Prompt Mint website")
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
                Text("Prompt Mint")
                    .foregroundStyle(.primary)
            }
        } footer: {
            Text("Prompt Mint is an independent app. Not affiliated with, endorsed by, or sponsored by Anthropic.")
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

    // MARK: - Sign out / Delete

    private func signOut() {
        AccountStore.shared.signOut()
        signedInUserID = ""
        signedInUserName = ""
        signedInUserEmail = ""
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
        hasSeenWelcomeV2 = false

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
    // LocalizedStringKey, not String: Text(String) renders verbatim and
    // skips the catalogue, leaving these rows English on an Arabic device.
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

                paragraph("Prompt Mint is a curated library of more than 5,500 ready-to-use AI prompts and workflows, designed for the way you actually work.")

                paragraph("Every prompt is hand-organized into thirty-five categories — Writing, Coding, Marketing, Productivity, Design, and many more — and surfaced through editorial collections like Editor's Picks, Trending, Productivity, Coding, and Content Creation.")

                paragraph("Open any prompt, tap Copy, and paste it into the official Claude app. Or use the Open in Claude action to launch directly into a new conversation with the prompt pre-loaded.")

                sectionTitle("What you can do")
                bullet("Browse 5,500+ prompts by category, tag, or full-text search.")
                bullet("Save favorites and pick up where you left off.")
                bullet("Use system Spotlight to find a prompt from anywhere on iPhone, iPad, and Mac.")
                bullet("Add Home Screen widgets for your recently used prompts and a daily Featured pick.")
                bullet("Sync favorites and history privately through iCloud across all your devices.")

                sectionTitle("Privacy first")
                paragraph("Your account and favorites live in your private iCloud database. Prompt Mint makes no server-side requests of its own. Read the full Privacy Policy in Settings → Legal.")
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
            Image("AppLogo")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 96, height: 96)
                .clipShape(.rect(cornerRadius: 22, style: .continuous))
                .shadow(color: .black.opacity(0.2), radius: 12, y: 6)
                .accessibilityHidden(true)

            Text("Prompt Mint")
                .font(.title.bold())

            Text("The premium prompt library")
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
                        UIApplication.shared.open(
                            AppLinks.supportMailto(diagnostics: StoreManager.shared.diagnosticSummary)
                        )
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
                    .accessibilityHint("Opens the Prompt Mint help center")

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
