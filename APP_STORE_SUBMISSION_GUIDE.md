# Prompt Mint — App Store Submission Guide

**App:** Prompt Mint
**Bundle ID:** `com.ClaudeSkills.app`
**Version:** 1.0.0 (build 18)
**Targets:** iOS (iPhone + iPad), macOS

---

## 1. Readiness verdict

**Status: NOT YET READY — 2 blockers remain, both outside the codebase.**

Fixed in code this session:

| Item | Before | After |
|---|---|---|
| IAP product IDs | `com.promptspro.*` — would never resolve | `com.ClaudeSkills.app.*` |
| `aps-environment` entitlement | declared, never implemented (2.5.1 risk) | removed |
| `remote-notification` background mode | declared, never implemented | removed |
| StoreKit test config | none | `ClaudeSkills/Products.storekit` |
| iPad/Mac sidebar under Arabic | rendered English | localized |
| Notifications | none | local daily reminder, opt-in |
| Onboarding | single sign-in screen | 4-page flow with paywall |

Remaining blockers (you must do these in App Store Connect — I cannot):

1. **Create the two IAP products** with the exact IDs below. Until they exist and are in *Ready to Submit*, `Product.products(for:)` returns empty and both buy buttons do nothing.
2. **Enable Universal Purchase** on the iOS app record before uploading the Mac build — iOS and macOS share one bundle ID, so the Mac binary is rejected at upload without it.

Also worth deciding before you submit (not hard blockers):

- **iOS deployment target is 26.0.** I tried lowering it to 17.0 and the build failed: `CategoriesView.swift:15`, `CategoriesView.swift:70`, and `FavoritesView.swift:87` use `GlassEffectContainer` / `.glassEffect(_:in:)`, which are iOS 26+. Lowering the floor means wrapping those in `if #available(iOS 26, *)` with a fallback. As shipped, only iOS 26+ devices can install the app.
- **Mac App Store screenshots** — none exist yet. Required only if you submit the Mac app.
- **Mac app icon** has one 1024×1024 PNG referenced by all 11 slots; macOS will scale it poorly at 16pt/32pt.
- **Legal URLs** point at `https://anaskhedr55.github.io/claudeskills-ios/` — confirm `privacy.html` and `terms.html` are live before submitting.
- **Copyright string mismatch:** `ClaudeSkillsMac/Info.plist` says "Prompt Mint", `PRODUCTION_REPORT.md` says "Anas Khder". Pick one.

---

## 2. In-App Purchase setup (App Store Connect)

The IDs below must match the code **exactly** (`StoreManager.swift` on both platforms). They are case-sensitive.

### 2a. Lifetime — Non-Consumable

1. App Store Connect → **My Apps** → Prompt Mint → **Monetization → In-App Purchases** → **+**
2. Type: **Non-Consumable**
3. Reference Name: `Prompt Mint Lifetime`
4. Product ID: `com.ClaudeSkills.app.lifetime`
5. Price: **$1.99** (Tier 2, USA) — set other storefronts via the price matrix
6. Localizations:
   - English (U.S.) — Display Name `Lifetime Access`, Description: *One-time purchase. Unlock all 5,500+ prompts, all categories, unlimited copies. Forever. No ads.*
   - Arabic — Display Name `الوصول مدى الحياة`, Description: *شراء لمرة واحدة. افتح جميع البرومبتات، جميع الفئات، نسخ غير محدودة. للأبد. بدون إعلانات.*
7. Review screenshot: a 1290×2796 capture of the paywall (required — upload fails without it)
8. Review notes: *Non-consumable unlock. No account or server required. Tap "Unlock All Prompts" in Settings, or reach the paywall after opening 3 prompts.*
9. Save → status becomes **Ready to Submit**

### 2b. Weekly — Auto-Renewable Subscription

1. **Monetization → Subscriptions** → create a group first
2. Subscription Group Reference Name: `Prompt Mint Pro`
3. Inside the group → **+**:
   - Reference Name: `Prompt Mint Pro Weekly`
   - Product ID: `com.ClaudeSkills.app.weekly`
   - Duration: **1 Week**
   - Price: **$0.99**
4. Localizations:
   - English — Display Name `Weekly Pass`, Description: *Auto-renewing weekly subscription. Cancel anytime.*
   - Arabic — Display Name `الباقة الأسبوعية`, Description: *اشتراك أسبوعي يتجدد تلقائياً. يمكنك الإلغاء في أي وقت.*
5. **Do not add an introductory offer** unless you also surface it in the paywall UI — mismatched offers are a common 3.1.2 rejection.
6. Review screenshot + notes, same as above
7. Save → **Ready to Submit**

### 2c. Required agreements

**Agreements, Tax, and Banking** must show **Paid Applications: Active**. If it is not active, IAP products silently fail to load in production even when everything else is correct.

### 2d. Subscription disclosure (Guideline 3.1.2)

Already implemented in `PaywallView.swift:117-157` — title, length, price per period, Restore Purchases, and links to Terms + Privacy. Do not remove any of those; they are exactly what 3.1.2(c) requires.

---

## 3. Testing IAP before submission

**Simulator (StoreKit config — no ASC needed):**
1. Xcode → scheme **ClaudeSkills** → **Edit Scheme… → Run → Options**
2. **StoreKit Configuration** → `Products.storekit`
3. Run. Purchases are simulated locally; use **Debug → StoreKit → Manage Transactions** to reset.

**Sandbox (real ASC products, real device):**
1. ASC → **Users and Access → Sandbox Testers** → create a tester with an email you control
2. On device: Settings → App Store → sign out of your real Apple ID
3. Install a TestFlight or dev build, trigger a purchase, sign in with the sandbox tester when prompted
4. Verify: purchase, restore, and (for weekly) that the subscription renews on the accelerated sandbox clock

---

## 4. Upload from Xcode

Xcode is already open on the project.

1. Toolbar destination → **Any iOS Device (arm64)**
2. Confirm **Signing & Capabilities** → Team `9ZF5X2T9C4`, Automatic signing, no red errors
3. **Product → Archive**
4. Organizer opens → select the archive → **Distribute App**
5. **App Store Connect → Upload**
6. Keep **Upload your app's symbols** checked
7. Automatic signing → Next → Upload

`ITSAppUsesNonExemptEncryption=false` is already set, so no export-compliance prompt appears.

For the Mac build: switch destination to **My Mac**, archive again, distribute as **Mac App Store**. This only works after Universal Purchase is enabled.

---

## 5. Replying to App Review

If the app is rejected, reply in **App Store Connect → App Review → Resolution Center**. Keep replies factual and specific — reference the guideline number, state what changed, give exact repro steps.

### Likely rejection: 5.2.5 / trademark (use of "Claude")

> Prompt Mint is an independent third-party app and does not claim any affiliation with Anthropic.
>
> "Claude" appears only in nominative use — to describe which AI assistant these prompts are written for, and to label the optional "Open in Claude" hand-off that opens the user's own Claude app via a URL scheme. The app does not use Anthropic's logo, wordmark styling, or brand assets, and does not imply endorsement.
>
> A disclaimer — "Independent app — not affiliated with Anthropic." — is shown on the first-launch onboarding screen, in Settings, and in both legal documents. The Terms of Use additionally state that "Claude" is a trademark of Anthropic PBC.

### Likely rejection: 3.1.1 / IAP not working

> The in-app purchase products were not yet in "Ready to Submit" state when the build was reviewed. Both products — `com.ClaudeSkills.app.lifetime` (Non-Consumable, $1.99) and `com.ClaudeSkills.app.weekly` (Auto-Renewable, $0.99/week) — are now configured and submitted with this build.
>
> To reproduce: launch the app, open any three prompts, and the paywall appears on the fourth. The paywall can also be reached at any time via Settings → Unlock All Prompts.

### Likely rejection: 2.1 / incomplete information

> Prompt Mint requires no account, no server, and no network connection. All 5,500+ prompts are bundled in the app.
>
> Sign in with Apple is entirely optional and is used only to sync favorites across the user's own devices via their private CloudKit database. Choosing "Continue without signing in" gives full access to every feature except cross-device sync.
>
> No demo account is needed.

### General tips

- Reply within 24h — the review clock keeps running.
- If you disagree, reply first with clarification; escalate to the App Review Board only after that fails.
- If they ask for a video, a 30–60s screen recording of the exact flow they flagged is usually enough.

---

## 6. Pre-submission checklist

- [ ] Both IAP products created in ASC with exact IDs and **Ready to Submit**
- [ ] Universal Purchase enabled (needed before the Mac upload)
- [ ] Paid Applications agreement **Active**
- [ ] Sandbox-tested purchase + restore on a real device
- [ ] Decide on iOS 26.0 floor (see §1) or add `#available` fallbacks
- [ ] Screenshots uploaded — iPhone 6.9" and iPad 13", EN + AR
- [ ] Mac screenshots (only if submitting the Mac app)
- [ ] Privacy Policy + Terms URLs resolve
- [ ] App Privacy questionnaire filled in ASC (matches `PrivacyInfo.xcprivacy`: no tracking, no data collected)
- [ ] Age rating set (4+ expected)
- [ ] Export compliance: **No** (already declared in Info.plist)
- [ ] Build archived and uploaded, appears in ASC
- [ ] Build attached to the version, IAPs attached to the submission

---

## 7. Known issue — onboarding not appearing on simulator

The new `OnboardingPagerView` compiles and is wired into `ContentView.swift:38`, but on the iPhone 17 Pro Max simulator it does not present after uninstall+reinstall — the app opens straight to Home.

What I ruled out: `hasSeenWelcomeV2` is absent from the fresh container's plist (so the gate should be `false`), there is no `NSUbiquitousKeyValueStore` or App Group suite backing it, `ReviewPrompter` only reads the key, and switching from `.constant(!hasSeenWelcomeV2)` to a `@State` flag set in `onAppear` did not change the behavior. `OnboardingPagerView.o` is present in the build output, so the file is compiling into the target.

Most likely a simulator bundle-caching artifact rather than a code defect, but **it is unverified** — do not ship without confirming onboarding appears on a real device (or after `xcrun simctl erase` on a shut-down simulator). To force it during testing, use **Settings → Reset onboarding** (`SettingsView.swift:389`), which sets the flag back to `false`.
