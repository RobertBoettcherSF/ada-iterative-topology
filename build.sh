#!/bin/sh
# Builds the Ada core to WebAssembly (AdaWebPack 24, D-006, D-027) and the
# pages: docs/index.html (hub), docs/pi/index.html (item 1) and
# docs/epicycles/index.html (item 2), docs/lissajous/index.html (item 3), docs/collatz/index.html (item 4), docs/mandelbrot/index.html (item 5), docs/riemann/index.html (item 6), docs/hopf/index.html (item 7), each self-contained, plus a version.txt
# beside each (D-005).
# Never downloads a toolchain (D-016): stops if ADAWEBPACK is missing.
set -e
cd "$(dirname "$0")"
ADAWEBPACK=${ADAWEBPACK:-$HOME/toolchains/adawebpack-24}
CC=$ADAWEBPACK/usr/bin/llvm-gcc
RTS=$ADAWEBPACK/usr/lib/rts-native
if [ ! -x "$CC" ]; then
  echo "AdaWebPack not found at $ADAWEBPACK (set ADAWEBPACK; install it once, with agreement, as in ada-bot-brain PRACTICES.md)"
  exit 1
fi
LD=$(command -v wasm-ld || ls /usr/bin/wasm-ld-* 2>/dev/null | tail -1 || true)
if [ -z "$LD" ]; then
  echo "wasm-ld not found (install the lld package)"
  exit 1
fi
export LD_LIBRARY_PATH="$ADAWEBPACK/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"

# Stamp (D-005): vMAJOR.MINOR bYYYYMMDD-HHMM <short-sha>, Berlin time,
# trailing + when tracked sources differ from HEAD (built pages excluded).
MAJOR=$(sed -n 's/.*Version_Major : constant := \([0-9]*\);.*/\1/p' src/core/iterative_topology.ads)
MINOR=$(sed -n 's/.*Version_Minor : constant := \([0-9]*\);.*/\1/p' src/core/iterative_topology.ads)
PATCH=$(sed -n 's/.*Version_Patch : constant := \([0-9]*\);.*/\1/p' src/core/iterative_topology.ads)
SHA=$(git rev-parse --short=7 HEAD 2>/dev/null || echo nogit)
DIRTY=""
if [ "$SHA" != nogit ] && [ -n "$(git status --porcelain --untracked-files=no -- . ':!docs/index.html' ':!docs/version.txt' ':!docs/pi/index.html' ':!docs/pi/version.txt' ':!docs/epicycles/index.html' ':!docs/epicycles/version.txt' ':!docs/lissajous/index.html' ':!docs/lissajous/version.txt' ':!docs/collatz/index.html' ':!docs/collatz/version.txt' ':!docs/mandelbrot/index.html' ':!docs/mandelbrot/version.txt' ':!docs/riemann/index.html' ':!docs/riemann/version.txt' ':!docs/hopf/index.html' ':!docs/hopf/version.txt')" ]; then
  DIRTY="+"
fi
if [ "$PATCH" = 0 ]; then VER="$MAJOR.$MINOR"; else VER="$MAJOR.$MINOR.$PATCH"; fi
STAMP="v$VER b$(TZ=Europe/Berlin date +%Y%m%d-%H%M) $SHA$DIRTY"

rm -rf obj/wasm
mkdir -p obj/wasm docs/pi docs/epicycles docs/lissajous docs/collatz docs/mandelbrot docs/riemann docs/hopf
cd obj/wasm
FLAGS="-c --target=wasm32 -O2 -gnat2022 -gnatwa -gnatwe -gnatw.X -gnatp --RTS=$RTS"
for F in iterative_topology.ads real_math.adb polygon_pi.adb polygon_view.adb pi_sound.adb epicycles.adb lissajous.adb collatz.adb mandelbrot.adb riemann.adb hopf.adb host_api-sphere.adb host_api-hopf.adb host_api.adb; do
  "$CC" $FLAGS -I../../src/core "../../src/core/$F"
done
# memcpy / memmove / memset / memcmp from the AdaWebPack runtime
ar x "$RTS/adalib/libgnat.a" s-memcop.o s-memmov.o s-memset.o s-memcom.o
EXPORTS="hf_set_size hf_view hf_home hf_rotate hf_pan hf_zoom_at hf_base_size hf_base_view hf_base_rotate hf_max hf_count hf_add \
hf_add_ll hf_hit hf_move hf_clear hf_point hf_presets hf_preset hf_last_preset hf_set_latitude hf_latitude \
hf_per_latitude hf_set_turn hf_turn hf_set_t hf_t hf_set_pair hf_pair hf_linking hf_all_links hf_frame hf_buffer \
hf_vertex hf_base_frame hf_base_buffer hf_base_vertex \
rs_set_size rs_view rs_home rs_rotate rs_pan rs_zoom_at rs_shapes rs_set_shape rs_shape rs_curves rs_highlight \
rs_set_map rs_map rs_set_shift rs_set_turn rs_set_mobius rs_param rs_steps rs_step_kind rs_set_t rs_t rs_preset rs_pick rs_pick_slide \
rs_pick_abs rs_pick_clear rs_point rs_marker rs_frame rs_buffer rs_vertex \
md_set_size md_width md_height md_home md_presets md_preset md_pan md_zoom_at md_zoom md_max_zoom \
md_iterations md_begin md_render md_buffer md_pixel md_preview md_coord md_pixel_size md_escape_at md_pick md_orbit_len \
md_orbit_escaped md_pick_escape md_orbit_point md_orbit_note md_period md_cycle_note jl_set_size jl_begin jl_render jl_buffer jl_pixel \
cz_set_start cz_start cz_max_start cz_result cz_steps cz_value cz_peak cz_peak_step cz_digits \
cz_record_start cz_record_steps cz_is_record cz_next32 cz_steps32 li_ratios li_part li_set_ratio li_ratio li_set_phase li_phase li_set_detune li_detune \
li_set_size li_point li_box li_returns li_tone_mhz ep_curves ep_set_curve ep_curve ep_circles ep_set_k ep_k ep_set_size ep_zoom ep_zoom_step \
ep_frame ep_chain ep_target ep_error ep_tip_ratio_milli ep_tone_mhz pp_zoom_centred pp_centred it_abi_version it_version_major it_version_minor it_version_patch it_init \
pm_set_size pm_trace pm_zoom_step pp_mark pp_gap pp_gap_ratio_milli pp_note_mhz pp_beat_mhz pp_drone_mhz \
pp_levels pp_sides pp_agreed pp_chunk pp_set_size pp_set_level pp_level \
pp_pan pp_zoom pp_reset pp_zoom_edge pp_zoom_step pp_trace pp_seg pp_stride \
pp_error_mpx pp_trace_level"
set --
for E in $EXPORTS; do set -- "$@" "--export=$E"; done
"$LD" --no-entry --allow-undefined --strip-all "$@" \
  -z stack-size=1048576 --initial-memory=33554432 \
  -o it.wasm ./*.o
cd ../..
# Every Ada symbol must be linked in: the only import allowed is the
# runtime's exception hook (a missing unit would otherwise link as an
# import thanks to --allow-undefined).
if command -v node >/dev/null; then
  node -e 'const m = new WebAssembly.Module(require("fs").readFileSync(process.argv[1]));
    const bad = WebAssembly.Module.imports(m).filter((i) => i.name !== "__gnat_put_exception");
    if (bad.length) { console.error("unexpected wasm imports:", bad.map((i) => i.name).join(" ")); process.exit(1); }' obj/wasm/it.wasm
fi
python3 tools/embed.py obj/wasm/it.wasm web/pi.html docs/pi/index.html "$STAMP"
python3 tools/embed.py obj/wasm/it.wasm web/epicycles.html docs/epicycles/index.html "$STAMP"
python3 tools/embed.py obj/wasm/it.wasm web/lissajous.html docs/lissajous/index.html "$STAMP"
python3 tools/embed.py obj/wasm/it.wasm web/collatz.html docs/collatz/index.html "$STAMP"
python3 tools/embed.py obj/wasm/it.wasm web/mandelbrot.html docs/mandelbrot/index.html "$STAMP"
python3 tools/embed.py obj/wasm/it.wasm web/riemann.html docs/riemann/index.html "$STAMP"
python3 tools/embed.py obj/wasm/it.wasm web/hopf.html docs/hopf/index.html "$STAMP"
python3 tools/embed.py - web/hub.html docs/index.html "$STAMP"
printf '%s\n' "$STAMP" > docs/version.txt
printf '%s\n' "$STAMP" > docs/pi/version.txt
printf '%s\n' "$STAMP" > docs/epicycles/version.txt
printf '%s\n' "$STAMP" > docs/lissajous/version.txt
printf '%s\n' "$STAMP" > docs/collatz/version.txt
printf '%s\n' "$STAMP" > docs/mandelbrot/version.txt
printf '%s\n' "$STAMP" > docs/riemann/version.txt
printf '%s\n' "$STAMP" > docs/hopf/version.txt
touch docs/.nojekyll
echo "Built docs/index.html and the pi, epicycles, lissajous, collatz, mandelbrot, riemann and hopf pages: $STAMP ($(wc -c < obj/wasm/it.wasm) bytes of WebAssembly)"
