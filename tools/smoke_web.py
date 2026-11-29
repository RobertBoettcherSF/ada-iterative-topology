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
        check("Öffnen" in page.locator("a.go").inner_text(), tag + " hub: German labels")
        page.wait_for_timeout(100)
        check(page.evaluate("AUDIO.last") == "chime:de", tag + " hub: flag plays the German chime")
        page.locator(".flag[data-lang=en-GB]").click()
        report(page, tag + " hub", via_key=not phone)
        page.wait_for_timeout(2500)     # blob URL revoked after 800 ms; Firefox logs an error if we leave before
        page.locator("a.go").click()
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
        check(not errors, tag + ": no console errors " + json.dumps(errors)[:300])
        ctx.close()

    # MIME labels and reduced motion (one viewport is enough)
    for label in ("wasm-a", "wasm-o"):
        ctx = browser.new_context(viewport={"width": 390, "height": 844})
        page = ctx.new_page()
        page.goto(base + f"/docs/pi/index.html?wasm=/{label}/it.wasm")
        page.wait_for_function("window.IT && IT.ready", timeout=15000)
        check(page.evaluate("IT.e.pp_sides(17)") == 786432, f"{browser_name}: wasm served as {label}")
        ctx.close()
    ctx = browser.new_context(viewport={"width": 390, "height": 844}, reduced_motion="reduce")
    page = ctx.new_page()
    page.goto(base + "/docs/pi/index.html")
    page.wait_for_function("window.IT && IT.ready", timeout=15000)
    check(page.evaluate("matchMedia('(prefers-reduced-motion: reduce)').matches"), f"{browser_name}: reduced motion respected")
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
