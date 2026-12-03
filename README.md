# ada-iterative-topology

The mathematical arc of the Manim video *The Point at Infinity*, built step by step: one small,
touchable experiment per step, with the maths in **Plain Ada** compiled to WebAssembly.

**Open it live:** https://robertboettchersf.github.io/ada-iterative-topology/

- Steps: step 1: https://robertboettchersf.github.io/ada-iterative-topology/pi/ ·
  step 2: https://robertboettchersf.github.io/ada-iterative-topology/epicycles/ ·
  step 3: https://robertboettchersf.github.io/ada-iterative-topology/lissajous/ ·
  step 4: https://robertboettchersf.github.io/ada-iterative-topology/collatz/ ·
  step 5: https://robertboettchersf.github.io/ada-iterative-topology/mandelbrot/ ·
  step 6: https://robertboettchersf.github.io/ada-iterative-topology/riemann/ ·
  step 7: https://robertboettchersf.github.io/ada-iterative-topology/hopf/
- Design and roadmap: [docs/DESIGN.md](docs/DESIGN.md) · web-safe checklist: [docs/WEB_SAFE.md](docs/WEB_SAFE.md)

| Step | Page | Status |
| --- | --- | --- |
| 1 Archimedes' π (hexagon doubled to 786,432 sides) | `docs/pi/` | v0.1.3 |
| 2 Fourier epicycles (up to 401 turning circles draw ∞, square, heart, star) | `docs/epicycles/` | v0.2.1 |
| 3 Lissajous curves (ratios 1:1 … 5:4, phase, detune: closed or open; type exact values such as +0.015) | `docs/lissajous/` | v0.3.1 |
| 4 The Collatz loop (any start up to 999,999,999,999,999: path, peak, record; coral and steps of 1 … N) | `docs/collatz/` | v0.4 |
| 5 The Mandelbrot set (zoom and pan, Seahorse and Elephant Valley, a mini-brot; tap for the orbit and its tune; the Julia set of that point; with a mouse, hold the right button to drag) | `docs/mandelbrot/` | v0.5.1 |
| 6 The Riemann sphere (the plane on a ball, ∞ at the north pole: turn it, tap a point and its line from the pole, send it to ∞; 1/z, z + a, a·z and typed Möbius maps animated step by step, looping forward and back; loxodrome) | `docs/riemann/` | v0.7.1 |
| 7 The Hopf fibration (every point of a sphere is a circle of S³: tap a small sphere to draw the rings, a latitude makes a torus, the equator the Clifford torus, the north pole a line through infinity; a flow that loops; Linked? computes the linking number in Ada) | `docs/hopf/` | v0.7.1 |
| 8 physics toys | one page | planned |

## Commands

On Linux with GNAT 12.3 and gprbuild in `/usr/bin` (tested on Linux Mint), from a fresh clone:

```
make test
```

That builds the `it` runner with warnings as errors, runs the smoke test (every core unit with
contracts on), prints the table's last rows and checks that the GNAT runtime is linked statically.

```
./bin/it pi
```

Prints Archimedes' table: 18 rows from 6 to 786,432 sides.

```
./bin/it epicycles
```

Prints, for each curve, the largest error of the drawing with 1, 3, 10, 30, 100 and 401 circles.

```
./bin/it lissajous
```

Prints, for each ratio, the two tones and the pen at the start and after one turn (in tune: the
same point; detuned by 0.03: another one).

```
./bin/it collatz
```

Prints steps, peak and the record holder for some starts (27, 97, 871, …), including one that
stops because 3n + 1 would need more than 64 bits. `./bin/it collatz 27` does one start.

```
./bin/it mandelbrot
```

Prints a text picture of the Mandelbrot set and, for some known points (0, −1, the rabbit, the
mini-brot, 1, i, …), when they escape or which loop they settle into.

```
./bin/it riemann
```

Prints where 0, 1, i, 2, 10, 100, 10⁶ and ∞ land on the sphere and how far from the north pole,
checks that 1/z is a half turn of the sphere, and lists the animation steps of (z − i)/(z + i).

```
./bin/it hopf
```

Checks that every fibre maps back to its point, that fibres over a latitude lie on a torus (the
Clifford torus over the equator), that the north pole's fibre is a line through infinity, and that
300 random pairs of fibres all have linking number 1.

Optional, wherever AdaWebPack is installed under `~/toolchains/adawebpack-24`
(never downloaded by these scripts):

```
./build.sh
./tests/determinism.sh
python3 tools/smoke_web.py
```

`build.sh` writes `docs/index.html`, `docs/pi/index.html`, `docs/epicycles/index.html`,
`docs/lissajous/index.html`, `docs/collatz/index.html`, `docs/mandelbrot/index.html`,
`docs/riemann/index.html`, `docs/hopf/index.html` and a
`version.txt` beside each.
`determinism.sh` checks that the native and WebAssembly builds print identical numbers.
`smoke_web.py` drives all eight pages in Chromium, Firefox and WebKit at 390 px and 320 px phone
sizes (touch: drag, pinch, double tap) and at 1280 px.

If the Ada compiler has another name: `make test ADA_DRIVER=gcc-12`.

A release zip can be built with `make zip`; see [docs/LOCAL-ZIP.md](docs/LOCAL-ZIP.md).

## Layout

```
src/core/   Plain Ada core, web-safe (no heap, tasking, exceptions or I/O)
            iterative_topology.ads  version
            real_math.*             Newton square root, Floor, Sin/Cos, Exp, Ln, Arctan2 (no Elementary_Functions)
            polygon_pi.*            Archimedes' doubling, half-angle geometry
            polygon_view.*          view, zoom, traced and clipped screen segments
            pi_sound.*              notes for step 1
            epicycles.*             curves, discrete Fourier transform, circle chains (step 2)
            lissajous.*             ratios, gcd, pen position, returns, tones (step 3)
            collatz.*               64-bit rule with overflow guard, paths, records (step 4)
            mandelbrot.*            escape time, orbits, loops, notes, zoom steps (step 5)
            riemann.*               stereographic projection, Moebius maps and their animation steps (step 6)
            hopf.*                  Hopf map, fibres, projection of S3, linking numbers (step 7)
            host_api.*              integer-only WebAssembly exports (it_*, pp_*, ep_*, li_*, cz_*, md_*, jl_*);
            host_api-sphere.*       the Riemann sphere page's state and exports (rs_*)
            host_api-hopf.*         the Hopf fibration page's state and exports (hf_*)
src/cli/    it_cli.adb, raw_report.*  native runner (Text_IO allowed)
tests/      smoke.adb, tests.gpr, determinism.sh, wasm_raw.js, check_version.sh
web/        page templates and the shared shell (languages, sound, Debug/F9 report)
tools/      embed.py, smoke_web.py, make-zip.sh
docs/       DESIGN.md, WEB_SAFE.md, built pages (GitHub Pages from main /docs)
```

## Credit and AI use

The sequence of ideas follows the Manim video *The Point at Infinity*; no frames, narration or
code from it are used. Background reading is cited from Wikipedia (see `docs/DESIGN.md`) and
paraphrased. All code and text here were written by an AI coding assistant (Grok Bot) for Robert
Boettcher, step by step. MIT licence.
