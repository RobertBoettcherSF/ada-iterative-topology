#!/usr/bin/env python3
"""Web smoke for docs/index.html (hub) and docs/pi/index.html (item 1).
Bot-side check; needs Python Playwright. Run after ./build.sh:

    python3 tools/smoke_web.py [shots-dir]

BROWSERS (default "chromium firefox webkit") and VIEWPORTS (default
"390x844 320x640 1280x800") narrow or widen it. Phone viewports run with
touch and a device pixel ratio of 3 (iPhone 13 class).

Per browser and viewport: no console errors; the stamp equals
docs/version.txt; no horizontal scroll; every button at least 44 x 44 px;
the hub lists 8 steps and links to pi/; a flag switches to German; Sound
toggles; on the pi page Ada draws the hexagon (6 segments), + and the
slider change the level, the whole circle stays centred under drag and pinch,
"Zoom to an edge" allows pan and pinch, a double tap re-centres, "Zoom to an edge" at 786,432 sides shows real edges
(stride 1); F9 and the Debug button download a light report (D-009) with
stamp, settings, fps and errors; the wasm also loads when served as
application/wasm and as application/octet-stream; reduced motion loads.
Later items add their own sections (epicycles … hopf), each reached from
its hub link, with gestures, sound, number boxes, report and screenshots.
"""
import functools
import http.server
import json
import os
import re
import sys
import threading

from playwright.sync_api import sync_playwright

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHOTS = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "test-shots")
WASM = os.path.join(ROOT, "obj", "wasm", "it.wasm")
BROWSERS = os.environ.get("BROWSERS", "chromium firefox webkit").split()
VIEWPORTS = [tuple(map(int, v.split("x"))) for v in os.environ.get("VIEWPORTS", "390x844 320x640 1280x800").split()]
STAMP = open(os.path.join(ROOT, "docs", "version.txt"), encoding="utf-8").read().strip()
FAILS = []
CHECKS = [0]


class Handler(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_GET(self):
        for prefix, mime in (("/wasm-a/", "application/wasm"), ("/wasm-o/", "application/octet-stream")):
            if self.path.startswith(prefix):
                data = open(WASM, "rb").read()
                self.send_response(200)
                self.send_header("Content-Type", mime)
                self.send_header("Content-Length", str(len(data)))
                self.end_headers()
                self.wfile.write(data)
                return
        super().do_GET()


def check(ok, what):
    CHECKS[0] += 1
    if not ok:
        FAILS.append(what)
        print("FAIL", what)


POINTER_JS = """([kind, pts]) => {
  // Synthetic touch pointers on the canvas: pts = [[id, x, y], ...] in CSS px.
  const cv = document.getElementById('cv'), r = cv.getBoundingClientRect();
  for (const [id, x, y] of pts)
    cv.dispatchEvent(new PointerEvent(kind, { pointerId: id, pointerType: 'touch', isPrimary: id === 1,
      clientX: r.left + x, clientY: r.top + y, bubbles: true, cancelable: true }));
}"""


def touch(page, kind, pts):
    page.evaluate(POINTER_JS, [kind, pts])


def trace_sum(page):
    return page.evaluate("""() => { const e = IT.e; let s = 0;
      for (const sh of [0, 1, 2]) { const n = e.pp_trace(sh); for (let i = 1; i <= n; i++) s += e.pp_seg(i, 0) + 3 * e.pp_seg(i, 1); }
      return s; }""")


def common(page, tag):
    check(page.evaluate("document.querySelector('meta[name=stamp]').content") == STAMP, tag + ": stamp = version.txt")
    check(page.locator(".stamp-text").first.inner_text() == STAMP, tag + ": visible stamp")
    check(page.evaluate("document.documentElement.scrollWidth <= innerWidth + 1"), tag + ": no horizontal scroll")
    small = page.evaluate("""() => [...document.querySelectorAll('button')].filter((b) => b.offsetParent)
       .map((b) => { const r = b.getBoundingClientRect(); return [b.id || b.textContent.trim().slice(0, 12), Math.round(r.width), Math.round(r.height)]; })
       .filter(([, w, h]) => w < 44 || h < 44)""")
    check(not small, tag + ": buttons >= 44 px " + json.dumps(small))
    before = page.locator("#sound").inner_text()
    page.locator("#sound").click()
    check(page.locator("#sound").inner_text() != before, tag + ": sound toggle")
    page.locator("#sound").click()


def report(page, tag, via_key):
    with page.expect_download() as dl:
        if via_key:
            page.keyboard.press("F9")
        else:
            page.locator("#debug").click()
        page.locator("#rp-download").click()
    path = dl.value.path()
    data = json.load(open(path, encoding="utf-8"))
    for key in ("schema", "stamp", "settings", "fps", "errors", "environment"):
        check(key in data, tag + ": report has " + key)
    check(data.get("stamp") == STAMP and re.sub(r"[^A-Za-z0-9.-]+", "_", STAMP) in dl.value.suggested_filename,
          tag + ": report stamp in body and file name")
    check(data.get("errors") == [], tag + ": report shows no errors " + json.dumps(data.get("errors"))[:200])
    return data


def epicycles(page, tag, phone, browser_name, w):
    """Item 2 (v0.2): reached from the hub's second Open link."""
    page.goto(page.url.split("/docs/")[0] + "/docs/index.html")
    page.wait_for_selector("#steps li")
    page.locator("a.go").nth(1).click()
    page.wait_for_function("window.EP && EP.ready", timeout=15000)
    tag = tag + " epi"
    check(page.url.endswith("/docs/epicycles/"), tag + ": hub links to epicycles/")
    common(page, tag)
    e = "EP.e."
    check(page.evaluate(e + "ep_curve()") == 0 and page.evaluate(e + "ep_k()") == 401, tag + ": infinity with 401 circles by default")
    check(page.locator("#count").inner_text() == "401 circles", tag + ": 401 circles label")
    check(page.locator(".curve[data-curve='0']").get_attribute("aria-pressed") == "true", tag + ": Infinity button pressed")
    check(page.evaluate("EP.playing") is True, tag + ": plays on load")
    page.wait_for_timeout(300)
    check(page.evaluate("EP.tone") is None, tag + ": no tone before Tap for sound (even after other taps)")
    # sound: Tap for sound, then a tone while playing and a click per closed loop
    if phone:
        page.locator("#tap-sound").tap()
    else:
        page.locator("#tap-sound").click()
    try:
        page.wait_for_function("AUDIO.test && AUDIO.ctx.state === 'running' && EP.tone", timeout=6000)
    except Exception:
        pass
    check(page.evaluate("EP.tone && EP.tone.o.type === 'sine' && EP.tone.peak <= 0.01"), tag + ": tone is a quiet sine (peak gain <= 0.01)")
    check(page.evaluate("!!EP.tone && EP.toneHz >= 220 && EP.toneHz <= 330"), tag + ": tone follows the tip after Tap for sound (" + str(page.evaluate("EP.toneHz")) + " Hz)")
    page.evaluate("() => { const s = document.getElementById('speed'); s.value = '10'; s.dispatchEvent(new Event('input')); }")
    loops0 = page.evaluate("EP.loops")
    try:
        page.wait_for_function(f"EP.loops > {loops0} && EP.trace.length > 60", timeout=8000)
    except Exception:
        pass
    check(page.evaluate("EP.loops") > loops0 and page.evaluate("EP.clicks || 0") >= 1, tag + ": a loop closes with a click")
    page.wait_for_timeout(1500)
    box = page.evaluate("""() => { let x0 = 1e9, x1 = -1e9, y0 = 1e9, y1 = -1e9;
      for (const [x, y] of EP.trace) { x0 = Math.min(x0, x); x1 = Math.max(x1, x); y0 = Math.min(y0, y); y1 = Math.max(y1, y); }
      return { w: x1 - x0, h: y1 - y0, cx: (x0 + x1) / 2 - EP.w / 2, cy: (y0 + y1) / 2 - EP.h / 2, n: EP.trace.length }; }""")
    check(box["n"] > 60 and box["w"] > 2.4 * box["h"] and abs(box["cx"]) <= 3 and abs(box["cy"]) <= 3,
          tag + ": the drawing is a centred infinity sign " + json.dumps(box))
    ln = page.evaluate("EP.lines")
    check(ln["arm"] >= (3 if phone else 2) and ln["circle"] >= (2 if phone else 1.4) and ln["dot"] >= (7.5 if phone else 5),
          tag + ": thick arm, circles and pen dot " + json.dumps(ln))
    page.screenshot(path=os.path.join(SHOTS, f"epi-{browser_name}-{w}.png"), full_page=False)
    # error falls with k
    errs = []
    for k in (1, 10, 100):
        page.evaluate(f"() => {{ const s = document.getElementById('k'); s.value = '{k}'; s.dispatchEvent(new Event('input')); }}")
        m, x = page.evaluate("[EP.err.mantissa, EP.err.exponent]")
        errs.append(m / 100 * 10 ** x if m else 0)
    check(errs[0] > errs[1] > errs[2] and errs[0] > 0.1, tag + ": error falls with more circles " + json.dumps(errs))
    page.locator("#plus").click()
    check(page.evaluate(e + "ep_k()") == 101 and page.locator("#count").inner_text() == "101 circles", tag + ": + adds a circle")
    page.locator("#minus").click()
    check(page.evaluate(e + "ep_k()") == 100, tag + ": − removes a circle")
    page.locator(".curve[data-curve='2']").click()
    page.evaluate("() => { const s = document.getElementById('k'); s.value = '10'; s.dispatchEvent(new Event('input')); }")
    check(page.evaluate(e + "ep_curve()") == 2 and "10⁻¹²" in page.locator("#err").inner_text(),
          tag + ": heart is exact with 10 circles")
    for c in (1, 3, 0):
        page.locator(f".curve[data-curve='{c}']").click()
        check(page.evaluate(e + "ep_curve()") == c and page.locator(f".curve[data-curve='{c}']").get_attribute("aria-pressed") == "true",
              tag + f": curve button {c}")
    page.evaluate("() => { const s = document.getElementById('k'); s.value = '401'; s.dispatchEvent(new Event('input')); }")
    # pinch zooms about the centre; double tap fits
    def target_centre():
        return page.evaluate("""() => { let x0 = 1e9, x1 = -1e9, y0 = 1e9, y1 = -1e9;
          for (let i = 0; i < 401; i++) { const x = EP.e.ep_target(i, 0) / 16, y = EP.e.ep_target(i, 1) / 16;
            x0 = Math.min(x0, x); x1 = Math.max(x1, x); y0 = Math.min(y0, y); y1 = Math.max(y1, y); }
          return Math.max(Math.abs((x0 + x1) / 2 - EP.w / 2), Math.abs((y0 + y1) / 2 - EP.h / 2)); }""")
    c0 = target_centre()
    touch(page, "pointerdown", [[1, 120, 150], [2, 180, 150]])
    for k in range(1, 6):
        touch(page, "pointermove", [[1, 120 - 8 * k, 150 + 4 * k], [2, 180 + 8 * k, 150 + 4 * k]])
    touch(page, "pointerup", [[1, 80, 170], [2, 220, 170]])
    check(page.evaluate(e + "ep_zoom_step()") > 8 and target_centre() <= max(1.0, c0 + 0.5), tag + ": pinch zooms about the centre")
    page.wait_for_timeout(400)
    for _ in range(2):
        touch(page, "pointerdown", [[3, 150, 150]])
        touch(page, "pointerup", [[3, 150, 150]])
    check(page.evaluate(e + "ep_zoom_step()") == 0, tag + ": double tap fits")
    page.locator("#play").click()
    page.wait_for_timeout(300)
    check(page.evaluate("EP.playing") is False and page.evaluate("EP.tone") is None and page.evaluate("EP.trace.length") >= 400,
          tag + ": pause stops the tone and shows the whole drawing")
    page.locator("#play").click()
    check(page.evaluate("EP.playing") is True, tag + ": play resumes")
    data = report(page, tag, via_key=not phone)
    st = data["settings"]
    check(st.get("curve") == 0 and st.get("circles") == 401 and st.get("playing") is True and st.get("speed") == 10,
          tag + ": report settings " + json.dumps(st))
    au = data.get("audio", {})
    check((au.get("tap_sound_test") or {}).get("web_audio_tone") is True and au.get("state") == "running",
          tag + ": report has the tap-for-sound outcome and a running context")


def lissajous(page, tag, phone, browser_name, w):
    """Item 3 (v0.3): reached from the hub's third Open link."""
    page.goto(page.url.split("/docs/")[0] + "/docs/index.html")
    page.wait_for_selector("#steps li")
    page.locator("a.go").nth(2).click()
    page.wait_for_function("window.LI && LI.ready", timeout=15000)
    tag = tag + " lis"
    check(page.url.endswith("/docs/lissajous/"), tag + ": hub links to lissajous/")
    common(page, tag)
    e = "LI.e."
    check(page.locator("#ratios button").count() == 6 and [b.inner_text() for b in page.locator("#ratios button").all()]
          == ["1:1", "1:2", "2:3", "3:4", "3:5", "5:4"], tag + ": six ratio buttons")
    check(page.locator("#ratios button").nth(2).get_attribute("aria-pressed") == "true" and page.evaluate(e + "li_phase()") == 90,
          tag + ": 2:3 at 90 degrees by default")
    check(page.evaluate("LI.playing") is True, tag + ": plays on load")
    page.wait_for_timeout(300)
    check(page.evaluate("LI.tones") is None, tag + ": no sound before Tap for sound")
    if phone:
        page.locator("#tap-sound").tap()
    else:
        page.locator("#tap-sound").click()
    try:
        page.wait_for_function("AUDIO.test && AUDIO.ctx.state === 'running' && LI.tones", timeout=6000)
    except Exception:
        pass
    check(page.evaluate("!!LI.tones && LI.tones.length === 2 && LI.tones.every((t) => t.o.type === 'sine' && t.peak <= 0.004)"),
          tag + ": two quiet sines after Tap for sound (each <= 0.004)")
    check(page.evaluate("LI.toneHz && Math.abs(LI.toneHz[0] / LI.toneHz[1] - 2 / 3) < 1e-9 && LI.toneHz[0] === 220"),
          tag + ": tones 220 and 330 Hz, ratio 2:3 " + json.dumps(page.evaluate("LI.toneHz")))
    page.evaluate("() => { const s = document.getElementById('speed'); s.value = '10'; s.dispatchEvent(new Event('input')); }")
    try:
        page.wait_for_function(LI_RET + " >= 1", timeout=8000)
    except Exception:
        pass
    check(page.evaluate(LI_RET) >= 1 and ("once" in page.locator("#loops").inner_text() or "times" in page.locator("#loops").inner_text()),
          tag + ": loop counter counts returns (" + page.locator("#loops").inner_text() + ")")
    box = page.evaluate("""() => { let x0 = 1e9, x1 = -1e9, y0 = 1e9, y1 = -1e9;
      for (const [x, y] of LI.trace) { x0 = Math.min(x0, x); x1 = Math.max(x1, x); y0 = Math.min(y0, y); y1 = Math.max(y1, y); }
      const B = LI.e.li_box() / 16; return { w: (x1 - x0) / B, h: (y1 - y0) / B, cx: (x0 + x1) / 2 - LI.w / 2, cy: (y0 + y1) / 2 - LI.h / 2 }; }""")
    check(box["w"] > 1.95 and box["h"] > 1.95 and abs(box["cx"]) < 2 and abs(box["cy"]) < 2, tag + ": closed 2:3 curve fills the box, centred " + json.dumps(box))
    ln = page.evaluate("LI.lines")
    check(ln["curve"] >= (3.3 if phone else 2.2) and ln["dot"] >= (7.5 if phone else 5), tag + ": thick curve and pen dot " + json.dumps(ln))
    page.screenshot(path=os.path.join(SHOTS, f"lis-{browser_name}-{w}.png"), full_page=False)
    # 1:1 and phase: line, ellipse, circle (paused: whole curve)
    page.locator("#play").click()
    check(page.evaluate("LI.playing") is False and page.evaluate("LI.tones") is None, tag + ": pause stops the tones")
    page.locator("#ratios button").nth(0).click()
    def set_range(sel, v):
        page.evaluate(f"() => {{ const s = document.querySelector('{sel}'); s.value = '{v}'; s.dispatchEvent(new Event('input')); }}")
    shape = """() => { const B = LI.e.li_box() / 16, cx = LI.w / 2, cy = LI.h / 2; let line = 0, circ = 0;
      for (const [x, y] of LI.trace) { const u = (x - cx) / B, v = (cy - y) / B; line = Math.max(line, Math.abs(u - v)); circ = Math.max(circ, Math.abs(u * u + v * v - 1)); }
      return { line, circ, n: LI.trace.length }; }"""
    set_range("#phase", 0)
    s0 = page.evaluate(shape)
    set_range("#phase", 90)
    s9 = page.evaluate(shape)
    set_range("#phase", 45)
    s4 = page.evaluate(shape)
    check(s0["line"] < 0.02 and s9["circ"] < 0.02 and s4["line"] > 0.3 and s4["circ"] > 0.1,
          tag + ": 1:1 phase 0 line, 90 circle, 45 ellipse " + json.dumps([s0, s9, s4]))
    check(page.locator("#phaseval").input_value() == "45", tag + ": phase box follows the slider")
    # detune: open, never back at the start, fills more of the box
    def coverage():
        return page.evaluate("""() => { const B = LI.e.li_box() / 16, cx = LI.w / 2, cy = LI.h / 2, cells = new Set();
          for (const [x, y] of LI.trace) cells.add(Math.floor(((x - cx) / B + 1) * 10) + "," + Math.floor(((cy - y) / B + 1) * 10));
          return cells.size; }""")
    page.locator("#ratios button").nth(2).click()
    set_range("#phase", 90)
    c0 = coverage()
    set_range("#detune", 30)
    c1 = coverage()
    check(page.evaluate(e + "li_detune()") == 30 and page.evaluate(e + "li_returns(5000000)") == -1 and "Open" in page.locator("#loops").inner_text(),
          tag + ": detuned shows open")
    check(c1 > 1.5 * c0, tag + f": detuned curve fills more of the box ({c0} -> {c1} cells)")
    check("2.030 : 3" in page.locator("#ratiotag").inner_text(), tag + ": ratio tag 2.030 : 3")
    page.screenshot(path=os.path.join(SHOTS, f"lis-open-{browser_name}-{w}.png"), full_page=False)
    page.locator("#play").click()
    page.wait_for_timeout(1200)
    tz = page.evaluate("LI.toneHz")
    check(page.evaluate("!!LI.tones") and abs(tz[0] - 223.3) < 0.01, tag + ": detuned tone 223.3 Hz against 330 Hz " + json.dumps(tz))
    typed_input(page, tag)
    set_range("#detune", 0)
    set_range("#phase", 90)
    data = report(page, tag, via_key=not phone)
    st = data["settings"]
    check(st.get("ratio") == "2:3" and st.get("phase") == 90 and st.get("detune_milli") == 0 and st.get("playing") is True,
          tag + ": report settings " + json.dumps(st))


LI_RET = "LI.e.li_returns(LI.tq)"


def typed_input(page, tag):
    """v0.3.1: Phase and Detune typed into number boxes, applied on Enter or blur, clamped."""
    e = "LI.e."
    db, pb = page.locator("#detuneval"), page.locator("#phaseval")
    check(db.get_attribute("inputmode") == "decimal" and pb.get_attribute("inputmode") == "numeric"
          and page.locator("#detunesign").count() == 1, tag + ": number boxes use the decimal / numeric keypad, sign button beside detune")
    check(page.evaluate("parseFloat(getComputedStyle(document.getElementById('detuneval')).fontSize)") >= 16,
          tag + ": 16 px text in the boxes (no iOS zoom on focus)")
    check(page.locator("#detune").get_attribute("step") == "1", tag + ": detune slider steps by 0.001")

    def typed(box, text, how="enter"):
        box.fill(text)
        if how == "enter":
            box.press("Enter")
        else:
            box.evaluate("(b) => b.blur()")
        page.wait_for_timeout(30)

    typed(db, "+0.015")
    check(page.evaluate(e + "li_detune()") == 15 and db.input_value() == "+0.015" and page.locator("#detune").input_value() == "15"
          and "2.015 : 3" in page.locator("#ratiotag").inner_text() and "Open" in page.locator("#loops").inner_text(),
          tag + ": typed +0.015 sticks (slider snaps to 15, ratio 2.015 : 3, open)")
    page.locator("#detuneval").scroll_into_view_if_needed()
    page.screenshot(path=os.path.join(SHOTS, "lis-typed-" + tag.split()[0] + "-" + str(page.viewport_size["width"]) + ".png"), full_page=False)
    page.wait_for_timeout(400)
    check(page.evaluate(e + "li_detune()") == 15 and db.input_value() == "+0.015", tag + ": +0.015 still there a moment later")
    check(page.evaluate("document.activeElement.id") != "detuneval", tag + ": Enter closes the box (keyboard goes away)")
    typed(db, "0.5", how="blur")
    check(page.evaluate(e + "li_detune()") == 100 and db.input_value() == "+0.100", tag + ": 0.5 clamped to +0.100 (applied on blur)")
    typed(db, "-7")
    check(page.evaluate(e + "li_detune()") == -100 and db.input_value() == "-0.100", tag + ": -7 clamped to -0.100")
    typed(db, "abc")
    check(page.evaluate(e + "li_detune()") == -100 and db.input_value() == "-0.100", tag + ": garbled input keeps -0.100 and shows it")
    typed(db, "0,0154")
    check(page.evaluate(e + "li_detune()") == 15 and db.input_value() == "+0.015", tag + ": 0,0154 (comma) rounds to +0.015")
    page.locator("#detunesign").click()
    check(page.evaluate(e + "li_detune()") == -15 and db.input_value() == "-0.015" and page.locator("#detune").input_value() == "-15",
          tag + ": sign button makes it -0.015")
    page.locator("#detunesign").click()
    check(page.evaluate(e + "li_detune()") == 15, tag + ": sign button back to +0.015")
    typed(db, "\u22120.02")
    check(page.evaluate(e + "li_detune()") == -20 and db.input_value() == "-0.020", tag + ": typographic minus accepted (-0.020)")
    typed(db, "0")
    check(page.evaluate(e + "li_detune()") == 0 and db.input_value() == "0.000" and "Open" not in page.locator("#loops").inner_text(),
          tag + ": 0 is in tune again")
    typed(pb, "270")
    check(page.evaluate(e + "li_phase()") == 270 and page.locator("#phase").input_value() == "270", tag + ": typed phase 270, slider snaps")
    typed(pb, "400")
    check(page.evaluate(e + "li_phase()") == 360 and pb.input_value() == "360", tag + ": 400 clamped to 360")
    typed(pb, "-5", how="blur")
    check(page.evaluate(e + "li_phase()") == 0 and pb.input_value() == "0", tag + ": -5 clamped to 0 (on blur)")
    typed(pb, "45.6")
    check(page.evaluate(e + "li_phase()") == 46 and pb.input_value() == "46", tag + ": 45.6 rounds to 46")
    typed(pb, "xyz")
    check(page.evaluate(e + "li_phase()") == 46 and pb.input_value() == "46", tag + ": garbled phase keeps 46")
    r0 = page.evaluate(e + "li_ratio()")
    pb.fill("")
    pb.press_sequentially("5")
    check(page.evaluate(e + "li_ratio()") == r0, tag + ": typing digits in a box does not switch the ratio")
    pb.press("Escape")
    check(page.evaluate(e + "li_phase()") == 46 and pb.input_value() == "46", tag + ": Escape leaves the phase as it was")


def collatz(page, tag, phone, browser_name, w):
    """Item 4 (v0.4): reached from the hub's fourth Open link."""
    page.goto(page.url.split("/docs/")[0] + "/docs/index.html")
    page.wait_for_selector("#steps li")
    page.locator("a.go").nth(3).click()
    page.wait_for_function("window.CZ && CZ.ready", timeout=15000)
    tag = tag + " cz"
    e = "CZ.e."
    check(page.url.endswith("/docs/collatz/"), tag + ": hub links to collatz/")
    common(page, tag)
    sb = page.locator("#start")
    check(sb.input_value() == "27" and page.evaluate(e + "cz_steps()") == 111 and page.locator("#steps").inner_text() == "111 steps to 1"
          and "9,232" in page.locator("#peak").inner_text() and "step 77" in page.locator("#peak").inner_text(),
          tag + ": 27 by default: 111 steps, peak 9,232 at step 77")
    rec = page.locator("#record").inner_text()
    check("below 100, 97 takes the most steps (118)" in rec and "27 is a record itself" in rec, tag + ": record line " + rec)
    check(sb.get_attribute("inputmode") == "numeric" and page.evaluate("parseFloat(getComputedStyle(document.getElementById('start')).fontSize)") >= 16,
          tag + ": start box: numeric keypad, 16 px text")
    check(page.evaluate("CZ.playing") is True, tag + ": plays on load")
    page.wait_for_timeout(300)
    check(page.evaluate("CZ.voice") is None and page.evaluate("CZ.notes") == 0, tag + ": no sound before Tap for sound")
    if phone:
        page.locator("#tap-sound").tap()
    else:
        page.locator("#tap-sound").click()
    try:
        page.wait_for_function("AUDIO.test && AUDIO.ctx && AUDIO.ctx.state === 'running'", timeout=6000)
    except Exception:
        pass
    page.locator("#step").click()
    page.wait_for_timeout(50)
    check(page.evaluate("CZ.playing") is False and page.evaluate("CZ.notes") >= 1
          and page.evaluate("!!CZ.voice && CZ.voice.o.type === 'sine' && CZ.voice.peak <= 0.008 && CZ.lastHz >= 196 && CZ.lastHz <= 785"),
          tag + ": Step pauses and plays one quiet sine note (peak <= 0.008) " + json.dumps(page.evaluate("[CZ.notes, CZ.lastHz]")))
    s0 = page.evaluate("CZ.shown")
    page.locator("#step").click()
    check(page.evaluate("CZ.shown") == s0 + 1 and f"step {s0 + 1} of 111" in page.locator("#tag").inner_text(),
          tag + ": Step moves one step (" + page.locator("#tag").inner_text() + ")")
    # a short path to the end: 7 (16 steps), then the 4, 2, 1 figure
    sb.fill("7")
    sb.press("Enter")
    check(page.evaluate(e + "cz_steps()") == 16 and page.evaluate("CZ.playing") is True and page.evaluate("CZ.shown") <= 1,
          tag + ": typed 7 plays from the start")
    try:
        page.wait_for_function("CZ.shown === total() && !CZ.playing", timeout=12000)
    except Exception:
        pass
    check(page.evaluate("CZ.shown === total() && total() === 19 && !CZ.playing"), tag + ": 7 ends after 16 steps plus the 4, 2, 1 loop")
    check(page.evaluate("JSON.stringify(CZ.figure)") == "[392,329.63,261.63]", tag + ": the loop plays as three soft notes G4, E4, C4 " + page.evaluate("JSON.stringify(CZ.figure)"))
    check(page.locator("#play").inner_text() == "▶ Play", tag + ": Play button back after the end")
    page.screenshot(path=os.path.join(SHOTS, f"cz-end-{browser_name}-{w}.png"), full_page=False)

    def typed(text, how="enter"):
        sb.fill(text)
        if how == "enter":
            sb.press("Enter")
        else:
            sb.evaluate("(b) => b.blur()")
        page.wait_for_timeout(30)

    typed("1,000,000")
    check(page.evaluate(e + "cz_steps()") == 152 and sb.input_value() == "1000000", tag + ": 1,000,000 typed with commas: 152 steps")
    typed("1e15", how="blur")
    check(sb.input_value() == "999999999999999" and page.evaluate(e + "cz_steps()") == 567,
          tag + ": 1e15 clamped to 999,999,999,999,999 (567 steps), applied on blur")
    typed("99999999999999999999")
    check(sb.input_value() == "999999999999999", tag + ": 20 digits clamped to the largest start")
    typed("abc")
    check(sb.input_value() == "999999999999999", tag + ": garbled input keeps the start")
    typed("-5")
    check(sb.input_value() == "1" and page.locator("#steps").inner_text() == "Already 1: 0 steps", tag + ": -5 clamped to 1 (0 steps)")
    typed("12327829503")
    st = page.locator("#steps")
    check(page.evaluate(e + "cz_result()") == 1 and "Stopped at step 201" in st.inner_text() and "stop" in st.get_attribute("class")
          and "6,907,466,304,801,683,909" in page.locator("#peak").inner_text(),
          tag + ": 12,327,829,503 stops at step 201 with a clear message, no wrong answer")
    page.evaluate("setPlaying(false); CZ.shown = total(); CZ.pos = CZ.shown; refreshText(); dirty = true")
    page.wait_for_timeout(100)
    page.screenshot(path=os.path.join(SHOTS, f"cz-stop-{browser_name}-{w}.png"), full_page=False)
    page.locator("#random").click()
    rv = page.evaluate("Number(CZ.start)")
    check(3 <= rv <= 1e9 and page.evaluate(e + "cz_result()") == 0 and sb.input_value() == str(rv), tag + f": Random picks {rv}")
    typed("27")
    page.locator("#play").click()
    check(page.evaluate("CZ.playing") is False, tag + ": Pause")
    check(page.evaluate("CZ.voice") is None, tag + ": pause stops the sound")
    page.evaluate("CZ.shown = total(); CZ.pos = CZ.shown; refreshText(); dirty = true")
    ln = page.evaluate("CZ.lines")
    check(ln["path"] >= (3.3 if phone else 2.2) and ln["dot"] >= (7.5 if phone else 5), tag + ": thick path and pen dot " + json.dumps(ln))
    page.wait_for_timeout(100)
    page.evaluate("window.scrollTo(0, 0)")
    page.screenshot(path=os.path.join(SHOTS, f"cz-{browser_name}-{w}.png"), full_page=False)
    # all starts 1 .. N: coral and steps chart
    check(page.evaluate("CZ.coral.N") == 1000 and page.evaluate("CZ.coralNodes") > 2000 and page.evaluate("CZ.coralHighlight") is True
          and page.evaluate("CZ.chartMax") == 178, tag + ": coral of 1..1000 (27 highlighted), most steps below 1000 = 178")
    t0 = page.evaluate("performance.now()")
    page.evaluate("() => { const s = document.getElementById('n'); s.value = '5000'; s.dispatchEvent(new Event('input')); }")
    page.wait_for_function("CZ.coral.N === 5000", timeout=10000)
    ms = page.evaluate("performance.now()") - t0
    check(page.evaluate("CZ.chartMax") == 237 and page.locator("#nval").inner_text() == "5,000" and ms < 3000,
          tag + f": N = 5,000: chart max 237 steps (3,711), drawn in {ms:.0f} ms")
    page.locator("#coral").scroll_into_view_if_needed()
    page.screenshot(path=os.path.join(SHOTS, f"cz-coral-{browser_name}-{w}.png"), full_page=False)
    page.evaluate("() => { const s = document.getElementById('n'); s.value = '1000'; s.dispatchEvent(new Event('input')); }")
    r0 = page.evaluate(e + "cz_steps()")
    sb.fill("")
    sb.press_sequentially("5")
    check(page.evaluate(e + "cz_steps()") == r0 and page.evaluate("CZ.playing") is False, tag + ": typing in the box changes nothing until Enter")
    sb.press("Escape")
    check(sb.input_value() == "27", tag + ": Escape keeps 27")
    data = report(page, tag, via_key=not phone)
    st = data["settings"]
    check(st.get("start") == "27" and st.get("steps") == 111 and st.get("result") == 0 and st.get("n") == 1000,
          tag + ": report settings " + json.dumps(st))


MB_XY_JS = """([cx, cy]) => { const e = MB.e, W = e.md_width(), H = e.md_height(), p = Math.max(3.2 / W, 2.6 / H);
  const r = document.getElementById('cv').getBoundingClientRect();
  return [(W / 2 + (cx + 0.75) / p) * r.width / W, (H / 2 - cy / p) * r.height / H]; }"""


def mandelbrot(page, tag, phone, browser_name, w):
    """Item 5 (v0.5): reached from the hub's fifth Open link."""
    page.goto(page.url.split("/docs/")[0] + "/docs/index.html")
    page.wait_for_selector("#steps li")
    page.locator("a.go").nth(4).click()
    page.wait_for_function("window.MB && MB.ready", timeout=15000)
    tag = tag + " mb"
    e = "MB.e."
    check(page.url.endswith("/docs/mandelbrot/"), tag + ": hub links to mandelbrot/")
    sz = page.evaluate("() => { const r = cv.getBoundingClientRect(); return [r.width * MB.rs, cv.width, r.height * MB.rs, cv.height]; }")
    check(abs(sz[0] - sz[1]) < 1.5 and abs(sz[2] - sz[3]) < 1.5, tag + ": picture not stretched " + json.dumps(sz))
    common(page, tag)

    def done(what="MB.done", ms=30000):
        try:
            page.wait_for_function(what, timeout=ms)
            return True
        except Exception:
            return False

    t0 = page.evaluate("performance.now()")
    check(done() and page.evaluate("MB.renderMs") < 8000, tag + f": home picture rendered ({page.evaluate('MB.renderMs')} ms)")
    check(page.evaluate(e + "md_zoom()") == 0 and page.evaluate(e + "md_iterations()") == 200
          and "−0.75" in page.locator("#where").inner_text() and "200 iterations" in page.locator("#where").inner_text(),
          tag + ": home view, 200 iterations: " + page.locator("#where").inner_text())
    inside = page.evaluate("""() => { const e = MB.e, W = e.md_width(), H = e.md_height(), p = Math.max(3.2 / W, 2.6 / H);
        const x = Math.round(W / 2 + 0.55 / p), y = Math.round(H / 2), d = document.getElementById('img').getContext('2d').getImageData(x, y, 1, 1).data;
        return [e.md_pixel(y * W + x), d[0] + d[1] + d[2], e.md_pixel(0), e.md_pixel(W * H - 1)]; }""")
    check(inside[0] == 0 and inside[1] == 0 and inside[2] > 0 and inside[3] > 0,
          tag + ": c = -0.2 is black (never escapes), the corners escape " + json.dumps(inside))
    check(page.evaluate("MB.voice") is None and page.evaluate("MB.notes") == 0, tag + ": no sound on load")
    for i, name in enumerate(("Seahorse", "Elephant", "Mini")):
        page.locator(f"[data-preset='{i}']").click()
        ok = done()
        check(ok and page.evaluate(e + "md_zoom()") == 96 and page.evaluate(e + "md_iterations()") == 524,
              tag + f": {name} preset: zoom ×64, iterations rise to 524")
        if i == 0 and not phone:
            page.screenshot(path=os.path.join(SHOTS, f"mb-seahorse-{browser_name}-{w}.png"), full_page=False)
    check(page.evaluate(e + "md_escape_at(8 * MB.e.md_width(), 8 * MB.e.md_height())") == 0,
          tag + ": the mini-brot preset is centred inside")
    page.locator("#home").click()
    check(done() and page.evaluate(e + "md_zoom()") == 0, tag + ": Home goes back")

    # gestures on the canvas (synthetic touch pointers)
    def centre_x():
        return float(page.evaluate("coordText(0)").replace("−", "-"))

    cx0 = centre_x()
    touch(page, "pointerdown", [[1, 100, 100]])
    for k in range(1, 7):
        touch(page, "pointermove", [[1, 100 + 10 * k, 100 + 4 * k]])
    touch(page, "pointerup", [[1, 160, 124]])
    cx1 = centre_x()
    check(page.evaluate(e + "md_zoom()") == 0 and cx1 < cx0 - 0.1 and page.evaluate("MB.picked") is False,
          tag + f": drag right pans (centre {cx0} -> {cx1}), no pick")
    check(done(), tag + ": picture redrawn after the drag")
    page.locator("#home").click()
    done()
    touch(page, "pointerdown", [[1, 150, 150], [2, 190, 150]])
    for k in range(1, 6):
        touch(page, "pointermove", [[1, 150 - 4 * k, 150], [2, 190 + 4 * k, 150]])
    touch(page, "pointerup", [[1, 130, 150], [2, 210, 150]])
    zp = page.evaluate(e + "md_zoom()")
    check(14 <= zp <= 18, tag + f": pinch to twice the width zooms in one octave (zoom {zp}/16)")
    if not phone:
        bb = page.locator("#cv").bounding_box()
        page.mouse.move(bb["x"] + 150, bb["y"] + 150)
        z0 = page.evaluate(e + "md_zoom()")
        page.mouse.wheel(0, -120)
        page.wait_for_timeout(100)
        check(page.evaluate(e + "md_zoom()") == z0 + 10, tag + ": the wheel zooms in")
    if not phone:
        # v0.5.1: right or middle button held on the picture drags; no context menu; left click still picks
        bb = page.locator("#cv").bounding_box()
        page.locator("#home").click()
        done()
        page.evaluate("MB.picked = false; MB.menus = 0")
        page.evaluate("""() => { let shown = 0; const f = (ev) => { if (!ev.defaultPrevented) shown++; };
            window.addEventListener('contextmenu', f); window._menuProbe = () => shown; }""")
        for button in ("right", "middle"):
            c0 = centre_x()
            page.mouse.move(bb["x"] + 200, bb["y"] + 150)
            page.mouse.down(button=button)
            for k in range(1, 7):
                page.mouse.move(bb["x"] + 200 + 10 * k, bb["y"] + 150, steps=1)
            page.mouse.up(button=button)
            page.wait_for_timeout(50)
            c1 = centre_x()
            check(c1 < c0 - 0.05 and page.evaluate(e + "md_zoom()") == 0 and page.evaluate("MB.picked") is False,
                  tag + f": holding the {button} button drags the view ({c0} -> {c1}), no pick")
            check(done(), tag + f": picture redrawn after the {button}-button drag")
        page.mouse.click(bb["x"] + 200, bb["y"] + 150, button="right")
        page.wait_for_timeout(50)
        check(page.evaluate("MB.menus") >= 1 and page.evaluate("window._menuProbe()") == 0 and page.evaluate("MB.picked") is False,
              tag + ": no context menu on the picture, a right click picks nothing")
        check(page.evaluate("""() => { const ev = new MouseEvent('contextmenu', { bubbles: true, cancelable: true });
            document.querySelector('.readout').dispatchEvent(ev); return ev.defaultPrevented; }""") is False,
              tag + ": the context menu still works off the picture")
        page.locator("#home").click()
        done()
        x, y = page.evaluate(MB_XY_JS, [-1.0, 0.0])
        page.mouse.click(bb["x"] + x, bb["y"] + y)
        page.wait_for_timeout(50)
        check(page.evaluate("MB.picked") is True and page.evaluate(e + "md_period()") == 2 and page.evaluate("MB.shownPts") >= 1,
              tag + ": a left click still picks a point and shows its orbit (-1: a loop of 2)")
        page.wait_for_timeout(400)     # not a double click with the taps below
    page.locator("#home").click()
    done()
    for _ in range(2):
        touch(page, "pointerdown", [[1, 120, 140]])
        touch(page, "pointerup", [[1, 120, 140]])
        page.wait_for_timeout(60)
    check(page.evaluate(e + "md_zoom()") == 16, tag + ": double tap zooms in one octave at the spot")
    page.locator("#home").click()
    done()

    # tap a point: the rabbit (period 3)
    def tap_c(cx, cy):
        x, y = page.evaluate(MB_XY_JS, [cx, cy])
        touch(page, "pointerdown", [[1, x, y]])
        touch(page, "pointerup", [[1, x, y]])
        page.wait_for_timeout(400)     # not a double tap with the next one

    tap_c(-0.1226, 0.7449)
    pk = page.locator("#pick").inner_text()
    check(page.evaluate(e + "md_period()") == 3 and "loop of 3" in pk and page.evaluate("MB.shownPts") >= 2,
          tag + ": tapping the rabbit shows its orbit, a loop of 3: " + pk)
    check(page.evaluate("MB.voice") is None and page.evaluate("MB.notes") == 0, tag + ": no sound before Tap for sound")
    if phone:
        page.locator("#tap-sound").tap()
    else:
        page.locator("#tap-sound").click()
    done("AUDIO.test && AUDIO.ctx && AUDIO.ctx.state === 'running'", 6000)
    tap_c(-1.0, 0.0)
    check(page.evaluate("MB.notes") >= 1 and page.evaluate("!!MB.voice && MB.voice.o.type === 'sine' && MB.voice.peak <= 0.008 && MB.lastHz >= 196 && MB.lastHz <= 785"),
          tag + ": the orbit plays as quiet sine notes (peak <= 0.008) " + json.dumps(page.evaluate("[MB.notes, MB.lastHz]")))
    check(page.evaluate(e + "md_period()") == 2 and page.evaluate("MB.tune.length") > 24, tag + ": -1: a loop of 2, the tune ends on the loop")
    tap_c(0.5, 0.0)
    check(page.evaluate(e + "md_orbit_escaped()") == 1 and "out" in page.locator("#pick").get_attribute("class")
          and "outside" in page.locator("#pick").inner_text(), tag + ": 0.5 flies off: " + page.locator("#pick").inner_text())
    tap_c(-0.1226, 0.7449)
    done("MB.shownPts === MB.e.md_orbit_len()", 8000)
    ln = page.evaluate("MB.lines")
    check(ln["orbit"] >= (1.79 if phone else 1.19) and ln["dot"] >= (3.89 if phone else 2.59), tag + ": thick orbit lines and dots " + json.dumps(ln))
    page.evaluate("window.scrollTo(0, 0)")
    page.screenshot(path=os.path.join(SHOTS, f"mb-{browser_name}-{w}.png"), full_page=False)

    # Julia set of the picked point
    jb = page.locator("#julia")
    jb.click()
    check(done("MB.jdone") and page.evaluate(e + "jl_pixel(0)") > 0, tag + ": Julia set rendered (its corner escapes)")
    jinside = page.evaluate("() => { const v = document.getElementById('jv'); return MB.e.jl_pixel((v.height >> 1) * v.width + (v.width >> 1)); }")
    jt = page.locator("#jtag").inner_text()
    check(jinside == 0 and re.search(r"c = −0\.12\d\d \+ 0\.74[45]\di", jt) is not None, tag + f": the rabbit's Julia set is filled at 0 ({jinside}), labelled: {jt}")
    ms, js = page.locator("#mstage"), page.locator("#jstage")
    if w >= 900:
        a, b = ms.bounding_box(), js.bounding_box()
        check(ms.is_visible() and js.is_visible() and b["x"] > a["x"] + a["width"] - 1 and abs(a["y"] - b["y"]) < 2,
              tag + ": Julia beside the Mandelbrot set on a wide screen")
    else:
        check(not ms.is_visible() and js.is_visible() and jb.get_attribute("aria-pressed") == "true", tag + ": Julia replaces the picture on a phone")
        page.screenshot(path=os.path.join(SHOTS, f"mb-julia-{browser_name}-{w}.png"), full_page=False)
        jb.click()
        check(ms.is_visible() and not js.is_visible(), tag + ": the toggle goes back to the Mandelbrot set")
    if w >= 900:
        page.screenshot(path=os.path.join(SHOTS, f"mb-julia-{browser_name}-{w}.png"), full_page=False)
        jb.click()
    done()

    # the deepest zoom a 64-bit number allows
    page.evaluate("() => { for (let i = 0; i < 6; i++) MB.e.md_zoom_at(8 * MB.e.md_width(), 8 * MB.e.md_height(), 160); viewChanged(); }")
    check(page.evaluate(e + "md_zoom() === " + e + "md_max_zoom()") and "Deepest zoom" in page.locator("#depth").inner_text()
          and page.evaluate(e + "md_iterations()") == 3980, tag + ": stops at the deepest zoom (x 2^42) with a clear note, 3,980 iterations")
    page.locator("#home").click()
    check(done() and page.locator("#depth").inner_text() == "", tag + ": Home clears the note")
    data = report(page, tag, via_key=not phone)
    st = data["settings"]
    check(st.get("zoom") == 0 and st.get("iterations") == 200 and st.get("period") == 3 and st.get("done") is True,
          tag + ": report settings " + json.dumps(st))


def riemann(page, tag, phone, browser_name, w):
    """Item 6 (v0.6): reached from the hub's sixth Open link."""
    page.goto(page.url.split("/docs/")[0] + "/docs/index.html")
    page.wait_for_selector("#steps li")
    page.locator("a.go").nth(5).click()
    page.wait_for_function("window.RS && RS.ready && RS.draws > 0", timeout=15000)
    tag = tag + " rs"
    e = "RS.e."

    def ev(js):
        return page.evaluate(js)

    def wait(what, ms=15000):
        try:
            page.wait_for_function(what, timeout=ms)
            return True
        except Exception:
            return False

    def played():
        return wait("!RS.anim && RS.e.rs_t() === 10000")

    check(page.url.endswith("/docs/riemann/"), tag + ": hub links to riemann/")
    sz = ev("() => { const r = cv.getBoundingClientRect(); return [r.width * RS.rs, cv.width, r.height * RS.rs, cv.height]; }")
    check(abs(sz[0] - sz[1]) < 1.5 and abs(sz[2] - sz[3]) < 1.5, tag + ": picture not stretched " + json.dumps(sz))
    common(page, tag)
    check(ev("document.querySelector('header.bar').getBoundingClientRect().height") >= 44, tag + ": the page header is not squashed by page styles")
    lay = ev("RS.layers")
    check(ev("RS.verts") > 1500 and all(lay.get(str(k), 0) > 0 for k in (0, 1, 2, 3, 4)),
          tag + ": sphere, equator, plane grid and the grid shape on plane and sphere drawn " + json.dumps(lay))
    check(ev(e + "rs_shape()") == 0 and ev(e + "rs_map()") == 0 and ev(e + "rs_point(0)") == 0 and "Tap the plane" in page.locator("#detail").inner_text(),
          tag + ": home: grid, no map, no point, a hint")
    check(ev("RS.voice") is None and ev("RS.notes") == 0, tag + ": no sound on load")

    # drag turns the sphere (no pick), pinch zooms, the wheel zooms
    y0, p0 = ev(e + "rs_view(0)"), ev(e + "rs_view(1)")
    touch(page, "pointerdown", [[1, 100, 100]])
    for k in range(1, 7):
        touch(page, "pointermove", [[1, 100 + 10 * k, 100 + 5 * k]])
    touch(page, "pointerup", [[1, 160, 130]])
    check(ev(e + "rs_view(0)") != y0 and ev(e + "rs_view(1)") != p0 and ev(e + "rs_point(0)") == 0,
          tag + f": drag turns the sphere (yaw {y0} -> {ev(e + 'rs_view(0)')}, pitch {p0} -> {ev(e + 'rs_view(1)')}), no pick")
    page.locator("#home").click()
    check(ev(e + "rs_view(0)") == y0 and ev(e + "rs_view(2)") == 16, tag + ": Home resets the view")
    touch(page, "pointerdown", [[1, 150, 150], [2, 190, 150]])
    for k in range(1, 6):
        touch(page, "pointermove", [[1, 150 - 4 * k, 150], [2, 190 + 4 * k, 150]])
    touch(page, "pointerup", [[1, 130, 150], [2, 210, 150]])
    zp = ev(e + "rs_view(2)")
    check(30 <= zp <= 34 and ev(e + "rs_point(0)") == 0, tag + f": pinch to twice the width zooms in one octave (zoom {zp}/16)")
    page.locator("#home").click()
    if not phone:
        bb = page.locator("#cv").bounding_box()
        page.mouse.move(bb["x"] + 150, bb["y"] + 150)
        page.mouse.wheel(0, -120)
        page.wait_for_timeout(100)
        check(ev(e + "rs_view(2)") == 26, tag + ": the wheel zooms in")
        page.locator("#home").click()
        ev("RS.menus = 0")
        ev("""() => { let shown = 0; const f = (ev) => { if (!ev.defaultPrevented) shown++; };
            window.addEventListener('contextmenu', f); window._menuProbe = () => shown; }""")
        for button in ("right", "middle"):
            px0, yaw0 = ev(e + "rs_view(3)"), ev(e + "rs_view(0)")
            page.mouse.move(bb["x"] + 200, bb["y"] + 150)
            page.mouse.down(button=button)
            for k in range(1, 7):
                page.mouse.move(bb["x"] + 200 + 10 * k, bb["y"] + 150, steps=1)
            page.mouse.up(button=button)
            page.wait_for_timeout(50)
            check(ev(e + "rs_view(3)") > px0 + 16 * 40 and ev(e + "rs_view(0)") == yaw0 and ev(e + "rs_point(0)") == 0,
                  tag + f": holding the {button} button moves the view, does not turn or pick")
        page.mouse.click(bb["x"] + 200, bb["y"] + 150, button="right")
        page.wait_for_timeout(50)
        check(ev("RS.menus") >= 1 and ev("window._menuProbe()") == 0 and ev(e + "rs_point(0)") == 0,
              tag + ": no context menu on the sphere, a right click picks nothing")
        check(ev("""() => { const ev = new MouseEvent('contextmenu', { bubbles: true, cancelable: true });
            document.querySelector('.readout').dispatchEvent(ev); return ev.defaultPrevented; }""") is False,
              tag + ": the context menu still works off the picture")
        page.locator("#home").click()

    # a tap picks a point on the plane; its line from the north pole shows
    xy = ev("""() => { const e = RS.e; e.rs_pick_abs(1500); const p = [e.rs_marker(2, 0) / 16 / RS.rs, e.rs_marker(2, 1) / 16 / RS.rs];
        e.rs_pick_clear(); changed(); return p; }""")
    touch(page, "pointerdown", [[1, xy[0], xy[1]]])
    touch(page, "pointerup", [[1, xy[0], xy[1]]])
    page.wait_for_timeout(80)
    b = ev(e + "rs_point(12)")
    check(ev(e + "rs_point(0)") == 1 and abs(b - 1500) < 120 and ev("RS.layers['6']") > 0 and "|z| = 1.5" in page.locator("#abs").inner_text(),
          tag + f": a tap picks z on the plane (|z| {b / 1000}), the line from N is drawn: " + page.locator("#abs").inner_text())
    check(abs(ev(e + "rs_point(4)") - round(10000 * (1.5 ** 2 - 1) / (1.5 ** 2 + 1))) <= 600, tag + ": its height on the sphere is (|z|² − 1)/(|z|² + 1)")
    # sound after Tap for sound: a quiet sine
    check(ev("RS.voice") is None and ev("RS.notes") == 0, tag + ": no sound before Tap for sound")
    if phone:
        page.locator("#tap-sound").tap()
    else:
        page.locator("#tap-sound").click()
    wait("AUDIO.test && AUDIO.ctx && AUDIO.ctx.state === 'running'", 6000)
    touch(page, "pointerdown", [[1, xy[0], xy[1]]])
    touch(page, "pointerup", [[1, xy[0], xy[1]]])
    page.wait_for_timeout(80)
    check(ev("RS.notes") >= 1 and ev("!!RS.voice && RS.voice.o.type === 'sine' && RS.voice.peak <= 0.008 && RS.lastHz >= 196 && RS.lastHz <= 785"),
          tag + ": a picked point sounds as one quiet sine (peak <= 0.008) " + json.dumps(ev("[RS.notes, RS.lastHz]")))

    # send it to infinity: the readout grows, then shows ∞ at the north pole
    page.locator("#toinf").click()
    hs = []
    for _ in range(6):
        page.wait_for_timeout(260)
        hs.append(ev(e + "rs_point(4)"))
    ok = wait(e + "rs_point(1) === 1", 8000)
    check(ok and hs == sorted(hs) and hs[-1] > hs[0] and "∞" in page.locator("#abs").inner_text()
          and "inf" in page.locator("#abs").get_attribute("class") and ev(e + "rs_point(4)") == 10000 and ev(e + "rs_point(5)") == 0,
          tag + f": Send to ∞ climbs the sphere (heights {hs}) and ends at the north pole: " + page.locator("#abs").inner_text())
    check(page.locator("#absbox").input_value() == "∞" and page.locator("#slide").input_value() == "10000", tag + ": the |z| box and slider show ∞")

    # number boxes accept sensible values only
    box = page.locator("#absbox")
    box.fill("abc"); box.press("Enter")
    check(ev(e + "rs_point(1)") == 1, tag + ": a word in the |z| box changes nothing")
    box.fill("2e7"); box.press("Enter")
    check(ev(e + "rs_point(12)") == 1000000000, tag + ": |z| is capped at a million")
    box.fill("2"); box.press("Enter")
    check(ev(e + "rs_point(12)") == 2000 and "|z| = 2" in page.locator("#abs").inner_text(), tag + ": typing 2 moves the point to |z| = 2")

    # v0.6.1 / v0.7.1: Loop (on by default): forward 1.65 s per step, then straight back (no hold), again
    check(page.locator("#loop").get_attribute("aria-pressed") == "true" and ev("RS.loop") is True, tag + ": Loop is on by default")
    page.locator("[data-map='1']").click()
    tm = ev("""() => new Promise((res) => { const e = RS.e, t0 = performance.now(), r = {};
        (function f() { const T = e.rs_t(), n = Math.round(performance.now() - t0);
          if (T === 10000 && r.end === undefined) r.end = n;
          if (r.end !== undefined && T < 10000 && r.leaveEnd === undefined) r.leaveEnd = n;
          if (r.leaveEnd !== undefined && T === 0 && r.start === undefined) r.start = n;
          if (r.start !== undefined && T > 0) { r.again = n; r.anim = !!RS.anim; return res(r); }
          if (n > 15000) return res(r);
          requestAnimationFrame(f); })(); })""")
    ok = all(k in tm for k in ("end", "leaveEnd", "start", "again"))
    check(ok and 1450 <= tm["end"] <= 2400 and 1450 <= tm["start"] - tm["leaveEnd"] <= 2400,
          tag + ": 1/z takes about 1.65 s each way (10 % slower than v0.6) " + json.dumps(tm))
    check(ok and tm["leaveEnd"] - tm["end"] <= 250 and tm["again"] - tm["start"] <= 250 and tm["anim"],
          tag + ": no hold at either end: it turns straight back and loops on " + json.dumps(tm))
    page.wait_for_timeout(500)
    ev("() => { const el = document.getElementById('tt'); el.value = 30; el.dispatchEvent(new Event('input', { bubbles: true })); }")
    page.wait_for_timeout(300)
    check(ev("RS.anim") is None and ev(e + "rs_t()") == 3000 and page.locator("#ttb").input_value() == "30",
          tag + ": moving the time slider pauses the loop at 30 %")
    page.locator("#play").click()
    page.wait_for_timeout(250)
    tnow = ev(e + "rs_t()")
    check(ev("!!RS.anim") and 3000 < tnow < 10000, tag + f": Play goes on from there (t {tnow / 100} %)")
    page.locator("#ttb").fill("80"); page.locator("#ttb").press("Enter")
    check(ev("RS.anim") is None and ev(e + "rs_t()") == 8000, tag + ": typing a time pauses too")
    page.locator("#loop").click()
    check(page.locator("#loop").get_attribute("aria-pressed") == "false", tag + ": Loop switches off")
    page.locator("#play").click()
    check(played() and not ev("!!RS.anim"), tag + ": without Loop the map plays to the end and stops")
    page.wait_for_timeout(800)
    check(ev(e + "rs_t()") == 10000 and ev("RS.anim") is None, tag + ": ... and stays there")

    # maps: 1/z animates as a half turn of the sphere
    page.locator("[data-map='1']").click()
    check(ev("!!RS.anim") or ev(e + "rs_t()") > 0, tag + ": choosing 1/z starts the animation")
    ok = played()
    check(ok and ev(e + "rs_point(2)") == 500 and ev(e + "rs_point(3)") == -1, tag + ": 1/z sends |z| = 2 to 0.5")
    tb = page.locator("#ttb")
    tb.fill("50"); tb.press("Enter")
    m = ev(e + "rs_point(2)")
    check(ev(e + "rs_t()") == 5000 and 110 < m < 195 and ev(e + "rs_point(3)") == 0 and "flip" in page.locator("#step").inner_text(),
          tag + f": half way through the flip the point is between (|z| {m / 100}): " + page.locator("#step").inner_text())
    if not phone:
        page.screenshot(path=os.path.join(SHOTS, f"rs-flip-{browser_name}-{w}.png"), full_page=False)
    tb.fill("150"); tb.press("Enter")
    check(ev(e + "rs_t()") == 10000 and tb.input_value() == "100", tag + ": the time box is clamped to 100 %")
    # z + a and a z with their sliders and boxes
    page.locator("[data-map='2']").click()
    played()
    check(page.locator("#pshift").is_visible() and not page.locator("#pturn").is_visible(), tag + ": z + a shows its two sliders")
    page.locator("#sreb").fill("7.77"); page.locator("#sreb").press("Enter")
    page.locator("#simb").fill("0,04"); page.locator("#simb").press("Enter")
    check(ev(e + "rs_param(0)") == 300 and ev(e + "rs_param(1)") == 0 and page.locator("#sre").input_value() == "30",
          tag + ": shift boxes clamp to ±3 and round to 0.1")
    def shown_abs():
        m, x = ev("[RS.e.rs_point(2), RS.e.rs_point(3)]")
        return m / 100 * 10 ** x

    zb = complex(ev(e + "rs_point(13)") / 1000, ev(e + "rs_point(14)") / 1000)
    check(abs(shown_abs() - abs(zb + 3)) < 0.02, tag + f": z + 3 for z = {zb:.3f} has |z + 3| = {abs(zb + 3):.3f} ({shown_abs()})")
    page.locator("[data-map='3']").click()
    played()
    page.locator("#tmodb").fill("9"); page.locator("#tmodb").press("Enter")
    page.locator("#targb").fill("47"); page.locator("#targb").press("Enter")
    check(ev(e + "rs_param(2)") == 400 and ev(e + "rs_param(3)") == 45, tag + ": |a| box clamps to 4, angle rounds to 5°")
    page.locator("#tmodb").fill("0.33"); page.locator("#tmodb").press("Enter")
    check(ev(e + "rs_param(2)") == 35 and ev(e + "rs_point(2)") == 700 and ev(e + "rs_point(3)") == -1, tag + ": |a| 0.35 scales |z| = 2 to 0.7")
    # Moebius: the default (z - i)/(z + i) sends the real line to the unit circle
    page.locator("[data-map='4']").click()
    ok = played()
    want = abs((zb - 1j) / (zb + 1j))
    check(ok and ev(e + "rs_steps()") == 4 and abs(shown_abs() - want) < 0.01,
          tag + f": the Möbius map (z − i)/(z + i) runs 4 steps: |w| = {want:.3f} ({shown_abs()})")
    for i, v in enumerate(("1", "2", "2", "4")):
        page.locator("#m" + "abcd"[i]).fill(v)
    page.locator("#mapply").click()
    check("= 0" in page.locator("#merr").inner_text() and ev(e + "rs_param(4)") == 100 and ev(e + "rs_param(7)") == -100,
          tag + ": a d − b c = 0 is refused, the map kept: " + page.locator("#merr").inner_text())
    page.locator("#ma").fill("two")
    page.locator("#mapply").click()
    check("Type numbers" in page.locator("#merr").inner_text() and "bad" in page.locator("#ma").get_attribute("class"), tag + ": a word is refused")
    for i, v in enumerate(("0", "1", "1", "0")):
        page.locator("#m" + "abcd"[i]).fill(v)
    page.locator("#md").press("Enter")
    ok = played()
    check(ok and page.locator("#merr").inner_text() == "" and ev(e + "rs_point(2)") == 500, tag + ": typed 1/z as a Möbius map works")
    page.locator("#ma").fill("1.234+0.5i"); page.locator("#mb").fill("-i"); page.locator("#mc").fill("0"); page.locator("#md").fill("2")
    page.locator("#mapply").click()
    played()
    check(ev("[RS.e.rs_param(4), RS.e.rs_param(5), RS.e.rs_param(6), RS.e.rs_param(7)]") == [123, 50, 0, -100]
          and page.locator("#ma").input_value() == "1.23 + 0.5i", tag + ": Möbius parts round to two decimals: " + page.locator("#ma").input_value())

    # presets
    page.locator("[data-preset='0']").click()
    check(ev(e + "rs_shape()") == 1 and ev(e + "rs_highlight()") == 1 and abs(ev(e + "rs_point(4)")) <= 1 and ev(e + "rs_point(2)") == 100,
          tag + ": unit circle preset: the point on the unit circle sits on the equator")
    page.locator("[data-preset='1']").click()
    check(ev(e + "rs_shape()") == 2 and ev(e + "rs_highlight()") == 3 and ev(e + "rs_map()") == 0, tag + ": line preset highlights a line")
    page.evaluate("window.scrollTo(0, 0)")
    page.screenshot(path=os.path.join(SHOTS, f"rs-{browser_name}-{w}.png"), full_page=False)
    page.locator("[data-preset='2']").click()
    ok = played()
    check(ok and ev(e + "rs_map()") == 1 and ev(e + "rs_point(1)") == 1, tag + ": swap preset: 1/z takes 0 to ∞")
    page.locator("[data-preset='3']").click()
    ok = played()
    check(ok and ev(e + "rs_shape()") == 4 and ev(e + "rs_map()") == 3, tag + ": loxodrome preset plays a z")
    page.locator("#loop").click()
    check(ev("RS.loop") is True, tag + ": Loop back on")
    page.locator("[data-preset='3']").click()
    went = wait("RS.e.rs_t() === 10000", 8000) and wait("RS.e.rs_t() < 10000", 4000) and wait("RS.e.rs_t() === 0", 8000)
    check(went and ev("!!RS.anim"), tag + ": the loxodrome preset loops forward and back")
    page.locator("#play").click()
    check(ev("RS.anim") is None, tag + ": Pause stops the loop")
    page.locator("[data-shape='3']").click()
    check(ev(e + "rs_shape()") == 3 and ev("RS.layers['4']") > 0, tag + ": the picture shape is drawn on the sphere")
    page.locator("[data-map='0']").click()
    ln = ev("RS.lines")
    check(ln["shape"] >= (3.89 if phone else 2.59) and ln["pole"] >= (3.89 if phone else 2.59), tag + ": thick bright lines " + json.dumps(ln))
    data = report(page, tag, via_key=not phone)
    st = data["settings"]
    check(st.get("shape") == 3 and st.get("map") == 0 and st.get("picked") is True and len(st.get("view", [])) == 8,
          tag + ": report settings " + json.dumps(st)[:200])
    page.locator(".flag[data-lang=fr]").click()
    check(page.locator("#toinf").inner_text() == "Envoyer à ∞" and "sphère" in page.locator("header h1").inner_text(), tag + ": French labels")
    page.locator(".flag[data-lang=en-GB]").click()


BASE_JS = """([kind, pts]) => {
  // Synthetic touch pointers on the small base sphere: pts = [[id, x, y], ...] in CSS px.
  const el = document.getElementById('base'), r = el.getBoundingClientRect();
  for (const [id, x, y] of pts)
    el.dispatchEvent(new PointerEvent(kind, { pointerId: id, pointerType: 'touch', isPrimary: id === 1,
      clientX: r.left + x, clientY: r.top + y, bubbles: true, cancelable: true }));
}"""


def base_touch(page, kind, pts):
    page.evaluate(BASE_JS, [kind, pts])


def hopf(page, tag, phone, browser_name, w):
    """Item 7 (v0.7): reached from the hub's seventh Open link."""
    page.goto(page.url.split("/docs/")[0] + "/docs/index.html")
    page.wait_for_selector("#steps li")
    page.locator("a.go").nth(6).click()
    page.wait_for_function("window.HF && HF.ready && HF.draws > 0", timeout=15000)
    tag = tag + " hf"
    e = "HF.e."

    def ev(js):
        return page.evaluate(js)

    def wait(what, ms=15000):
        try:
            page.wait_for_function(what, timeout=ms)
            return True
        except Exception:
            return False

    def played():
        return wait("!HF.anim && HF.e.hf_t() === 10000")

    def slide(el_id, v):
        ev(f"() => {{ const el = document.getElementById('{el_id}'); el.value = {v}; el.dispatchEvent(new Event('input', {{ bubbles: true }})); }}")

    def box(el_id, text):
        b = page.locator("#" + el_id)
        b.fill(text)
        b.press("Enter")

    check(page.url.endswith("/docs/hopf/"), tag + ": hub links to hopf/")
    sz = ev("() => { const r = cv.getBoundingClientRect(), q = bc.getBoundingClientRect(); return [r.width * HF.rs, cv.width, r.height * HF.rs, cv.height, q.width * HF.rs, bc.width, q.height * HF.rs, bc.height]; }")
    check(all(abs(sz[i] - sz[i + 1]) < 1.5 for i in (0, 2, 4, 6)), tag + ": pictures not stretched " + json.dumps(sz))
    common(page, tag)
    check(ev("document.querySelector('header.bar').getBoundingClientRect().height") >= 44, tag + ": the page header is not squashed by page styles")
    lay = ev("HF.layers")
    check(ev(e + "hf_count()") == 16 and lay.get("1", 0) >= 16 * 160 and lay.get("0", 0) > 0 and ev("HF.bverts") > 600,
          tag + ": 16 rings round latitude 30, the faint unit sphere and the base sphere drawn " + json.dumps(lay))
    check("Yes" in page.locator("#linked").inner_text() and "120 pairs" in page.locator("#allpairs").inner_text()
          and "120 linked once" in page.locator("#allpairs").inner_text(),
          tag + ": Linked? Yes, all 120 pairs linked once: " + page.locator("#linked").inner_text() + " / " + page.locator("#allpairs").inner_text())
    check(ev("HF.voice") is None and ev("HF.notes") == 0, tag + ": no sound on load")
    ln = ev("HF.lines")
    check(ln["ring"] >= (3.89 if phone else 2.59) and ln["pair"] >= (6.29 if phone else 4.19) and ln["dot"] >= (5.09 if phone else 3.39),
          tag + ": thick bright rings " + json.dumps(ln))
    cw, ch = ev("[cv.clientWidth, cv.clientHeight]")
    bw = ev("bc.clientWidth")

    # drag turns the view (no ring picked), pinch zooms, the wheel zooms
    y0, p0, pair0 = ev(e + "hf_view(0)"), ev(e + "hf_view(1)"), ev("[HF.e.hf_pair(0), HF.e.hf_pair(1)]")
    x1, yy = cw - 150, 60
    touch(page, "pointerdown", [[1, x1, yy]])
    for k in range(1, 7):
        touch(page, "pointermove", [[1, x1 + 10 * k, yy + 5 * k]])
    touch(page, "pointerup", [[1, x1 + 60, yy + 30]])
    check(ev(e + "hf_view(0)") != y0 and ev(e + "hf_view(1)") != p0 and ev("[HF.e.hf_pair(0), HF.e.hf_pair(1)]") == pair0,
          tag + f": drag turns the view (yaw {y0} -> {ev(e + 'hf_view(0)')}), picks nothing")
    page.locator("#home").click()
    check(ev(e + "hf_view(0)") == y0 and ev(e + "hf_view(2)") == 16, tag + ": Home resets the view")
    mx = cw - 120
    touch(page, "pointerdown", [[1, mx - 20, 120], [2, mx + 20, 120]])
    for k in range(1, 6):
        touch(page, "pointermove", [[1, mx - 20 - 4 * k, 120], [2, mx + 20 + 4 * k, 120]])
    touch(page, "pointerup", [[1, mx - 40, 120], [2, mx + 40, 120]])
    zp = ev(e + "hf_view(2)")
    check(30 <= zp <= 34, tag + f": pinch to twice the width zooms in one octave (zoom {zp}/16)")
    page.locator("#home").click()
    if not phone:
        bb = page.locator("#cv").bounding_box()
        page.mouse.move(bb["x"] + cw - 150, bb["y"] + 150)
        page.mouse.wheel(0, -120)
        page.wait_for_timeout(100)
        check(ev(e + "hf_view(2)") == 26, tag + ": the wheel zooms in")
        page.locator("#home").click()
        ev("HF.menus = 0")
        ev("""() => { let shown = 0; const f = (ev) => { if (!ev.defaultPrevented) shown++; };
            window.addEventListener('contextmenu', f); window._menuProbe = () => shown; }""")
        for button in ("right", "middle"):
            px0, yaw0 = ev(e + "hf_view(3)"), ev(e + "hf_view(0)")
            page.mouse.move(bb["x"] + cw - 200, bb["y"] + 150)
            page.mouse.down(button=button)
            for k in range(1, 7):
                page.mouse.move(bb["x"] + cw - 200 + 10 * k, bb["y"] + 150, steps=1)
            page.mouse.up(button=button)
            page.wait_for_timeout(50)
            check(ev(e + "hf_view(3)") > px0 + 16 * 40 and ev(e + "hf_view(0)") == yaw0,
                  tag + f": holding the {button} button moves the view, does not turn it")
        page.mouse.click(bb["x"] + cw - 200, bb["y"] + 150, button="right")
        page.wait_for_timeout(50)
        check(ev("HF.menus") >= 1 and ev("window._menuProbe()") == 0, tag + ": no context menu on the picture")
        check(ev("""() => { const ev = new MouseEvent('contextmenu', { bubbles: true, cancelable: true });
            document.querySelector('.readout').dispatchEvent(ev); return ev.defaultPrevented; }""") is False,
              tag + ": the context menu still works off the picture")
        page.locator("#home").click()

    # tap a ring on the 3D view: it becomes ring B of the pair
    xy = ev("""() => { const e = HF.e, n = e.hf_frame(), b = new Int32Array(e.memory.buffer, e.hf_buffer(), n * 3);
        for (let i = 0; i < n; i++) { const f = b[3 * i + 2], x = b[3 * i] / 16 / HF.rs, y = b[3 * i + 1] / 16 / HF.rs;
          if ((f >> 3 & 7) === 1 && (f >> 8) === 5 && x > bc.clientWidth + 30 && y > 30 && x < cv.clientWidth - 10 && y < cv.clientHeight - 10) return [x, y]; }
        return null; }""")
    if xy:
        touch(page, "pointerdown", [[1, xy[0], xy[1]]])
        touch(page, "pointerup", [[1, xy[0], xy[1]]])
        page.wait_for_timeout(60)
    check(xy is not None and ev(e + "hf_pair(1)") == 5 and ev("HF.ringTaps") == 1 and "Ring 9" in page.locator("#detail").inner_text()
          and "ring 6" in page.locator("#detail").inner_text(),
          tag + ": a tap on ring 6 picks it as ring B: " + page.locator("#detail").inner_text())

    # the small sphere: a tap adds a ring, dragging a point moves it, dragging elsewhere turns it
    c = bw / 2
    br = ev("HF.e.hf_base_view(2) / 16 / HF.rs")
    tx, ty = c, c + 0.55 * br          # the front, south of the latitude-30 points
    check(ev(f"HF.e.hf_hit({round(tx * 16)} * HF.rs, {round(ty * 16)} * HF.rs, 16 * 14 * HF.rs)") == -1, tag + ": no point under the test tap")
    base_touch(page, "pointerdown", [[1, tx, ty]])
    base_touch(page, "pointerup", [[1, tx, ty]])
    page.wait_for_timeout(60)
    n = ev(e + "hf_count()")
    check(n == 17 and ev(e + "hf_pair(1)") == 16 and ev(e + "hf_last_preset()") == -1 and ev("HF.adds") == 1 and ev(e + "hf_linking()") == 1,
          tag + f": a tap on the small sphere adds ring 17, paired with the last ({n} rings, lk {ev(e + 'hf_linking()')})")
    check(abs(ev("HF.e.hf_point(16, 6) / 16 / HF.rs") - tx) < 1.5 and abs(ev("HF.e.hf_point(16, 7) / 16 / HF.rs") - ty) < 1.5,
          tag + ": its point sits where the finger was")
    lat0 = ev(e + "hf_point(16, 4)")
    base_touch(page, "pointerdown", [[1, tx, ty]])
    for k in range(1, 6):
        base_touch(page, "pointermove", [[1, tx, ty - 4 * k]])
    base_touch(page, "pointerup", [[1, tx, ty - 20]])
    check(ev(e + "hf_point(16, 4)") > lat0 + 500 and ev(e + "hf_count()") == 17 and ev("HF.moves") == 1,
          tag + f": dragging the point up moves it north (latitude {lat0 / 100} -> {ev(e + 'hf_point(16, 4)') / 100})")
    by0 = ev(e + "hf_base_view(0)")
    base_touch(page, "pointerdown", [[1, 4, 4]])
    for k in range(1, 6):
        base_touch(page, "pointermove", [[1, 4 + 3 * k, 4]])
    base_touch(page, "pointerup", [[1, 19, 4]])
    check(ev(e + "hf_base_view(0)") != by0 and ev(e + "hf_count()") == 17, tag + ": dragging beside the points turns the small sphere")
    base_touch(page, "pointerdown", [[1, 3, bw - 3]])
    base_touch(page, "pointerup", [[1, 3, bw - 3]])
    check(ev(e + "hf_count()") == 17, tag + ": a tap off the sphere adds nothing")

    # sound after Tap for sound: a quiet sine that follows the height
    check(ev("HF.voice") is None and ev("HF.notes") == 0, tag + ": no sound before Tap for sound")
    if phone:
        page.locator("#tap-sound").tap()
    else:
        page.locator("#tap-sound").click()
    wait("AUDIO.test && AUDIO.ctx && AUDIO.ctx.state === 'running'", 6000)
    base_touch(page, "pointerdown", [[1, c + 0.4 * br, c + 0.3 * br]])
    base_touch(page, "pointerup", [[1, c + 0.4 * br, c + 0.3 * br]])
    page.wait_for_timeout(80)
    check(ev("HF.notes") >= 1 and ev("!!HF.voice && HF.voice.o.type === 'sine' && HF.voice.peak <= 0.008 && HF.lastHz >= 196 && HF.lastHz <= 785"),
          tag + ": a new ring sounds as one quiet sine (peak <= 0.008) " + json.dumps(ev("[HF.notes, HF.lastHz]")))

    # number boxes accept sensible values only
    box("latb", "47")
    check(ev(e + "hf_latitude()") == 45 and ev(e + "hf_count()") == 16 and page.locator("#lat").input_value() == "45", tag + ": latitude box rounds 47 to 45°")
    box("latb", "200")
    check(ev(e + "hf_latitude()") == 85, tag + ": latitude box clamps to 85°")
    box("latb", "abc")
    check(ev(e + "hf_latitude()") == 85 and "bad" in page.locator("#latb").get_attribute("class"), tag + ": a word in the latitude box is refused")
    box("latb", "−30")
    check(ev(e + "hf_latitude()") == -30 and ev(e + "hf_point(0, 4)") == -3000, tag + ": typing −30 puts the rings at latitude −30°")
    box("nrb", "60")
    check(ev(e + "hf_count()") == 48 and page.locator("#nr").input_value() == "48", tag + ": rings box clamps to 48")
    box("nrb", "0")
    check(ev(e + "hf_count()") == 1 and "Place two" in page.locator("#linked").inner_text(), tag + ": rings box clamps to 1; one ring has no pair")
    box("nrb", "7.6")
    check(ev(e + "hf_count()") == 8, tag + ": rings box rounds to whole rings")
    slide("lat", 10)
    slide("nr", 12)
    check(ev(e + "hf_latitude()") == 10 and ev(e + "hf_count()") == 12, tag + ": latitude and rings sliders")
    box("turnb", "362")
    check(ev(e + "hf_turn()") == 355, tag + ": turn box clamps to 355°")
    box("turnb", "47")
    check(ev(e + "hf_turn()") == 45 and page.locator("#turn").input_value() == "45", tag + ": turn box rounds to 5°")
    slide("turn", 90)
    check(ev(e + "hf_turn()") == 90 and ev(e + "hf_linking()") == 1, tag + ": turning S³ keeps the rings linked")
    slide("turn", 0)
    box("ringa", "99")
    check(ev(e + "hf_pair(0)") == 11 or ev(e + "hf_pair(1)") == 11, tag + ": ring box clamps to the last ring")
    box("ringa", "3")
    box("ringb", "3")
    check(ev(e + "hf_pair(0)") == 2 and ev(e + "hf_pair(1)") != 2 and "bad" in page.locator("#ringb").get_attribute("class"),
          tag + ": a ring cannot pair with itself")
    box("ringb", "8")
    check(ev("[HF.e.hf_pair(0), HF.e.hf_pair(1)]") == [2, 7] and ev(e + "hf_linking()") == 1 and "Yes" in page.locator("#linked").inner_text(),
          tag + ": rings 3 and 8 are linked: " + page.locator("#linked").inner_text())

    # Loop (on by default): forward 1.65 s, straight back (no hold since v0.7.1), again
    check(page.locator("#loop").get_attribute("aria-pressed") == "true" and ev("HF.loop") is True, tag + ": Loop is on by default")
    page.locator("#play").click()
    tm = ev("""() => new Promise((res) => { const e = HF.e, t0 = performance.now(), r = {};
        (function f() { const T = e.hf_t(), n = Math.round(performance.now() - t0);
          if (T === 10000 && r.end === undefined) r.end = n;
          if (r.end !== undefined && T < 10000 && r.leaveEnd === undefined) r.leaveEnd = n;
          if (r.leaveEnd !== undefined && T === 0 && r.start === undefined) r.start = n;
          if (r.start !== undefined && T > 0) { r.again = n; r.anim = !!HF.anim; return res(r); }
          if (n > 15000) return res(r);
          requestAnimationFrame(f); })(); })""")
    ok = all(k in tm for k in ("end", "leaveEnd", "start", "again"))
    check(ok and 1450 <= tm["end"] <= 2400 and 1450 <= tm["start"] - tm["leaveEnd"] <= 2400,
          tag + ": the flow takes about 1.65 s each way " + json.dumps(tm))
    check(ok and tm["leaveEnd"] - tm["end"] <= 250 and tm["again"] - tm["start"] <= 250 and tm["anim"],
          tag + ": no hold at either end: it turns straight back and loops on " + json.dumps(tm))
    page.wait_for_timeout(300)
    slide("tt", 30)
    page.wait_for_timeout(300)
    check(ev("HF.anim") is None and ev(e + "hf_t()") == 3000 and page.locator("#ttb").input_value() == "30",
          tag + ": moving the flow slider pauses the loop at 30 %")
    check(ev(e + "hf_linking()") == 1, tag + ": still linked part way through the flow")
    page.locator("#play").click()
    page.wait_for_timeout(250)
    tnow = ev(e + "hf_t()")
    check(ev("!!HF.anim") and 3000 < tnow < 10000, tag + f": Play goes on from there (t {tnow / 100} %)")
    box("ttb", "80")
    check(ev("HF.anim") is None and ev(e + "hf_t()") == 8000, tag + ": typing a flow time pauses too")
    box("ttb", "150")
    check(ev(e + "hf_t()") == 10000 and page.locator("#ttb").input_value() == "100", tag + ": the flow box is clamped to 100 %")
    page.locator("#loop").click()
    check(page.locator("#loop").get_attribute("aria-pressed") == "false", tag + ": Loop switches off")
    box("ttb", "0")
    page.locator("#play").click()
    check(played() and not ev("!!HF.anim"), tag + ": without Loop the flow plays to the end and stops")
    page.wait_for_timeout(700)
    check(ev(e + "hf_t()") == 10000 and ev("HF.anim") is None, tag + ": ... and stays there")
    if not phone:
        box("ttb", "50")
        page.evaluate("window.scrollTo(0, 0)")
        page.screenshot(path=os.path.join(SHOTS, f"hf-flow-{browser_name}-{w}.png"), full_page=False)
    page.locator("#loop").click()

    # presets
    page.locator("[data-preset='1']").click()
    check(ev(e + "hf_count()") == 48 and ev(e + "hf_t()") == 0 and ev(e + "hf_turn()") == 0 and ev(e + "hf_linking()") == 1
          and page.locator("[data-preset='1']").get_attribute("aria-pressed") == "true", tag + ": nested tori: 48 rings on 4 latitudes")
    page.locator("[data-preset='2']").click()
    page.wait_for_timeout(350)
    check(ev(e + "hf_count()") == 16 and "120 linked once" in page.locator("#allpairs").inner_text(), tag + ": a great circle: the Clifford torus, all pairs linked")
    page.locator("[data-preset='3']").click()
    page.wait_for_timeout(350)
    check(ev(e + "hf_count()") == 8 and "28 pairs" in page.locator("#allpairs").inner_text() and "28 linked once" in page.locator("#allpairs").inner_text(),
          tag + ": random points: all 28 pairs linked once: " + page.locator("#allpairs").inner_text())
    page.locator("[data-preset='4']").click()
    check(ev(e + "hf_point(0, 10)") == 10000 and ev(e + "hf_point(0, 4)") == 9000 and ev(e + "hf_linking()") == 1,
          tag + ": the north pole's ring is a line through infinity, linked with the south pole's")
    page.locator("[data-preset='0']").click()
    page.evaluate("window.scrollTo(0, 0)" if not phone else "document.getElementById('presets').scrollIntoView()")
    page.wait_for_timeout(100)
    page.screenshot(path=os.path.join(SHOTS, f"hf-{browser_name}-{w}.png"), full_page=False)
    page.locator("#clear").click()
    page.wait_for_timeout(100)
    check(ev(e + "hf_count()") == 0 and ev("HF.layers['1']") is None and "Place two" in page.locator("#linked").inner_text()
          and ev("document.getElementById('play').disabled"),
          tag + ": Clear rings leaves the unit sphere; Play is off")
    for k in range(66):
        ev(f"HF.e.hf_add_ll({(k % 30) * 500 - 7000}, {k * 541})")
    ev("pointsChanged()")
    base_touch(page, "pointerdown", [[1, 3, 3]])
    base_touch(page, "pointerup", [[1, 3, 3]])
    ev("HF.e.hf_set_turn(0)")
    fx = ev("""() => { for (let y = 4; y < bc.height; y += 4) for (let x = 4; x < bc.width; x += 4)
        if (HF.e.hf_hit(x * 16, y * 16, 16 * 14 * HF.rs) === -1 && Math.hypot(x - bc.width / 2, y - bc.height / 2) < HF.e.hf_base_view(2) / 16 * 0.9) return [x / HF.rs, y / HF.rs];
      return null; }""")
    if fx:
        base_touch(page, "pointerdown", [[1, fx[0], fx[1]]])
        base_touch(page, "pointerup", [[1, fx[0], fx[1]]])
    check(ev(e + "hf_count()") == 64 and "64 rings is the most" in page.locator("#count").inner_text(), tag + ": 64 rings at most, said plainly")
    page.locator("[data-preset='0']").click()
    data = report(page, tag, via_key=not phone)
    st = data["settings"]
    check(st.get("count") == 16 and st.get("preset") == 0 and st.get("linking") == 1 and len(st.get("view", [])) == 8 and st.get("loop") is True,
          tag + ": report settings " + json.dumps(st)[:200])
    page.locator(".flag[data-lang=fr]").click()
    check(page.locator("#clear").inner_text() == "Effacer les anneaux" and "Hopf" in page.locator("header h1").inner_text()
          and "Enlacés ? Oui" in page.locator("#linked").inner_text(), tag + ": French labels")
    page.locator(".flag[data-lang=en-GB]").click()


def run(pw, browser_name, base):
    os.makedirs(SHOTS, exist_ok=True)
    browser = getattr(pw, browser_name).launch()
    for w, h in VIEWPORTS:
        phone = w < 600
        opts = dict(viewport={"width": w, "height": h}, accept_downloads=True)
        if phone:
            opts.update(has_touch=True, device_scale_factor=3, is_mobile=browser_name != "firefox")
        ctx = browser.new_context(**opts)
        page = ctx.new_page()
        errors = []
        page.on("console", lambda m: errors.append(m.text) if m.type == "error" else None)
        page.on("pageerror", lambda e: errors.append(str(e)))
        tag = f"{browser_name} {w}x{h}"

        # Hub
        page.goto(base + "/docs/index.html")
        page.wait_for_selector("#steps li")
        common(page, tag + " hub")
        # audio: the big "Tap for sound" button creates/resumes the context and plays a test tone
        check(page.locator("#tap-sound").is_visible() and page.locator("#tap-sound").bounding_box()["height"] >= 52,
              tag + " hub: Tap for sound button is large and visible")
        if phone:
            page.locator("#tap-sound").tap()
        else:
            page.locator("#tap-sound").click()
        try:
            page.wait_for_function("window.AUDIO && AUDIO.ctx && AUDIO.ctx.state === 'running' && AUDIO.test && AUDIO.test.state_later", timeout=6000)
            running = True
        except Exception:
            running = False
        test = page.evaluate("AUDIO.test")
        check(running and test["web_audio_tone"] is True and page.evaluate("AUDIO.taps") == 1,
              tag + " hub: Tap for sound runs the AudioContext and plays the tone once " + json.dumps(test))
        try:
            page.wait_for_function("AUDIO.test.html_play !== 'pending'", timeout=4000)
        except Exception:
            pass
        test = page.evaluate("AUDIO.test")
        check(test["html_play"] == "resolved", tag + " hub: HTML audio fallback play() resolved (" + test["html_play"] + ")")
        check("🔊" in page.locator("#tap-sound").inner_text(), tag + " hub: button shows sound on")
        check(page.locator("#steps li").count() == 8, tag + " hub: 8 steps")
        page.locator(".flag[data-lang=de]").click()
        check("Öffnen" in page.locator("a.go").first.inner_text(), tag + " hub: German labels")
        page.wait_for_timeout(100)
        check(page.evaluate("AUDIO.last") == "chime:de", tag + " hub: flag plays the German chime")
        page.locator(".flag[data-lang=en-GB]").click()
        report(page, tag + " hub", via_key=not phone)
        page.wait_for_timeout(2500)     # blob URL revoked after 800 ms; Firefox logs an error if we leave before
        check(page.locator("a.go").count() == 7 and page.locator("a.go").nth(1).get_attribute("href") == "epicycles/"
              and page.locator("a.go").nth(2).get_attribute("href") == "lissajous/"
              and page.locator("a.go").nth(3).get_attribute("href") == "collatz/"
              and page.locator("a.go").nth(4).get_attribute("href") == "mandelbrot/"
              and page.locator("a.go").nth(5).get_attribute("href") == "riemann/"
              and page.locator("a.go").nth(6).get_attribute("href") == "hopf/",
              tag + " hub: steps 1-7 are open (pi/, epicycles/, lissajous/, collatz/, mandelbrot/, riemann/, hopf/)")
        page.locator("a.go").first.click()
        page.wait_for_function("window.IT && IT.ready", timeout=15000)
        check(page.url.endswith("/docs/pi/"), tag + ": hub links to pi/")

        # Item 1
        common(page, tag + " pi")
        page.wait_for_timeout(150)
        check(page.evaluate("IT.counts[1]") == 6 and page.evaluate("IT.e.pp_level()") == 0, tag + " pi: hexagon drawn")
        check(page.locator("#sides").inner_text() == "6 sides", tag + " pi: 6 sides label")
        page.locator("#plus").click()
        check(page.evaluate("IT.e.pp_level()") == 1, tag + " pi: + doubles")
        try:   # headless Firefox opens its audio device ~2 s late; the note waits for it
            page.wait_for_function("AUDIO.last === 'note:1'", timeout=6000)
        except Exception:
            pass
        check(page.evaluate("AUDIO.last") == "note:1" and page.evaluate("Math.round(IT.lastNote.f)") == 220,
              tag + " pi: doubling plays the next pentatonic note (A3)")
        page.locator("#minus").click()
        check(page.evaluate("IT.e.pp_level()") == 0, tag + " pi: − halves")
        # drag the slider to its end (a value past max is clamped by the browser)
        page.eval_on_selector("#level", "el => { el.value = '17'; el.dispatchEvent(new Event('input')); }")
        page.wait_for_timeout(100)
        check(page.locator("#rows tr").count() == 18, tag + " pi: table lists all 18 rows")
        if phone:
            check(page.evaluate("IT.e.pp_level()") == 5 and page.locator("#level").get_attribute("max") == "5",
                  tag + " pi: phone slider stops at level 5")
            check(page.locator("#sides").inner_text() == "192 sides", tag + " pi: phone max is 192 sides")
            page.locator("#plus").click()
            check(page.evaluate("IT.e.pp_level()") == 5, tag + " pi: phone + stays at 192")
            page.locator("#rows tr").nth(17).dispatch_event("click")
            check(page.evaluate("IT.e.pp_level()") == 5, tag + " pi: phone table row 17 stays at 192")
            check(page.locator("#capnote").is_visible(), tag + " pi: phone cap note shown")
        else:
            check(page.evaluate("IT.e.pp_level()") == 17, tag + " pi: slider to 17")
            check("786,432" in page.locator("#sides").inner_text(), tag + " pi: 786,432 sides")
            check(page.locator("#vin b").inner_text() == "3.141592653", tag + " pi: 10 agreed digits highlighted")
            check(not page.locator("#capnote").is_visible(), tag + " pi: no cap note on a wide screen")
        check(page.locator("#mag").count() == 0 and page.locator("#gap").count() == 0, tag + " pi: no magnifier or gap readout (v0.1 look)")
        page.wait_for_timeout(150)
        page.screenshot(path=os.path.join(SHOTS, f"pi-max-{browser_name}-{w}.png"), full_page=False)
        # whole-circle view (v0.1.3): drag does not move it, pinch zooms about the middle
        def centre_off():
            return page.evaluate("""() => { const e = IT.e, n = e.pp_trace(0); let x0 = 1e9, x1 = -1e9, y0 = 1e9, y1 = -1e9;
              for (let i = 1; i <= n; i++) for (const [xf, yf] of [[0, 1], [2, 3]]) { const x = e.pp_seg(i, xf), y = e.pp_seg(i, yf);
                x0 = Math.min(x0, x); x1 = Math.max(x1, x); y0 = Math.min(y0, y); y1 = Math.max(y1, y); }
              return Math.max(Math.abs((x0 + x1) / 2 - IT.w / 2), Math.abs((y0 + y1) / 2 - IT.h / 2)); }""")
        def drag():
            touch(page, "pointerdown", [[1, 100, 100]])
            for k in range(1, 6):
                touch(page, "pointermove", [[1, 100 + 8 * k, 100 + 5 * k]])
            touch(page, "pointerup", [[1, 140, 125]])
        def pinch():
            touch(page, "pointerdown", [[1, 120, 150], [2, 180, 150]])
            for k in range(1, 8):
                touch(page, "pointermove", [[1, 120 - 10 * k, 150 + 3 * k], [2, 180 + 10 * k, 150 + 3 * k]])
            touch(page, "pointerup", [[1, 50, 171], [2, 250, 171]])
        def double_tap():
            page.wait_for_timeout(400)
            for _ in range(2):
                touch(page, "pointerdown", [[3, 150, 150]])
                touch(page, "pointerup", [[3, 150, 150]])
        check(page.evaluate("IT.e.pp_centred()") == 1 and centre_off() <= 1.5, tag + " pi: whole circle starts centred")
        s0 = trace_sum(page)
        drag()
        check(trace_sum(page) == s0 and page.evaluate("IT.e.pp_centred()") == 1 and centre_off() <= 1.5,
              tag + " pi: whole circle stays centred after a drag")
        pinch()
        check(page.evaluate("IT.e.pp_zoom_step()") > 16 and page.evaluate("IT.e.pp_centred()") == 1 and centre_off() <= 1.5,
              tag + " pi: pinch zooms the whole circle about the centre")
        page.wait_for_timeout(150)
        page.screenshot(path=os.path.join(SHOTS, f"pi-whole-{browser_name}-{w}.png"), full_page=False)
        double_tap()
        check(page.evaluate("IT.e.pp_zoom_step()") == 0 and page.evaluate("IT.e.pp_centred()") == 1, tag + " pi: double tap: centred whole circle")
        # "Zoom to an edge": unchanged, free pan and pinch there
        page.locator("#edge").click()
        page.wait_for_timeout(150)
        check(page.evaluate("IT.e.pp_zoom_step()") > (100 if phone else 500) and page.evaluate("IT.counts[1] >= 1 && IT.e.pp_stride() === 1"),
              tag + " pi: zoom to edge shows real polygon edges")
        os.makedirs(SHOTS, exist_ok=True)
        page.screenshot(path=os.path.join(SHOTS, f"pi-edge-{browser_name}-{w}.png"), full_page=False)
        s0 = trace_sum(page)
        drag()
        check(trace_sum(page) != s0, tag + " pi: drag pans in edge view")
        z0 = page.evaluate("IT.e.pp_zoom_step()")
        pinch()
        check(page.evaluate("IT.e.pp_zoom_step()") > z0 + 16, tag + " pi: pinch zooms in edge view")
        double_tap()
        check(page.evaluate("IT.e.pp_zoom_step()") == 0 and page.evaluate("IT.e.pp_centred()") == 1 and centre_off() <= 1.5,
              tag + " pi: double tap returns to the centred whole circle")
        page.locator("#whole").click()
        page.locator("#level").fill("3")
        page.wait_for_timeout(150)
        page.screenshot(path=os.path.join(SHOTS, f"pi-{browser_name}-{w}.png"), full_page=False)
        data = report(page, tag + " pi", via_key=not phone)
        check(data["settings"].get("whole_view") is True and data["settings"].get("centred") is True, tag + " pi: report says whole view, centred")
        check(data["settings"].get("level") == 3, tag + " pi: report settings carry the level")
        au = data.get("audio", {})
        check(au.get("state") == "running" and au.get("unlocked") is True and au.get("sample_rate", 0) > 0
              and au.get("muted") is False, tag + " pi: report audio state " + json.dumps(au))
        page.locator(".flag[data-lang=fr]").click()
        check("côtés" in page.locator("#sides").inner_text(), tag + " pi: French labels")
        page.locator(".flag[data-lang=en-GB]").click()
        epicycles(page, tag, phone, browser_name, w)
        lissajous(page, tag, phone, browser_name, w)
        collatz(page, tag, phone, browser_name, w)
        mandelbrot(page, tag, phone, browser_name, w)
        riemann(page, tag, phone, browser_name, w)
        hopf(page, tag, phone, browser_name, w)
        check(not errors, tag + ": no console errors " + json.dumps(errors)[:300])
        ctx.close()

    # MIME labels and reduced motion (one viewport is enough)
    for label in ("wasm-a", "wasm-o"):
        ctx = browser.new_context(viewport={"width": 390, "height": 844})
        page = ctx.new_page()
        page.goto(base + f"/docs/pi/index.html?wasm=/{label}/it.wasm")
        page.wait_for_function("window.IT && IT.ready", timeout=15000)
        check(page.evaluate("IT.e.pp_sides(17)") == 786432, f"{browser_name}: wasm served as {label}")
        page.goto(base + f"/docs/epicycles/index.html?wasm=/{label}/it.wasm")
        page.wait_for_function("window.EP && EP.ready", timeout=15000)
        check(page.evaluate("EP.e.ep_circles()") == 401, f"{browser_name}: epicycles with wasm served as {label}")
        page.goto(base + f"/docs/lissajous/index.html?wasm=/{label}/it.wasm")
        page.wait_for_function("window.LI && LI.ready", timeout=15000)
        check(page.evaluate("LI.e.li_ratios()") == 6, f"{browser_name}: lissajous with wasm served as {label}")
        page.goto(base + f"/docs/collatz/index.html?wasm=/{label}/it.wasm")
        page.wait_for_function("window.CZ && CZ.ready", timeout=15000)
        check(page.evaluate("CZ.e.cz_steps()") == 111, f"{browser_name}: collatz with wasm served as {label}")
        page.goto(base + f"/docs/mandelbrot/index.html?wasm=/{label}/it.wasm")
        page.wait_for_function("window.MB && MB.ready", timeout=15000)
        check(page.evaluate("MB.e.md_iterations()") == 200, f"{browser_name}: mandelbrot with wasm served as {label}")
        page.goto(base + f"/docs/riemann/index.html?wasm=/{label}/it.wasm")
        page.wait_for_function("window.RS && RS.ready && RS.draws > 0", timeout=15000)
        check(page.evaluate("RS.e.rs_shapes()") == 4 and page.evaluate("RS.verts") > 1500, f"{browser_name}: riemann with wasm served as {label}")
        page.goto(base + f"/docs/hopf/index.html?wasm=/{label}/it.wasm")
        page.wait_for_function("window.HF && HF.ready && HF.draws > 0", timeout=15000)
        check(page.evaluate("HF.e.hf_count()") == 16 and page.evaluate("HF.verts") > 2500, f"{browser_name}: hopf with wasm served as {label}")
        ctx.close()
    ctx = browser.new_context(viewport={"width": 390, "height": 844}, reduced_motion="reduce")
    page = ctx.new_page()
    page.goto(base + "/docs/pi/index.html")
    page.wait_for_function("window.IT && IT.ready", timeout=15000)
    check(page.evaluate("matchMedia('(prefers-reduced-motion: reduce)').matches"), f"{browser_name}: reduced motion respected")
    page.goto(base + "/docs/epicycles/index.html")
    page.wait_for_function("window.EP && EP.ready", timeout=15000)
    check(page.evaluate("EP.playing") is False and page.evaluate("EP.trace.length") >= 400, f"{browser_name}: epicycles start paused under reduced motion, whole drawing shown")
    page.goto(base + "/docs/lissajous/index.html")
    page.wait_for_function("window.LI && LI.ready", timeout=15000)
    check(page.evaluate("LI.playing") is False and page.evaluate("LI.trace.length") >= 1600, f"{browser_name}: lissajous starts paused under reduced motion, whole curve shown")
    page.goto(base + "/docs/collatz/index.html")
    page.wait_for_function("window.CZ && CZ.ready", timeout=15000)
    check(page.evaluate("CZ.playing") is False and page.evaluate("CZ.shown === total()"), f"{browser_name}: collatz does not play under reduced motion, whole path shown")
    page.goto(base + "/docs/mandelbrot/index.html")
    page.wait_for_function("window.MB && MB.ready && MB.done", timeout=30000)
    page.evaluate("pick(MB.e.md_width() / 2, MB.e.md_height() / 2)")
    check(page.evaluate("MB.shownPts === MB.e.md_orbit_len()"), f"{browser_name}: mandelbrot shows the whole orbit at once under reduced motion")
    page.goto(base + "/docs/riemann/index.html")
    page.wait_for_function("window.RS && RS.ready", timeout=15000)
    page.locator("[data-map='1']").click()
    check(page.evaluate("!RS.anim && RS.e.rs_t() === 10000"), f"{browser_name}: riemann maps jump to the end under reduced motion")
    page.locator("#play").click()
    check(page.evaluate("!RS.anim && RS.e.rs_t() === 0"), f"{browser_name}: riemann Play jumps back to the start under reduced motion")
    page.locator("#play").click()
    page.wait_for_timeout(1500)
    check(page.evaluate("!RS.anim && RS.e.rs_t() === 10000"), f"{browser_name}: riemann: no automatic loop under reduced motion")
    page.locator("#toinf").click()
    check(page.evaluate("!RS.slideAnim && RS.e.rs_point(12) === -1"), f"{browser_name}: riemann sends the point to ∞ at once under reduced motion")
    page.goto(base + "/docs/hopf/index.html")
    page.wait_for_function("window.HF && HF.ready", timeout=15000)
    page.locator("#play").click()
    check(page.evaluate("!HF.anim && HF.e.hf_t() === 10000"), f"{browser_name}: hopf flow jumps to the end under reduced motion")
    page.locator("#play").click()
    check(page.evaluate("!HF.anim && HF.e.hf_t() === 0"), f"{browser_name}: hopf Play jumps back to the start under reduced motion")
    page.wait_for_timeout(1200)
    check(page.evaluate("!HF.anim && HF.e.hf_t() === 0"), f"{browser_name}: hopf: no automatic loop under reduced motion")
    ctx.close()
    browser.close()


def main():
    handler = functools.partial(Handler, directory=ROOT)
    server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    base = f"http://127.0.0.1:{server.server_address[1]}"
    with sync_playwright() as pw:
        for b in BROWSERS:
            run(pw, b, base)
    server.shutdown()
    print(f"web smoke: {CHECKS[0] - len(FAILS)} of {CHECKS[0]} checks passed ({' '.join(BROWSERS)}; "
          f"{' '.join(f'{w}x{h}' for w, h in VIEWPORTS)}); screenshots in {SHOTS}")
    sys.exit(1 if FAILS else 0)


if __name__ == "__main__":
    main()
