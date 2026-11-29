// Same report as `bin/it raw`, from the WebAssembly build (determinism test).
// usage: node tests/wasm_raw.js obj/wasm/it.wasm
"use strict";
const fs = require("fs");
const bytes = fs.readFileSync(process.argv[2]);
const env = { __gnat_put_exception() { throw new Error("Ada exception in wasm"); } };
WebAssembly.instantiate(bytes, { env }).then(({ instance }) => {
  const e = instance.exports;
  e.it_init();
  const out = [];
  for (let k = 0; k < e.pp_levels(); k++) {
    let s = `row ${k} sides ${e.pp_sides(k)} agreed ${e.pp_agreed(k)}`;
    for (let w = 0; w < 2; w++) for (let c = 0; c < 4; c++) s += " " + e.pp_chunk(k, w, c);
    s += ` note ${e.pp_note_mhz(k)} beat ${e.pp_beat_mhz(k)}`;
    out.push(s);
  }
  const trace = (name) => {
    for (let shape = 0; shape < 3; shape++) {
      const n = e.pp_trace(shape);
      let sum = 0n;
      for (let i = 1; i <= n; i++)
        for (let f = 0; f < 4; f++) sum += BigInt(e.pp_seg(i, f)) * BigInt(i + f);
      out.push(`trace ${name} shape ${shape} count ${n} level ${e.pp_trace_level()} stride ${e.pp_stride()} err ${e.pp_error_mpx()} sum ${sum}`);
    }
  };
  const extra = (name) => {
    let s = `extra ${name} mark ${e.pp_mark(0)} ${e.pp_mark(1)} ${e.pp_mark(2)} ratio ${e.pp_gap_ratio_milli()} drone ${e.pp_drone_mhz()} magzoom ${e.pm_zoom_step()} gap`;
    for (let w = 0; w < 4; w++) s += ` ${e.pp_gap(w, 0)}e${e.pp_gap(w, 1)}`;
    for (let shape = 0; shape < 3; shape++) {
      const n = e.pm_trace(shape);
      let sum = 0n;
      for (let i = 1; i <= n; i++) for (let f = 0; f < 4; f++) sum += BigInt(e.pp_seg(i, f)) * BigInt(i + f);
      s += ` mag${shape} ${n} ${sum}`;
    }
    out.push(s);
  };
  for (const k of [0, 3, 9, 17]) {
    e.pp_set_size(390, 700);
    e.pp_set_level(k);
    e.pp_reset();
    trace(`level${k}-whole`);
    e.pm_set_size(150, 150);
    extra(`level${k}`);
    e.pp_zoom_edge();
    trace(`level${k}-edge zoom ${e.pp_zoom_step()}`);
    e.pp_pan(37, -11);
    e.pp_zoom(100, 600, -23);
    trace(`level${k}-moved zoom ${e.pp_zoom_step()}`);
  }
  process.stdout.write(out.join("\n") + "\n");
});
