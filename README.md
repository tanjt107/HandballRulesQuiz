# Handball Rules Quiz

**手球規則測驗** (`HandballRulesQuiz`) — 100% offline-first indoor handball rules quiz (432 IHF questions across 19 rule chapters + built-in 2025 rulebook lookup) in Traditional Chinese (Hong Kong) and English, shipping as both a native iOS app and a zero-dependency PWA.

| | |
| --- | --- |
| **Live PWA** | [https://tanjt107.github.io/HandballRulesQuiz/](https://tanjt107.github.io/HandballRulesQuiz/) |
| **Privacy Policy** | [https://tanjt107.github.io/HandballRulesQuiz/privacy/](https://tanjt107.github.io/HandballRulesQuiz/privacy/) |
| **Data source** | `hk-handball-data` (`/v1/rules/manifest` & `/v1/snapshots/rules/*`) |
| **Platforms** | iOS 18+ (SwiftUI, Swift 6) · Web PWA (Vanilla JS + Service Worker) |

This is an independent, non-commercial study tool and is not affiliated with IHF or HAHKC.

---

## What it does

- **432 bilingual questions across 19 rule chapters** — practise in Traditional Chinese (Hong Kong) or English, filter by selected rule chapters, and track completed questions locally
- **Built-in 2025 rulebook lookup** — jump directly from any question's rule citation to the matching offline rulebook passage
- **Offline-first with silent background sync** — ships compiled `bundle_zh_hk.json` and `bundle_en.json` locally and checks `hk-handball-data` (`/v1/rules/manifest`) in the background for newer SHA-verified bundles
- **Zero tracking, local-only storage** — no accounts, ads, analytics, or third-party SDKs; quiz progress stays on-device (`UserDefaults` on iOS, `localStorage` + Cache Storage on Web)

---

## Stack

| Target | Technologies | Hosting / Distribution |
| --- | --- | --- |
| Web PWA | Vanilla HTML, CSS, ES Modules, Web App Manifest, Service Worker (`sw.js`) | **GitHub Pages** (auto-staged via `deploy-pages.yml`) |
| iOS app | Swift 6 (strict concurrency), SwiftUI, XcodeGen (`ios/project.yml`), XCTest | **Xcode / App Store** |
| Staging script | Python 3.12 stdlib (`scripts/stage_pages.py`) | **GitHub Actions** |
| Rulebook & quiz compiler | Python pipeline (`pipelines/rules/`) | **`hk-handball-data`** (separate repo) |

---

## Local setup

### Web PWA

**Prerequisites:** Python 3.12+.

```bash
# Stage the site (fetches latest bundles from hk-handball-data, falls back to shared/compiled/)
python3 scripts/stage_pages.py --stage-pages _site

# Serve locally
python3 -m http.server 8000 --directory _site
```

Open `http://localhost:8000`. Override the upstream API base with `DATA_PLATFORM_API_URL` if testing against a local `hk-handball-data` Worker.

### iOS app (macOS)

**Prerequisites:** Xcode 16+, [XcodeGen](https://github.com/yonaskolb/XcodeGen) (if modifying `ios/project.yml`).

```bash
cd ios
xcodegen generate
open HandballRulesQuiz.xcodeproj
```

Run tests from Xcode or via CLI:

```bash
xcodebuild -project ios/HandballRulesQuiz.xcodeproj \
  -scheme HandballRulesQuiz \
  -destination 'generic/platform=iOS Simulator' \
  build CODE_SIGN_ALLOWED=NO
```

---

## Project structure

```text
HandballRulesQuiz/
├── ios/
│   ├── project.yml                  # XcodeGen manifest (iOS 18+, Swift 6)
│   ├── HandballRulesQuiz/           # SwiftUI views, ViewModels, Models, Services (QuizBundleLoader, SessionStore)
│   └── HandballRulesQuizTests/      # Unit tests
├── web/                             # Zero-dependency offline PWA (index.html, app.js, styles.css, sw.js, manifest.json)
├── shared/compiled/                 # Offline fallback bundles (bundle_en.json, bundle_zh_hk.json)
├── scripts/stage_pages.py           # Stages _site with live/fallback bundles, privacy page, and hashed SW cache
├── docs/index.html                  # Bilingual privacy policy (published to /privacy/)
└── .github/workflows/
    └── deploy-pages.yml             # Stages & deploys GitHub Pages on push to main
```

---

## Deploy

Pushing to `main` (or triggering `deploy-pages.yml` manually) runs `scripts/stage_pages.py --stage-pages _site`, stamps a content-hashed Service Worker cache version, copies `docs/index.html` to `/privacy/`, and deploys to **GitHub Pages**.

---

## Disclaimer

Official handball rules and question sources belong to their respective copyright holders, including the International Handball Federation (IHF) and the Handball Association of Hong Kong, China (HAHKC).
