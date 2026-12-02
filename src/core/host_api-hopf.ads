--  Item 7 (v0.7): the Hopf fibration page's integer-only interface (hf_*).
--  This child of Host_API owns the page's state: the base points on S2
--  (their fibres are the rings), the 3D view of projected S3, the small
--  base sphere's view, the turn of S3, the flow time and the chosen pair of
--  rings, plus both drawing buffers; Host_API's it_init resets it.
--  Screen positions cross in 1/16 px, angles in hundredths of a degree
--  (latitude, longitude, view) or whole degrees (settings), time in
--  1/10000 of the flow.
package Host_API.Hopf is

   procedure Reset;      --  called by it_init

   --  The 3D view: size, then 0 yaw, 1 pitch (centidegrees), 2 zoom step
   --  (0 .. 64, 16 = x1), 3, 4 pan (1/16 px), 5, 6 origin on screen, 7 one
   --  unit of space (1/16 px).
   procedure HF_Set_Size (W, H : Integer)
     with Export, Convention => C, External_Name => "hf_set_size";
   function HF_View (Field : Integer) return Integer
     with Export, Convention => C, External_Name => "hf_view";
   procedure HF_Home
     with Export, Convention => C, External_Name => "hf_home";
   procedure HF_Rotate (D_Yaw, D_Pitch : Integer)
     with Export, Convention => C, External_Name => "hf_rotate";
   procedure HF_Pan (Dx, Dy : Integer)
     with Export, Convention => C, External_Name => "hf_pan";
   procedure HF_Zoom_At (Px, Py, Steps : Integer)
     with Export, Convention => C, External_Name => "hf_zoom_at";

   --  The base sphere view: a square of S px; 0 yaw, 1 pitch, 2 radius (1/16 px).
   procedure HF_Base_Size (S : Integer)
     with Export, Convention => C, External_Name => "hf_base_size";
   function HF_Base_View (Field : Integer) return Integer
     with Export, Convention => C, External_Name => "hf_base_view";
   procedure HF_Base_Rotate (D_Yaw, D_Pitch : Integer)
     with Export, Convention => C, External_Name => "hf_base_rotate";

   --  Base points (at most hf_max). hf_add: the point of the base sphere
   --  under (Px, Py) becomes a new point; its index, -1 when off the sphere,
   --  -2 when full. hf_add_ll by latitude and longitude (centidegrees).
   --  hf_hit: the shown point within R (1/16 px) of (Px, Py), else -1.
   --  hf_move: point I goes under (Px, Py); 0, or -1 off the sphere.
   function HF_Max return Integer
     with Export, Convention => C, External_Name => "hf_max";
   function HF_Count return Integer
     with Export, Convention => C, External_Name => "hf_count";
   function HF_Add (Px, Py : Integer) return Integer
     with Export, Convention => C, External_Name => "hf_add";
   function HF_Add_LL (Lat, Lon : Integer) return Integer
     with Export, Convention => C, External_Name => "hf_add_ll";
   function HF_Hit (Px, Py, R : Integer) return Integer
     with Export, Convention => C, External_Name => "hf_hit";
   function HF_Move (I, Px, Py : Integer) return Integer
     with Export, Convention => C, External_Name => "hf_move";
   procedure HF_Clear
     with Export, Convention => C, External_Name => "hf_clear";
   --  About point I: 0, 1, 2 where it is shown (after the flow) x 1e4,
   --  3 its hue (centidegrees, from its longitude), 4 latitude and
   --  5 longitude (centidegrees, before the flow), 6, 7 on the base view
   --  (1/16 px), 8 hidden behind the base sphere, 9 its note (mHz, from the
   --  shown height), 10 how near its ring comes to infinity x 1e4.
   function HF_Point (I, Field : Integer) return Integer
     with Export, Convention => C, External_Name => "hf_point";

   --  Presets: 0 a latitude (a torus), 1 nested tori, 2 a great circle (a
   --  Clifford torus), 3 random points, 4 the north pole (a line). They set
   --  the points, the pair, turn 0 and time 0; the views stay.
   function HF_Presets return Integer
     with Export, Convention => C, External_Name => "hf_presets";
   function HF_Preset (K : Integer) return Integer
     with Export, Convention => C, External_Name => "hf_preset";
   function HF_Last_Preset return Integer
     with Export, Convention => C, External_Name => "hf_last_preset";
   --  N rings evenly round latitude Lat (degrees, a multiple of 5 in
   --  -85 .. 85; N in 1 .. 48); 0, or -1 refused (state kept).
   function HF_Set_Latitude (Lat, N : Integer) return Integer
     with Export, Convention => C, External_Name => "hf_set_latitude";
   function HF_Latitude return Integer
     with Export, Convention => C, External_Name => "hf_latitude";
   function HF_Per_Latitude return Integer
     with Export, Convention => C, External_Name => "hf_per_latitude";
   --  The turn of S3 (degrees 0 .. 359); 0, or -1 refused.
   function HF_Set_Turn (Degrees : Integer) return Integer
     with Export, Convention => C, External_Name => "hf_set_turn";
   function HF_Turn return Integer
     with Export, Convention => C, External_Name => "hf_turn";
   --  The flow: time 0 .. 10000 turns the base points half round the X axis.
   procedure HF_Set_T (T : Integer)
     with Export, Convention => C, External_Name => "hf_set_t";
   function HF_T return Integer
     with Export, Convention => C, External_Name => "hf_t";

   --  The pair of rings for "Linked?": two different points; 0, or -1.
   function HF_Set_Pair (A, B : Integer) return Integer
     with Export, Convention => C, External_Name => "hf_set_pair";
   function HF_Pair (Which : Integer) return Integer
     with Export, Convention => C, External_Name => "hf_pair";
   --  Their linking number; -99 without a pair, -98 too close to tell.
   function HF_Linking return Integer
     with Export, Convention => C, External_Name => "hf_linking";
   --  Every pair among the first 16 points: field 0 computes and returns the
   --  number of pairs, 1 how many link once, 2 how many were too close.
   function HF_All_Links (Field : Integer) return Integer
     with Export, Convention => C, External_Name => "hf_all_links";

   --  The drawings. hf_frame (3D view) and hf_base_frame fill their buffers
   --  and return the vertex count; three integers per vertex: x, y (1/16 px)
   --  and flags. 3D: bit 0 new line, bits 1 .. 2 depth (0 front .. 3 back),
   --  bits 3 .. 5 layer (0 the faint unit sphere, 1 a ring), bits 8 .. 15
   --  the ring. Base: bit 0 new line, bit 1 hidden, bits 2 .. 5 layer
   --  (0 wire, 1 equator, 2 the latitude circle).
   function HF_Frame return Integer
     with Export, Convention => C, External_Name => "hf_frame";
   function HF_Buffer return Integer
     with Export, Convention => C, External_Name => "hf_buffer";
   function HF_Vertex (I, Field : Integer) return Integer
     with Export, Convention => C, External_Name => "hf_vertex";
   function HF_Base_Frame return Integer
     with Export, Convention => C, External_Name => "hf_base_frame";
   function HF_Base_Buffer return Integer
     with Export, Convention => C, External_Name => "hf_base_buffer";
   function HF_Base_Vertex (I, Field : Integer) return Integer
     with Export, Convention => C, External_Name => "hf_base_vertex";

end Host_API.Hopf;
