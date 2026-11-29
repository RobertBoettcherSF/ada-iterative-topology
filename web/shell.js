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
  "en-GB": { tapSound: "Tap for sound", tapAgain: "Sound on · tap to test again", tapHelp: "Hear nothing? Turn the volume up and check the ring/silent switch, then press Debug and download a report.", sound: "Sound", soundOff: "Sound off", debug: "Debug", rpTitle: "Debug report (F9)", rpPrompt: "What did you expect? (optional)",
    download: "Download", cancel: "Cancel", newer: "A newer version is online:", reload: "Load it",
    crash: "The last visit hit an error. Press Debug to download a report.", dismiss: "OK" },
  de: { tapSound: "Für Ton tippen", tapAgain: "Ton an · zum Testen erneut tippen", tapHelp: "Nichts zu hören? Lauter stellen, den Klingel-/Lautlos-Schalter prüfen, dann Debug drücken und einen Bericht herunterladen.", sound: "Ton", soundOff: "Ton aus", debug: "Debug", rpTitle: "Debug-Bericht (F9)", rpPrompt: "Was hast du erwartet? (optional)",
    download: "Herunterladen", cancel: "Abbrechen", newer: "Eine neuere Version ist online:", reload: "Laden",
    crash: "Beim letzten Besuch trat ein Fehler auf. Debug lädt einen Bericht herunter.", dismiss: "OK" },
  es: { tapSound: "Toca para activar el sonido", tapAgain: "Sonido activado · toca para probar otra vez", tapHelp: "¿No oyes nada? Sube el volumen y revisa el interruptor de silencio; luego pulsa Debug y descarga un informe.", sound: "Sonido", soundOff: "Sin sonido", debug: "Debug", rpTitle: "Informe de depuración (F9)", rpPrompt: "¿Qué esperabas? (opcional)",
    download: "Descargar", cancel: "Cancelar", newer: "Hay una versión más reciente:", reload: "Cargar",
    crash: "La última visita tuvo un error. Pulsa Debug para descargar un informe.", dismiss: "OK" },
  fr: { tapSound: "Touchez pour le son", tapAgain: "Son activé · touchez pour retester", tapHelp: "Rien entendu ? Montez le volume, vérifiez le bouton sonnerie/silencieux, puis touchez Debug et téléchargez un rapport.", sound: "Son", soundOff: "Son coupé", debug: "Debug", rpTitle: "Rapport de débogage (F9)", rpPrompt: "Qu’attendiez-vous ? (facultatif)",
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
  updateTapButton();
  if (PAGE.onLang) PAGE.onLang();
}
document.querySelectorAll(".flag").forEach((f) => f.addEventListener("click", () => {
  lang = f.dataset.lang; store.set("lang", lang); event("lang", { lang }); applyLang(); chime(lang);
}));

// Sound (v0.1.2). iPhone Safari rules handled here:
// - an AudioContext only starts inside a user gesture (touchend, click, key;
//   not pointerdown), so it is created there, never at load, and resumed with a
//   silent buffer on every later gesture until it runs ("interrupted" too);
// - Web Audio is "ambient" by default and the ring/silent switch mutes it, while
//   HTML media is "playback": navigator.audioSession.type = "playback" (Safari
//   16.4+) is set right before we make a sound, and the big "Tap for sound"
//   button also plays a tiny generated WAV through an <audio> element in the
//   same gesture (older iOS);
// - old Safari only has webkitAudioContext.
// Outcomes go into the F9 report (AUDIO.test).
let soundOn = store.get("sound", true);
const AUDIO = { ctx: null, master: null, unlocked: false, last: "", count: 0, created_by: "",
  ios: /iP(hone|ad|od)/.test(navigator.userAgent) || (navigator.platform === "MacIntel" && navigator.maxTouchPoints > 1),
  prefixed: !window.AudioContext && !!window.webkitAudioContext, test: null, taps: 0, html: null };
window.AUDIO = AUDIO;
function playbackSession() { try { if (navigator.audioSession && navigator.audioSession.type !== "playback") navigator.audioSession.type = "playback"; } catch (e) { /* ignore */ } }
function ensureAudio(by) {
  if (AUDIO.ctx) return AUDIO.ctx;
  try {
    const C = window.AudioContext || window.webkitAudioContext;
    AUDIO.ctx = new C();
    AUDIO.created_by = by || "";
    AUDIO.master = AUDIO.ctx.createGain();
    AUDIO.master.gain.value = soundOn ? 1 : 0;
    AUDIO.master.connect(AUDIO.ctx.destination);
    AUDIO.ctx.onstatechange = () => { event("audio_state", { state: AUDIO.ctx.state }); if (AUDIO.ctx.state === "running") AUDIO.unlocked = true; };
  } catch (e) { AUDIO.ctx = null; recordError("AudioContext unavailable: " + e); }
  return AUDIO.ctx;
}
function kick(c) {   // inside a gesture: silent buffer + resume
  if (!c || c.state === "running" || c.state === "closed") return;
  try { const b = c.createBuffer(1, 1, 22050), src = c.createBufferSource(); src.buffer = b; src.connect(c.destination); src.start(0); } catch (e) { /* ignore */ }
  try { const r = c.resume(); if (r && r.then) r.then(() => { if (c.state === "running") AUDIO.unlocked = true; }).catch(() => {}); } catch (e) { /* ignore */ }
}
function unlockAudio(e) { kick(ensureAudio(e ? e.type : "")); }
["touchend", "click", "keydown"].forEach((t) => window.addEventListener(t, unlockAudio, { capture: true, passive: true }));
document.addEventListener("visibilitychange", () => {
  if (!AUDIO.ctx) return;
  (document.hidden ? AUDIO.ctx.suspend() : AUDIO.ctx.resume()).catch(() => {});  // rejects when leaving the page
});
// Run fn(ctx, t0) once audio runs; dropped when sound is off or the tab hidden.
function withAudio(label, fn) {
  if (!soundOn || document.hidden) return;
  const c = AUDIO.ctx;   // made by unlockAudio on the first gesture
  if (!c) return;
  playbackSession();
  const go = () => { if (c.state === "running") { fn(c, c.currentTime + 0.01); AUDIO.last = label; AUDIO.count++; } };
  if (c.state === "running") go(); else c.resume().then(go).catch(() => {});
}
function tone(c, t0, freq, dur, type, peak) {
  const o = c.createOscillator(), g = c.createGain();
  o.type = type || "sine"; o.frequency.value = freq;
  g.gain.setValueAtTime(0.0001, t0);
  g.gain.exponentialRampToValueAtTime(peak || 0.05, t0 + Math.min(0.02, dur / 4));
  g.gain.exponentialRampToValueAtTime(0.0001, t0 + dur);
  o.connect(g); g.connect(AUDIO.master); o.start(t0); o.stop(t0 + dur + 0.02);
}
function blip(freq) { withAudio("blip", (c, t0) => tone(c, t0, freq || 520, 0.12, "sine", 0.05)); }
function note(label, freq) { withAudio(label, (c, t0) => tone(c, t0, freq, 0.22, "triangle", 0.12)); }
// A short chime per language: a major triad on its own root.
const CHIMES = { "en-GB": [523.25, 659.25, 783.99], de: [587.33, 739.99, 880.0], es: [659.25, 830.61, 987.77], fr: [698.46, 880.0, 1046.5] };
function chime(l) { withAudio("chime:" + l, (c, t0) => (CHIMES[l] || CHIMES["en-GB"]).forEach((f, i) => tone(c, t0 + i * 0.09, f, 0.35, "sine", 0.045))); }

// A 0.3 s 440 Hz WAV (16-bit mono, 22,050 Hz) as a data URI, for <audio>.
function testWav() {
  const rate = 22050, n = Math.round(rate * 0.3), buf = new DataView(new ArrayBuffer(44 + 2 * n));
  const str = (o, x) => { for (let i = 0; i < x.length; i++) buf.setUint8(o + i, x.charCodeAt(i)); };
  str(0, "RIFF"); buf.setUint32(4, 36 + 2 * n, true); str(8, "WAVEfmt "); buf.setUint32(16, 16, true);
  buf.setUint16(20, 1, true); buf.setUint16(22, 1, true); buf.setUint32(24, rate, true); buf.setUint32(28, 2 * rate, true);
  buf.setUint16(32, 2, true); buf.setUint16(34, 16, true); str(36, "data"); buf.setUint32(40, 2 * n, true);
  for (let i = 0; i < n; i++) {
    const env = Math.min(1, i / 400, (n - i) / 1200);
    buf.setInt16(44 + 2 * i, Math.round(0.35 * 32767 * env * Math.sin(2 * Math.PI * 440 * i / rate)), true);
  }
  let bin = ""; const u = new Uint8Array(buf.buffer);
  for (let i = 0; i < u.length; i += 4096) bin += String.fromCharCode.apply(null, u.subarray(i, i + 4096));
  return "data:audio/wav;base64," + btoa(bin);
}
try { AUDIO.html = new Audio(testWav()); AUDIO.html.preload = "auto"; } catch (e) { AUDIO.html = null; }

// The big button: everything below runs synchronously inside the gesture.
const tapBtn = document.getElementById("tap-sound");
let lastTapSound = -1e9;
function tapForSound(ev) {
  const now = performance.now();
  if (now - lastTapSound < 700) return;   // touchend then click: once
  lastTapSound = now; AUDIO.taps++;
  if (!soundOn) { soundOn = true; store.set("sound", true); updateSoundButton(); }
  playbackSession();
  const before = AUDIO.ctx ? AUDIO.ctx.state : "none";
  const c = ensureAudio("tap-sound:" + ev.type);
  const test = { trigger: ev.type, session_type: navigator.audioSession ? navigator.audioSession.type : "unsupported",
    state_before: before, state_after: "", state_later: "", sample_rate: 0, web_audio_tone: false, html_play: "not tried" };
  if (c) {
    kick(c);
    if (AUDIO.master) AUDIO.master.gain.value = 1;
    try {   // straight to the destination, not waiting for resume()
      const o = c.createOscillator(), g = c.createGain(), t0 = c.currentTime;
      o.frequency.value = 440; g.gain.setValueAtTime(0.0001, t0);
      g.gain.exponentialRampToValueAtTime(0.3, t0 + 0.02); g.gain.exponentialRampToValueAtTime(0.0001, t0 + 0.3);
      o.connect(g); g.connect(c.destination); o.start(t0); o.stop(t0 + 0.32);
      test.web_audio_tone = true;
    } catch (e) { test.web_audio_tone = "error: " + (e && e.name); }
    test.state_after = c.state; test.sample_rate = c.sampleRate;
  }
  if (AUDIO.html) {
    try {
      AUDIO.html.currentTime = 0;
      const p = AUDIO.html.play();
      test.html_play = "pending";
      if (p && p.then) p.then(() => { test.html_play = "resolved"; updateTapButton(); }, (e) => { test.html_play = "rejected: " + (e && e.name || e); updateTapButton(); });
      else test.html_play = "played (no promise)";
    } catch (e) { test.html_play = "threw: " + (e && e.name); }
  }
  AUDIO.test = test; AUDIO.last = "test-tone"; AUDIO.count++;
  setTimeout(() => { test.state_later = AUDIO.ctx ? AUDIO.ctx.state : "none"; if (test.state_later === "running") AUDIO.unlocked = true; updateTapButton(); }, 500);
  event("tap_sound", { state_before: before, state_after: test.state_after });
  updateTapButton();
}
function updateTapButton() {
  if (!tapBtn) return;
  const ok = AUDIO.test && (AUDIO.test.state_later === "running" || AUDIO.test.html_play === "resolved");
  tapBtn.textContent = ok ? "🔊 " + t("tapAgain") : "🔈 " + t("tapSound");
  tapBtn.classList.toggle("done", !!ok);
  const help = document.getElementById("tap-help");
  if (help) { help.textContent = t("tapHelp"); help.hidden = !(ok && AUDIO.ios); }
}
if (tapBtn) { tapBtn.addEventListener("touchend", tapForSound); tapBtn.addEventListener("click", tapForSound); }

const soundBtn = document.getElementById("sound");
function updateSoundButton() { soundBtn.textContent = soundOn ? "🔊 " + t("sound") : "🔇 " + t("soundOff"); soundBtn.setAttribute("aria-pressed", String(!soundOn)); }
soundBtn.addEventListener("click", () => {
  soundOn = !soundOn; store.set("sound", soundOn); event("sound", { on: soundOn }); updateSoundButton();
  if (AUDIO.master) AUDIO.master.gain.setTargetAtTime(soundOn ? 1 : 0, AUDIO.ctx.currentTime, 0.02);
  blip(440);
});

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
      sample_rate: AUDIO.ctx ? AUDIO.ctx.sampleRate : 0, created_by: AUDIO.created_by, webkit_prefixed: AUDIO.prefixed,
      session_type: navigator.audioSession ? navigator.audioSession.type : "unsupported", ios: AUDIO.ios,
      sounds_played: AUDIO.count, last_sound: AUDIO.last, tap_sound_taps: AUDIO.taps, tap_sound_test: AUDIO.test },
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
