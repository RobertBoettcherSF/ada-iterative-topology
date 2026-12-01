--  Item 6 (v0.6): the Riemann sphere page's integer-only interface (rs_*).
--  This child of Host_API owns the sphere page's state (view, shape, map,
--  time, picked point, the drawing buffer); Host_API's it_init resets it.
--  Screen positions cross in 1/16 px, angles in hundredths of a degree,
--  map parameters in hundredths, time in 1/10000 of the animation.
package Host_API.Sphere is

   procedure Reset;      --  called by it_init

   procedure RS_Set_Size (W, H : Integer)
     with Export, Convention => C, External_Name => "rs_set_size";
   --  The view: 0 yaw, 1 pitch (centidegrees), 2 zoom step (0 .. 64, 16 = x1),
   --  3, 4 pan (1/16 px), 5, 6 sphere centre, 7 sphere radius (1/16 px).
   function RS_View (Field : Integer) return Integer
     with Export, Convention => C, External_Name => "rs_view";
   procedure RS_Home
     with Export, Convention => C, External_Name => "rs_home";
   procedure RS_Rotate (D_Yaw, D_Pitch : Integer)
     with Export, Convention => C, External_Name => "rs_rotate";
   procedure RS_Pan (Dx, Dy : Integer)
     with Export, Convention => C, External_Name => "rs_pan";
   procedure RS_Zoom_At (Px, Py, Steps : Integer)
     with Export, Convention => C, External_Name => "rs_zoom_at";

   --  Shapes: 0 grid, 1 circles, 2 lines, 3 picture, 4 loxodrome (spiral).
   function RS_Shapes return Integer
     with Export, Convention => C, External_Name => "rs_shapes";
   function RS_Set_Shape (K : Integer) return Integer
     with Export, Convention => C, External_Name => "rs_set_shape";
   function RS_Shape return Integer
     with Export, Convention => C, External_Name => "rs_shape";
   function RS_Curves return Integer
     with Export, Convention => C, External_Name => "rs_curves";
   function RS_Highlight return Integer
     with Export, Convention => C, External_Name => "rs_highlight";

   --  Maps: 0 none, 1 z -> 1/z, 2 z + a, 3 a z, 4 (a z + b) / (c z + d).
   procedure RS_Set_Map (Kind : Integer)
     with Export, Convention => C, External_Name => "rs_set_map";
   function RS_Map return Integer
     with Export, Convention => C, External_Name => "rs_map";
   --  a = (Re + i Im) / 100, Re and Im in -300 .. 300; 0 done, -1 refused.
   function RS_Set_Shift (Re, Im : Integer) return Integer
     with Export, Convention => C, External_Name => "rs_set_shift";
   --  a = Modulus / 100 at Degrees; Modulus 25 .. 400, Degrees -180 .. 180.
   function RS_Set_Turn (Modulus, Degrees : Integer) return Integer
     with Export, Convention => C, External_Name => "rs_set_turn";
   --  a, b, c, d in hundredths, each part -1000 .. 1000; refused (-1, state
   --  kept) when out of range or a d - b c = 0.
   function RS_Set_Mobius (Ar, Ai, Br, Bi, Cr, Ci, Dr, Di : Integer) return Integer
     with Export, Convention => C, External_Name => "rs_set_mobius";
   --  Read back: 0, 1 shift; 2, 3 turn; 4 .. 11 the Moebius parts.
   function RS_Param (I : Integer) return Integer
     with Export, Convention => C, External_Name => "rs_param";
   function RS_Steps return Integer
     with Export, Convention => C, External_Name => "rs_steps";
   --  The step kind of step I (1 .. rs_steps): 0 shift, 1 turn and scale, 2 flip.
   function RS_Step_Kind (I : Integer) return Integer
     with Export, Convention => C, External_Name => "rs_step_kind";
   procedure RS_Set_T (T : Integer)
     with Export, Convention => C, External_Name => "rs_set_t";
   function RS_T return Integer
     with Export, Convention => C, External_Name => "rs_t";

   --  Presets: 0 unit circle to equator, 1 line to circle, 2 swap 0 and
   --  infinity, 3 loxodrome. They set shape, map, point and view, time 0.
   function RS_Preset (K : Integer) return Integer
     with Export, Convention => C, External_Name => "rs_preset";

   --  The picked point. rs_pick: under the screen point (1/16 px); 1 on the
   --  plane (within 10 of 0), 2 on the sphere, 0 nothing there. The point is kept as it was
   --  before the map; what shows is its image at the current time.
   function RS_Pick (Px, Py : Integer) return Integer
     with Export, Convention => C, External_Name => "rs_pick";
   --  Along its ray: S 0 .. 10000 from 0 (south pole) to infinity (north pole).
   procedure RS_Pick_Slide (S : Integer)
     with Export, Convention => C, External_Name => "rs_pick_slide";
   --  |z| = Milli / 1000, 0 .. 1e9 (1e6); -1 sends it to infinity.
   function RS_Pick_Abs (Milli : Integer) return Integer
     with Export, Convention => C, External_Name => "rs_pick_abs";
   procedure RS_Pick_Clear
     with Export, Convention => C, External_Name => "rs_pick_clear";
   --  About the shown point: 0 picked, 1 infinity, 2, 3 |z| as mantissa
   --  (100 .. 999) and exponent (-99 for 0), 4 height on the sphere x 1e4,
   --  5 distance to the north pole x 1e4, 6, 7 Re z and 8, 9 Im z as signed
   --  mantissa and exponent, 10 its note (mHz), 11 the base point's slide
   --  (0 .. 10000), 12 its base |z| in thousandths (capped at 1e9, -1 at
   --  infinity), 13, 14 the base Re and Im in thousandths (capped).
   function RS_Point (Field : Integer) return Integer
     with Export, Convention => C, External_Name => "rs_point";
   --  Markers: 0 north pole, 1 south pole, 2 the point on the plane, 3 its
   --  image on the sphere; fields 0, 1 screen (1/16 px), 2 hidden, 3 shown.
   function RS_Marker (Which, Field : Integer) return Integer
     with Export, Convention => C, External_Name => "rs_marker";

   --  The drawing: rs_frame fills the buffer and returns the vertex count;
   --  each vertex is three integers x, y (1/16 px) and flags: bit 0 starts a
   --  new line, bit 1 hidden behind the sphere, bits 2 .. 5 the layer, bits
   --  8 .. 15 the curve. Layers: 0 sphere wire, 1 equator, 2 plane grid,
   --  3 shape on the plane, 4 shape on the sphere, 5 the shape before the
   --  map on the sphere, 6 the line from the north pole, 7 the shape before
   --  the map on the plane.
   function RS_Frame return Integer
     with Export, Convention => C, External_Name => "rs_frame";
   function RS_Buffer return Integer
     with Export, Convention => C, External_Name => "rs_buffer";
   function RS_Vertex (I, Field : Integer) return Integer
     with Export, Convention => C, External_Name => "rs_vertex";

end Host_API.Sphere;
