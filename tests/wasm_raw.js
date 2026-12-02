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
  e.ep_set_size(390, 520);
  for (let curve = 0; curve < e.ep_curves(); curve++) {
    e.ep_set_curve(curve);
    let s = `epi curve ${curve} err`;
    for (const k of [1, 3, 10, 30, 100, 401]) s += ` ${k}:${e.ep_error(k, 0)}e${e.ep_error(k, 1)}`;
    out.push(s);
    for (const k of [1, 25, 401]) {
      e.ep_set_k(k);
      for (const tq of [0, 123457, 500000, 876543]) {
        const n = e.ep_frame(tq);
        let sum = 0n;
        for (let i = 0; i <= n; i++) for (let f = 0; f < 3; f++) sum += BigInt(e.ep_chain(i, f)) * BigInt(i + f + 1);
        out.push(`epi chain curve ${curve} k ${k} t ${tq} tip ${e.ep_chain(n, 0)} ${e.ep_chain(n, 1)} ratio ${e.ep_tip_ratio_milli()} tone ${e.ep_tone_mhz()} sum ${sum}`);
      }
    }
    let sum = 0n;
    for (let i = 0; i < e.ep_circles(); i++) sum += BigInt(e.ep_target(i, 0)) * BigInt(i + 1) + BigInt(e.ep_target(i, 1)) * BigInt(i + 2);
    out.push(`epi target curve ${curve} sum ${sum}`);
  }
  e.ep_set_curve(0);
  e.ep_set_k(e.ep_circles());
  e.li_set_size(390, 520);
  for (let r = 0; r < e.li_ratios(); r++) {
    e.li_set_ratio(r);
    for (const d of [0, -37, 100]) {
      e.li_set_detune(d);
      for (const ph of [0, 45, 90, 180]) {
        e.li_set_phase(ph);
        let sum = 0n;
        for (let i = 0; i <= 400; i++) sum += BigInt(e.li_point(i * 1234567, 0)) * BigInt(i + 1) + BigInt(e.li_point(i * 1234567, 1)) * BigInt(i + 2);
        out.push(`lis ratio ${r} detune ${d} phase ${ph} start ${e.li_point(0, 0)} ${e.li_point(0, 1)} returns ${e.li_returns(1999999999)} tones ${e.li_tone_mhz(0)} ${e.li_tone_mhz(1)} sum ${sum}`);
      }
    }
  }
  e.li_set_ratio(2); e.li_set_detune(0); e.li_set_phase(90);
  const starts = [[0, 0, 1], [0, 0, 2], [0, 0, 27], [0, 0, 97], [0, 0, 871], [0, 0, 837799],
    [0, 63, 728127], [0, 1410, 123943], [0, 8528, 817511], [0, 12327, 829503],
    [7, 887663, 552367], [942, 488749, 153153], [999, 999999, 999999],
    [1000, 0, 0], [0, 0, 0], [0, 0, 1000000]];
  for (const [p2, p1, p0] of starts) {
    const ok = e.cz_set_start(p2, p1, p0);
    let sum = 0n;
    for (let i = 0; i <= e.cz_steps(); i++)
      sum += BigInt(e.cz_value(i, 0)) * BigInt(i + 1) + BigInt(e.cz_value(i, 1)) * BigInt(i + 2) + BigInt(e.cz_value(i, 2)) * BigInt(i + 3);
    out.push(`cz start ${p2} ${p1} ${p0} set ${ok} now ${e.cz_start(2)} ${e.cz_start(1)} ${e.cz_start(0)} result ${e.cz_result()} steps ${e.cz_steps()}` +
      ` peak ${e.cz_peak(2)} ${e.cz_peak(1)} ${e.cz_peak(0)} at ${e.cz_peak_step()} digits ${e.cz_digits()}` +
      ` record ${e.cz_record_start(2)} ${e.cz_record_start(1)} ${e.cz_record_start(0)} ${e.cz_record_steps()} is ${e.cz_is_record()} sum ${sum}`);
  }
  {
    let ss = 0n, ns = 0n;
    for (let n = 0; n <= 10000; n++) { ss += BigInt(e.cz_steps32(n)) * BigInt(n + 1); ns += BigInt(e.cz_next32(n)) * BigInt(n + 1); }
    out.push(`cz small steps ${ss} next ${ns} edge ${e.cz_next32(715827882)} ${e.cz_next32(715827883)} ${e.cz_next32(2147483647)} ${e.cz_steps32(2147483647)}`);
  }
  e.cz_set_start(0, 0, 27);
  e.md_set_size(64, 48);
  for (let view = 0; view <= 5; view++) {
    if (view === 0) e.md_home();
    else if (view <= 3) e.md_preset(view - 1);
    else if (view === 4) { e.md_preset(2); e.md_zoom_at(16 * 40, 16 * 20, 160); e.md_zoom_at(16 * 30, 16 * 25, 160); }
    else { e.md_home(); e.md_pan(-337, 211); e.md_zoom_at(16 * 10, 16 * 7, 37); }
    const iters = e.md_begin();
    let count = 0, sum = 0n;
    for (const step of [8, 4, 2, 1]) count += e.md_render(0, 48, step, step === 8 ? 0 : 1);
    for (let i = 0; i < 64 * 48; i++) sum += BigInt(e.md_pixel(i)) * BigInt(i + 1);
    e.md_pick(16 * 21 + 5, 16 * 17 + 3);
    let osum = 0n;
    for (let i = 0; i < e.md_orbit_len(); i++) osum += BigInt(e.md_orbit_point(i, 0)) * BigInt(i + 1) + BigInt(e.md_orbit_point(i, 1)) * BigInt(i + 2) + BigInt(e.md_orbit_note(i));
    const c = (w) => `${e.md_coord(w, 3)}:${e.md_coord(w, 2)}.${e.md_coord(w, 1)}.${e.md_coord(w, 0)}`;
    out.push(`md view ${view} zoom ${e.md_zoom()} iters ${iters} pixels ${count} sum ${sum} centre ${c(0)} ${c(1)} pixel ${e.md_pixel_size(0)}e${e.md_pixel_size(1)}` +
      ` preview ${e.md_preview(0)} ${e.md_preview(1)} ${e.md_preview(2)} pick ${c(2)} orbit ${e.md_orbit_len()} esc ${e.md_orbit_escaped()} period ${e.md_period()} osum ${osum}`);
  }
  e.jl_set_size(48, 48);
  {
    let sum = 0n;
    e.jl_begin();
    for (const step of [8, 4, 2, 1]) e.jl_render(0, 48, step, step === 8 ? 0 : 1);
    for (let i = 0; i < 48 * 48; i++) sum += BigInt(e.jl_pixel(i)) * BigInt(i + 1);
    out.push(`jl last pick sum ${sum}`);
  }
  e.md_home(); e.md_set_size(390, 390);
  e.rs_set_size(360, 300);
  e.rs_set_mobius(150, -50, 20, 100, -30, 40, 100, 0);
  const M = 1000000007n, mod = (a) => ((a % M) + M) % M;   // Ada's mod: never negative
  for (let line = 0; line <= 63; line++) {
    if (line < 60) {
      e.rs_set_shape(Math.floor(line / 15)); e.rs_set_map(Math.floor(line / 3) % 5);
      e.rs_set_t([0, 4321, 10000][line % 3]); e.rs_pick_abs(1234 + 977 * line);
    } else {
      e.rs_preset(line - 60); e.rs_set_t(6789); e.rs_rotate(1234 * (line - 59), -567); e.rs_zoom_at(16 * 100, 16 * 80, 5 * (line - 58));
    }
    const n = e.rs_frame();
    let sum = 0n, point = 0n;
    for (let i = 0; i < n; i++)
      sum += BigInt(e.rs_vertex(i, 0)) * BigInt(i % 977 + 1) + BigInt(e.rs_vertex(i, 1)) * BigInt(i % 991 + 2) + BigInt(e.rs_vertex(i, 2));
    for (let f = 0; f <= 14; f++) point = mod(point * 7n) + BigInt(e.rs_point(f));
    for (let w = 0; w <= 3; w++) for (let f = 0; f <= 3; f++) point = mod(point * 7n) + BigInt(e.rs_marker(w, f));
    out.push(`rs ${line} shape ${e.rs_shape()} map ${e.rs_map()} steps ${e.rs_steps()} t ${e.rs_t()} verts ${n} sum ${sum}` +
      ` point ${e.rs_point(1)} ${e.rs_point(2)}e${e.rs_point(3)} h ${e.rs_point(4)} pole ${e.rs_point(5)} note ${e.rs_point(10)} check ${point}`);
  }
  e.rs_home(); e.rs_rotate(-4321, 1111); e.rs_set_map(4); e.rs_set_t(5555);
  {
    let kinds = 0n;
    for (let y = 0; y <= 14; y++) for (let x = 0; x <= 17; x++) {
      kinds = mod(kinds * 3n) + BigInt(e.rs_pick(16 * 20 * x + 7, 16 * 20 * y + 3));
      kinds = mod(kinds * 11n) + BigInt(e.rs_point(13)) + 3n * BigInt(e.rs_point(14)) + 5n * BigInt(e.rs_point(11));
    }
    out.push(`rs picks ${kinds} view ${e.rs_view(0)} ${e.rs_view(1)} ${e.rs_view(7)}`);
  }
  e.rs_set_map(0); e.rs_set_shape(0); e.rs_pick_clear(); e.rs_home();
  e.hf_set_size(360, 300); e.hf_base_size(150);
  const frameSum = (n, v) => { let s = 0n; for (let i = 0; i < n; i++) s += BigInt(v(i, 0)) * BigInt(i % 977 + 1) + BigInt(v(i, 1)) * BigInt(i % 991 + 2) + BigInt(v(i, 2)); return s; };
  const hfLinks = () => `lk ${e.hf_linking()} links ${e.hf_all_links(0)} ${e.hf_all_links(1)} ${e.hf_all_links(2)}`;
  for (let line = 0; line <= 44; line++) {
    e.hf_preset(Math.floor(line / 9)); e.hf_set_turn([0, 45, 170][Math.floor(line / 3) % 3]); e.hf_set_t([0, 3333, 10000][line % 3]);
    const n = e.hf_frame(), sum = frameSum(n, e.hf_vertex);
    const nb = e.hf_base_frame(), bsum = frameSum(nb, e.hf_base_vertex);
    let point = 0n;
    for (let i = 0; i < e.hf_count(); i++) for (let f = 0; f <= 10; f++) point = mod(point * 7n) + BigInt(e.hf_point(i, f));
    out.push(`hf ${line} preset ${e.hf_last_preset()} rings ${e.hf_count()} turn ${e.hf_turn()} t ${e.hf_t()} verts ${n} sum ${sum}` +
      ` base ${nb} ${bsum} points ${point} ${hfLinks()}`);
  }
  e.hf_set_turn(0); e.hf_set_t(0); e.hf_clear(); e.hf_base_rotate(-1234, 2345);
  {
    let taps = 0n;
    for (let y = 0; y <= 9; y++) for (let x = 0; x <= 9; x++) taps = mod(taps * 3n) + BigInt(e.hf_add(16 * 15 * x + 11, 16 * 15 * y + 5) + 2);
    e.hf_set_turn(77);
    for (let i = 0; i < e.hf_count(); i++) for (let f = 0; f <= 10; f++) taps = mod(taps * 7n) + BigInt(e.hf_point(i, f));
    e.hf_move(3, 16 * 70, 16 * 40); e.hf_set_pair(3, 9);
    out.push(`hf taps ${e.hf_count()} ${taps} hit ${e.hf_hit(16 * 70, 16 * 40, 64)} ${hfLinks()}`);
  }
  e.hf_rotate(4321, -1111); e.hf_zoom_at(16 * 100, 16 * 80, 23); e.hf_pan(-333, 444);
  {
    const n = e.hf_frame();
    out.push(`hf view ${e.hf_view(0)} ${e.hf_view(1)} ${e.hf_view(2)} ${e.hf_view(5)} ${e.hf_view(6)} ${e.hf_view(7)} verts ${n} sum ${frameSum(n, e.hf_vertex)}`);
  }
  e.hf_set_turn(0); e.hf_home(); e.hf_set_size(390, 390); e.hf_base_size(160); e.hf_preset(0);
  process.stdout.write(out.join("\n") + "\n");
});
