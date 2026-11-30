# Web-safe Ada subset: checklist for the core

Template from `ada-bot-brain` (`PRACTICES.md`, "Web-safe Ada subset"), ticked for
ada-iterative-topology at **v0.5.1**. The core is everything in `src/core/`. The native runner
(`src/cli/`) and the tests are not bound by this list.

- [x] No tasking
- [x] No heap, allocators, or unbounded containers (fixed arrays: the pi table has 18 rows, a
      trace holds at most 4,096 segments; the Mandelbrot and Julia buffers are fixed arrays of
      2,000,000 and 1,000,000 counts in `Host_API`)
- [x] No exception handlers (none written; the runtime's `__gnat_put_exception` hook is the only
      wasm import, supplied by the page, and `build.sh` fails if anything else is imported)
- [x] No `Text_IO` or other OS/file units
- [x] Fixed-size arrays and records only
- [x] No access types, and no `Unchecked_Conversion` (the buffer addresses for the page come from
      `System.Storage_Elements.To_Integer`)
- [x] Contracts and ranged subtypes on quantities (`Level`, `Side_Count`, `Geo_Level`,
      `Vertex_Index`, `Zoom_Step`, `Pixels`, `Screen_Coord`, `Mantissa_3`, `Shrink`, `Millihertz`; `Pre`/`Post` on `Sqrt`, `Floor`,
      `Build` (every row brackets pi, bounds tighten), `Make_Angles`, `Vertex`, `Nearest_Index`,
      `Pan`, `Zoom_At`, `Zoom_Centred`, `Zoom_To_Edge`, `Sin_Cos`, the `Epicycles` functions
      (`Transform`: radii sorted; `Curve_Point`, `Sample`: inside the unit square; `Make_Twiddles`),
      the `Lissajous` functions (`Gcd` is the greatest common divisor, `Point_At` stays in the box,
      `Closing_Loops`, `Returns`, `Tone_Millihertz`), the `Collatz` functions (`Next` needs
      `Can_Step`, so 3n + 1 never wraps; `Trace` ends at 1 or reports `Overflow`; `Digits_Of`,
      `Record_Below`), the `Mandelbrot` functions (`Escape`, `Mandel`: the main bulbs are inside;
      `Orbit` states the recurrence; `Find_Cycle`, `Pow2`, `Note_Millihertz`), `Trace`, `Edge_Gap`, `To_Scientific` and the `Pi_Sound`
      note, beat and drone functions)
- [x] Functions have no side effects; state is passed in. The one owner of state is `Host_API`
      (angle table, pi table, main and magnifier views, last trace, the Mandelbrot view, pick and
      buffers) behind the integer interface; WebAssembly has no
      elaboration, so `it_init` fills it.
- [x] Native and wasm results must match: Robert chose IEEE binary64 (2026-11-29) instead of
      fixed point, using only `+ - * /`, our own Newton square root and our own `Floor`; no
      `Math.random` or wall clock in the maths. `tests/determinism.sh` compares the native
      (`-gnata`) and wasm (`-gnatp`) output digit for digit (210 lines at v0.5: item 1 table and
      views, item 2's errors and circle chains, item 3's pen for every ratio, phase and detune,
      item 4's paths, peaks and records for chosen starts and the small-start chart, item 5's
      pixel checksums of six views rendered in passes, orbits and a Julia checksum).
- [x] English identifiers

Wasm maths pitfalls from the brain: no `Elementary_Functions` (sine and cosine are ours since v0.2), no `Float'Floor`, and
`Integer (Float)` rounds (our `Floor` corrects it). A non-static `**` on 64-bit integers needs a
runtime unit AdaWebPack lacks; the core uses `2 ** L` (compiled to shifts) and case tables instead.

SPARK-ready (Robert, 2026-11-29): `SPARK_Mode` stays off for now; no access types, exceptions or
hidden state in the core, so adding it later is a matter of `Global`/`Depends` and loop
invariants (D-001, D-008).

Checked by: `rg -n -i 'access|text_io|exception|task|new |unchecked' src/core` (only comments
match), and a warning-free build with `-gnat2022 -gnata -gnatwa` (tests add `-gnatwe`) on
GNAT 12.3 and GNAT 14.2.
