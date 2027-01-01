# Handball Rules Quiz

**手球規則測驗 Web PWA** (`handball-quiz-web`) — 100% offline-first indoor handball rules quiz (432 IHF questions across 19 rule chapters + built-in 2025 rulebook lookup) in Traditional Chinese (Hong Kong) and English.

| | |
| --- | --- |
| **Live PWA** | [https://tanjt107.github.io/handball-quiz-web/](https://tanjt107.github.io/handball-quiz-web/) |
| **Privacy Policy** | [https://tanjt107.github.io/handball-quiz-web/privacy/](https://tanjt107.github.io/handball-quiz-web/privacy/) |
| **iOS App Repo** | [`handball-quiz-ios`](https://github.com/tanjt107/handball-quiz-ios) |
| **Data source** | `hk-handball-api` (`/v1/rules/manifest` & `/v1/snapshots/rules/*`) |
| **Platform** | Web PWA (Vanilla JS + Service Worker) |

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
| Staging script | Python 3.12 stdlib (`scripts/stage_pages.py`) | **GitHub Actions** |
| Rulebook & quiz compiler | Python pipeline (`pipelines/rules/`) | **`hk-handball-api`** (separate repo) |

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

Open `http://localhost:8000`. Override the upstream API base with `DATA_PLATFORM_API_URL` if testing against a local `hk-handball-api` Worker.

---

## Project structure

```text
handball-quiz-web/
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
