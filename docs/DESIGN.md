# ada-iterative-topology — design 0.7.1

Status: item 1 landed as v0.1 … v0.1.3, item 2 as v0.2 and v0.2.1, item 3 as v0.3 and v0.3.1, item 4 as v0.4, item 5 as v0.5 and v0.5.1, item 6 as v0.6 and v0.6.1, item 7 as v0.7 and v0.7.1 (2026-11-29 … 12-03, Europe/Berlin). Later sections are plans, refined at
each item's own plan and Go.

## 1. Purpose and audience

A public teaching site that walks through the mathematical arc of the Manim video
*The Point at Infinity*, one step per page. A casual visitor gets one plain opening and something
to move with a finger; formulas and engineering notes sit in a collapsed fold. Robert tests on an
iPhone 13 (Safari) and in mobile Chrome, so every page is mobile first: 320 px and up, drag,
pinch, double tap, buttons at least 44 px.

All mathematics runs in Plain Ada with contracts, compiled to WebAssembly (AdaWebPack).
JavaScript only draws what Ada computes and runs the page shell (D-014).

## 2. The arc (from the video) and sources

The video's sequence, as Robert summarised it, gives the eight steps. Background reading came to
Robert as Wikipedia references (suggested by Gemini); we cite them and paraphrase, never copy:

| Step | Idea | Wikipedia |
| --- | --- | --- |
| 1 | Archimedes squeezes π between polygons of 6 · 2^k sides (to 786,432) | [Approximations of π](https://en.wikipedia.org/wiki/Approximations_of_pi), [Method of exhaustion](https://en.wikipedia.org/wiki/Method_of_exhaustion) |
| 2 | 401 circles on circles (Fourier epicycles) draw the infinity sign | [Fourier series](https://en.wikipedia.org/wiki/Fourier_series), [Epicycle](https://en.wikipedia.org/wiki/Deferent_and_epicycle) |
| 3 | Lissajous curves close for a whole-number ratio; detuned, never | [Lissajous curve](https://en.wikipedia.org/wiki/Lissajous_curve) |
| 4 | Collatz: 27 peaks at 9,232, then 4 → 2 → 1; does every start halt? | [Collatz conjecture](https://en.wikipedia.org/wiki/Collatz_conjecture), [Halting problem](https://en.wikipedia.org/wiki/Halting_problem) |
| 5 | Mandelbrot escape time and zoom; orbits; Julia sets | [Mandelbrot set](https://en.wikipedia.org/wiki/Mandelbrot_set), [Julia set](https://en.wikipedia.org/wiki/Julia_set) |
| 6 | The plane wrapped onto a sphere; infinity becomes one point | [Stereographic projection](https://en.wikipedia.org/wiki/Stereographic_projection), [Riemann sphere](https://en.wikipedia.org/wiki/Riemann_sphere), [Projectively extended real line](https://en.wikipedia.org/wiki/Projectively_extended_real_line) |
| 7 | Hopf fibration: circles of S³ turned through 4D | [Hopf fibration](https://en.wikipedia.org/wiki/Hopf_fibration) |
| 8 | Physics toys: conformal diagrams, cyclic cosmology; double slit | [Penrose diagram](https://en.wikipedia.org/wiki/Penrose_diagram), [Conformal cyclic cosmology](https://en.wikipedia.org/wiki/Conformal_cyclic_cosmology) |

Credit: the video *The Point at Infinity* (made with Manim) for the sequence of ideas. No frames,
narration or source from it are used. Where a page states a historical or physical claim, it is
checked against the cited article first and marked as ours where it is our own model.

## 3. ada-bot-brain rules that apply

Every project: plan and Go per item (D-010), Plain Ada aim (D-014), D-022 SPARK level names,
D-023, D-024. Ada core: D-001 (web-safe subset, see `WEB_SAFE.md`), D-003, D-008, D-011, D-012,
D-015; native binary D-002; Ada/wasm D-004, D-006, D-016, D-027; every page D-005 (stamp and
`version.txt`), D-025 (en-GB, de, es, fr flags; sound toggle; reduced motion; Debug button) and
the light F9 report D-009 (not a game, D-026).

## 4. Numbers

- Host interface: integers only (D-004). Reals cross as pixels or as decimal digit groups.
- Exact things are integers: side counts, Collatz values (`Unsigned_64`), ratios, iteration
  counts, zoom steps (sixteenths of an octave).
- Geometry and analysis use IEEE binary64 (`Long_Float`) with only `+ - * /`, our own Newton
  square root and later our own sine/cosine/arctangent (AdaWebPack has no
  `Elementary_Functions`). These operations round identically natively and in WebAssembly;
  `tests/determinism.sh` proves it digit for digit at every item.
- Zoom depth ends where binary64 does (about 5·10⁻¹⁵ units per pixel); pages say so.

## 5. SPARK-readiness

Code is written SPARK-friendly from the start: no access types, no exceptions, no hidden state in
the core (only `Host_API` owns the page state behind the integer interface), contracts and ranged
subtypes everywhere. `SPARK_Mode` stays off and only smoke tests run until features freeze
(D-008, Robert 2026-11-29). Proof comes in item 9.

## 6. Pages and layout

- `docs/index.html`: the hub, one card per step, the reference list.
- `docs/<step>/index.html`: one self-contained page per step (Ada as base64 wasm inline), each with
  the same stamp and its own `version.txt`; step 1 is `docs/pi/`.
- GitHub Pages serves `main` `/docs`. Each deploy is two commits: sources, then built pages.
- Shared shell (`web/shell.*`): flags, sound, reduced motion, stamp, version banner from the raw
  origin, Debug button and F9 light report with a crash notice after reload.

## 7. Testing

- `make test`: version check, warning-free build (`-gnatwe`), smoke test calling every core unit
  with contracts on (D-027), static runtime check. CI runs it on GNAT 12.3 and 14.
- `tests/determinism.sh`: native vs wasm output identical.
- `tools/smoke_web.py`: Chromium, Firefox, WebKit at 390 × 844 and 320 × 640 (touch, DPR 3) and
  1280 × 800: console clean, stamp, no sideways scroll, 44 px buttons, drag/pinch/double tap,
  languages, sound, report download, wasm served as `application/wasm` and as
  `application/octet-stream`, reduced motion.

## 8. Items

1. Skeleton + Polygon_Pi + touch page (v0.1) — landed, see section 10.
2. Fourier epicycles — landed as v0.2, see section 10b.
3. Lissajous curves — landed as v0.3, see section 10c.
4. The Collatz loop — landed as v0.4, see section 10d.
5. The Mandelbrot set — landed as v0.5 and v0.5.1, see section 10e.
6. The Riemann sphere — landed as v0.6 and v0.6.1, see section 10f.
7. The Hopf fibration — landed as v0.7 and v0.7.1, see section 10g.
8. Physics toys (kept): Penrose/CCC conformal diagram; double slit with a delayed-choice toggle. v0.8.
9. Freeze, then SPARK Stone → Silver, `proof/gnatprove.out`, Robert-run pending until his FSF 15.0 run. v1.0.

## 9. Decided 2026-11-29 (Robert)

- Repo `RobertBoettcherSF/ada-iterative-topology`, public, MIT.
- One separate page per item; a hub at the site root links them.
- 64-bit floats with a native/wasm match test (not fixed point everywhere).
- Item 8 physics toys stay in.
- SPARK-ready code from the start, `SPARK_Mode` off, Plain Ada and smoke tests only for now.
- Mobile first: 320 px and up, drag, pinch, double tap, 44 px buttons.
- Go on item 1 as planned: "OK" (22:09 Berlin).

## 10. Item 1 as landed (v0.1, 2026-11-29)

**Kernel.** `Polygon_Pi.Build` starts from the hexagon (inside 3, outside 2√3) and doubles 17
times with the Borchardt–Pfaff form of Archimedes' rule, free of cancellation:
`Outer' = 2·Outer·Inner / (Outer + Inner)`, `Inner' = Sqrt (Outer'·Inner)`. Its postcondition
states that every row brackets π and that both bounds tighten. Agreed digits: the common leading
digits of `floor (bound · 10¹⁵)`, which are π's digits because π lies between the bounds.
Results: 96 sides give 3.14103 < π < 3.14271 (inside Archimedes' 3 10/71 and 3 1/7);
786,432 sides give 3.141592653581438 < π < 3.141592653606505, 10 agreed digits.

**Geometry without trigonometry.** Every central angle is 60°/2^L. `Make_Angles` builds cos and
sin for L = 0 .. 32 by half-angle square roots; `Vertex` composes at most 32 rotations from the
binary digits of the index; `Nearest_Index` finds the corner facing a direction by bisection with
cross products. `Polygon_View.Trace` draws only corners that can be on screen, clips segments
(Liang–Barsky) into integer pixels, and when more than 4,096 corners are visible draws every
k-th one and reports the bound on the error (under 0.001 px at full view of 786,432 sides). The
circle is drawn as the coarsest polygon whose sag is under ¼ px. "Zoom to an edge" brings the
inner edge, the circle and the outer corner of the 786,432-gon onto one phone screen
(zoom ≈ 2^36).

**Interface.** `Host_API`: `it_init`, `it_abi_version` (1), `it_version_major/minor`,
`pp_levels`, `pp_sides`, `pp_agreed`, `pp_chunk` (digit groups), `pp_set_size`, `pp_set_level`,
`pp_level`, `pp_pan`, `pp_zoom`, `pp_reset`, `pp_zoom_edge`, `pp_zoom_step`, `pp_trace`,
`pp_seg`, `pp_stride`, `pp_error_mpx`, `pp_trace_level`. Bad arguments return -1 or are ignored.

**Page** `docs/pi/`: canvas with drag, pinch, wheel and double tap; −/+ and a slider over the 18
levels; "Zoom to an edge", "Whole circle"; live bounds with the agreed digits highlighted; the
18-row table (tap a row); formulas fold; flags, Sound, Debug/F9 report, stamp.

**Native runner** `bin/it`: `--version`, `pi` (the table), `raw` (determinism report).

## 10a. v0.1.1 and v0.1.2 as landed (Go "OK" 23:39, 2026-11-29)

**Magnifier.** An inset (bottom right) stays on one edge (corner 0 to 1) and zooms itself so that
the edge span fills it at every level (`Zoom_To_Edge` on a second view, `pm_set_size`,
`pm_trace`, `pm_zoom_step`); a square on the main view marks the spot (`Edge_Mark`, `pp_mark`).
At 786,432 sides inside, circle and outside are 93.6 px apart in a 150 px inset (zoom step 583).

**Gap readout.** `Polygon_Pi.Edge_Gap` is the inside–outside distance at the edge midpoint,
s²/c of the half-angle, as a fraction of the radius (1.60e-11 at 786,432 sides), in screen px of
the main view and of the magnifier; `Real_Math.To_Scientific` hands it to the page as a 3-digit
mantissa and exponent (`pp_gap`). Each doubling shrinks it by ×4.000 (`pp_gap_ratio_milli`).

**Sound** (package `Pi_Sound`, integer millihertz). Each doubling plays the next pentatonic note
from G3 (196 Hz) to B6 (1,975.534 Hz, `pp_note_mhz`); two soft tones beat at 8 Hz × R^(1/8),
R = bracket width / hexagon's (0.417 Hz at 786,432 sides, `pp_beat_mhz`); dragging or zooming hums
a drone, 55 Hz plus a semitone per two octaves of zoom (`pp_drone_mhz`). Beating and drone are
off under reduced motion; all sound follows the Sound toggle.

**iPhone audio.** The AudioContext is made on the first activating gesture (touchend, click, key;
not pointerdown, which Firefox does not count) and resumed with a silent buffer; a one-time hint
says the ring/silent switch mutes web audio. Flags play a short chime per language. The F9
report adds `audio` (unlocked, muted, state, sample_rate, sounds played, last sound, drone).

**v0.1.2 (Go "OK" 00:15, 2026-11-30)** takes the page back to the v0.1 look: the magnifier inset,
the gap readout, the beating pair and the drone are gone from the page (their Ada stays, tested
natively and in the determinism report). Phones (< 600 px) stop the slider and + at 192 sides
(level 5); wider screens keep 786,432; the table lists all 18 rows everywhere. Each doubling plays
one short note (`pp_note_mhz`). A large "Tap for sound" button, inside the touchend/click itself,
sets `navigator.audioSession.type = "playback"` (Safari 16.4+, so the ring/silent switch does not
mute Web Audio), creates or resumes the AudioContext (`webkitAudioContext` fallback), plays a
440 Hz 0.3 s tone straight to the destination and plays a generated WAV through an `<audio>`
element (HTML media is "playback" on older iOS). The F9 report records the state before, right
after and 0.5 s after, the sample rate, the session type and whether `play()` resolved or the
error name. Notes set the session type right before they sound.

**v0.1.3 (Go "OK" 00:31, 2026-11-30).** Whole-circle view keeps the circle centred: a drag does
nothing there, and pinch, wheel and keys zoom about the middle (`Polygon_View.Zoom_Centred`, whose
postcondition keeps the centre; `pp_zoom_centred`, `pp_centred`; ABI 3). "Zoom to an edge" is
unchanged and allows free pan and pinch; double tap or "Whole circle" returns to the centred view.

**Interface.** ABI 2: adds `it_version_patch`, `pm_*`, `pp_mark`, `pp_gap`,
`pp_gap_ratio_milli`, `pp_note_mhz`, `pp_beat_mhz`, `pp_drone_mhz`.

## 10b. Item 2 as landed (v0.2, Go "OK" 00:42, 2026-11-30)

**Background.** A closed curve, read as a complex function of time, is a sum of turning circles:
its Fourier series (Wikipedia, [Fourier series](https://en.wikipedia.org/wiki/Fourier_series)),
the modern form of Ptolemy's circles on circles (Wikipedia,
[Deferent and epicycle](https://en.wikipedia.org/wiki/Deferent_and_epicycle)). Paraphrased.

**Kernel** (`Epicycles`, Pure, no heap). N = 401 samples per curve, so frequencies −200 … 200 give
exactly 401 circles. `Make_Twiddles` holds cos/sin of 2πm/401; `Transform` is the plain DFT
`c_f = (1/401) Σ z_n e^(−2πi f n/401)` with table angles (index f·n mod 401), then a stable
insertion sort by radius (ties: smaller |f|, then positive f); its postcondition says the radii do
not grow. `Partial` sums the first k circles at time t with `Sin_Cos`; `Sample_Tip` does the same
at t = n/401 with table angles; `Max_Error` is the largest distance to the samples. Curves:
lemniscate of Bernoulli (default), square, heart (x = 16 sin³t, y = 13 cos t − 5 cos 2t − 2 cos 3t −
cos 4t, scaled) and a five-pointed star, each inside the square −1 … 1.

**Sine and cosine** (`Real_Math.Sin_Cos`): reduction by π/2 in two parts (Cody–Waite with
fdlibm's constants), then fdlibm's kernel polynomials on [−π/4, π/4]; only + − × ÷ and `Floor`, so
native and WebAssembly agree to the bit. Checked: sin(π/6) = 0.5, sin(1000) to 1e-12,
sin² + cos² = 1 within 1e-15 on 2,001 angles.

**Results** (`bin/it epicycles`, largest error as a fraction of the half-size):

| curve | k = 1 | 3 | 10 | 30 | 100 | 401 |
| --- | --- | --- | --- | --- | --- | --- |
| infinity | 0.62 | 0.33 | 1.1e-2 | 1.7e-6 | 1.3e-15 | 1.3e-15 |
| square | 0.21 | 7.4e-2 | 2.2e-2 | 6.3e-3 | 1.1e-3 | 2.5e-15 |
| heart | 0.36 | 0.22 | 2.1e-15 | 2.1e-15 | 2.1e-15 | 2.1e-15 |
| star | 0.31 | 7.1e-2 | 2.3e-2 | 7.8e-3 | 2.2e-3 | 2.7e-15 |

The heart has only nine frequencies (−4 … 4), so ten circles draw it exactly.

**Interface** (ABI 4): `ep_curves`, `ep_set_curve`, `ep_curve`, `ep_circles`, `ep_set_k`, `ep_k`,
`ep_set_size`, `ep_zoom`, `ep_zoom_step`, `ep_frame` (time in millionths of a loop), `ep_chain`
(centres and radii in 1/16 px), `ep_target`, `ep_error` (mantissa, exponent), `ep_tip_ratio_milli`,
`ep_tone_mhz` (220 → 330 Hz with the tip's distance from the centre, since v0.2.1).

**Page** `docs/epicycles/` (v0.1 look): canvas with the circle chain, the orange drawing of the last
loop and the faint target; Infinity / Square / Heart / Star buttons; circles slider 1 … 401 with
− and +; Play/Pause and a speed slider (30 s to 3 s per loop); the error readout. The drawing stays
centred: pinch, wheel and keys zoom about the middle, double tap fits. Paused (or under reduced
motion, where it starts paused) it shows the whole loop. Sound only after "Tap for sound" (the
v0.1.2 unlock): a soft sine follows the tip, a short click marks each closed loop. Phones keep all
401 circles: with Chromium's CPU slowed 6×, a frame of 401 circles costs 0.07 ms in Ada and the
page held 44–58 fps, so the planned cap (~101) was not needed (`PHONE_MAX` in the page is the
one-line switch if a real phone proves sluggish).

**v0.2.1 (Go "OK" 11:07, 2026-11-30).** After Robert's iPhone test: the tone is much quieter
(peak gain 0.008, was 0.035), a sine that fades in over 0.8 s and glides with a 0.6 s time
constant over a narrow fifth (220 → 330 Hz, was 196 → 588 Hz); the loop click is a soft 35 ms sine
tick (gain 0.01, was a square click at 0.04). Circles are drawn 1.4 px wide and brighter, the arm
from the centre to the pen 2 px and near-white, both 1.5× on phones and never under 2 device
pixels; circles down to ¼ px radius are shown; the pen has a bright dot (white core, orange ring).

## 10c. Item 3 as landed (v0.3, Go "OK" 11:42, 2026-11-30)

**Background.** A point moving along two perpendicular sine waves draws a Lissajous curve; a
whole-number frequency ratio closes it, an irrational one never does (Wikipedia,
[Lissajous curve](https://en.wikipedia.org/wiki/Lissajous_curve)). Paraphrased.

**Kernel** (`Lissajous`, Pure, no heap). `Point_At` gives x = sin (a′t + δ), y = sin (b t) with
a′ = a + detune/1000 (detune −100 … 100), δ in whole degrees 0 … 360 (v0.3.1; 0 … 180 at v0.3) and t = 2π · Tq / 10⁶ (Tq:
millionths of a turn, up to 2,000 turns); its postcondition keeps the pen in the box. Ratios: 1:1,
1:2, 2:3, 3:4, 3:5, 5:4, all coprime (`Gcd`, whose postcondition says it divides both and nothing
larger does). The curve repeats after 2π / gcd (a, b), so in tune the pen is back at the start
after every turn (`Closing_Loops` = 1, `Returns` = Tq / 10⁶); detuned it never is (`Returns` = −1).
`Tone_Millihertz`: 110 Hz × a′ and 110 Hz × b, so the ratio is heard as an interval (2:3 is a fifth,
220 and 330 Hz) and, detuned, beats. Tests: every ratio closes within 10⁻¹² after 1 and 7 turns at
four phases; detuned by 0.03 it misses by more than 10⁻³; 1:1 at 0°, 45° and 90° is exactly a
line, the ellipse x² − 2xy cos δ + y² = sin² δ and the unit circle.

**Interface** (ABI 5): `li_ratios`, `li_part`, `li_set_ratio`, `li_ratio`, `li_set_phase`,
`li_phase`, `li_set_detune`, `li_detune`, `li_set_size`, `li_point` (1/16 px, box centred, half-side
42 % of the shorter canvas side), `li_box`, `li_returns`, `li_tone_mhz`.

**Page** `docs/lissajous/` (v0.1 look, v0.2.1 lines): the box with its axes, the orange curve
(2.2 px, 3.3 px on phones), dashed guides from the box edges to the pen and the bright pen dot;
six ratio buttons; Phase and Detune sliders with readouts; Play/Pause and Speed (24 s to 2.4 s per
turn); the counter "Back at the start n times" or "Open: never back at the start". In tune the
last turn is kept (the closed curve); detuned, up to 40 turns pile up and fill the box. Paused or
under reduced motion (starts paused) it shows the whole curve: one turn, or 12 when detuned. Sound
only after "Tap for sound": two sines of peak gain 0.004 each (0.008 together), 0.8 s fade-in,
0.6 s glides.

**v0.3.1** (Go "OK" 12:01): Phase and Detune can be typed. Each slider has a number box beside it,
applied on Enter or when it loses focus; the slider snaps to the typed value. Detune takes any
value to 3 decimals (e.g. +0.015; the slider already steps by 0.001), phase whole degrees 0 … 360
(slider now 0 … 360). Out-of-range input is clamped to the nearest allowed value and shown (0.5 →
+0.100, 400° → 360°); a comma or a typographic minus is accepted; input with no number at all keeps
the current value; Escape leaves it as it was. iPhone: the boxes ask for the decimal / numeric
keypad (`inputmode`), and since the decimal keypad has no minus key, a ± button beside the detune
box flips the sign; 16 px text so Safari does not zoom in on focus. Digits typed in a box do not
trigger the 1–6 ratio keys. Nothing else changed.

## 10d. Item 4 as landed (v0.4, Go "OK" 13:40, 2026-11-30)

**Background.** Halve an even number, send an odd n to 3n + 1, repeat. The Collatz conjecture says
every start reaches 1 (then 4, 2, 1 for ever); computers have checked every start up to 2⁷¹ ≈
2.36 · 10²¹, but it is unproved (Wikipedia, [Collatz conjecture](https://en.wikipedia.org/wiki/Collatz_conjecture);
paraphrased). **This page illustrates the conjecture for chosen starts; it proves nothing.**

**Kernel** (`Collatz`, Pure, no heap). Values are `Unsigned_64` (as section 4 planned), so a
run goes as high as 2⁶⁴ − 1. `Next` has the precondition `Can_Step`: n even, or n ≤ Limit =
(2⁶⁴ − 2) / 3, so 3n + 1 never wraps round; its postcondition states the rule. `Trace` fills a
fixed path (at most 3,000 steps; every start ≤ 999,999,999,999,999 known to reach 1 needs at
most 1,862) and ends with `Reached_One`, `Overflow` (the next 3n + 1 would not fit; the page says
so and shows the path so far, never a wrapped value) or `Gave_Up` (step limit). Its postcondition
says each value is `Next` of the one before, 1 appears only at the end, and the peak and its step
are right. `Digits_Of`, a powers-of-ten table (AdaWebPack has no 64-bit `**`), and the 116 delay
records below 10¹⁵ (OEIS A006877 / A006878: starts needing more steps than every smaller one)
give "the record holder for its size", the start below 10^digits with the most steps.

**Tests** (native, contracts on): 27 → 111 steps, peak 9,232 at step 77, ending 4, 2, 1; 1 → 0
steps; 2, 3, 7, 97, 871, 837,799, 63,728,127, 8,528,817,511 (peak 1.8 · 10¹⁹, still fits),
942,488,749,153,153 (1,862 steps) and the largest start 999,999,999,999,999 (567 steps) with
their known counts and peaks; 12,327,829,503 stops at step 201 with `Overflow`, and so do the
10 record starts whose paths pass 2⁶⁴ (for example 7,887,663,552,367, the record below 10¹³:
the page shows it from the table but cannot trace it); the other 106 records match their OEIS
step counts; a brute-force scan below 10⁶ finds exactly the table's 44 records. Native and wasm
print the same paths, peaks and checksums (`tests/determinism.sh`, now 203 lines).

**Interface** (ABI 6). Big numbers cross the integer-only interface as three base-10⁶ parts
(units, millions, millions of millions): `cz_set_start (p2, p1, p0)` (0 done, −1 refused, state
kept), `cz_start`, `cz_max_start`, `cz_result`, `cz_steps`, `cz_value (i, part)`, `cz_peak`,
`cz_peak_step`, `cz_digits`, `cz_record_start`, `cz_record_steps`, `cz_is_record`; for the coral
and the chart `cz_next32` and `cz_steps32` on starts below 2³¹. The page rebuilds values with
`BigInt`, so nothing passes through a rounded double.

**Page** `docs/collatz/`: a Start box (typed as in v0.3.1: Enter or blur; spaces, commas and dots
ignored; `1e15` understood; clamped to 1 … 999,999,999,999,999; no digits keeps the start; the
iPhone numeric keypad) and Random (3 … 10⁹, spread over sizes). The path plays as a bouncing line
(log scale, so a peak of 10¹⁹ and the final 4, 2, 1 both show), then the 4, 2, 1 loop once more
in teal; Step and Play; the readout gives steps to 1, the peak and its step, and the record line.
"All starts from 1 to N" (N 10 … 5,000): the coral, every path drawn backwards from 1 turning
0.14 rad left on an even step and 0.3 rad right on an odd one (geometry in JavaScript, the rule
from Ada), the current start in orange; and a dot chart of steps for every start. Sound only after
"Tap for sound": one sine voice, peak 0.008, each step a note whose pitch follows log₂ n
(pentatonic, two octaves from G3 up to the path's peak, at most about 14 notes a second, short
glides), and the loop at the end as G4, E4, C4, slower and softer; then a 1.2 s fade. Reduced
motion: nothing plays, the whole path is shown.

## 10e. Item 5 as landed (v0.5, Go "OK" 15:58, 2026-11-30)

**Background.** Take a complex number c, start at z = 0 and repeat z → z² + c. The Mandelbrot set
is the set of c for which z stays bounded; once |z| > 2 it is sure to fly off, so "escape time"
(the first step with |z|² > 4) colours the outside and points that never escape are black. Its
boundary shows new detail at every scale. For each c the Julia set is the boundary of the starting
points z₀ whose orbit stays bounded under the same map; it is connected exactly when c is in the
Mandelbrot set (Wikipedia, [Mandelbrot set](https://en.wikipedia.org/wiki/Mandelbrot_set) and
[Julia set](https://en.wikipedia.org/wiki/Julia_set); paraphrased).

**Kernel** (`Mandelbrot`, Pure, no heap, binary64 with + − × ÷ only). `Escape (z₀, c, Max)` is
the first n with |zₙ|² > 4, or 0 for "did not escape within Max"; its postcondition states the
one-step case. `Mandel` skips the main cardioid and the period-2 disc (`In_Main_Bulbs`, two exact
inequalities) and its postcondition says those are inside and |c|² > 4 escapes at step 1. Zoom is
counted in sixteenths of an octave, 0 … 672 (2⁴², where a pixel is a few units in the last place
of a 64-bit number); `Pow2` uses a 16-entry table (AdaWebPack has no 64-bit `**`) and the
iteration limit rises with zoom: `Iterations_For (Z) = min (20,000, 200 + 3Z + Z²/256)` (200 at
home, 524 at ×64, 3,980 at the deepest zoom). `Orbit` records up to 400 points until |z|² > 10⁴;
`Find_Cycle` runs 5,000 settling steps and then looks for a repeating figure of period 1 … 64;
`Note_Millihertz` maps Re z (−2 … 2) to a pentatonic note from G3 to G5.

**Tests** (native, contracts on, 292 checks in all): 0, −1, −2, ¼ and i are inside; 1 escapes at
step 3; −2.0001, 0.26, 3 and 2.1i escape; the bulb shortcut agrees with full iteration on a 41 × 31
grid; loops 0 → 1, −1 → 2, the rabbit → 3, −1.75488 (the mini-brot's centre) → 3, −1.3107 → 4;
outside points have none; the four progressive passes compute every pixel exactly once and equal
one full render; picking, panning, zooming, the deepest-zoom stop, the presets and the Julia view
go through the `Host_API` interface. Native and wasm print the same six views (home, the three
presets, a deep mini-brot zoom, a panned and zoomed view) pixel for pixel, with orbits and a
Julia checksum (`tests/determinism.sh`, now 210 lines).

**Interface** (ABI 7). The render buffers live in Ada (`md_buffer`, `jl_buffer` give their
addresses in wasm memory; JavaScript only maps counts to colours). `md_set_size`, `md_home`,
`md_preset`, `md_pan (dx, dy)` and `md_zoom_at (x, y, steps)` in 1/16 px, `md_begin` and
`md_render (y0, y1, step, skip)` for the passes 8, 4, 2, 1, `md_preview` (shift and scale of the
last picture while a gesture runs), `md_coord` (centre and picked point as base-10⁶ digit groups of
|v| · 10¹⁵ and a sign, so the page prints Ada's digits), `md_pixel_size`, `md_pick`,
`md_orbit_point`, `md_orbit_note`, `md_period`, `md_cycle_note`, `md_pick_escape`; Julia:
`jl_set_size`, `jl_begin` (takes the picked c), `jl_render`, `jl_buffer`.

**Page** `docs/mandelbrot/`: Home, Seahorse Valley, Elephant Valley and Mini-brot buttons; drag to
pan, pinch or scroll to zoom, double tap to zoom in one octave at a spot; + − 0 keys. While a
gesture runs the last picture is moved and stretched; 140 ms after it stops a coarse 8 × 8 pass
replaces it in one go, then 4, 2 and 1 sharpen it row by row in time slices (9 ms a frame on a
phone), so the page stays smooth. A tap shows the point's orbit as dots joined by lines (8 points
a second, then the rest; at once under reduced motion) with a ring at c, and the readout says
"inside, a loop of p points", "bounded" or "outside after n steps". The Julia button shows the
Julia set of the tapped point beside the picture on wide screens and instead of it on phones
(a toggle). Sound only after "Tap for sound": one sine voice, peak 0.008; the orbit plays as
notes (pitch from Re z), about 7 a second for 24 steps, then inside points repeat their loop up
to three times (softer) and the note fades; outside points drift and stop.

**Deviations from the plan.** The Julia view is fixed (no zoom of its own) and uses 300
iterations; colours are by whole escape counts (no smooth colouring); zoom stops at 2⁴².

**v0.5.1** (Go "OK" 19:18, 2026-11-30). With a mouse, holding the right or the middle button on the
picture drags the view and never picks; the context menu is suppressed on the picture only (and
the middle-button autoscroll there). A left click still picks a point and shows its orbit; touch,
pinch, wheel and trackpad are unchanged. The how-to line mentions the right button. Web checks:
right and middle drag pan without a pick, no context menu on the picture but still elsewhere,
left click sets an orbit. No Ada change.

## 10f. Item 6 as landed (v0.6, Go "OK" 17:12, 2026-12-01)

**Background.** Stereographic projection puts a unit sphere on the complex plane and joins each
plane point z to the north pole N by a straight line; the line meets the sphere once more, and
that point is z on the sphere. Points far from 0 land near N, and N itself is the single point
∞ that closes the plane into the Riemann sphere. The projection keeps angles and sends circles
to circles; a straight line becomes a circle through N. A Möbius map (az + b)/(cz + d) with
ad − bc ≠ 0 is a one-to-one map of the whole sphere, ∞ included; every one is a chain of
shifts, a·z (turn and scale) and the flip 1/z. A loxodrome is the image of a logarithmic
spiral: it winds from S to N crossing every meridian at the same angle (Wikipedia,
[Riemann sphere](https://en.wikipedia.org/wiki/Riemann_sphere), [Stereographic
projection](https://en.wikipedia.org/wiki/Stereographic_projection), [Möbius
transformation](https://en.wikipedia.org/wiki/M%C3%B6bius_transformation), [Rhumb
line](https://en.wikipedia.org/wiki/Rhumb_line); paraphrased).

**Convention.** The sphere has radius 1, its equator in the plane Z = 0 (so the unit circle is the
equator), 0 at the south pole and N = (0, 0, 1) = ∞. z = x + iy goes to
(2x, 2y, |z|² − 1)/(1 + |z|²); back, z = (X + iY)/(1 − Z), computed as (X + iY)(1 + Z)/(X² + Y²)
near N so large |z| keep their digits.

**Kernel** (`Riemann`, Pure, no heap, binary64 with + − × ÷ only). `Complex` with Smith's division;
`Ext` (a complex number or ∞, `Far` = 10¹⁵⁰); `To_Sphere`, `To_Plane`, `Pole_Distance`; `Mobius`
with `Det`, `Is_Map`, `Apply` (∞ ↦ a/c, −d/c ↦ ∞), `Compose`, `Inverse`. `Chain_Of` splits a map
into at most four `Step`s: c = 0 gives turn-and-scale a/d then shift b/d, else shift d/c, flip,
turn-and-scale −det/c², shift a/c (identity steps dropped). `Partial (S, T, P)` moves a point a
fraction T of one step: a shift by T·a, a turn-and-scale by |a|ᵀ e^(iT arg a), and the flip as
the SU(2) matrix [[cos h, i sin h], [i sin h, cos h]] with h = Tπ/2, a true rotation of the
sphere about the real axis that is exactly 1/z at T = 1. `Matrix_At` composes them, so the shape
moves smoothly from before to after. `Real_Math` gained `Exp` (Cody–Waite and a Taylor series),
`Ln` (2 atanh), `Arctan2`, `Pi` and `Half_Pi`, each with a contract.

**Tests** (native, contracts on, 363 checks in all): `Exp`, `Ln` and `Arctan2` against known
values and each other; 0 ↦ S, 1 and i ↦ the equator, ∞ ↦ N; the unit circle lands on the equator;
round trips plane → sphere → plane; far points close in on N as 2/√(1 + |z|²); the line Re z = 1.5
becomes a circle through N and a circle stays a circle; 1/z swaps 0 and ∞ and is the half turn
(X, Y, Z) ↦ (X, −Y, −Z); (z − i)/(z + i) sends the real line onto the unit circle; ad − bc = 0 is
not a map; every chain starts at the identity, ends exactly on its map, and each moment of the
flip is a rigid turn of the sphere; turn-and-scale halfway values; the page interface
(`Host_API.Sphere`): defaults, the drawing buffer and hidden lines, rotate, zoom and pan, picks on
plane and sphere, the slide to ∞, refusals, every map and preset. Native and wasm print the same
64 frames (4 shapes × 5 maps × 3 times and the 4 presets mid-way) and an 18 × 15 grid of picks
(`tests/determinism.sh`, now 275 lines). `it riemann` prints the projection table, the 1/z half
turn and the chain of (z − i)/(z + i) with their largest errors.

**Interface** (ABI 8, child package `Host_API.Sphere`, reset by `it_init`). `rs_set_size`,
`rs_view`, `rs_home`, `rs_rotate` (centidegrees), `rs_pan`, `rs_zoom_at` (1/16 px); `rs_set_shape`
(grid, circles, lines, picture, spiral), `rs_set_map` (none, 1/z, z + a, a·z, Möbius),
`rs_set_shift`, `rs_set_turn`, `rs_set_mobius` (hundredths; −1 and state kept when refused),
`rs_param`, `rs_steps`, `rs_step_kind`, `rs_set_t` (0 … 10,000); `rs_preset`; `rs_pick` (plane
within |x|, |y| ≤ 10, or sphere), `rs_pick_slide` (along the meridian, 10,000 = ∞),
`rs_pick_abs`, `rs_pick_clear`, `rs_point` (∞ flag, |z|, height, distance to N, Re, Im as
3-digit mantissa and exponent, the note), `rs_marker`; `rs_frame` fills a vertex buffer (x, y in
1/16 px, flags: new line, hidden, layer, curve) that the page strokes. Ada projects, clips the
plane to |x|, |y| ≤ 2.5 and decides what the sphere hides.

**Page** `docs/riemann/`: a parallel view of the ball over the plane, drawn as thick bright lines
(×1.5 on phones), with the shape on the plane, its image on the sphere and a faint ghost of the
shape before the map. Drag turns the sphere, pinch or the wheel zooms at the fingers, right or
middle mouse drag moves the view (no context menu on the picture); arrows, + − 0 keys. A tap on
the plane or the sphere picks a point and draws its line from N; a slider and a |z| box
(0 … 10⁶ or ∞) move it along its meridian; "Send to ∞" climbs it to N while the readout grows and
ends at "z = ∞, the north pole". Shapes: grid, circles, lines, picture, spiral. Maps: 1/z, z + a
(Re, Im sliders and boxes, −3 … 3 in steps of 0.1), a·z (|a| 0.25 … 4 in 0.05, arg in 5°), and
Möbius from four typed complex numbers (two decimals, ±10; ad − bc = 0 refused with a note);
each plays step by step ("Step 2 of 4: flip …"), with a time slider and box. Presets: unit circle
→ equator, line → circle, swap 0 and ∞, loxodrome. Sound only after "Tap for sound": one sine
voice, peak 0.008, its pitch following the point's height (G3 … G5) and gliding as it moves.
Reduced motion jumps to the end of maps and of the climb to ∞. Debug button and F9 report the
settings; four languages.

**Deviations from the plan.** The view is a parallel projection, not perspective. Picks on the
plane stop at |x|, |y| ≤ 10 (beyond that the slider and box reach up to 10⁶ and ∞); the plane is
drawn to ±2.5. The Mandelbrot-on-the-sphere idea of the first plan was not part of the agreed
v0.6 plan.

**v0.6.1** (Go "OK" 19:10, 2026-12-01). A Loop switch beside Play, on by default: every map and
preset (the loxodrome too) runs forward, holds 0.6 s, runs back to the start, holds, and repeats
until paused. Each direction takes 1.65 s per step, 1.1 times v0.6's 1.5 s. Moving the time slider
or typing a time pauses the loop; Play goes on forward from there (and from the end it runs back).
With Loop off a map plays once and stops at the end. Under reduced motion nothing loops: choosing
a map jumps to its end, and Play jumps to the start and back to the end. Also fixed: dragging the
time slider while a map played read the slider after the page had reset it. Web checks: Loop on by
default, about 1.65 s each way and 0.6 s holds, the slider and box pause, Play resumes, Loop off
stops at the end, the loxodrome preset loops, reduced motion jumps without looping. No Ada change
beyond the version.

## 10g. Item 7 as landed (v0.7, Go "OK" 20:27, 2026-12-02)

**Background.** Write a point of the 3-sphere S³ as two complex numbers (z₁, z₂) with
|z₁|² + |z₂|² = 1. The Hopf map (z₁, z₂) ↦ (2 z₁ z̄₂, |z₁|² − |z₂|²) lands on the unit sphere S²,
and multiplying both numbers by e^(it) does not move the image, so the points over one point of S²
form a great circle of S³, its fibre. Fibres over a latitude fill a torus; over the equator it is
the Clifford torus |z₁|² = |z₂|² = ½. Stereographic projection from a point of S³ into space keeps
circles circles, except the fibre through the pole, which becomes a straight line. Any two fibres
are linked once: their linking number, the signed count of how often one passes through a surface
bounded by the other, is 1 (Wikipedia, [Hopf fibration](https://en.wikipedia.org/wiki/Hopf_fibration),
[3-sphere](https://en.wikipedia.org/wiki/3-sphere), [Clifford torus](https://en.wikipedia.org/wiki/Clifford_torus),
[Linking number](https://en.wikipedia.org/wiki/Linking_number); paraphrased).

**Convention.** (z₁, z₂) = (W + iX, Y + iZ); Hopf_Map = (2(WY + XZ), 2(XY − WZ), W² + X² − Y² − Z²).
The fibre over P = (x, y, z) is, for z ≥ 0, z₁ = R e^(it), z₂ = (x − iy)/(2R) e^(it) with
R = √((1 + z)/2), and for z < 0, z₂ = R e^(it), z₁ = (x + iy)/(2R) e^(it) with R = √((1 − z)/2), so
no division comes near zero. "Turn S³" turns (W, Y) by an angle before the projection
(X, Y, Z)/(1 − W) from (1, 0, 0, 0); at turn 0 the north pole's fibre is the x axis. The flow
turns the base points about the base sphere's x axis by up to 180°.

**Kernel** (`Hopf`, Pure, no heap, binary64 with + − × ÷ only, uses `Riemann.Vec3`). `Quaternion`,
`Norm2`, vector operations, `On_S2`, `On_S3`, `From_Lat_Lon`, `Hopf_Map`, `Fibre_Point`, `Turn_WY`,
`Turn_X`, `Project` (a `Point3` that is either a point or infinity, `Far3` = 10¹²), `Ring_Point`
(fibre, turn, projection), `Pole_Reach` (how near a ring comes to infinity, exact from two
samples), and the linking number: `Disc_Linking` takes the circle of one ring through three exact
points (t = 0, 2π/3, 4π/3), samples the other at 720 points and counts signed crossings of the
flat disc it spans; `Linking (P, Q, Turn)` uses the ring that stays farther from infinity as the
disc and reports `Too_Close` (−98) when the base points are within 0.035. Every subprogram has a
contract (points on S² or S³, ranges of angles).

**Tests** (native, contracts on, 412 checks in all): every fibre lies on S³ and maps back to its
base point (largest miss below 10⁻¹⁴); fibres over a latitude lie on |z₁|² = (1 + z)/2 and those
over the equator on the Clifford torus; the north pole's fibre projects to the x axis through
infinity and the south pole's to the unit circle of the yz plane; turning S³ moves which fibre
runs through infinity; 400 random pairs at five turns all link once; circles side by side give 0,
a circle through the disc ±1, reversed 1 ↔ −1; the page interface (`Host_API.Hopf`): defaults,
views, frame layout and depth bands, every preset, latitude and turn refusals, the flow, adding,
hitting and moving points on the base sphere, 64 points at most, pairs, rotate, zoom, pan and
home. Native and wasm print the same 47 hf lines (5 presets × 3 turns × 3 flow times, a tap grid
on the base sphere and a turned, zoomed, panned view; `tests/determinism.sh`, now 322 lines).
`it hopf` prints the largest misses of the map, the tori, the line and the circle, and the linking
numbers of 300 random pairs.

**Interface** (ABI 9, child package `Host_API.Hopf`, reset by `it_init`). Views: `hf_set_size`,
`hf_view`, `hf_home`, `hf_rotate`, `hf_pan`, `hf_zoom_at`; `hf_base_size`, `hf_base_view`,
`hf_base_rotate`. Points: `hf_max` (64), `hf_count`, `hf_add` (a tap on the base sphere; −1 off
it, −2 full), `hf_add_ll`, `hf_hit`, `hf_move`, `hf_clear`, `hf_point` (shown position, hue,
latitude, longitude, base-view position, hidden, note, pole reach). Settings: `hf_presets`,
`hf_preset`, `hf_last_preset`, `hf_set_latitude` (multiples of 5° within ±85°, 1 … 48 rings),
`hf_latitude`, `hf_per_latitude`, `hf_set_turn` (0 … 359°), `hf_turn`, `hf_set_t`, `hf_t`.
Linking: `hf_set_pair`, `hf_pair`, `hf_linking` (−99 no pair, −98 too close), `hf_all_links`
(every pair among the first 16 rings). Drawing: `hf_frame`/`hf_buffer`/`hf_vertex` (x, y in
1/16 px; flags: new line, depth band 0 … 3, layer, ring) and `hf_base_frame`/`hf_base_buffer`/
`hf_base_vertex` (new line, hidden, layer: wire, equator, latitude guide). Rings are drawn with 160
segments and broken where they leave for infinity (beyond 30 units).

**Page** `docs/hopf/`: the projected S³ fills the picture with a small base sphere S² in the
bottom-left corner. A tap on the small sphere adds a point and its ring, in a colour from the
point's longitude, lighter toward the north; dragging a point moves it and its ring live; dragging
elsewhere turns the small sphere. On the big view, drag turns, pinch or the wheel zooms, right or
middle drag moves it (no context menu on the pictures), and a tap on a ring picks it for the
"Linked?" readout, which shows the linking number computed in Ada for ring A and ring B (number
boxes, too) and how many of all pairs among the first 16 rings link once. Rings farther back are
drawn fainter; all are thick and bright (×1.5 on phones), the chosen pair thicker still. Presets:
latitude → torus, nested tori, great circle → Clifford torus, random points (all linked), north
pole → a line. Sliders with number boxes: latitude (−85 … 85 in 5°), rings (1 … 48), turn S³
(0 … 355 in 5°), flow (0 … 100 %). The flow has Play and the same Loop as Riemann v0.6.1: forward
1.65 s, hold 0.6 s, back, repeat (the holds went in v0.7.1); the slider or the box pauses it, Play goes on. Reduced motion:
no loop, Play jumps between start and end. Sound only after "Tap for sound": one sine voice,
peak 0.008, following the height of the point placed, moved or flowing. Debug and F9 report the
settings; four languages.

**Known limits.** A parallel view of the projected space, not perspective. Ring parts beyond 30
units are not drawn, so far out, zoomed out, rings show gaps. "All pairs" covers the first 16 rings
(120 pairs); two base points closer than 0.035 report "too close to tell". 64 rings at most.

**v0.7.1** (Go "OK" 10:52, 2026-12-03). The Loop on the Hopf and Riemann pages no longer holds
0.6 s at either end: the animation turns straight back and keeps moving (each leg is eased, so it
slows into the turn rather than jumping). Still 1.65 s per direction (per step on Riemann), the
Loop switch, the slider and box pause it and Play goes on; reduced motion never loops. Web checks
now ask for no hold (at most 0.25 s between reaching an end and leaving it) and about 1.65 s each
way. No Ada change beyond the version.

## 11. Planned package specs (item 8)

Sketches only; each is refined in its item's plan.

```ada
-- item 8 (kept, Robert 2026-11-29): Conformal_Toys: Penrose_Coordinates (T, R) -> (U, V) via Atan; Double_Slit_Intensity
-- (Y, Slit_Gap, Wavelength, Which_Path : Boolean) return Real range 0.0 .. 4.0.

```
