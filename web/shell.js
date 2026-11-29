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
  "en-GB": { iosHint: "iPhone: no sound? Flip the ring/silent switch to ring — silent mode mutes web audio.", sound: "Sound", soundOff: "Sound off", debug: "Debug", rpTitle: "Debug report (F9)", rpPrompt: "What did you expect? (optional)",
    download: "Download", cancel: "Cancel", newer: "A newer version is online:", reload: "Load it",
    crash: "The last visit hit an error. Press Debug to download a report.", dismiss: "OK" },
  de: { iosHint: "iPhone: kein Ton? Den Klingel-/Lautlos-Schalter auf Klingeln stellen – im Lautlos-Modus schweigt Web-Audio.", sound: "Ton", soundOff: "Ton aus", debug: "Debug", rpTitle: "Debug-Bericht (F9)", rpPrompt: "Was hast du erwartet? (optional)",
    download: "Herunterladen", cancel: "Abbrechen", newer: "Eine neuere Version ist online:", reload: "Laden",
    crash: "Beim letzten Besuch trat ein Fehler auf. Debug lädt einen Bericht herunter.", dismiss: "OK" },
  es: { iosHint: "iPhone: ¿sin sonido? Pon el interruptor de timbre/silencio en timbre: el modo silencio apaga el audio web.", sound: "Sonido", soundOff: "Sin sonido", debug: "Debug", rpTitle: "Informe de depuración (F9)", rpPrompt: "¿Qué esperabas? (opcional)",
    download: "Descargar", cancel: "Cancelar", newer: "Hay una versión más reciente:", reload: "Cargar",
    crash: "La última visita tuvo un error. Pulsa Debug para descargar un informe.", dismiss: "OK" },
  fr: { iosHint: "iPhone : pas de son ? Mettez le bouton sonnerie/silencieux sur sonnerie – le mode silencieux coupe l’audio web.", sound: "Son", soundOff: "Son coupé", debug: "Debug", rpTitle: "Rapport de débogage (F9)", rpPrompt: "Qu’attendiez-vous ? (facultatif)",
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
  showIosHint();
  if (PAGE.onLang) PAGE.onLang();
}
document.querySelectorAll(".flag").forEach((f) => f.addEventListener("click", () => {
  lang = f.dataset.lang; store.set("lang", lang); event("lang", { lang }); applyLang(); chime(lang);
}));

// Sound (v0.1.1): one AudioContext behind a master gain (the Sound toggle).
// iPhone Safari only starts audio inside a tap, so every pointerdown /
// touchend / click / key resumes the context and plays a silent buffer until
// it runs; sounds asked for before that wait for the resume. The ring/silent
// switch still mutes web audio on iPhone: a short hint says so.
let soundOn = store.get("sound", true);
const AUDIO = { ctx: null, master: null, unlocked: false, last: "", count: 0, drone: null, ios: /iP(hone|ad|od)/.test(navigator.userAgent) || (navigator.platform === "MacIntel" && navigator.maxTouchPoints > 1), hintShown: false };
window.AUDIO = AUDIO;
function ensureAudio() {
  if (AUDIO.ctx) return AUDIO.ctx;
  try {
    const C = window.AudioContext || window.webkitAudioContext;
    AUDIO.ctx = new C();
    AUDIO.master = AUDIO.ctx.createGain();
    AUDIO.master.gain.value = soundOn ? 1 : 0;
    AUDIO.master.connect(AUDIO.ctx.destination);
    AUDIO.ctx.onstatechange = () => { event("audio_state", { state: AUDIO.ctx.state }); if (AUDIO.ctx.state === "running") AUDIO.unlocked = true; };
  } catch (e) { AUDIO.ctx = null; recordError("AudioContext unavailable: " + e); }
  return AUDIO.ctx;
}
// Firefox grants activation on click, not pointerdown: create the context
// only on an activating event (touchend/click/keydown), else just resume.
function unlockAudio(e) {
  const activating = !e || e.type !== "pointerdown";
  const c = activating ? ensureAudio() : AUDIO.ctx;
  if (!c || c.state === "running" || c.state === "closed") return;
  try {   // a silent one-sample buffer, started inside the gesture (iOS)
    const b = c.createBuffer(1, 1, 22050), src = c.createBufferSource();
    src.buffer = b; src.connect(c.destination); src.start(0);
  } catch (e) { /* ignore */ }
  c.resume().then(() => { if (!AUDIO.unlocked) { AUDIO.unlocked = true; event("audio_unlocked", { state: c.state, rate: c.sampleRate }); } }).catch(() => {});
}
["pointerdown", "touchend", "click", "keydown"].forEach((t) => window.addEventListener(t, unlockAudio, { capture: true, passive: true }));
document.addEventListener("visibilitychange", () => {
  if (!AUDIO.ctx) return;
  (document.hidden ? AUDIO.ctx.suspend() : AUDIO.ctx.resume()).catch(() => {});  // rejects when leaving the page
  if (document.hidden) stopDrone();
});
// Run fn(ctx, t0) once audio runs; dropped when sound is off or the tab hidden.
function withAudio(label, fn) {
  if (!soundOn || document.hidden) return;
  const c = AUDIO.ctx;   // made by unlockAudio on the first activating gesture
  if (!c) return;
  const go = () => { if (c.state === "running") { fn(c, c.currentTime + 0.01); AUDIO.last = label; AUDIO.count++; } };
  if (c.state === "running") go(); else c.resume().then(go).catch(() => {});
}
function tone(c, t0, freq, dur, type, peak, detune) {
  const o = c.createOscillator(), g = c.createGain();
  o.type = type || "sine"; o.frequency.value = freq; if (detune) o.detune.value = detune;
  g.gain.setValueAtTime(0.0001, t0);
  g.gain.exponentialRampToValueAtTime(peak || 0.05, t0 + Math.min(0.02, dur / 4));
  g.gain.exponentialRampToValueAtTime(0.0001, t0 + dur);
  o.connect(g).connect(AUDIO.master); o.start(t0); o.stop(t0 + dur + 0.02);
}
function blip(freq) { withAudio("blip", (c, t0) => tone(c, t0, freq || 520, 0.12, "sine", 0.05)); }
// A short chime per language: a major triad on its own root.
const CHIMES = { "en-GB": [523.25, 659.25, 783.99], de: [587.33, 739.99, 880.0], es: [659.25, 830.61, 987.77], fr: [698.46, 880.0, 1046.5] };
function chime(l) { withAudio("chime:" + l, (c, t0) => (CHIMES[l] || CHIMES["en-GB"]).forEach((f, i) => tone(c, t0 + i * 0.09, f, 0.35, "sine", 0.045))); }
// Continuous sounds (drone) are skipped under reduced motion.
function startDrone(freq) {
  if (AUDIO.drone || reducedMotion()) return;
  withAudio("drone", (c, t0) => {
    if (AUDIO.drone) return;
    const o = c.createOscillator(), o2 = c.createOscillator(), g = c.createGain();
    o.type = "triangle"; o2.type = "sine"; o.frequency.value = freq; o2.frequency.value = freq * 1.5;
    g.gain.setValueAtTime(0.0001, t0); g.gain.exponentialRampToValueAtTime(0.03, t0 + 0.15);
    o.connect(g); o2.connect(g); g.connect(AUDIO.master); o.start(t0); o2.start(t0);
    AUDIO.drone = { o, o2, g };
  });
}
function setDrone(freq) {
  if (!AUDIO.drone) return;
  const t = AUDIO.ctx.currentTime;
  AUDIO.drone.o.frequency.setTargetAtTime(freq, t, 0.05); AUDIO.drone.o2.frequency.setTargetAtTime(freq * 1.5, t, 0.05);
}
function stopDrone() {
  const d = AUDIO.drone;
  if (!d) return;
  AUDIO.drone = null;
  const t = AUDIO.ctx.currentTime;
  d.g.gain.cancelScheduledValues(t); d.g.gain.setValueAtTime(Math.max(0.0001, d.g.gain.value), t);
  d.g.gain.exponentialRampToValueAtTime(0.0001, t + 0.25); d.o.stop(t + 0.3); d.o2.stop(t + 0.3);
}
const soundBtn = document.getElementById("sound");
function updateSoundButton() { soundBtn.textContent = soundOn ? "🔊 " + t("sound") : "🔇 " + t("soundOff"); soundBtn.setAttribute("aria-pressed", String(!soundOn)); }
soundBtn.addEventListener("click", () => {
  soundOn = !soundOn; store.set("sound", soundOn); event("sound", { on: soundOn }); updateSoundButton();
  if (AUDIO.master) AUDIO.master.gain.setTargetAtTime(soundOn ? 1 : 0, AUDIO.ctx.currentTime, 0.02);
  if (!soundOn) stopDrone();
  blip(440); showIosHint();
});
function showIosHint() {
  const el = document.getElementById("ios-hint");
  const show = AUDIO.ios && soundOn && !store.get("iosHintDone", false);
  el.hidden = !show;
  if (show) AUDIO.hintShown = true;
}
document.getElementById("ios-hint-ok").addEventListener("click", () => { store.set("iosHintDone", true); showIosHint(); });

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
    audio: { unlocked: AUDIO.unlocked, muted: !soundOn, state: AUDIO.ctx ? AUDIO.ctx.state : "none",
      sample_rate: AUDIO.ctx ? AUDIO.ctx.sampleRate : 0, ios: AUDIO.ios, ios_hint_shown: AUDIO.hintShown,
      sounds_played: AUDIO.count, last_sound: AUDIO.last, drone: !!AUDIO.drone },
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
