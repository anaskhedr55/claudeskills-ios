import SwiftUI

// MARK: - MacLegalDocumentView
//
// Long-form legal sheet for macOS. Reuses the LegalCopy text and the
// LegalParser splitter from the iOS LegalDocumentView (both pure-Swift
// types living in the shared LegalCopy file via the iOS target). To
// avoid touching iOS files, the Mac target ships its own copy of the
// parser + copy below.

struct MacLegalDocumentView: View {
    let title: String
    let text: String

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                ForEach(MacLegalParser.sections(in: text)) { section in
                    VStack(alignment: .leading, spacing: 8) {
                        if let heading = section.heading {
                            Text(heading)
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(.primary)
                                .accessibilityAddTraits(.isHeader)
                        }
                        ForEach(Array(section.paragraphs.enumerated()), id: \.offset) { _, paragraph in
                            Text(paragraph)
                                .font(.body)
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .textSelection(.enabled)
                        }
                    }
                }

                Text("Effective \(MacLegalCopy.effectiveDate). © \(Calendar.current.component(.year, from: .now)) Prompt Mint.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.top, 24)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(24)
            .frame(maxWidth: 760, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background { MacBrandBackground() }
        .navigationTitle(title)
    }
}

// MARK: - Mac parser (mirror of iOS LegalParser)

enum MacLegalParser {
    struct Section: Identifiable {
        let id = UUID()
        var heading: String?
        var paragraphs: [String]
    }

    static func sections(in text: String) -> [Section] {
        var result: [Section] = []
        var current = Section(heading: nil, paragraphs: [])

        for rawLine in text.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = String(rawLine).trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("## ") {
                if !current.paragraphs.isEmpty || current.heading != nil {
                    result.append(current)
                }
                current = Section(heading: String(line.dropFirst(3)), paragraphs: [])
            } else if line.isEmpty {
                continue
            } else {
                current.paragraphs.append(line)
            }
        }
        if !current.paragraphs.isEmpty || current.heading != nil {
            result.append(current)
        }
        return result
    }
}

// MARK: - Mac copy (mirror of iOS LegalCopy)

enum MacLegalCopy {

    static let effectiveDate = "May 24, 2026"

    static let privacyPolicy = """
This Privacy Policy describes how Prompt Mint ("we", "us", or "the App") handles your information. Prompt Mint is an independent application and is not affiliated with, endorsed by, or sponsored by Anthropic PBC.

## 1. What we collect

Prompt Mint is designed to collect as little information as possible. Specifically:

Sign in with Apple identifier. If you choose to sign in, Apple provides us with a stable, opaque user identifier and (optionally) your name and email. We store the identifier in the macOS Keychain on your device. We never transmit it to any server we control.

Favorites and recently-used skills. When you favorite a skill or open one, we write a small record to your device's local SwiftData store. If iCloud sync is enabled and you are signed in to iCloud on your Mac, these records also sync to your private CloudKit database — which only you can read.

App preferences. Your theme choice, onboarding completion, and a small set of feature flags are stored in the local UserDefaults database for this app.

## 2. What we do not collect

We do not collect analytics. We do not run an A/B testing framework. We do not collect crash reports beyond what Apple already provides through the App Store. We do not include any third-party SDK that tracks you across apps or websites. We do not use advertising identifiers.

## 3. Third parties

Apple processes Sign in with Apple under Apple's own privacy policy. Apple processes your iCloud sync data inside your private database — Anthropic, we, and any other third party cannot read it.

If you click "Open in Claude" on a prompt, Prompt Mint tries to send your selected prompt to the official Claude desktop app, or to https://claude.ai in your default browser. From that point forward, Anthropic's privacy policy governs how your prompt is handled.

**Purchases.** Prompt Mint is free to download. Optional in-app purchases (Lifetime Access and Weekly Premium) are processed entirely by Apple under Apple's own privacy policy. We never receive or store your payment card, billing address, or Apple Account credentials — only an anonymous signal from StoreKit that an entitlement is active.

We do not include any other third-party SDKs.

## 4. Your control

You can remove favorites at any time from the Favorites view.

You can sign out from Settings → Account. Signing out clears the Keychain entry on this Mac. iCloud data remains on Apple's servers under your iCloud account until you delete it from System Settings → Apple ID → iCloud → Manage.

Deleting Prompt Mint from your Mac removes all locally-stored data on that device immediately.

## 5. Children's privacy

Prompt Mint is rated 12+ and is not directed at children under 13. We do not knowingly collect any information from children.

## 6. International users

Because Prompt Mint stores all user data on your device or in your own Apple iCloud account, no information is transferred across borders by us. Apple's own data-residency rules govern iCloud storage.

## 7. Changes to this policy

If we materially change this policy we will update the effective date below and notify you in-app on next launch.

## 8. Contact

Questions, requests, or complaints about this policy can be sent to a.m.khder.91@gmail.com. We aim to respond within five business days.
"""

    static let termsOfUse = """
By installing or using Prompt Mint ("the App") you agree to these Terms of Use. If you do not agree, do not install or use the App.

## 1. License

Subject to your compliance with these Terms, we grant you a personal, non-exclusive, non-transferable, revocable license to use Prompt Mint on devices you own or control, for personal or commercial work. You may use the prompts and workflows included in the App for any lawful purpose, including paid client work.

You may not: redistribute the bundled prompt library as your own product or service; sell, sublicense, or rent the App or any substantial portion of its content; reverse engineer, decompile, or disassemble the App except as expressly permitted by law; remove or alter copyright notices or attribution.

## 2. Independent app

Prompt Mint is an independent application. It is not made by, affiliated with, endorsed by, or sponsored by Anthropic PBC. "Claude" is a trademark of Anthropic PBC and is used here nominatively to describe interoperability with the official Claude app.

## 3. Output disclaimer

The App provides prompt templates. The output you receive after running a prompt in Claude is generated by an AI model operated by a third party. We do not guarantee accuracy, completeness, or fitness for any particular purpose. You are responsible for reviewing AI-generated output before using it in any decision, communication, or work product.

## 4. Acceptable use

You agree not to use Prompt Mint, or any prompts you obtain from it, to: create unlawful content, including content that infringes a third party's intellectual property or privacy rights; generate harmful, deceptive, or harassing material; circumvent any safety or content-moderation system of the Claude service; impersonate any person or entity in a way that misleads others.

## 5. Account and sync

If you sign in with Apple, your Apple ID identifier is stored in the macOS Keychain on your device. Your favorites and history sync via your private iCloud database. We have no access to your account contents.

You are responsible for the security of the device and Apple ID you use to access the App.

## 6. Purchases, subscriptions, and pricing

Prompt Mint is free to download and lets you open a limited number of prompts at no charge. Unlimited access to the full prompt library is available through optional in-app purchases:

- **Lifetime Access** — a one-time, non-consumable purchase that unlocks all prompts permanently.
- **Weekly Premium** — an auto-renewable subscription billed weekly. Payment is charged to your Apple Account at confirmation of purchase. It renews automatically each week unless cancelled at least 24 hours before the end of the current period. Manage or cancel in System Settings → Apple Account → Subscriptions.

Prices are shown in the app at the time of purchase. All payments, refunds, and family-sharing are handled by Apple under its standard policies; we never see or store your payment details. Restore Purchases re-validates a prior purchase on a new device.

## 7. Updates

We may update the App from time to time to add features, fix issues, or improve compatibility. Updates may change features, performance, and these Terms. Continued use of the App after an update constitutes acceptance of the updated Terms.

## 8. Disclaimer of warranties

The App is provided "as is" and "as available". To the maximum extent permitted by law, we disclaim all warranties, express or implied, including warranties of merchantability, fitness for a particular purpose, and non-infringement.

## 9. Limitation of liability

To the maximum extent permitted by law, we are not liable for any indirect, incidental, special, consequential, or punitive damages, or any loss of profits or revenues, arising out of your use of the App. Our total liability for any claim arising out of or relating to these Terms or the App is limited to the greater of (a) the total amount you paid through the App in the twelve months before the claim, or (b) US $20.

## 10. Termination

These Terms remain in effect until terminated. You may terminate by deleting the App. We may suspend or terminate your license if you materially breach these Terms.

## 11. Governing law

These Terms are governed by the laws of the jurisdiction in which you reside, without regard to its conflict-of-laws principles. Any dispute will be resolved in the courts of competent jurisdiction in that place.

## 12. Contact

Questions about these Terms can be sent to a.m.khder.91@gmail.com.
"""
}

// Bridge so MacSettingsView can keep using `LegalCopy.*` symbol names.
enum LegalCopy {
    static var effectiveDate: String { MacLegalCopy.effectiveDate }
    static var privacyPolicy: String { MacLegalCopy.privacyPolicy }
    static var termsOfUse: String    { MacLegalCopy.termsOfUse }
}
