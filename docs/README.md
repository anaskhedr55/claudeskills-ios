# Claude Skills — GitHub Pages site

Public landing page + legal documents (Privacy, Terms) for the Claude Skills iOS app. Served from this `docs/` folder via **GitHub Pages**.

## Live URLs (after enabling Pages — see below)

| Page | URL |
|---|---|
| Landing | `https://anaskhedr55.github.io/claudeskills-ios/` |
| Privacy Policy | `https://anaskhedr55.github.io/claudeskills-ios/privacy.html` |
| Terms of Use | `https://anaskhedr55.github.io/claudeskills-ios/terms.html` |

> Replace `claudeskills/claudeskills-ios` with your actual GitHub org/repo if different. If you push to a *user* repo (e.g. your personal account `username/claudeskills-ios`), the URL becomes `https://username.github.io/claudeskills-ios/`.

## One-time setup to enable GitHub Pages

1. Push this repo to GitHub.
2. On GitHub: **Settings → Pages**.
3. Under **Build and deployment**:
   - **Source**: Deploy from a branch
   - **Branch**: `main` (or `master`), folder **`/docs`**
4. Click **Save**.
5. Wait ~30 seconds — GitHub builds + serves it. The URL appears at the top of the same Pages settings screen.

After that, every push to the `main` branch with changes inside `docs/` automatically redeploys the site.

## Custom domain (optional)

If you own `claudeskills.app`, set up a CNAME:

1. Create a file `docs/CNAME` with one line: `claudeskills.app`
2. In your DNS, add a CNAME record: `claudeskills.app → claudeskills.github.io`
   (or A records to GitHub's IPs — see GitHub docs)
3. In Pages settings, set the custom domain → tick "Enforce HTTPS"

Once that's done, the live URLs become:
- `https://claudeskills.app/`
- `https://claudeskills.app/privacy.html`
- `https://claudeskills.app/terms.html`

…which is what the app's Settings → Help menu links already point at.

## File layout

```
docs/
├── _shared.css       # Apple-style CSS, supports light + dark via prefers-color-scheme
├── _header.html      # Reference header markup (inlined into each page)
├── index.html        # Landing
├── privacy.html      # Privacy Policy (matches the in-app copy)
├── terms.html        # Terms of Use (matches the in-app copy)
└── README.md         # This file (ignored by GitHub Pages)
```

## Keeping in-app legal copy in sync

The app ships the same legal text inline in
[`ClaudeSkills/Views/Components/LegalDocumentView.swift`](../ClaudeSkills/Views/Components/LegalDocumentView.swift)
in the `LegalCopy` enum. When you update one, update the other so the App
Store listing, the in-app reader, and the public website all match.

## Design notes

- Brand color `#D97757` light, `#F18F6B` dark — matches the app's `BrandAccent` asset
- SF Pro fallback chain (system font on macOS/iOS, system-ui elsewhere)
- Light/Dark automatic via `prefers-color-scheme`
- Responsive: collapses nav at 480px wide
- The header icon is an inline SVG sunburst matching the iOS app icon — no external images, instant load
- No JS frameworks, no analytics, no trackers — total payload < 25 KB per page
