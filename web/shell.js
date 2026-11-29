// Shared page shell: languages (D-025), sound toggle, reduced motion, stamp
// and version check (D-005), Debug button + F9 light report (D-009) with a
// crash notice after reload. Each page defines PAGE = { id, strings, settings() }.
"use strict";
const REPO = "RobertBoettcherSF/ada-iterative-topology";
const STAMP = document.querySelector("meta[name=stamp]").content;
const store = {
  get(k, d) { try { const v = localStorage.getItem("it." + k); return v === null ? d : JSON.parse(v); } catch (e) { return d; } },
  set(k, v) { try { localStorage.setItem("it." + k, JSON.stringify(v)); } catch (e) { /* private mode */ } },
};
const LOG = { errors: [], events: [], started: Date.now(), frames: 0, fpsSamples: [] };
function event(name, data) { LOG.events.push({ t: Date.now() - LOG.started, name, ...(data || {}) }); if (LOG.events.length > 80) LOG.events.shift(); }
function recordError(msg, file, line, col) {
  LOG.errors.push({ t: Date.now() - LOG.started, msg: String(msg), file: file || "", line: line || 0, col: col || 0 });
  store.set("crash", { stamp: STAMP, page: PAGE.id, when: new Date().toISOString(), msg: String(msg), file: file || "", line: line || 0 });
}
window.addEventListener("error", (e) => recordError(e.message, e.filename, e.lineno, e.colno));
window.addEventListener("unhandledrejection", (e) => recordError("unhandled rejection: " + (e.reason && e.reason.stack || e.reason)));

const SHELL_STRINGS = {
  "en-GB": { sound: "Sound", soundOff: "Sound off", debug: "Debug", rpTitle: "Debug report (F9)", rpPrompt: "What did you expect? (optional)",
    download: "Download", cancel: "Cancel", newer: "A newer version is online:", reload: "Load it",
    crash: "The last visit hit an error. Press Debug to download a report.", dismiss: "OK" },
  de: { sound: "Ton", soundOff: "Ton aus", debug: "Debug", rpTitle: "Debug-Bericht (F9)", rpPrompt: "Was hast du erwartet? (optional)",
    download: "Herunterladen", cancel: "Abbrechen", newer: "Eine neuere Version ist online:", reload: "Laden",
    crash: "Beim letzten Besuch trat ein Fehler auf. Debug lädt einen Bericht herunter.", dismiss: "OK" },
  es: { sound: "Sonido", soundOff: "Sin sonido", debug: "Debug", rpTitle: "Informe de depuración (F9)", rpPrompt: "¿Qué esperabas? (opcional)",
    download: "Descargar", cancel: "Cancelar", newer: "Hay una versión más reciente:", reload: "Cargar",
    crash: "La última visita tuvo un error. Pulsa Debug para descargar un informe.", dismiss: "OK" },
  fr: { sound: "Son", soundOff: "Son coupé", debug: "Debug", rpTitle: "Rapport de débogage (F9)", rpPrompt: "Qu’attendiez-vous ? (facultatif)",
    download: "Télécharger", cancel: "Annuler", newer: "Une version plus récente est en ligne :", reload: "Charger",
    crash: "La dernière visite a rencontré une erreur. Debug télécharge un rapport.", dismiss: "OK" },
};
const LANGS = ["en-GB", "de", "es", "fr"];
function pickLang() {
  const q = new URLSearchParams(location.search).get("lang");
  if (LANGS.includes(q)) return q;
  const s = store.get("lang", null);
  if (LANGS.includes(s)) return s;
  const n = (navigator.language || "en").slice(0, 2);
  return { de: "de", es: "es", fr: "fr" }[n] || "en-GB";
}
let lang = pickLang();
function t(key) { const p = PAGE.strings[lang] || PAGE.strings["en-GB"]; const s = SHELL_STRINGS[lang];
  return (p && p[key]) ?? (s && s[key]) ?? PAGE.strings["en-GB"][key] ?? SHELL_STRINGS["en-GB"][key] ?? key; }
function applyLang() {
  document.documentElement.lang = lang;
  document.querySelectorAll("[data-t]").forEach((el) => { el.textContent = t(el.dataset.t); });
  document.querySelectorAll("[data-th]").forEach((el) => { el.innerHTML = t(el.dataset.th); });
  document.querySelectorAll(".flag").forEach((f) => f.setAttribute("aria-pressed", String(f.dataset.lang === lang)));
  updateSoundButton();
  if (PAGE.onLang) PAGE.onLang();
}
document.querySelectorAll(".flag").forEach((f) => f.addEventListener("click", () => {
  lang = f.dataset.lang; store.set("lang", lang); event("lang", { lang }); applyLang(); blip(660);
}));

// Sound: soft blips only, unlocked on the first tap anywhere, silent when hidden.
let soundOn = store.get("sound", true);
let audio = null;
function unlockAudio() {
  if (audio) return;
  try { audio = new (window.AudioContext || window.webkitAudioContext)(); event("audio_unlocked"); } catch (e) { audio = null; }
}
window.addEventListener("pointerdown", unlockAudio, { once: true, capture: true });
window.addEventListener("keydown", unlockAudio, { once: true, capture: true });
document.addEventListener("visibilitychange", () => { if (audio) { (document.hidden ? audio.suspend() : audio.resume()).catch(() => {}); } });  // the promise rejects when leaving the page
function blip(freq) {
  if (!soundOn || !audio || document.hidden) return;
  const o = audio.createOscillator(), g = audio.createGain(), now = audio.currentTime;
  o.type = "sine"; o.frequency.value = freq || 520;
  g.gain.setValueAtTime(0.0001, now); g.gain.exponentialRampToValueAtTime(0.05, now + 0.01); g.gain.exponentialRampToValueAtTime(0.0001, now + 0.12);
  o.connect(g).connect(audio.destination); o.start(now); o.stop(now + 0.14);
}
const soundBtn = document.getElementById("sound");
function updateSoundButton() { soundBtn.textContent = soundOn ? "🔊 " + t("sound") : "🔇 " + t("soundOff"); soundBtn.setAttribute("aria-pressed", String(!soundOn)); }
soundBtn.addEventListener("click", () => { soundOn = !soundOn; store.set("sound", soundOn); event("sound", { on: soundOn }); updateSoundButton(); blip(440); });

const reducedMotion = () => matchMedia("(prefers-reduced-motion: reduce)").matches;

// FPS: frames actually drawn per second, sampled each second.
function countFrame() { LOG.frames++; }
setInterval(() => { LOG.fpsSamples.push(LOG.frames); LOG.frames = 0; if (LOG.fpsSamples.length > 60) LOG.fpsSamples.shift(); }, 1000);

// F9 light report (D-009): settings, fps, errors; stamp in name and body (D-005).
const modal = document.getElementById("report");
function openReport() { event("report_open"); modal.hidden = false; document.getElementById("expect").focus(); }
function downloadReport() {
  const fps = LOG.fpsSamples.filter((f) => f > 0);
  const report = {
    schema: "it-light-report v1", stamp: STAMP, page: PAGE.id, url: location.href, created: new Date().toISOString(),
    expected: document.getElementById("expect").value,
    settings: { lang, sound: soundOn, reduced_motion: reducedMotion(), ...(PAGE.settings ? PAGE.settings() : {}) },
    fps: { samples: LOG.fpsSamples.slice(-20), mean_when_drawing: fps.length ? Math.round(fps.reduce((a, b) => a + b, 0) / fps.length) : 0 },
    errors: LOG.errors, previous_crash: store.get("crash", null), events: LOG.events,
    environment: { ua: navigator.userAgent, viewport: [innerWidth, innerHeight], dpr: devicePixelRatio, touch: navigator.maxTouchPoints || 0 },
  };
  const name = "it-report-" + PAGE.id + "-" + STAMP.replace(/[^A-Za-z0-9.-]+/g, "_") + ".json";
  const a = document.createElement("a");
  a.href = URL.createObjectURL(new Blob([JSON.stringify(report, null, 2)], { type: "application/json" }));
  a.download = name; document.body.appendChild(a); a.click(); a.remove();
  setTimeout(() => URL.revokeObjectURL(a.href), 800);
  event("report_saved", { name }); modal.hidden = true; store.set("crash", null);
  document.getElementById("crash").hidden = true;
}
document.getElementById("debug").addEventListener("click", openReport);
document.getElementById("rp-download").addEventListener("click", downloadReport);
document.getElementById("rp-cancel").addEventListener("click", () => { modal.hidden = true; });
window.addEventListener("keydown", (e) => {
  if (e.key === "F9" || e.code === "F9") { e.preventDefault(); openReport(); }
  if ((e.key === "Escape" || e.code === "Escape") && !modal.hidden) modal.hidden = true;
});

// Crash notice after reload.
const lastCrash = store.get("crash", null);
if (lastCrash) document.getElementById("crash").hidden = false;
document.getElementById("crash-ok").addEventListener("click", () => { store.set("crash", null); document.getElementById("crash").hidden = true; });

// Version check (D-005): the raw origin, never githack; no-store.
document.querySelectorAll(".stamp-text").forEach((el) => { el.textContent = STAMP; });
(function checkVersion() {
  const live = /github\.io$|githack\.com$/.test(location.hostname);
  const url = live ? "https://raw.githubusercontent.com/" + REPO + "/main/docs/version.txt" : "version.txt";
  fetch(url + "?t=" + Date.now(), { cache: "no-store" }).then((r) => (r.ok ? r.text() : "")).then((txt) => {
    const remote = txt.trim();
    if (remote && remote !== STAMP && live) {
      document.getElementById("newer-stamp").textContent = remote;
      document.getElementById("newer").hidden = false;
      event("newer_version", { remote });
    }
  }).catch(() => {});
})();
document.getElementById("newer-reload").addEventListener("click", () => {
  location.href = "https://robertboettchersf.github.io/ada-iterative-topology/" + (PAGE.path || "") + "?v=" + Date.now();
});
