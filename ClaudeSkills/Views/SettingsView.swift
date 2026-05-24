import SwiftUI

struct SettingsView: View {

    @AppStorage(AppStorageKey.appearance) private var appearanceRaw: String = AppearanceMode.defaultRaw
    @AppStorage(AppStorageKey.signedInUserID)    private var signedInUserID: String    = ""
    @AppStorage(AppStorageKey.signedInUserName)  private var signedInUserName: String  = ""
    @AppStorage(AppStorageKey.signedInUserEmail) private var signedInUserEmail: String = ""

    @State private var showSignOutConfirm = false
    @State private var showContactSheet = false
    @State private var showSignInSheet = false

    private var appearance: Binding<AppearanceMode> {
        Binding(
            get: { AppearanceMode(rawValue: appearanceRaw) ?? .dark },
            set: { appearanceRaw = $0.rawValue }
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
                userSection
                appearanceSection
                aboutSection
                featuresSection
                legalSection
                supportSection
                versionSection
            }
            .scrollContentBackground(.hidden)
            .background { BrandBackground() }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.large)
            .frame(maxWidth: 800)
            .frame(maxWidth: .infinity)
            .confirmationDialog(
                "Sign out of Claude Skills?",
                isPresented: $showSignOutConfirm,
                titleVisibility: .visible
            ) {
                Button("Sign Out", role: .destructive, action: signOut)
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Your favorites and history stay on this device.")
            }
            .sheet(isPresented: $showContactSheet) {
                ContactSupportSheet()
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            }
            .fullScreenCover(isPresented: $showSignInSheet) {
                // Re-present the same Welcome page used on first launch so
                // Sign in with Apple stays the single, consistent entry point.
                WelcomeView {
                    showSignInSheet = false
                }
                .interactiveDismissDisabled(false)
                .overlay(alignment: .topLeading) {
                    Button {
                        showSignInSheet = false
                    } label: {
                        Image(systemName: "xmark")
                            .font(.headline)
                            .padding(10)
                            .background(.ultraThinMaterial, in: .circle)
                            .foregroundStyle(.primary)
                    }
                    .padding(.leading, 16)
                    .padding(.top, 16)
                    .accessibilityLabel("Close sign-in")
                }
            }
        }
    }

    // MARK: - User section

    @ViewBuilder
    private var userSection: some View {
        Section {
            if isSignedIn {
                signedInProfileRow
                Button(role: .destructive) {
                    showSignOutConfirm = true
                } label: {
                    Label("Sign Out", systemImage: "rectangle.portrait.and.arrow.right")
                }
                .accessibilityHint("Sign out of your account on this device")
            } else {
                signedOutProfileRow
                Button {
                    showSignInSheet = true
                } label: {
                    Label("Sign In", systemImage: "person.crop.circle.badge.plus")
                        .foregroundStyle(.tint)
                }
                .accessibilityHint("Opens the welcome screen to sign in with Apple")
            }
        } header: {
            Text("Account")
        } footer: {
            Text(isSignedIn
                 ? "Your favorites and recent skills sync across your devices via iCloud."
                 : "Sign in with Apple from the welcome screen to sync favorites across your devices.")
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
                    .foregroundStyle(.tint)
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
                HStack(spacing: 4) {
                    Image(systemName: "icloud.fill")
                        .font(.caption2)
                    Text("iCloud sync active")
                        .font(.caption)
                }
                .foregroundStyle(.tint)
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
                    .fill(Color.secondary.opacity(0.15))
                    .frame(width: 52, height: 52)
                Image(systemName: "person.crop.circle")
                    .font(.system(size: 30, weight: .regular))
                    .foregroundStyle(.secondary)
            }
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text("Not signed in")
                    .font(.headline)
                    .foregroundStyle(.primary)
                Text("Local-only mode")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Not signed in. Local-only mode.")
    }

    // MARK: - Appearance

    private var appearanceSection: some View {
        Section {
            Picker(selection: appearance) {
                ForEach(AppearanceMode.allCases) { mode in
                    Label(mode.label, systemImage: mode.systemImage)
                        .tag(mode)
                }
            } label: {
                Label("Theme", systemImage: "paintpalette")
            }
            .pickerStyle(.menu)
            .accessibilityLabel("App appearance")
            .accessibilityValue(appearance.wrappedValue.label)
        } header: {
            Text("Appearance")
        } footer: {
            Text("Dark is the default. Choose System to follow your device setting.")
        }
    }

    // MARK: - About

    private var aboutSection: some View {
        Section("About") {
            NavigationLink {
                AboutView()
            } label: {
                Label("About Claude Skills", systemImage: "info.circle")
            }
        }
    }

    // MARK: - Features

    private var featuresSection: some View {
        Section("Features") {
            FeatureRow(symbol: "books.vertical",         title: "5,000+ curated skills")
            FeatureRow(symbol: "sparkles",               title: "Editorial workflows")
            FeatureRow(symbol: "heart",                  title: "Favorites & history")
            FeatureRow(symbol: "magnifyingglass",        title: "Search & Spotlight")
            FeatureRow(symbol: "rectangle.stack.badge.plus", title: "Home Screen widgets")
            FeatureRow(symbol: "icloud",                 title: "iCloud sync")
        }
    }

    // MARK: - Legal

    private var legalSection: some View {
        Section {
            Link(destination: AppLinks.privacyPolicy) {
                HStack {
                    Label("Privacy Policy", systemImage: "hand.raised")
                    Spacer()
                    Image(systemName: "arrow.up.right.square")
                        .foregroundStyle(.tertiary)
                        .font(.subheadline)
                }
            }
            .accessibilityHint("Opens the Privacy Policy in your browser")

            Link(destination: AppLinks.termsOfUse) {
                HStack {
                    Label("Terms of Use", systemImage: "doc.text")
                    Spacer()
                    Image(systemName: "arrow.up.right.square")
                        .foregroundStyle(.tertiary)
                        .font(.subheadline)
                }
            }
            .accessibilityHint("Opens the Terms of Use in your browser")
        } header: {
            Text("Legal")
        } footer: {
            Text("Opens in your default browser.")
        }
    }

    // MARK: - Support

    private var supportSection: some View {
        Section {
            Button {
                showContactSheet = true
            } label: {
                Label("Contact Support", systemImage: "envelope")
            }
            .accessibilityHint("Opens email and other contact options")

            Link(destination: AppLinks.githubRepo) {
                Label {
                    Text("View on GitHub")
                } icon: {
                    Image(systemName: "chevron.left.forwardslash.chevron.right")
                }
            }
            .accessibilityHint("Opens the source repository in your browser")

            Link(destination: AppLinks.landing) {
                Label {
                    Text("Website")
                } icon: {
                    Image(systemName: "safari")
                }
            }
            .accessibilityHint("Opens the Claude Skills website")
        } header: {
            Text("Support")
        }
    }

    // MARK: - Version

    private var versionSection: some View {
        Section {
            LabeledContent("App Version") {
                Text(appVersion)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("App version \(appVersion)")

            LabeledContent("Made by") {
                Text("Claude Skills")
                    .foregroundStyle(.secondary)
            }
        } footer: {
            Text("Claude Skills is an independent app. Not affiliated with, endorsed by, or sponsored by Anthropic.")
                .font(.footnote)
        }
    }

    // MARK: - Sign out

    private func signOut() {
        AccountStore.shared.signOut()
        signedInUserID = ""
        signedInUserName = ""
        signedInUserEmail = ""
    }
}

// MARK: - Feature row

private struct FeatureRow: View {
    let symbol: String
    let title: String

    var body: some View {
        Label {
            Text(title)
                .foregroundStyle(.primary)
        } icon: {
            Image(systemName: symbol)
                .foregroundStyle(.tint)
        }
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

                paragraph("Claude Skills is a curated library of more than five thousand ready-to-use AI prompts and workflows, designed for the way you actually work.")

                paragraph("Every prompt is hand-organized into thirty-five categories — Writing, Coding, Marketing, Productivity, Design, and many more — and surfaced through editorial collections like Editor's Picks, Trending, Productivity, Coding, and Content Creation.")

                paragraph("Open any skill, tap Copy, and paste it into the official Claude app. Or use the Open in Claude action to launch directly into a new conversation with the prompt pre-loaded.")

                sectionTitle("What you can do")
                bullet("Browse 5,000+ prompts by category, tag, or full-text search.")
                bullet("Save favorites and pick up where you left off.")
                bullet("Use system Spotlight to find a skill from anywhere on iPhone, iPad, and Mac.")
                bullet("Add Home Screen widgets for your recently used skills and a daily Featured pick.")
                bullet("Sync favorites and history privately through iCloud across all your devices.")

                sectionTitle("Privacy first")
                paragraph("Your account and favorites live in your private iCloud database. Claude Skills makes no server-side requests of its own. Read the full Privacy Policy in Settings → Legal.")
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
                    .foregroundStyle(.tint)
            }
            .accessibilityHidden(true)

            Text("Claude Skills")
                .font(.title.bold())

            Text("The premium prompt library for Claude")
                .font(.title3)
                .foregroundStyle(.secondary)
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
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func bullet(_ s: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .font(.body)
                .foregroundStyle(.tint)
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
                Section {
                    Link(destination: AppLinks.supportMailto) {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Email Support")
                                Text(AppLinks.supportEmail)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "envelope")
                                .foregroundStyle(.tint)
                        }
                    }
                    .accessibilityHint("Opens Mail to compose a message to support")
                } header: {
                    Text("Get in touch")
                } footer: {
                    Text("We typically reply within 1–2 business days.")
                }

                Section {
                    Link(destination: AppLinks.helpCenter) {
                        Label("Help Center", systemImage: "questionmark.circle")
                    }
                    .accessibilityHint("Opens the Claude Skills help center")

                    Link(destination: AppLinks.releaseNotes) {
                        Label("Release Notes", systemImage: "sparkles")
                    }
                    .accessibilityHint("Opens the release notes page")

                    Link(destination: AppLinks.githubIssues) {
                        Label("Report a Bug", systemImage: "ladybug")
                    }
                    .accessibilityHint("Opens the issue tracker on GitHub")
                } header: {
                    Text("Resources")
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
