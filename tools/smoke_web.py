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
slider change the level, a one-finger drag pans, a two-finger pinch zooms,
a double tap resets, "Zoom to an edge" at 786,432 sides shows real edges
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
        # audio: a tap anywhere resumes the AudioContext (iPhone rule)
        page.locator("p.lead").click()
        try:
            page.wait_for_function("window.AUDIO && AUDIO.ctx && AUDIO.ctx.state === 'running'", timeout=5000)
            running = True
        except Exception:
            running = False
        check(running, tag + " hub: AudioContext running after a tap (" + str(page.evaluate("AUDIO.ctx && AUDIO.ctx.state")) + ")")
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
        page.locator("#level").fill("17")
        page.wait_for_timeout(100)
        check(page.evaluate("IT.e.pp_level()") == 17, tag + " pi: slider to 17")
        check("786,432" in page.locator("#sides").inner_text(), tag + " pi: 786,432 sides")
        check(page.locator("#vin b").inner_text() == "3.141592653", tag + " pi: 10 agreed digits highlighted")
        # magnifier: visible, three distinct curves at 786,432 sides
        page.wait_for_timeout(150)
        box = page.locator("#mag").bounding_box()
        mag = page.evaluate("IT.mag")
        mx = mag["meanX"]
        check(box and box["width"] >= 100 and box["height"] >= 100, tag + " pi: magnifier visible " + str(box))
        check(min(mag["counts"]) >= 1 and mx[1] + 8 < mx[0] < mx[2] - 8,
              tag + " pi: magnifier shows inside < circle < outside apart " + json.dumps(mag))
        check("×4.000" in page.locator("#gap").inner_text(), tag + " pi: gap readout shrinks ×4.000")
        page.screenshot(path=os.path.join(SHOTS, f"pi-mag-{browser_name}-{w}.png"), full_page=False)
        # one-finger drag pans
        s0 = trace_sum(page)
        touch(page, "pointerdown", [[1, 100, 100]])
        for k in range(1, 6):
            touch(page, "pointermove", [[1, 100 + 8 * k, 100 + 5 * k]])
        touch(page, "pointerup", [[1, 140, 125]])
        check(trace_sum(page) != s0, tag + " pi: drag pans")
        # two-finger pinch zooms
        z0 = page.evaluate("IT.e.pp_zoom_step()")
        touch(page, "pointerdown", [[1, 120, 150], [2, 180, 150]])
        for k in range(1, 8):
            touch(page, "pointermove", [[1, 120 - 10 * k, 150], [2, 180 + 10 * k, 150]])
        touch(page, "pointerup", [[1, 50, 150], [2, 250, 150]])
        check(page.evaluate("IT.e.pp_zoom_step()") > z0 + 16, tag + " pi: pinch zooms in")
        # double tap resets
        page.wait_for_timeout(400)
        for _ in range(2):
            touch(page, "pointerdown", [[3, 150, 150]])
            touch(page, "pointerup", [[3, 150, 150]])
        check(page.evaluate("IT.e.pp_zoom_step()") == 0, tag + " pi: double tap resets")
        page.locator("#edge").click()
        page.wait_for_timeout(150)
        check(page.evaluate("IT.e.pp_zoom_step()") > 500 and page.evaluate("IT.counts[1] >= 1 && IT.e.pp_stride() === 1"),
              tag + " pi: zoom to edge shows real 786,432-gon edges")
        os.makedirs(SHOTS, exist_ok=True)
        page.screenshot(path=os.path.join(SHOTS, f"pi-edge-{browser_name}-{w}.png"), full_page=False)
        page.locator("#whole").click()
        page.locator("#level").fill("3")
        page.wait_for_timeout(150)
        page.screenshot(path=os.path.join(SHOTS, f"pi-{browser_name}-{w}.png"), full_page=False)
        data = report(page, tag + " pi", via_key=not phone)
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
