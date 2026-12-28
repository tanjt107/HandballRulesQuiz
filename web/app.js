const STORAGE_KEY = "HandballRulesQuiz.SavedSession.v1";
const BANNER_KEY = "HandballRulesQuiz.InstallBannerDismissed.v1";
const MANIFEST_SHA_KEY = "HandballRulesQuiz.PlatformRulesSha.v1";
const BUNDLE_CACHE_NAME = "hk-handball-rules-bundles-v1";
const PLATFORM_API_BASE = "https://hk-handball-data-api.hkhandball.workers.dev";
const LANGS = [
  { id: "zh_hk", label: "繁體中文（香港）", file: "./data/bundle_zh_hk.json", remotePath: "/v1/snapshots/rules/bundle_zh_hk.json" },
  { id: "en", label: "English", file: "./data/bundle_en.json", remotePath: "/v1/snapshots/rules/bundle_en.json" },
];
const ICONS = {
  square: `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><rect x="3" y="3" width="18" height="18" rx="4"/></svg>`,
  checkSq: `<svg viewBox="0 0 24 24" fill="currentColor"><path d="M5 3h14a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2zm5.2 13.7 6.5-6.5-1.4-1.4-5.1 5.1-2.5-2.5-1.4 1.4 3.9 3.9z"/></svg>`,
  check: `<svg viewBox="0 0 24 24" fill="currentColor"><path d="M12 2a10 10 0 1 0 0 20 10 10 0 0 0 0-20zm-1.2 14.3-4.1-4.1 1.4-1.4 2.7 2.7 5.5-5.5 1.4 1.4-6.9 6.9z"/></svg>`,
  warn: `<svg viewBox="0 0 24 24" fill="currentColor"><path d="M12 2a10 10 0 1 0 0 20 10 10 0 0 0 0-20zm1 15h-2v-2h2v2zm0-4h-2V7h2v6z"/></svg>`,
  xmark: `<svg viewBox="0 0 24 24" fill="currentColor"><path d="M12 2a10 10 0 1 0 0 20 10 10 0 0 0 0-20zm3.5 12.1-1.4 1.4L12 13.4l-2.1 2.1-1.4-1.4 2.1-2.1-2.1-2.1 1.4-1.4L12 10.6l2.1-2.1 1.4 1.4-2.1 2.1 2.1 2.1z"/></svg>`,
  circle: `<svg viewBox="0 0 24 24" width="22" height="22" fill="none" stroke="currentColor" stroke-width="2"><circle cx="12" cy="12" r="9"/></svg>`,
  book: `<svg viewBox="0 0 24 24" width="13" height="13" fill="none" stroke="currentColor" stroke-width="2"><path d="M4 19.5A2.5 2.5 0 0 1 6.5 17H20"/><path d="M6.5 2H20v20H6.5A2.5 2.5 0 0 1 4 19.5v-15A2.5 2.5 0 0 1 6.5 2z"/></svg>`,
};

const $ = (id) => document.getElementById(id);
const esc = (s) => String(s).replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
const fmt = (t, v) => Object.entries(v).reduce((a, [k, val]) => a.replaceAll(`{${k}}`, val), t || "");
const isStandalone = () => matchMedia("(display-mode: standalone)").matches || navigator.standalone === true;
const isMobile = () => /android|iphone|ipad|ipod/i.test(navigator.userAgent);

const cache = new Map();
const S = {
  lang: "zh_hk", bundle: null, qMap: new Map(),
  selectedRules: new Set(), completed: new Set(), remaining: new Set(), total: 0,
  currentID: null, picks: new Set(), result: null, error: null,
  sheetMode: null, draftRules: new Set(), installPrompt: null, swReady: false,
};
const str = () => S.bundle?.strings || {};

async function loadBundle(lang) {
  if (cache.has(lang)) return cache.get(lang);
  const entry = LANGS.find((l) => l.id === lang) || LANGS[0];
  if ("caches" in window) {
    try {
      const store = await caches.open(BUNDLE_CACHE_NAME);
      const cached = await store.match(`${PLATFORM_API_BASE}${entry.remotePath}`);
      if (cached) {
        const data = await cached.json();
        if (Array.isArray(data?.rules) && Array.isArray(data?.questions)) {
          cache.set(lang, data);
          return data;
        }
      }
    } catch {}
  }
  const res = await fetch(entry.file);
  if (!res.ok) throw new Error(`HTTP ${res.status}`);
  const data = await res.json();
  cache.set(lang, data);
  return data;
}

async function syncRemoteBundlesInBackground() {
  if (!("caches" in window)) return;
  try {
    const mRes = await fetch(`${PLATFORM_API_BASE}/v1/rules/manifest`, { cache: "no-store" });
    if (!mRes.ok) return;
    const manifest = await mRes.json();
    if (!manifest?.ready || !manifest?.sha256) return;
    if (localStorage.getItem(MANIFEST_SHA_KEY) === manifest.sha256) return;

    const store = await caches.open(BUNDLE_CACHE_NAME);
    const updated = new Map();
    for (const entry of LANGS) {
      const remoteUrl = `${PLATFORM_API_BASE}${manifest.bundles?.[entry.id] || entry.remotePath}`;
      const res = await fetch(remoteUrl, { cache: "no-store" });
      if (!res.ok) return;
      const text = await res.text();
      const parsed = JSON.parse(text);
      if (!Array.isArray(parsed?.rules) || !Array.isArray(parsed?.questions)) return;
      await store.put(
        `${PLATFORM_API_BASE}${entry.remotePath}`,
        new Response(text, { headers: { "Content-Type": "application/json; charset=utf-8" } })
      );
      updated.set(entry.id, parsed);
    }

    localStorage.setItem(MANIFEST_SHA_KEY, manifest.sha256);
    for (const [id, data] of updated.entries()) cache.set(id, data);

    // Refresh active bundle immediately only when the user isn't mid-question
    if (S.bundle && S.picks.size === 0 && !S.result && updated.has(S.lang)) {
      S.bundle = updated.get(S.lang);
      S.qMap = new Map(S.bundle.questions.map((q) => [q.id, q]));
      recomputePool();
      render();
    }
  } catch {}
}

function save() {
  if (!S.bundle) return;
  try {
    localStorage.setItem(STORAGE_KEY, JSON.stringify({
      completedQuestionIDs: [...S.completed],
      selectedRuleNumbers: S.bundle.rules.map((r) => r.ruleNumber).filter((n) => S.selectedRules.has(n)),
      currentQuestionID: S.currentID,
      language: S.lang,
    }));
  } catch {}
}

function recomputePool() {
  const active = S.bundle.rules.filter((r) => S.selectedRules.has(r.ruleNumber)).flatMap((r) => r.questionIDs);
  S.total = active.length;
  S.remaining = new Set(active.filter((id) => !S.completed.has(id)));
}

function pickRandom(exclude) {
  const arr = [...S.remaining];
  if (arr.length <= 1) return arr[0] ?? null;
  const pool = arr.filter((id) => id !== exclude);
  return (pool.length ? pool : arr)[Math.floor(Math.random() * (pool.length || arr.length))];
}

function advance(exclude) {
  S.picks = new Set();
  S.result = null;
  S.currentID = pickRandom(exclude);
  save();
  render();
  scrollTo({ top: 0, behavior: "smooth" });
}

function setRules(next) {
  const valid = new Set(S.bundle.rules.map((r) => r.ruleNumber));
  const filtered = new Set([...next].filter((n) => valid.has(n)));
  if (!filtered.size || (filtered.size === S.selectedRules.size && [...filtered].every((n) => S.selectedRules.has(n)))) return;
  S.selectedRules = filtered;
  recomputePool();
  if (S.currentID && S.remaining.has(S.currentID)) { save(); render(); } else { advance(null); }
}

function resetAll(closeSheet) {
  const t = str();
  if (!confirm(`${t.resetAlertTitle}\n\n${t.resetAlertMessage}`)) return;
  S.completed = new Set();
  if (!S.selectedRules.size) S.selectedRules = new Set(S.bundle.rules.map((r) => r.ruleNumber));
  recomputePool();
  advance(null);
  if (closeSheet) $("sheet").close();
}

async function switchLang(lang) {
  if (lang === S.lang) return;
  S.bundle = await loadBundle(lang);
  S.lang = lang;
  S.qMap = new Map(S.bundle.questions.map((q) => [q.id, q]));
  document.documentElement.lang = lang === "zh_hk" ? "zh-HK" : "en";
  document.title = str().appTitle;
  save();
  render();
  if ($("sheet").open) renderSheet();
}

async function triggerInstall() {
  if (S.installPrompt) {
    const ev = S.installPrompt; S.installPrompt = null;
    await ev.prompt();
    if ((await ev.userChoice).outcome === "accepted") localStorage.setItem(BANNER_KEY, "1");
    renderBanner();
    return;
  }
  const t = str();
  alert(/iphone|ipad|ipod/i.test(navigator.userAgent) ? t.installManualIOS : t.installManualAndroid);
}

// --- Render ---
function renderBanner() {
  const show = !isStandalone() && localStorage.getItem(BANNER_KEY) !== "1" && S.bundle && (S.installPrompt || isMobile());
  $("install-banner").classList.toggle("hidden", !show);
  if (!show) return;
  const t = str();
  $("install-banner-text").textContent = t.installBannerAndroid;
  $("install-banner-action").textContent = t.installBannerAction;
}

function render() {
  const t = str();
  $("app-title").textContent = t.appTitle || "Handball Rules Quiz";
  $("settings-btn").setAttribute("aria-label", t.settingsTitle || "Settings");
  renderBanner();

  if (S.error) {
    $("main").innerHTML = `<div class="empty"><h2>${esc(t.loadErrorTitle || "Error")}</h2><p>${esc(S.error)}</p></div>`;
    $("action-bar").classList.add("hidden");
    return;
  }
  if (!S.bundle) return;

  if (S.total > 0 && !S.remaining.size) {
    $("main").innerHTML = `
      <div class="empty">
        <div style="color:var(--green);width:60px">${ICONS.check}</div>
        <h2>${esc(t.allDoneTitle)}</h2>
        <p>${esc(fmt(t.allDoneSubtitleFormat, { total: S.total }))}</p>
        <button class="btn primary" data-act="reset">${esc(t.startOver)}</button>
      </div>`;
    $("action-bar").classList.add("hidden");
    return;
  }

  const q = S.qMap.get(S.currentID);
  if (!q) return;
  const done = Math.max(0, S.total - S.remaining.size);

  const optsHTML = q.answers.map((a) => {
    let cls = "", icon = ICONS.square, badge = "";
    if (S.result) {
      const picked = S.result.picks.has(a.answerNumber);
      if (a.isCorrect && picked) { cls = "correct"; icon = ICONS.check; badge = t.badgeCorrect; }
      else if (a.isCorrect) { cls = "missed"; icon = ICONS.warn; badge = t.badgeMissed; }
      else if (picked) { cls = "wrong"; icon = ICONS.xmark; badge = t.badgeWrong; }
      else { cls = "dimmed"; }
    } else if (S.picks.has(a.answerNumber)) {
      cls = "selected"; icon = ICONS.checkSq;
    }
    return `<button class="opt ${cls}" type="button" data-pick="${esc(a.answerNumber)}" ${S.result ? "disabled" : ""}>
      ${icon}<div class="opt-body"><div><span class="opt-key">${esc(a.answerNumber)})</span>${esc(a.phrase)}</div>
      ${badge ? `<span class="badge ${cls}">${esc(badge)}</span>` : ""}</div></button>`;
  }).join("");

  let fbHTML = "";
  if (S.result) {
    const ok = S.result.ok;
    const ans = q.answers.filter((a) => a.isCorrect).map((a) => a.answerNumber).join(", ");
    const chips = q.ruleReferences.map((r, i) => `<button class="chip" type="button" data-ref="${i}">${ICONS.book}${esc(r.displayLabel)}</button>`).join("");
    fbHTML = `<section id="fb" class="card feedback ${ok ? "ok" : ""}">
      <div class="fb-head ${ok ? "ok" : ""}">${ok ? ICONS.check : ICONS.xmark}<span>${esc(ok ? t.correctHeadline : t.incorrectHeadline)}</span></div>
      <p class="fb-ans">${esc(t.correctAnswersPrefix)}${esc(ans)}</p>
      ${chips ? `<hr><div class="refs-head"><span>${esc(t.ruleReferencesTitle)}</span><span>${esc(t.tapRuleToReadHint)}</span></div><div class="chips">${chips}</div>` : ""}
    </section>`;
  }

  $("main").innerHTML = `<div class="stack">
    <div><span class="progress-label">${esc(fmt(t.progressSummaryFormat, { completed: done, total: S.total, remaining: S.remaining.size }))}</span>
      <div class="progress-track"><div class="progress-fill" style="width:${(done / S.total) * 100}%"></div></div></div>
    <article class="card"><div class="q-meta"><span class="qid">${esc(q.id)}</span><span class="rule-hdr">${esc(q.formattedRuleHeader)}</span></div>
      <p class="q-phrase">${esc(q.phrase)}</p></article>
    <div class="options">${optsHTML}</div>${fbHTML}</div>`;

  $("action-bar").classList.remove("hidden");
  $("action-bar-inner").innerHTML = !S.result
    ? `<button class="btn primary" data-act="submit" ${S.picks.size ? "" : "disabled"}>${esc(t.submit)}</button>`
    : S.result.ok
      ? `<button class="btn primary" data-act="complete">${esc(t.completeAndNext)}</button><button class="btn secondary" data-act="keep">${esc(t.keepInPool)}</button>`
      : `<button class="btn primary" data-act="keep">${esc(t.nextQuestion)}</button>`;
}

// --- Unified Sheet (<dialog>) for Settings, Rule Selection, and Rulebook ---
function openSheet(mode, ref) {
  S.sheetMode = mode;
  S.sheetRef = ref || null;
  if (mode === "rules") S.draftRules = new Set(S.selectedRules);
  renderSheet();
  if (!$("sheet").open) $("sheet").showModal();
  $("sheet-body").scrollTop = 0;
}

function renderSheet() {
  const t = str();
  $("sheet-done").textContent = t.done;
  $("sheet-back").classList.toggle("hidden", S.sheetMode !== "rules");
  $("sheet-back").textContent = `‹ ${t.back}`;

  if (S.sheetMode === "rulebook") {
    const ref = S.sheetRef;
    $("sheet-title").textContent = ref.displayLabel;
    const entries = ref.entryIDs.map((id) => S.bundle.rulebook[id]).filter(Boolean);
    $("sheet-body").innerHTML = entries.length
      ? entries.map((e) => `<article class="rb-entry"><div><small>${esc(e.sectionTitle)}</small><h3>${esc(e.title)}</h3></div><hr>
          ${e.paragraphs.map((p, i) => `<p class="rb-p ${ref.highlights?.[e.id]?.includes(i) ? "hl" : ""}">${esc(p)}</p>`).join("")}</article>`).join("")
        + (S.bundle.edition ? `<div class="rb-ed">${esc(S.bundle.edition)}</div>` : "")
      : `<div class="empty" style="min-height:25vh"><h2>${esc(t.ruleNotFoundTitle)}</h2><p>${esc(ref.displayLabel)}</p></div>`;
    return;
  }

  if (S.sheetMode === "rules") {
    $("sheet-title").textContent = t.ruleSelectionTitle;
    const totalR = S.bundle.rules.length, d = S.draftRules;
    const qCnt = S.bundle.rules.filter((r) => d.has(r.ruleNumber)).reduce((a, r) => a + r.questionIDs.length, 0);
    const foot = !d.size
      ? `<div class="group-foot warn">${esc(t.selectAtLeastOneRuleHint)}</div>`
      : `<div class="group-foot">${esc(fmt(t.ruleSelectionFooterFormat, { selected: d.size, total: totalR, count: qCnt }))}</div>`;
    $("sheet-body").innerHTML = `
      <section class="group"><div class="list"><div class="rule-btns">
        <button class="btn secondary" data-act="selAll" ${d.size === totalR ? "disabled" : ""}>${esc(t.selectAll)}</button>
        <button class="btn secondary" data-act="clrAll" ${!d.size ? "disabled" : ""}>${esc(t.clearAll)}</button>
      </div></div>${foot}</section>
      <section class="group"><div class="list">${S.bundle.rules.map((r) => {
        const on = d.has(r.ruleNumber);
        const done = r.questionIDs.filter((id) => S.completed.has(id)).length;
        return `<button class="row" type="button" data-rule="${esc(r.ruleNumber)}"><div class="rule-left">
          <span style="color:${on ? "var(--accent)" : "var(--sub)"};width:22px;display:inline-flex">${on ? ICONS.check : ICONS.circle}</span>
          <div>${esc(r.formattedTitle)}<span class="rule-sub">${esc(fmt(t.ruleProgressSubtitleFormat, { completed: done, total: r.questionIDs.length }))}</span></div>
        </div></button>`;
      }).join("")}</div></section>`;
    return;
  }

  $("sheet-title").textContent = t.settingsTitle;
  const done = Math.max(0, S.total - S.remaining.size);
  const totalR = S.bundle.rules.length, selR = S.selectedRules.size;
  const ruleSum = selR >= totalR ? fmt(t.selectedRulesAllFormat, { total: totalR }) : fmt(t.selectedRulesSubsetFormat, { selected: selR, total: totalR, count: S.total });

  $("sheet-body").innerHTML = `
    <section class="group"><div class="group-title">${esc(t.languageSection)}</div><div class="list">
      ${LANGS.map((l) => `<button class="row" data-lang="${l.id}"><span>${esc(l.label)}</span><span class="row-accent">${S.lang === l.id ? "✓" : ""}</span></button>`).join("")}
    </div></section>
    <section class="group"><div class="group-title">${esc(t.questionPoolSection)}</div><div class="list">
      <button class="row" data-act="rules"><span>${esc(t.selectedRulesLabel)}</span><span class="row-val">${esc(ruleSum)} ›</span></button>
    </div></section>
    <section class="group"><div class="group-title">${esc(t.sessionSection)}</div><div class="list">
      <div class="row"><span>${esc(t.completedLabel)}</span><span class="row-val">${done}</span></div>
      <div class="row"><span>${esc(t.remainingLabel)}</span><span class="row-val">${S.remaining.size}</span></div>
      <div class="row"><span>${esc(t.totalLabel)}</span><span class="row-val">${S.total}</span></div>
      <button class="row" data-act="resetSheet"><span class="row-danger">${esc(t.resetButton)}</span></button>
    </div></section>
    ${isStandalone() ? "" : `<section class="group"><div class="group-title">${esc(t.installSection)}</div><div class="list">
      <button class="row" data-act="install"><span class="row-accent">${esc(t.installButton)}</span></button></div>
      ${S.swReady ? `<div class="group-foot">${esc(t.offlineReadyBadge)}</div>` : ""}</section>`}
    <section class="group"><div class="group-title">${esc(t.aboutSection)}</div><div class="list">
      <div class="row"><span>${esc(t.rulesVersionLabel)}</span><span class="row-val">${esc(t.rulesVersionValue)}</span></div>
    </div><div class="group-foot">${esc(t.disclaimerFooter)}</div></section>`;
}

// --- Delegated Events ---
document.addEventListener("click", (e) => {
  const el = e.target.closest("[data-pick],[data-ref],[data-act],[data-lang],[data-rule]");
  if (!el) return;
  if (el.dataset.pick && !S.result) {
    S.picks.has(el.dataset.pick) ? S.picks.delete(el.dataset.pick) : S.picks.add(el.dataset.pick);
    render();
  } else if (el.dataset.ref !== undefined) {
    openSheet("rulebook", S.qMap.get(S.currentID)?.ruleReferences[Number(el.dataset.ref)]);
  } else if (el.dataset.lang) {
    switchLang(el.dataset.lang);
  } else if (el.dataset.rule) {
    const r = el.dataset.rule;
    S.draftRules.has(r) ? S.draftRules.delete(r) : S.draftRules.add(r);
    if (S.draftRules.size) setRules(S.draftRules);
    renderSheet();
  } else if (el.dataset.act === "submit") {
    const q = S.qMap.get(S.currentID);
    const correct = new Set(q.answers.filter((a) => a.isCorrect).map((a) => a.answerNumber));
    S.result = { picks: new Set(S.picks), ok: correct.size === S.picks.size && [...correct].every((id) => S.picks.has(id)) };
    render();
    $("fb")?.scrollIntoView({ behavior: "smooth", block: "nearest" });
  } else if (el.dataset.act === "complete") {
    S.completed.add(S.currentID); S.remaining.delete(S.currentID); advance(S.currentID);
  } else if (el.dataset.act === "keep") { advance(S.currentID); }
  else if (el.dataset.act === "reset") { resetAll(false); }
  else if (el.dataset.act === "resetSheet") { resetAll(true); }
  else if (el.dataset.act === "rules") { openSheet("rules"); }
  else if (el.dataset.act === "selAll") { S.draftRules = new Set(S.bundle.rules.map((r) => r.ruleNumber)); setRules(S.draftRules); renderSheet(); }
  else if (el.dataset.act === "clrAll") { S.draftRules = new Set(); renderSheet(); }
  else if (el.dataset.act === "install") { triggerInstall(); }
});

$("settings-btn").addEventListener("click", () => openSheet("settings"));
$("sheet-done").addEventListener("click", () => $("sheet").close());
$("sheet-back").addEventListener("click", () => openSheet("settings"));
$("sheet").addEventListener("click", (e) => { if (e.target === $("sheet")) $("sheet").close(); });
$("install-banner-action").addEventListener("click", triggerInstall);
$("install-banner-dismiss").addEventListener("click", () => { localStorage.setItem(BANNER_KEY, "1"); renderBanner(); });

addEventListener("beforeinstallprompt", (e) => { e.preventDefault(); S.installPrompt = e; renderBanner(); });
addEventListener("appinstalled", () => { S.installPrompt = null; localStorage.setItem(BANNER_KEY, "1"); renderBanner(); });

// --- Bootstrap ---
(async () => {
  if ("serviceWorker" in navigator) {
    navigator.serviceWorker.register("./sw.js", { scope: "./" })
      .then(() => navigator.serviceWorker.ready)
      .then(() => { S.swReady = true; if ($("sheet").open && S.sheetMode === "settings") renderSheet(); })
      .catch(() => {});
  }
  let saved = null;
  try { saved = JSON.parse(localStorage.getItem(STORAGE_KEY) || "null"); } catch {}
  S.lang = saved?.language === "en" ? "en" : "zh_hk";
  try {
    S.bundle = await loadBundle(S.lang);
    S.qMap = new Map(S.bundle.questions.map((q) => [q.id, q]));
    document.documentElement.lang = S.lang === "zh_hk" ? "zh-HK" : "en";
    document.title = str().appTitle;
    const allR = new Set(S.bundle.rules.map((r) => r.ruleNumber));
    const allQ = new Set(S.bundle.questions.map((q) => q.id));
    S.completed = new Set((saved?.completedQuestionIDs || []).filter((id) => allQ.has(id)));
    const validR = new Set((saved?.selectedRuleNumbers || []).filter((n) => allR.has(n)));
    S.selectedRules = validR.size ? validR : allR;
    recomputePool();
    S.currentID = saved?.currentQuestionID && S.remaining.has(saved.currentQuestionID) ? saved.currentQuestionID : pickRandom(null);
    save();
    render();
    syncRemoteBundlesInBackground();
  } catch (err) { S.error = String(err); render(); }
})();
