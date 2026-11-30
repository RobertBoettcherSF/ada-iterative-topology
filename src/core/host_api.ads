--  Integer-only interface for the JavaScript host (D-004). The page calls
--  these WebAssembly exports; every real number crosses as an integer
--  (pixels, or decimal digit groups). Out-of-range arguments return -1 or
--  are ignored: the wasm build has no exceptions (D-027), the native smoke
--  test runs the same code with contracts on.
--
--  Host_API owns the one page state record (angle table, pi table, view).
--  WebAssembly has no elaboration, so it_init fills it before anything else.
package Host_API is

   function ABI_Version return Integer
     with Export, Convention => C, External_Name => "it_abi_version";
   function Version_Major return Integer
     with Export, Convention => C, External_Name => "it_version_major";
   function Version_Minor return Integer
     with Export, Convention => C, External_Name => "it_version_minor";
   function Version_Patch return Integer
     with Export, Convention => C, External_Name => "it_version_patch";
   procedure Init
     with Export, Convention => C, External_Name => "it_init";

   --  The table: rows 0 .. pp_levels - 1.
   function PP_Levels return Integer
     with Export, Convention => C, External_Name => "pp_levels";
   function PP_Sides (K : Integer) return Integer
     with Export, Convention => C, External_Name => "pp_sides";
   function PP_Agreed (K : Integer) return Integer
     with Export, Convention => C, External_Name => "pp_agreed";
   --  Which: 0 inner, 1 outer. Chunk 0: the integer digit (3); chunks 1 .. 3:
   --  five decimals each, so the value shows with 15 decimals.
   function PP_Chunk (K, Which, Chunk : Integer) return Integer
     with Export, Convention => C, External_Name => "pp_chunk";

   --  View and touch.
   procedure PP_Set_Size (W, H : Integer)
     with Export, Convention => C, External_Name => "pp_set_size";
   procedure PP_Set_Level (K : Integer)
     with Export, Convention => C, External_Name => "pp_set_level";
   function PP_Level return Integer
     with Export, Convention => C, External_Name => "pp_level";
   procedure PP_Pan (Dx, Dy : Integer)
     with Export, Convention => C, External_Name => "pp_pan";
   procedure PP_Zoom (Px, Py, D : Integer)
     with Export, Convention => C, External_Name => "pp_zoom";
   procedure PP_Reset
     with Export, Convention => C, External_Name => "pp_reset";
   --  Whole-circle view (v0.1.3): zoom about the middle; 1 when centred.
   procedure PP_Zoom_Centred (D : Integer)
     with Export, Convention => C, External_Name => "pp_zoom_centred";
   function PP_Centred return Integer
     with Export, Convention => C, External_Name => "pp_centred";
   procedure PP_Zoom_Edge
     with Export, Convention => C, External_Name => "pp_zoom_edge";
   function PP_Zoom_Step return Integer
     with Export, Convention => C, External_Name => "pp_zoom_step";

   --  Trace a shape (0 circle, 1 inner, 2 outer); returns the segment count.
   function PP_Trace (Shape : Integer) return Integer
     with Export, Convention => C, External_Name => "pp_trace";
   --  Field 0 .. 3: x1, y1, x2, y2 of segment I (1-based) of the last trace.
   function PP_Seg (I, Field : Integer) return Integer
     with Export, Convention => C, External_Name => "pp_seg";
   function PP_Stride return Integer
     with Export, Convention => C, External_Name => "pp_stride";
   function PP_Error_Mpx return Integer
     with Export, Convention => C, External_Name => "pp_error_mpx";
   function PP_Trace_Level return Integer
     with Export, Convention => C, External_Name => "pp_trace_level";

   --  Magnifier (v0.1.1): a second, small view locked on the middle of edge
   --  0 of the current level, zoomed so the inner edge, the circle and the
   --  outer corner stay apart. pm_trace fills the same segment buffer that
   --  pp_seg reads.
   procedure PM_Set_Size (W, H : Integer)
     with Export, Convention => C, External_Name => "pm_set_size";
   function PM_Trace (Shape : Integer) return Integer
     with Export, Convention => C, External_Name => "pm_trace";
   function PM_Zoom_Step return Integer
     with Export, Convention => C, External_Name => "pm_zoom_step";
   --  Where the magnifier looks, in the main view: field 0 x, 1 y, 2 visible (0/1).
   function PP_Mark (Field : Integer) return Integer
     with Export, Convention => C, External_Name => "pp_mark";

   --  Gap between the polygons at the current level, three significant
   --  digits: value = mantissa / 100 * 10 ** exponent. Which: 0 fraction of
   --  the radius, 1 pixels in the main view, 2 pixels in the magnifier,
   --  3 outside minus inside half-perimeter (the pi bracket). Part: 0
   --  mantissa (100 .. 999), 1 exponent.
   function PP_Gap (Which, Part : Integer) return Integer
     with Export, Convention => C, External_Name => "pp_gap";
   --  Previous level's radius gap / this level's, times 1000 (about 4000).
   function PP_Gap_Ratio_Milli return Integer
     with Export, Convention => C, External_Name => "pp_gap_ratio_milli";

   --  Soundscape numbers (Pi_Sound), in millihertz.
   function PP_Note_Mhz (K : Integer) return Integer
     with Export, Convention => C, External_Name => "pp_note_mhz";
   function PP_Beat_Mhz (K : Integer) return Integer
     with Export, Convention => C, External_Name => "pp_beat_mhz";
   function PP_Drone_Mhz return Integer
     with Export, Convention => C, External_Name => "pp_drone_mhz";

   --  Item 2, epicycles (v0.2). Curves 0 infinity, 1 square, 2 heart, 3 star.
   --  Screen coordinates are in sixteenths of a pixel; the drawing is
   --  centred in the canvas and zooms about its middle (0 .. 64 sixteenths
   --  of an octave).
   function EP_Curves return Integer
     with Export, Convention => C, External_Name => "ep_curves";
   procedure EP_Set_Curve (Kind : Integer)
     with Export, Convention => C, External_Name => "ep_set_curve";
   function EP_Curve return Integer
     with Export, Convention => C, External_Name => "ep_curve";
   function EP_Circles return Integer
     with Export, Convention => C, External_Name => "ep_circles";
   procedure EP_Set_K (K : Integer)
     with Export, Convention => C, External_Name => "ep_set_k";
   function EP_K return Integer
     with Export, Convention => C, External_Name => "ep_k";
   procedure EP_Set_Size (W, H : Integer)
     with Export, Convention => C, External_Name => "ep_set_size";
   procedure EP_Zoom (D : Integer)
     with Export, Convention => C, External_Name => "ep_zoom";
   function EP_Zoom_Step return Integer
     with Export, Convention => C, External_Name => "ep_zoom_step";
   --  Compute the chain at time Tq / 1_000_000 of a loop; returns K.
   function EP_Frame (Tq : Integer) return Integer
     with Export, Convention => C, External_Name => "ep_frame";
   --  Chain point I (0 centre .. K tip), field 0 x, 1 y; field 2: radius of
   --  circle I (1 .. K), drawn around point I - 1.
   function EP_Chain (I, Field : Integer) return Integer
     with Export, Convention => C, External_Name => "ep_chain";
   --  Sample point I (0 .. 400) of the target curve, field 0 x, 1 y.
   function EP_Target (I, Field : Integer) return Integer
     with Export, Convention => C, External_Name => "ep_target";
   --  Largest distance from the K-circle drawing to the samples, as a
   --  fraction of the drawing's half-size: part 0 mantissa (100 .. 999),
   --  1 exponent; mantissa 0, exponent -99 when it is below 1e-30.
   function EP_Error (K, Part : Integer) return Integer
     with Export, Convention => C, External_Name => "ep_error";
   --  Tip distance from the centre / reach, times 1000; and its tone (mHz).
   function EP_Tip_Ratio_Milli return Integer
     with Export, Convention => C, External_Name => "ep_tip_ratio_milli";
   function EP_Tone_Mhz return Integer
     with Export, Convention => C, External_Name => "ep_tone_mhz";

   --  Item 3, Lissajous curves (v0.3). Ratios 0 .. 5: 1:1, 1:2, 2:3, 3:4,
   --  3:5, 5:4. Time Tq in millionths of the base period (0 .. 2e9).
   --  Screen coordinates in sixteenths of a pixel, box centred.
   function LI_Ratios return Integer
     with Export, Convention => C, External_Name => "li_ratios";
   function LI_Part (I, Which : Integer) return Integer
     with Export, Convention => C, External_Name => "li_part";
   procedure LI_Set_Ratio (I : Integer)
     with Export, Convention => C, External_Name => "li_set_ratio";
   function LI_Ratio return Integer
     with Export, Convention => C, External_Name => "li_ratio";
   procedure LI_Set_Phase (Degrees : Integer)
     with Export, Convention => C, External_Name => "li_set_phase";
   function LI_Phase return Integer
     with Export, Convention => C, External_Name => "li_phase";
   procedure LI_Set_Detune (Milli : Integer)
     with Export, Convention => C, External_Name => "li_set_detune";
   function LI_Detune return Integer
     with Export, Convention => C, External_Name => "li_detune";
   procedure LI_Set_Size (W, H : Integer)
     with Export, Convention => C, External_Name => "li_set_size";
   --  Field 0 x, 1 y of the pen at time Tq (-1 when Tq is out of range).
   function LI_Point (Tq, Field : Integer) return Integer
     with Export, Convention => C, External_Name => "li_point";
   --  Half the box side in sixteenths of a pixel.
   function LI_Box return Integer
     with Export, Convention => C, External_Name => "li_box";
   --  Returns to the start by time Tq; -1 when detuned (never closes).
   function LI_Returns (Tq : Integer) return Integer
     with Export, Convention => C, External_Name => "li_returns";
   --  The two tones in millihertz: 0 for x (a'), 1 for y (b).
   function LI_Tone_Mhz (Which : Integer) return Integer
     with Export, Convention => C, External_Name => "li_tone_mhz";

   --  Item 4, the Collatz loop (v0.4). Numbers up to 64 bits cross the
   --  integer interface as three base-1,000,000 parts: part 0 = units,
   --  1 = millions, 2 = millions of millions (value = p2 * 10^12 + p1 * 10^6 + p0).
   --  Set a start (1 .. 999,999,999,999,999): 0 = done, -1 = refused (state kept).
   function CZ_Set_Start (P2, P1, P0 : Integer) return Integer
     with Export, Convention => C, External_Name => "cz_set_start";
   function CZ_Start (Part : Integer) return Integer
     with Export, Convention => C, External_Name => "cz_start";
   function CZ_Max_Start (Part : Integer) return Integer
     with Export, Convention => C, External_Name => "cz_max_start";
   --  0 = reached 1, 1 = stopped: the next 3n + 1 would not fit in 64 bits,
   --  2 = gave up after the step limit.
   function CZ_Result return Integer
     with Export, Convention => C, External_Name => "cz_result";
   --  Steps taken (to 1, or until the stop); values 0 .. steps.
   function CZ_Steps return Integer
     with Export, Convention => C, External_Name => "cz_steps";
   function CZ_Value (I, Part : Integer) return Integer
     with Export, Convention => C, External_Name => "cz_value";
   function CZ_Peak (Part : Integer) return Integer
     with Export, Convention => C, External_Name => "cz_peak";
   function CZ_Peak_Step return Integer
     with Export, Convention => C, External_Name => "cz_peak_step";
   --  Digits of the start; the record holder below 10^digits; 1 when the
   --  start itself takes more steps than every smaller start.
   function CZ_Digits return Integer
     with Export, Convention => C, External_Name => "cz_digits";
   function CZ_Record_Start (Part : Integer) return Integer
     with Export, Convention => C, External_Name => "cz_record_start";
   function CZ_Record_Steps return Integer
     with Export, Convention => C, External_Name => "cz_record_steps";
   function CZ_Is_Record return Integer
     with Export, Convention => C, External_Name => "cz_is_record";
   --  For the coral and the steps chart (starts 1 .. 2^31 - 1): the next
   --  value (-1 when it would not fit in 31 bits) and the steps to 1.
   function CZ_Next32 (N : Integer) return Integer
     with Export, Convention => C, External_Name => "cz_next32";
   function CZ_Steps32 (N : Integer) return Integer
     with Export, Convention => C, External_Name => "cz_steps32";

   --  Item 5, the Mandelbrot set (v0.5). Screen positions in sixteenths of
   --  a render pixel, zoom in sixteenths of an octave. The page renders in
   --  passes (step 8, 4, 2, 1; skip = 1 leaves points the last pass made)
   --  into a buffer of escape counts (0 = inside) that JavaScript reads from
   --  WebAssembly memory at md_buffer (or one by one with md_pixel).
   procedure MD_Set_Size (W, H : Integer)
     with Export, Convention => C, External_Name => "md_set_size";
   function MD_Width return Integer
     with Export, Convention => C, External_Name => "md_width";
   function MD_Height return Integer
     with Export, Convention => C, External_Name => "md_height";
   procedure MD_Home
     with Export, Convention => C, External_Name => "md_home";
   function MD_Presets return Integer
     with Export, Convention => C, External_Name => "md_presets";
   procedure MD_Preset (I : Integer)
     with Export, Convention => C, External_Name => "md_preset";
   procedure MD_Pan (Dx, Dy : Integer)
     with Export, Convention => C, External_Name => "md_pan";
   procedure MD_Zoom_At (Px, Py, D : Integer)
     with Export, Convention => C, External_Name => "md_zoom_at";
   function MD_Zoom return Integer
     with Export, Convention => C, External_Name => "md_zoom";
   function MD_Max_Zoom return Integer
     with Export, Convention => C, External_Name => "md_max_zoom";
   function MD_Iterations return Integer
     with Export, Convention => C, External_Name => "md_iterations";
   --  Start a render of the current view (returns its iteration limit).
   function MD_Begin return Integer
     with Export, Convention => C, External_Name => "md_begin";
   function MD_Render (Y0, Y1, Step, Skip : Integer) return Integer
     with Export, Convention => C, External_Name => "md_render";
   function MD_Buffer return Integer
     with Export, Convention => C, External_Name => "md_buffer";
   function MD_Pixel (I : Integer) return Integer
     with Export, Convention => C, External_Name => "md_pixel";
   --  Where the rendered picture sits in the current view: 0, 1 its centre
   --  offset (1/16 px), 2 its scale times 1e6.
   function MD_Preview (Field : Integer) return Integer
     with Export, Convention => C, External_Name => "md_preview";
   --  Coordinates as digits: which 0 centre x, 1 centre y, 2 picked x,
   --  3 picked y; parts 0 .. 2 of round (|v| * 1e15) in base 10^6, 3 the sign.
   function MD_Coord (Which, Part : Integer) return Integer
     with Export, Convention => C, External_Name => "md_coord";
   --  Pixel size: 0 mantissa (100 .. 999), 1 exponent.
   function MD_Pixel_Size (Part : Integer) return Integer
     with Export, Convention => C, External_Name => "md_pixel_size";
   function MD_Escape_At (Px, Py : Integer) return Integer
     with Export, Convention => C, External_Name => "md_escape_at";
   --  Pick the point under (Px, Py): its orbit, loop and notes.
   procedure MD_Pick (Px, Py : Integer)
     with Export, Convention => C, External_Name => "md_pick";
   function MD_Orbit_Len return Integer
     with Export, Convention => C, External_Name => "md_orbit_len";
   function MD_Orbit_Escaped return Integer
     with Export, Convention => C, External_Name => "md_orbit_escaped";
   function MD_Orbit_Point (I, Field : Integer) return Integer
     with Export, Convention => C, External_Name => "md_orbit_point";
   function MD_Orbit_Note (I : Integer) return Integer
     with Export, Convention => C, External_Name => "md_orbit_note";
   --  Escape time of the picked point (0 = inside) at the current limit.
   function MD_Pick_Escape return Integer
     with Export, Convention => C, External_Name => "md_pick_escape";
   function MD_Period return Integer
     with Export, Convention => C, External_Name => "md_period";
   function MD_Cycle_Note (I : Integer) return Integer
     with Export, Convention => C, External_Name => "md_cycle_note";
   --  The Julia set of the picked point, in its own buffer (fixed view).
   procedure JL_Set_Size (W, H : Integer)
     with Export, Convention => C, External_Name => "jl_set_size";
   function JL_Begin return Integer
     with Export, Convention => C, External_Name => "jl_begin";
   function JL_Render (Y0, Y1, Step, Skip : Integer) return Integer
     with Export, Convention => C, External_Name => "jl_render";
   function JL_Buffer return Integer
     with Export, Convention => C, External_Name => "jl_buffer";
   function JL_Pixel (I : Integer) return Integer
     with Export, Convention => C, External_Name => "jl_pixel";

end Host_API;
