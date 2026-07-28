# Prompt Mint — Production Report
## Rebrand + Freemium IAP + Upload · June 24, 2026

---

## SUMMARY

The app is now **Prompt Mint** (renamed from "Prompt Pro" → "Prompt Mint", which
was itself renamed from "Claude Skills"). It was converted from a $19.99 paid app
to a **free, freemium** model with a StoreKit 2 paywall. **Submitted to App
Review on 2026-06-24:** iOS **build 15 (1.0.0)** + native macOS **build 17
(1.0.0)**, both bundle id `com.ClaudeSkills.app`, free with the two IAPs
(`com.promptspro.lifetime` $1.99, `com.promptspro.weekly` $0.99/wk).

---

## NAME

`Prompt Mint` (plural) is the only official product name. All user-facing
strings, `CFBundleDisplayName` (app + widget), localization keys, marketing,
and legal copy use it. Nominative "Claude" references (the "Open in Claude"
feature + trademark disclaimer) and immutable technical identifiers
(`com.ClaudeSkills.app`, app group, scheme, target names, repo slug, SKU) are
intentionally unchanged — see prior report sections in git history.

---

## MONETIZATION (new this round)

Free download + freemium paywall, built with **StoreKit 2**:

| Item | Detail |
|------|--------|
| Free tier | Open the **first 3 prompts** free; search + browse always free |
| Lifetime Access | Non-consumable · `com.promptspro.lifetime` · **$1.99** |
| Weekly Premium | Auto-renewable (group "Prompt Mint Premium") · `com.promptspro.weekly` · **$0.99/week** |
| Entitlement | Any owned product ⇒ `isPremium` ⇒ everything unlocked |
| Restore | In the paywall and Settings → Premium (`AppStore.sync()`) |

**Code added**
- `ClaudeSkills/Services/StoreManager.swift` — `@Observable` StoreKit 2 manager: product loading, purchase, restore, `Transaction.currentEntitlements`/`updates`, and the 3-free unlocked-set gate (persisted in `UserDefaults`).
- `ClaudeSkills/Views/Components/PaywallView.swift` — paywall sheet (two products, restore, subscription disclosure + Terms/Privacy links), `PROBadge`, and the `.proBadge(_:)` overlay modifier.
- `ClaudeSkills/Products.storekit` — local StoreKit config for simulator testing (attach via Edit Scheme → Run → Options → StoreKit Configuration).

**Wiring**
- `StoreManager` injected at `ContentView` (`.environment`).
- `SkillDetailView` — locked prompts blur the body, disable selection, show a lock overlay + "Unlock Premium" bar, and present the paywall. First 3 opens consume a free slot.
- `HomeView` — editorial cards show a **PRO** badge when locked; "Popular categories" rail renamed **"Explore Prompts"** and seeded with the marketing category order.
- `SettingsView` — new **Premium** section (Upgrade to Premium / Restore Purchases). Sign Out + Delete Account remain at the bottom.
- `WelcomeView` — hero subtitle replaced with the new positioning copy.

---

## BUILD & VERIFICATION

| Item | Result |
|------|--------|
| Xcode | 26.5 (17F42) |
| iPhone 17 Pro build (Debug) | ✅ BUILD SUCCEEDED, 0 warnings |
| iPad Pro 13" M5 build (Debug) | ✅ BUILD SUCCEEDED, 0 warnings |
| Built display name (app + widget) | ✅ `Prompt Mint` |
| Home (live sim) | ✅ title "Prompt Mint"; **PRO badges on locked prompts**; "Explore Prompts" rail |
| Gating (live sim) | ✅ with 3 slots consumed, further prompts render locked (badge + lock) |
| Brand scan (`Prompt Pro` singular / `Claude Skills` / `Cloud(e) Skill`) | ✅ 0 user-facing hits |

> The paywall sheet and locked-detail screens are compile-verified and the lock
> state renders at runtime (PRO badges shown). Full tap-through of the paywall
> purchase flow was not exercised because (a) Simulator-control approval timed
> out and (b) live purchases need the IAP products to exist in App Store Connect.
> The simulator showed an "Apple Account Verification" dialog on launch — a
> sim-only StoreKit artifact (no sandbox account / no attached .storekit);
> loading products on a real device with real products requires no sign-in.

---

## RELEASE

| Item | Detail |
|------|--------|
| Marketing version | 1.0.0 |
| Build number | **15** (universal iOS binary — also runs on Apple Silicon Mac via Designed-for-iPad) |
| Signing | Automatic · Team `9ZF5X2T9C4` · Apple Distribution: Anas Khedr |
| Archive | ✅ ARCHIVE SUCCEEDED |
| Upload | ✅ **UPLOAD SUCCEEDED with no errors** |
| Delivery UUID | `23befee4-2708-4aca-b96d-d500916609a6` |
| App Review | ✅ **Submitted 2026-06-24** — iOS build 15 + macOS build 17 |
| Platforms | iPhone + iPad + **Mac (Apple Silicon, "Designed for iPad")** — one universal iOS binary; `SUPPORTS_MACCATALYST = NO`, `SUPPORTS_MAC_DESIGNED_FOR_IPHONE_IPAD = YES`. No separate macOS build. |

---

## BLOCKERS / RISKS — must be done in App Store Connect (web) before IAP works

These cannot be done from the build machine (they need ASC web access / the
account agreements) and the paywall purchases will NOT function until they're done:

1. **Paid Applications Agreement** — sign it (ASC → Business) and complete banking + tax. IAPs are inert until this is active.
2. ~~Create the 2 IAP products~~ — **DONE** by the developer: `com.promptspro.lifetime` (Non-Consumable, $1.99) and `com.promptspro.weekly` (Auto-Renewable, $0.99/wk). Build 15 references these exact IDs. Still attach a paywall review screenshot to each, and set each product's state to "Ready to Submit".
3. **Change the app price to Free** (Pricing and Availability). The old listing is $19.99 paid.
4. **Update the listing text** from `APP_STORE_METADATA.md` (name, subtitle, description, keywords, What's New) — a binary upload does not change listing text.
5. **Attach the IAPs to the version** (first submission) and pick **Build 15**.
6. **Regenerate App Store screenshots** to show the Prompt Mint UI + paywall (the 24 existing PNGs are old branding). The paywall IAP-review screenshot is ready at `screenshots/paywall-iap-review.png`.
7. **Mac availability** — this is a "Designed for iPad" app, so the SAME build 15 runs on Apple Silicon Macs. To publish on Mac, tick **Pricing and Availability → "Make this app available on Mac"** in App Store Connect (no separate Mac build/upload). Mac App Store screenshots can be added under the Apple Silicon Mac device family if desired.
8. (Optional, for local testing) Attach `Products.storekit` to the Run scheme to exercise the purchase flow in the simulator.

---

*Prompt Mint v1.0.0 (build 15) · Team ID: 9ZF5X2T9C4*
*Bundle: com.ClaudeSkills.app · Min iOS: 26.0 · Model: Free + In-App Purchases*
*Report generated: June 24, 2026*
