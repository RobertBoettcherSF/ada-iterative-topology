#!/usr/bin/env python3
"""Inline the wasm (base64) and the stamp into a page template.
usage: embed.py <file.wasm | -> web/template.html docs/out.html "<stamp>"
With "-" the template has no wasm placeholder (the hub page).
"""
import base64
import sys

wasm, template, out, stamp = sys.argv[1:5]
page = open(template, encoding="utf-8").read()
# Shared shell pieces: /*@file*/ or <!--@file--> is replaced by web/file.
import os, re
web = os.path.dirname(os.path.abspath(template))
page = re.sub(r"/\*@([\w.-]+)\*/|<!--@([\w.-]+)-->",
              lambda m: open(os.path.join(web, m.group(1) or m.group(2)), encoding="utf-8").read(), page)
# Link to the hub: "./" from docs/index.html, "../" from docs/pi/index.html.
depth = os.path.normpath(out).replace(os.sep, "/").split("docs/", 1)[-1].count("/")
page = page.replace("__HOME__", "../" * depth or "./")
needles = ["__STAMP__"] + ([] if wasm == "-" else ["__WASM_BASE64__"])
for needle in needles:
    if needle not in page:
        sys.exit(template + " has no " + needle + " placeholder")
page = page.replace("__STAMP__", stamp)
if wasm != "-":
    b64 = base64.b64encode(open(wasm, "rb").read()).decode("ascii")
    page = page.replace("__WASM_BASE64__", b64)
open(out, "w", encoding="utf-8").write(page)
print(f"wrote {out} ({len(page)} bytes)")
