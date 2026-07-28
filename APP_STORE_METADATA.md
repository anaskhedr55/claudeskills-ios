# App Store Connect — Metadata to paste

Copy each block into the matching field in **App Store Connect → My Apps → Prompt Mint → App Information / Version**.

> **Model change (build 14):** Prompt Mint is now **FREE with In-App Purchases** (freemium). The previous $19.99 paid model is replaced. You must change the price to **Free** and create the two IAP products below.

---

## App Name (30 char max)

```
Prompt Mint
```

## Subtitle (30 char max)

```
5,000+ AI prompts, unlocked
```

## Promotional Text (170 char max — editable after release without re-review)

```
5,000+ professional AI prompts for writing, coding, business, marketing, and more. Try 3 free, then unlock the full library. Synced via iCloud, widgets, Spotlight.
```

---

## Description (4000 char max)

```
Prompt Mint is a premium library of 5,000+ ready-to-use AI prompts for writing, coding, business, marketing, productivity, design, education, and more.

Search, save, and use professional prompts instantly. Open any prompt, copy it, and paste it into the Claude app — or tap Open in Claude to launch straight into a new conversation with the prompt pre-loaded.

——

FREE TO TRY

• Browse the entire library and search every prompt for free.
• Open your first 3 prompts at no charge.
• Unlock the complete 5,000+ prompt collection any time.

UNLOCK EVERYTHING

• Lifetime Access — pay once, unlock all prompts forever.
• Weekly Premium — unlimited access with a flexible weekly subscription.

——

WHAT YOU CAN DO

• Browse 5,000+ prompts by category, tag, or full-text search.
• Save favorites and pick up where you left off.
• Use system Spotlight to find a prompt from anywhere on iPhone, iPad, and Mac.
• Add Home Screen widgets for your recently used prompts and a daily Featured pick.
• Sync favorites and history privately through iCloud across all your devices.

——

BUILT FOR APPLE PLATFORMS

• Native iOS 26 design with Liquid Glass surfaces.
• Dark Mode by default; switch to Light or System.
• Dynamic Type and VoiceOver support throughout.
• iPad split-view layout with sidebar navigation.
• Designed for iPad runs natively on Apple Silicon Macs.
• 100% private — no analytics, no tracking, no third-party SDKs.

——

PRIVACY FIRST

• Your account, favorites, and history live in your private CloudKit database.
• Sign in with Apple is the only sign-in option — your real email stays yours.
• Purchases are handled entirely by Apple; we never see your payment details.
• Zero data collected by us. No third-party tracking.

——

Prompt Mint is an independent app and is not made by, affiliated with, endorsed by, or sponsored by Anthropic PBC. "Claude" is a trademark of Anthropic PBC and is used here nominatively to describe interoperability with the official Claude app.
```

---

## Keywords (100 char max, comma-separated)

```
claude,prompts,ai,prompt library,chatgpt,writing,coding,marketing,productivity,workflow
```

---

## Support / Marketing / Privacy URLs

```
Support:   https://anaskhedr55.github.io/claudeskills-ios/
Marketing: https://anaskhedr55.github.io/claudeskills-ios/
Privacy:   https://anaskhedr55.github.io/claudeskills-ios/privacy.html
```

---

## Price

**Free** (the app download is free). Set in App Store Connect → Pricing and Availability → Price → **USD 0 (Free)**.

---

## In-App Purchases (create these BEFORE selecting the build for review)

Create under **App Store Connect → (your app) → Monetization → In-App Purchases / Subscriptions**. The Product IDs MUST match the app exactly:

### 1. Lifetime Access — Non-Consumable
| Field | Value |
|-------|-------|
| Reference Name | Lifetime Access |
| Product ID | `com.promptspro.lifetime` |
| Price | **$1.99** (USD Tier 2) |
| Display Name | Lifetime Access |
| Description | Pay once. Unlock all prompts forever. |

### 2. Weekly Premium — Auto-Renewable Subscription
| Field | Value |
|-------|-------|
| Subscription Group | `Prompt Mint Premium` (create the group first) |
| Reference Name | Weekly Premium |
| Product ID | `com.promptspro.weekly` |
| Duration | 1 Week |
| Price | **$0.99 / week** (USD) |
| Display Name | Weekly Premium |
| Description | Unlimited access with a flexible weekly subscription. |

Both products need: a localized display name + description, a review screenshot (screenshot the in-app paywall), and the subscription needs the group + the standard subscription terms (the app's paywall already shows the required disclosure and links to Terms & Privacy).

---

## Category

- **Primary**: Productivity
- **Secondary** (optional): Developer Tools

## Age Rating

Answer **No** to every question → **4+**.

---

## App Privacy questionnaire (mirrors `PrivacyInfo.xcprivacy`)

- **Data Used to Track You:** None
- **Data Linked to You:** User ID (Sign in with Apple identifier) — used for App Functionality only, stored in Keychain + private CloudKit. Not used for tracking or advertising.
- **Data Not Linked to You:** None
- **Tracking:** No

> Purchases: payment processing is handled by Apple. Prompt Mint does not collect or receive payment information, so no Purchases data type needs to be declared as collected by the developer.

## Export Compliance

"Does your app use encryption?" → **Yes** → check **"…exempt (only standard HTTPS, iCloud, Keychain)."** Applies to every build.

---

## What's New (for 1.0.0)

```
Welcome to Prompt Mint.

• 5,000+ professional AI prompts across writing, coding, business, marketing, and more
• Free to try — open your first 3 prompts at no charge
• Unlock everything: Lifetime Access or flexible Weekly Premium
• iCloud sync, Home Screen widgets, and Spotlight
• Sign in with Apple · Privacy-first: no tracking, no analytics
```

---

## Review-time notes (only if Apple asks)

If the reviewer questions the nominative use of "Claude":

> Prompt Mint is an independent app providing prompt templates designed to be used with the official Claude app by Anthropic PBC. References to "Claude" are nominative (describing interoperability), like "Calculator for Excel." The app name "Prompt Mint" contains no third-party trademark. Terms, Privacy, the App Store description, and the Welcome screen all disclaim any affiliation with Anthropic PBC.

If the reviewer questions the in-app purchases:

> Prompt Mint is free to download. Users may open 3 prompts free, then unlock the full library via a one-time Lifetime purchase or an auto-renewable Weekly subscription. The paywall discloses the subscription title, duration, price, auto-renewal terms, and links to our Terms of Use and Privacy Policy. "Restore Purchases" is provided in the paywall and in Settings → Premium.

If the reviewer questions Sign in with Apple as the only sign-in:

> Per Guideline 4.8, when offering a single sign-in service, Sign in with Apple is permitted as that sole option. We offer no third-party sign-in.

---

## Final pre-submission checklist

- [ ] Sign the **Paid Applications Agreement** (App Store Connect → Business) and add banking/tax — required before IAPs work
- [ ] Set price to **Free** (Pricing and Availability)
- [ ] Create the 2 IAP products above (exact Product IDs)
- [ ] Add the paywall screenshot to each IAP for review
- [ ] Fill all metadata fields above
- [ ] Upload 5+ screenshots for iPhone 6.9" and iPad 13" (regenerate with the new Prompt Mint UI / paywall)
- [ ] Pick **Build 14 (1.0.0)** once it finishes processing
- [ ] In the version page, attach the two IAPs to this version (first submission only)
- [ ] Answer App Privacy + Export Compliance + Age Rating (4+)
- [ ] **Add for Review → Submit for Review** (only when you're ready)
```
