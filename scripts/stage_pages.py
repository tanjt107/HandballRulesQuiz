#!/usr/bin/env python3
"""Stage the HandballRulesQuiz GitHub Pages PWA using compiled bundles from hk-handball-data.
Falls back to shared/compiled/ if offline.

Usage:
  python3 scripts/stage_pages.py --stage-pages _site
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import shutil
import sys
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
COMPILED_DIR = ROOT / "shared" / "compiled"
WEB_DIR = ROOT / "web"
DOCS_DIR = ROOT / "docs"
API_BASE = os.getenv(
    "DATA_PLATFORM_API_URL",
    "https://hk-handball-data-api.hkhandball.workers.dev",
).rstrip("/")


def fetch_or_fallback(name: str, dest: Path) -> None:
    url = f"{API_BASE}/v1/snapshots/rules/{name}"
    try:
        req = urllib.request.Request(url, headers={"User-Agent": "HandballRulesQuiz-Pages/1.0"})
        with urllib.request.urlopen(req, timeout=20) as resp:
            blob = resp.read()
        parsed = json.loads(blob.decode("utf-8"))
        if not isinstance(parsed.get("rules"), list) or not isinstance(parsed.get("questions"), list):
            raise ValueError("Invalid bundle structure")
        dest.write_bytes(blob)
        print(f"[stage] Fetched live {name} ({len(blob):,} bytes) from {API_BASE}")
        return
    except Exception as exc:
        fallback = COMPILED_DIR / name
        if fallback.exists():
            shutil.copy2(fallback, dest)
            print(f"[stage] Warning: live fetch failed for {name} ({exc}); used fallback {fallback.relative_to(ROOT)}")
            return
        raise RuntimeError(f"Failed to fetch {name} and no local fallback exists") from exc


def stage_pages(stage_dir: Path) -> None:
    if stage_dir.exists():
        shutil.rmtree(stage_dir)
    shutil.copytree(WEB_DIR, stage_dir)
    (stage_dir / ".nojekyll").write_text("", "utf-8")

    data_dir = stage_dir / "data"
    data_dir.mkdir(exist_ok=True)
    for name in ("bundle_en.json", "bundle_zh_hk.json"):
        fetch_or_fallback(name, data_dir / name)

    privacy_dir = stage_dir / "privacy"
    privacy_dir.mkdir(exist_ok=True)
    shutil.copy2(DOCS_DIR / "index.html", privacy_dir / "index.html")

    h = hashlib.sha256()
    for p in sorted(stage_dir.rglob("*")):
        if p.is_file() and p.name != "sw.js":
            h.update(str(p.relative_to(stage_dir)).encode())
            h.update(p.read_bytes())
    ver = h.hexdigest()[:10]
    sw = stage_dir / "sw.js"
    sw.write_text(sw.read_text("utf-8").replace("__CACHE_VERSION__", ver), "utf-8")
    print(f"Staged {stage_dir} (cache: {ver})")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--stage-pages", type=Path, required=True)
    args = parser.parse_args()
    stage_pages(args.stage_pages)
    return 0


if __name__ == "__main__":
    sys.exit(main())
