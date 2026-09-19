import SwiftUI
import SwiftData
import AppKit

// MARK: - MacSettingsView
//
// Desktop Settings with tabbed sections (Account, Appearance, About,
// Legal, Support). Used both as the content column when the user picks
// Settings in the sidebar, and inside the standard `Settings { … }`
// scene that ⌘, opens.

struct MacSettingsView: View {

    @AppStorage(AppStorageKey.appearance)        private var appearanceRaw: String      = AppearanceMode.defaultRaw
    @AppStorage(AppStorageKey.signedInUserID)    private var signedInUserID: String     = ""
    @AppStorage(AppStorageKey.signedInUserName)  private var signedInUserName: String   = ""
    @AppStorage(AppStorageKey.signedInUserEmail) private var signedInUserEmail: String  = ""
    @AppStorage(AppStorageKey.hasSeenWelcomeV2)  private var hasSeenWelcomeV2: Bool     = false
    @AppStorage(AppStorageKey.appLanguage)       private var languageRaw: String        = AppLanguage.system.rawValue

    @State private var showRestartNotice = false

    @Environment(\.modelContext) private var modelContext
    @Environment(StoreManager.self) private var iap
    @Query private var favorites: [Favorite]
    @Query private var usages: [SkillUsage]

    @State private var showSignOutConfirm = false
    @State private var showDeleteAccountConfirm = false
    @State private var showLegal: LegalSheet?
    @State private var showPaywall = false
    @State private var selectedTab: SettingsTab = .general

    private enum LegalSheet: String, Identifiable {
        case privacy, terms
        var id: String { rawValue }
    }

    enum SettingsTab: String, CaseIterable, Identifiable {
        case general, account, about
        var id: String { rawValue }
        var title: String {
            switch self {
            case .general: String(localized: "General")
            case .account: String(localized: "Account")
            case .about:   String(localized: "About")
            }
        }
        var systemImage: String {
            switch self {
            case .general: "gearshape"
            case .account: "person.crop.circle"
            case .about:   "info.circle"
            }
        }
    }

    private var isSignedIn: Bool { !signedInUserID.isEmpty }

    private var appearance: Binding<AppearanceMode> {
        Binding(
            get: { AppearanceMode(rawValue: appearanceRaw) ?? .dark },
            set: { appearanceRaw = $0.rawValue }
        )
    }

    /// Writes AppleLanguages, which AppKit reads only at launch — hence the
    /// restart notice rather than a live switch.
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

    private var appVersion: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(v) (\(b))"
    }

    var body: some View {
        VStack(spacing: 0) {
            MacPageHeader(
                icon: "gearshape",
                title: String(localized: "Settings"),
                subtitle: String(localized: "Theme, account, and app preferences")
            )

            SettingsSegmentedPicker(selection: $selectedTab)
                .padding(.horizontal, 24)
                .padding(.bottom, 16)

            ScrollView {
                Group {
                    switch selectedTab {
                    case .general: generalTab
                    case .account: accountTab
                    case .about:   aboutTab
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 28)
                .frame(maxWidth: 720, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(minWidth: 540, minHeight: 480)
        .background { MacBrandBackground() }
        .navigationTitle(Text("Settings"))
        .sheet(isPresented: $showPaywall) {
            MacPaywallView()
                .environment(iap)
        }
        .sheet(item: $showLegal) { which in
            NavigationStack {
                MacLegalDocumentView(
                    title: which == .privacy ? "Privacy Policy" : "Terms of Use",
                    text: which == .privacy ? LegalCopy.privacyPolicy : LegalCopy.termsOfUse
                )
                .frame(minWidth: 620, minHeight: 520)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { showLegal = nil }
                    }
                }
            }
        }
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
    }

    // MARK: - Premium

    @ViewBuilder
    private var premiumGroup: some View {
        if iap.isPremium {
            SettingsGroup(title: "Premium") {
                SettingsRowContainer {
                    HStack(spacing: 14) {
                        SettingsIcon(systemName: "crown.fill")
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Premium unlocked")
                                .font(.headline)
                                .foregroundStyle(.primary)
                            Text("Thanks for your support — you have unlimited access.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "checkmark.seal.fill")
                            .font(.title3)
                            .foregroundStyle(Color.brandAccent)
                    }
                }
            }
        } else {
            SettingsGroup(title: "Premium") {
                SettingsRowContainer {
                    HStack(spacing: 14) {
                        SettingsIcon(systemName: "crown.fill")
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Unlock the full library")
                                .font(.headline)
                                .foregroundStyle(.primary)
                            Text("5,500+ premium prompts, unlimited access.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                    }
                }
                Divider().padding(.leading, 56)
                SettingsActionRow(icon: "crown", title: "Upgrade to Premium") {
                    showPaywall = true
                }
                Divider().padding(.leading, 56)
                SettingsActionRow(icon: "arrow.clockwise", title: "Restore Purchases") {
                    Task { await iap.restorePurchases() }
                }
            }
        }
    }

    // MARK: - General tab

    private var generalTab: some View {
        VStack(alignment: .leading, spacing: 24) {
            premiumGroup

            SettingsGroup(title: "Appearance") {
                SettingsRowContainer {
                    HStack(spacing: 14) {
                        SettingsIcon(systemName: "paintpalette")
                        Text("Theme")
                            .font(.body)
                            .foregroundStyle(.primary)
                        Spacer()
                        Picker("", selection: appearance) {
                            ForEach(AppearanceMode.allCases) { mode in
                                Label(mode.label, systemImage: mode.systemImage).tag(mode)
                            }
                        }
                        .pickerStyle(.menu)
                        .labelsHidden()
                        .tint(.brandAccent)
                        .fixedSize()
                    }
                }
                // The Mac never had this picker, so a Mac that inherited an
                // Arabic AppleLanguages override had no way back to English.
                SettingsRowContainer {
                    HStack(spacing: 14) {
                        SettingsIcon(systemName: "globe")
                        Text("App Language")
                            .font(.body)
                            .foregroundStyle(.primary)
                        Spacer()
                        Picker("", selection: language) {
                            ForEach(AppLanguage.allCases) { lang in
                                Text(lang.title).tag(lang)
                            }
                        }
                        .pickerStyle(.menu)
                        .labelsHidden()
                        .tint(.brandAccent)
                        .fixedSize()
                    }
                }
            }

            SettingsGroup(title: "Legal") {
                SettingsActionRow(icon: "hand.raised", title: "Privacy Policy") {
                    showLegal = .privacy
                }
                SettingsActionRow(icon: "doc.text", title: "Terms of Use") {
                    showLegal = .terms
                }
                SettingsActionRow(icon: "safari", title: "View Privacy Policy in Browser", external: true) {
                    NSWorkspace.shared.open(AppLinks.privacyPolicy)
                }
                SettingsActionRow(icon: "safari", title: "View Terms in Browser", external: true) {
                    NSWorkspace.shared.open(AppLinks.termsOfUse)
                }
            }

            SettingsGroup(title: "Support") {
                SettingsActionRow(icon: "star", title: "Rate Prompt Mint", external: true) {
                    NSWorkspace.shared.open(AppLinks.rateAppMacAppStore)
                }
                SettingsActionRow(icon: "envelope", title: "Contact Support") {
                    NSWorkspace.shared.open(AppLinks.supportMailto)
                }
                SettingsActionRow(icon: "safari", title: "Website", external: true) {
                    NSWorkspace.shared.open(AppLinks.landing)
                }
                SettingsActionRow(icon: "ladybug", title: "Report a Bug", external: true) {
                    NSWorkspace.shared.open(AppLinks.githubIssues)
                }
            }
        }
    }

    // MARK: - Account tab

    private var accountTab: some View {
        VStack(alignment: .leading, spacing: 24) {
            SettingsGroup(title: "Account") {
                SettingsRowContainer {
                    HStack(spacing: 14) {
                        ZStack {
                            Circle()
                                .fill(Color.brandAccent.opacity(isSignedIn ? 0.18 : 0.10))
                                .frame(width: 44, height: 44)
                            Image(systemName: isSignedIn ? "person.crop.circle.fill" : "person.crop.circle")
                                .font(.system(size: 24, weight: .semibold))
                                .foregroundStyle(isSignedIn ? Color.brandAccent : .secondary)
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            Text(isSignedIn
                                 ? (signedInUserName.isEmpty ? "Signed in with Apple" : signedInUserName)
                                 : "Not signed in")
                                .font(.headline)
                                .foregroundStyle(.primary)

                            if isSignedIn, !signedInUserEmail.isEmpty {
                                Text(signedInUserEmail)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }

                            if isSignedIn {
                                Label("iCloud sync active", systemImage: "icloud.fill")
                                    .font(.caption)
                                    .foregroundStyle(Color.brandAccent)
                            } else {
                                Text("Local-only mode — favorites stay on this Mac")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        }

                        Spacer(minLength: 0)
                    }
                }
            }

            SettingsGroup(title: "Storage on this Mac") {
                SettingsRowContainer {
                    HStack(spacing: 14) {
                        SettingsIcon(systemName: "heart.fill")
                        Text("Favorites")
                            .foregroundStyle(.primary)
                        Spacer()
                        Text("\(favorites.count)")
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                }
                Divider().padding(.leading, 56)
                SettingsRowContainer {
                    HStack(spacing: 14) {
                        SettingsIcon(systemName: "clock.arrow.circlepath")
                        Text("Skills opened")
                            .foregroundStyle(.primary)
                        Spacer()
                        Text("\(usages.reduce(0) { $0 + $1.openCount })")
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                }
            }

            SettingsGroup(title: "Danger Zone") {
                if isSignedIn {
                    SettingsActionRow(
                        icon: "rectangle.portrait.and.arrow.right",
                        title: "Sign Out",
                        destructive: true
                    ) {
                        showSignOutConfirm = true
                    }
                    Divider().padding(.leading, 56)
                }
                SettingsActionRow(
                    icon: "trash",
                    title: "Delete Account",
                    destructive: true
                ) {
                    showDeleteAccountConfirm = true
                }
            }
        }
    }

    // MARK: - About tab

    private var aboutTab: some View {
        VStack(alignment: .leading, spacing: 24) {
            // Hero
            VStack(spacing: 14) {
                Image("AppLogo")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: 96, height: 96)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .shadow(color: .black.opacity(0.25), radius: 8, y: 3)

                VStack(spacing: 4) {
                    Text("Prompt Mint for Mac")
                        .font(.title2.bold())
                    Text("Version \(appVersion)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)

            SettingsGroup(title: "About") {
                SettingsRowContainer {
                    Text("Prompt Mint is a curated library of more than 5,500 ready-to-use AI prompts and workflows. Open any skill, press ⇧⌘C to copy, or ⌘O to send it straight to the Claude desktop app.")
                        .font(.body)
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "info.circle")
                        .foregroundStyle(.secondary)
                    Text("Independent app")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                Text("Prompt Mint is not affiliated with, endorsed by, or sponsored by Anthropic PBC. \"Claude\" is a trademark of Anthropic PBC.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 4)
        }
    }

    // MARK: - Actions

    private func signOut() {
        AccountStore.shared.signOut()
        signedInUserID = ""
        signedInUserName = ""
        signedInUserEmail = ""
    }

    private func deleteAccount() {
        for fav in favorites { modelContext.delete(fav) }
        for use in usages    { modelContext.delete(use) }
        try? modelContext.save()

        AccountStore.shared.signOut()
        signedInUserID = ""
        signedInUserName = ""
        signedInUserEmail = ""

        hasSeenWelcomeV2 = false
    }
}

// MARK: - Settings primitives (brand-consistent cards)

/// A titled card group, with the section title above and rows inside a
/// rounded material card. Replaces SwiftUI's `Form { Section }` which had
/// awkward clipping at narrow column widths.
private struct SettingsGroup<Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // .textCase replaces the old String.uppercased() so the header can
            // stay a LocalizedStringKey — uppercasing is a no-op in Arabic.
            Text(title)
                .textCase(.uppercase)
                .font(.caption.weight(.semibold))
                .ltrTracking(0.6)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)

            VStack(spacing: 0) {
                content()
            }
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(.regularMaterial)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color.secondary.opacity(0.12))
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A single row inside a SettingsGroup card. Provides consistent padding.
private struct SettingsRowContainer<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        HStack {
            content()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}

/// Fixed-size icon with brand-tinted background — the standard glyph that
/// sits at the left of each settings row.
private struct SettingsIcon: View {
    let systemName: String
    var tint: Color = .brandAccent

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(tint.opacity(0.16))
                .frame(width: 28, height: 28)
            Image(systemName: systemName)
                .font(.callout.weight(.semibold))
                .foregroundStyle(tint)
        }
        .accessibilityHidden(true)
    }
}

/// Tappable settings row with leading icon + title + optional trailing
/// external-link chevron. Destructive variant tints icon + title red.
private struct SettingsActionRow: View {
    let icon: String
    let title: LocalizedStringKey
    var external: Bool = false
    var destructive: Bool = false
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                SettingsIcon(systemName: icon, tint: destructive ? .red : .brandAccent)

                Text(title)
                    .font(.body)
                    .foregroundStyle(destructive ? Color.red : .primary)

                Spacer(minLength: 0)

                if external {
                    Image(systemName: "arrow.up.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(hovering ? Color.primary.opacity(0.05) : Color.clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityLabel(title)
    }
}

// MARK: - Custom segmented picker (brand-orange selection)

private struct SettingsSegmentedPicker: View {
    @Binding var selection: MacSettingsView.SettingsTab

    var body: some View {
        HStack(spacing: 4) {
            ForEach(MacSettingsView.SettingsTab.allCases) { tab in
                SegmentPill(
                    title: tab.title,
                    systemImage: tab.systemImage,
                    isSelected: selection == tab
                ) {
                    selection = tab
                }
            }
        }
        .padding(4)
        .background(.regularMaterial, in: Capsule())
        .overlay(Capsule().stroke(Color.secondary.opacity(0.12)))
        .frame(maxWidth: 360)
        .frame(maxWidth: .infinity)
    }
}

private struct SegmentPill: View {
    let title: String
    let systemImage: String
    let isSelected: Bool
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: systemImage)
                    .font(.footnote.weight(.semibold))
                Text(title)
                    .font(.callout.weight(.medium))
            }
            .foregroundStyle(isSelected ? Color.white : Color.primary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .background {
                Capsule()
                    .fill(isSelected
                          ? Color.brandAccent
                          : (hovering ? Color.primary.opacity(0.06) : Color.clear))
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}
