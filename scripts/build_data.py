#!/usr/bin/env python3
"""Compile shared/source/* into single-source-of-truth bundles for iOS and Web.

Usage:
  python3 scripts/build_data.py
  python3 scripts/build_data.py --stage-pages _site
"""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SOURCE_DIR = ROOT / "shared" / "source"
COMPILED_DIR = ROOT / "shared" / "compiled"
WEB_DIR = ROOT / "web"
DOCS_DIR = ROOT / "docs"

RULE_FILES = [f"Rule{i:02d}" for i in range(1, 19)] + ["RuleSAR"]

CN_NUMS = {
    "1": "一", "2": "二", "3": "三", "4": "四", "5": "五", "6": "六",
    "7": "七", "8": "八", "9": "九", "10": "十", "11": "十一", "12": "十二",
    "13": "十三", "14": "十四", "15": "十五", "16": "十六", "17": "十七", "18": "十八",
}

LOCALIZE_ZH = [
    (re.compile(r'Appendix 1\s*\(Training [Ss]upport\s*[“"\']Passive [Pp]lay[”"\']\)'), "附錄 1（「消極比賽」練習指引）"),
    (re.compile(r"Regulations on Protective Equipment and Accessories"), "防護裝備及配備規則"),
    (re.compile(r"Electronic Team Time-[Oo]ut Regulations"), "電子隊暫停規則"),
    (re.compile(r"Substitution Area Regulations"), "替補區規則"),
    (re.compile(r"Video Replay Regulations"), "視像重播規則"),
    (re.compile(r"New Guideline"), "指引及闡釋"),
    (re.compile(r"[Gg]uideline\s+rule\s+"), "指引及闡釋 規則 "),
    (re.compile(r"[Gg]uidelines?\b"), "指引及闡釋"),
    (re.compile(r"[Cc]larification\s+no\.\s*"), "規則註釋 "),
    (re.compile(r"[Cc]larifications?\b"), "規則註釋"),
    (re.compile(r"Hand signals?"), "手號"),
    (re.compile(r"in connection with\b"), "聯同"),
    (re.compile(r"\b(?:2nd [Pp]aragraph|second paragraph)\b"), "第 2 段"),
    (re.compile(r"\bfirst paragraph\b"), "第 1 段"),
    (re.compile(r"\bthird paragraph\b"), "第 3 段"),
    (re.compile(r"\bparagraph\s+(\d+)\b"), r"第 \1 段"),
    (re.compile(r"\b[Cc]omments?\b"), "註釋"),
    (re.compile(r"\bnote\b"), "附註"),
    (re.compile(r"\band\b"), "及"),
]

STANDALONE_MODS = {
    "comment", "comments", "note",
    "first paragraph", "second paragraph", "2nd paragraph",
    "paragraph 3", "paragraph 10",
}

EXACT_OVERRIDES = {
    "4:11 – clarification 8": (["4:11", "clarification:8"], None),
    "4:11 - clarification 8": (["4:11", "clarification:8"], None),
    "12:1 – hand signals": (["12:1", "hand_signals"], None),
    "12:1 - hand signals": (["12:1", "hand_signals"], None),
    "16:6b 16:9c": (["16:6", "16:9"], ("subItem", "b")),
    "8:11a and guideline": (["8:11", "guideline:8:11a"], ("subItem", "a")),
    "8:5 comments and guideline": (["8:5", "guideline:8:5"], ("comment", None)),
    "4:9 guidelines": (["4:9", "guideline:4:9:equipment", "guideline:4:9:glue"], None),
    "clarification": (["clarification:6"], None),
    "clarification 2 and 8": (["clarification:2", "clarification:8"], None),
    "clarification 3 and 4": (["clarification:3", "clarification:4"], None),
    "clarification 4.b.2": (["clarification:4:B:2"], None),
    "clarification 4.b.3": (["clarification:4:B:3"], None),
    "clarification 4.c": (["clarification:4:C"], None),
    "clarification 7b": (["clarification:7:B"], None),
}

RE_CLAR = re.compile(r"^clarification(?:\s+no\.)?\s+(\d+)([a-z])?$")
RE_RANGE = re.compile(r"^(\d+):(\d+)-(\d+)$")
RE_LRANGE = re.compile(r"^(\d+):(\d+)[a-z]-[a-z]$")
RE_CLAUSE = re.compile(r"^(\d+):(\d+)([a-z])?(.*)$")
RE_ROMAN = re.compile(r"\((i+|iv)\)")
RE_PNUM = re.compile(r"paragraph\s+(\d+)")
RE_DIGITS = re.compile(r"\d+")
RE_DOT = re.compile(r"^(\d+)\.(\d+)")


def format_rule_header(num: str, name: str, lang: str) -> str:
    if num == "SAR":
        return name
    return f"第{CN_NUMS.get(num, num)}條 · {name}" if lang == "zh_hk" else f"Rule {num} · {name}"


def localize_ref(ref: str, lang: str) -> str:
    out = ref.strip()
    if lang != "zh_hk":
        return out
    for pat, repl in LOCALIZE_ZH:
        out = pat.sub(repl, out)
    return out.replace("  ", " ").strip()


def parse_highlight(text: str | None, base_id: str = "", letter: str = "") -> tuple | None:
    if text:
        t = text.lower()
        if "comment" in t:
            return ("comment", None)
        if "note" in t:
            return ("note", None)
        if "third" in t or "3rd" in t:
            return ("paragraph", 3)
        if "second" in t or "2nd" in t:
            return ("paragraph", 2)
        if "first" in t or "1st" in t:
            return ("paragraph", 1)
        if m := RE_PNUM.search(t):
            return ("paragraph", int(m.group(1)))
        if m := RE_ROMAN.search(t):
            return ("subItem", m.group(1))
    if letter and not (base_id == "8:9" and letter == "f"):
        return ("subItem", letter)
    return None


def matches_highlight(paragraph: str, index: int, target: tuple | None) -> bool:
    if not target:
        return False
    kind, val = target
    trimmed = paragraph.strip()
    lower = trimmed.lower()
    if kind == "subItem":
        k = val.lower()
        return lower.startswith((f"{k}.", f"{k})", f"({k})", f"（{k}）"))
    if kind == "comment":
        return lower.startswith("comment:") or trimmed.startswith(("註釋", "註 釋"))
    if kind == "note":
        return lower.startswith("note:") or trimmed.startswith(("附註", "附 註"))
    if kind == "paragraph":
        return index == val - 1
    return False


def resolve_guidelines(context_refs: list[str]) -> list[str]:
    joined = " ".join(context_refs).lower()
    ids: list[str] = []
    if "8:11a" in joined:
        ids += ["guideline:8:11a", "guideline:8:11"]
    if "8:11b" in joined:
        ids += ["guideline:8:11b:advantage", "guideline:8:11b:dq", "guideline:8:11"]
    if "clarification 6c" in joined or ("14:1" in joined and "6c" in joined):
        ids.append("guideline:14:1")
    if "8:5 comment" in joined or ("8:5" in joined and "8:11b" not in joined):
        ids.append("guideline:8:5")
    if ("4:7" in joined and "4:8" in joined) or ("4:7" in joined and "4:9" not in joined):
        ids.append("guideline:4:7-8")
    if "4:9" in joined:
        ids += ["guideline:4:9:equipment", "guideline:4:9:glue"]
    for key in ("13:2", "6:8", "16:8"):
        if key in joined:
            ids.append(f"guideline:{key}")
    return list(dict.fromkeys(ids or ["guideline:14:1"]))


def resolve_single(raw: str, mod: str | None, ctx: list[str]) -> tuple[list[str], tuple | None]:
    cleaned = raw.strip().strip(":")
    lower = cleaned.lower()
    mod_hl = parse_highlight(mod)

    if "electronic team time-out" in lower or "electronic team time out" in lower:
        return (["external:etto"], None)
    if "video replay" in lower:
        return (["external:vr"], None)
    if "protective equipment" in lower:
        return (["external:protective"], None)
    if "appendix 1" in lower:
        return (["appendix:1"], None)
    if lower in EXACT_OVERRIDES:
        eids, hl = EXACT_OVERRIDES[lower]
        return (list(eids), mod_hl or hl)
    if lower.startswith("in connection with "):
        return resolve_single(cleaned[19:], mod, ctx)
    if lower.startswith("substitution area regulations"):
        nums = RE_DIGITS.findall(cleaned)
        return ([f"sar:{n}" for n in (nums or range(1, 7))], None)
    if m := RE_CLAR.match(lower):
        return ([f"clarification:{m.group(1)}"], mod_hl or (("subItem", m.group(2)) if m.group(2) else None))
    if "guideline" in lower:
        for key in ("13:2", "8:11a", "6:8"):
            if key in lower:
                return ([f"guideline:{key}"], None)
        return (resolve_guidelines(ctx), None)

    norm = RE_DOT.sub(r"\1:\2", cleaned).lower()
    if (m := RE_RANGE.match(norm)) and int(m.group(2)) <= int(m.group(3)):
        return ([f"{m.group(1)}:{i}" for i in range(int(m.group(2)), int(m.group(3)) + 1)], mod_hl)
    if m := RE_LRANGE.match(norm):
        return ([f"{m.group(1)}:{m.group(2)}"], mod_hl)
    if m := RE_CLAUSE.match(norm):
        base_id = f"{m.group(1)}:{m.group(2)}"
        return ([base_id], mod_hl or parse_highlight(m.group(4).strip(), base_id, m.group(3) or ""))
    return ([], None)


def resolve_all(raw_refs: list[str], lang: str, rulebook: dict) -> list[dict]:
    merged: list[tuple[str, str | None]] = []
    for raw in raw_refs:
        t = raw.strip()
        if not t:
            continue
        if t.lower() in STANDALONE_MODS and merged:
            prev, prev_mod = merged.pop()
            merged.append((prev, f"{prev_mod}, {t}" if prev_mod else t))
        else:
            merged.append((t, None))

    ctx = [r.strip() for r in raw_refs]
    out: list[dict] = []
    for idx, (raw, mod) in enumerate(merged):
        base_label = localize_ref(raw, lang).rstrip(":")
        label = (
            f"{base_label}（{localize_ref(mod, lang)}）" if lang == "zh_hk" else f"{base_label} ({localize_ref(mod, lang)})"
        ) if mod else base_label

        eids, hl = resolve_single(raw, mod, ctx)
        unique_ids = list(dict.fromkeys(eids))
        highlights = {}
        if hl:
            for eid in unique_ids:
                paras = rulebook.get(eid, {}).get("paragraphs", [])
                hits = [i for i, p in enumerate(paras) if matches_highlight(p, i, hl)]
                if hits:
                    highlights[eid] = hits

        item = {
            "id": f"{idx}-{raw}{(' ' + mod) if mod else ''}",
            "rawReference": f"{raw} {mod}" if mod else raw,
            "displayLabel": label,
            "entryIDs": unique_ids,
        }
        if highlights:
            item["highlights"] = highlights
        out.append(item)
    return out


def build_bundle(lang: str, all_strings: dict) -> dict:
    folder = "Zh_hk" if lang == "zh_hk" else "En"
    rb_doc = json.loads((SOURCE_DIR / "rulebook" / f"Rulebook_{folder}.json").read_text("utf-8"))
    rulebook = rb_doc["entries"]
    rules, questions = [], []

    for fname in RULE_FILES:
        raw_rule = json.loads((SOURCE_DIR / "rules" / folder / f"{fname}.json").read_text("utf-8"))
        num, name = raw_rule["RuleNumber"], raw_rule["Name"]
        header = format_rule_header(num, name, lang)
        q_ids = []

        for q in raw_rule["Questions"]:
            qid = q["QuestionNumber"]
            q_ids.append(qid)
            refs = resolve_all(q["RuleReferences"], lang, rulebook)
            if not refs or any(not r["entryIDs"] for r in refs):
                raise ValueError(f"Unresolved reference on Q {qid} ({lang})")
            for r in refs:
                for eid in r["entryIDs"]:
                    if not rulebook.get(eid, {}).get("paragraphs"):
                        raise ValueError(f"Missing/empty rulebook entry '{eid}' on Q {qid} ({lang})")

            answers = [
                {"answerNumber": a["AnswerNumber"], "phrase": a["Phrase"], "isCorrect": bool(a["Correct"])}
                for a in q["Answers"]
            ]
            if not any(a["isCorrect"] for a in answers):
                raise ValueError(f"Q {qid} ({lang}) has no correct answer")

            questions.append({
                "id": qid,
                "ruleNumber": num,
                "ruleName": name,
                "formattedRuleHeader": header,
                "phrase": q["Phrase"],
                "answers": answers,
                "ruleReferences": refs,
            })

        rules.append({"ruleNumber": num, "name": name, "formattedTitle": header, "questionIDs": q_ids})

    return {
        "language": lang,
        "edition": rb_doc.get("edition", ""),
        "strings": all_strings[lang],
        "rules": rules,
        "questions": questions,
        "rulebook": rulebook,
    }


def validate(en: dict, zh: dict) -> None:
    assert len(en["questions"]) == 432 and len(zh["questions"]) == 432
    assert set(en["rulebook"]) == set(zh["rulebook"])
    assert set(en["strings"]) == set(zh["strings"])
    for eq, zq in zip(en["questions"], zh["questions"]):
        assert eq["id"] == zq["id"]
        ea = {a["answerNumber"] for a in eq["answers"] if a["isCorrect"]}
        za = {a["answerNumber"] for a in zq["answers"] if a["isCorrect"]}
        assert ea == za, f"Answer mismatch on {eq['id']}"
        if eq["id"] == "8.50":
            assert ea == {"b", "c", "e"}
        if eq["id"] == "8.71":
            g = eq["ruleReferences"][-1]["entryIDs"]
            assert g[0] == "guideline:8:11b:advantage" and "guideline:8:5" not in g


def stage_pages(stage_dir: Path) -> None:
    if stage_dir.exists():
        shutil.rmtree(stage_dir)
    shutil.copytree(WEB_DIR, stage_dir)
    (stage_dir / ".nojekyll").write_text("", "utf-8")

    data_dir = stage_dir / "data"
    data_dir.mkdir(exist_ok=True)
    for name in ("bundle_en.json", "bundle_zh_hk.json"):
        shutil.copy2(COMPILED_DIR / name, data_dir / name)

    privacy_dir = stage_dir / "privacy"
    privacy_dir.mkdir(exist_ok=True)
    shutil.copy2(DOCS_DIR / "index.html", privacy_dir / "index.html")

    app_redirect = stage_dir / "app"
    app_redirect.mkdir(exist_ok=True)
    (app_redirect / "index.html").write_text(
        '<!doctype html><meta charset="utf-8"><meta http-equiv="refresh" content="0;url=../"><a href="../">Continue</a>\n',
        "utf-8",
    )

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
    parser.add_argument("--stage-pages", type=Path)
    args = parser.parse_args()

    all_strings = json.loads((SOURCE_DIR / "strings.json").read_text("utf-8"))
    en, zh = build_bundle("en", all_strings), build_bundle("zh_hk", all_strings)
    validate(en, zh)

    COMPILED_DIR.mkdir(parents=True, exist_ok=True)
    for lang, bundle in (("en", en), ("zh_hk", zh)):
        out = COMPILED_DIR / f"bundle_{lang}.json"
        out.write_text(json.dumps(bundle, ensure_ascii=False, separators=(",", ":")), "utf-8")
        print(f"Wrote {out.relative_to(ROOT)} ({out.stat().st_size / 1024:.1f} KB)")

    if args.stage_pages:
        stage_pages(args.stage_pages)
    return 0


if __name__ == "__main__":
    sys.exit(main())
