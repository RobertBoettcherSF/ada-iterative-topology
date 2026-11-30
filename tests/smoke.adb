--  Smoke test (D-027): calls every core unit at least once with contracts
--  and assertions on. Prints one line per check; exits 1 on the first miss.
with Ada.Command_Line;
with Ada.Text_IO;  use Ada.Text_IO;
with Interfaces;   use Interfaces;
with Real_Math;    use Real_Math;
with Polygon_Pi;   use Polygon_Pi;
with Polygon_View; use Polygon_View;
with Host_API;     use Host_API;
with Pi_Sound;     use Pi_Sound;
with Epicycles;

procedure Smoke is
   Checks : Natural := 0;

   procedure Check (Ok : Boolean; What : String) is
   begin
      if not Ok then
         Put_Line ("FAIL: " & What);
         Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
         raise Program_Error with What;
      end if;
      Checks := Checks + 1;
      Put_Line ("ok   " & What);
   end Check;

   type Count_List is array (Positive range <>) of Epicycles.Circle_Count;
   T : constant Table := Build;
   A : constant Angle_Table := Make_Angles;
begin
   --  Real_Math
   Check (Sqrt (0.0) = 0.0, "Sqrt (0) = 0");
   Check (Sqrt (4.0) = 2.0, "Sqrt (4) = 2 exactly");
   Check (abs (Sqrt (2.0) - 1.41421_35623_73095) < 1.0E-15, "Sqrt (2)");
   Check (abs (Sqrt (1.0E-20) - 1.0E-10) < 1.0E-24, "Sqrt (1E-20)");
   Check (Floor (2.5) = 2 and then Floor (-2.5) = -3 and then Floor (3.0) = 3, "Floor");
   declare
      M : Mantissa_3;
      E : Integer;
   begin
      To_Scientific (6.4E-11, M, E);
      Check (M = 640 and then E = -11, "To_Scientific (6.4E-11) = 6.40e-11");
      To_Scientific (9.996, M, E);
      Check (M = 100 and then E = 1, "To_Scientific (9.996) rounds to 1.00e1");
   end;

   --  Polygon_Pi: the table
   Check (Sides (Max_Level) = 786_432, "level 17 has 786,432 sides");
   Check (T (0).Inner = 3.0, "hexagon inside: half-perimeter 3");
   Check (abs (T (0).Outer - 2.0 * Sqrt (3.0)) < 1.0E-15, "hexagon outside: 2 sqrt 3");
   Check (T (1).Outer < 3.2154 and then T (1).Outer > 3.2153, "12-gon outside ~ 3.21539");
   Check (T (4).Inner > 3.1408 and then T (4).Outer < 3.1429,
          "96-gon: Archimedes' 3 10/71 < pi < 3 1/7");
   Check (T (4).Inner > 3.0 + 10.0 / 71.0 and then T (4).Outer < 3.0 + 1.0 / 7.0,
          "96-gon bounds inside Archimedes' fractions");
   for K in Level loop
      Check (T (K).Inner < Pi_Reference and then Pi_Reference < T (K).Outer,
             "level" & K'Image & ": inner < pi < outer");
   end loop;
   Check (T (Max_Level).Agreed >= 10, "786,432 sides: at least 10 agreed digits ("
          & T (Max_Level).Agreed'Image & " )");
   Check (Scaled (T (0).Inner) = 3_000_000_000_000_000, "Scaled (3.0)");
   Check (Agreed_Digits (3.14159, 3.14160) = 4, "Agreed_Digits (3.14159, 3.14160) = 4 (3.141)");

   --  Polygon_Pi: geometry
   for L in Geo_Level loop
      Check (abs (A (L).C ** 2 + A (L).S ** 2 - 1.0) < 1.0E-14, "angle table row" & L'Image);
   end loop;
   declare
      P0 : constant Point := Vertex (A, 0, 0, False);
      P1 : constant Point := Vertex (A, 0, 1, False);
      Q  : constant Point := Vertex (A, 17, 393_216, False);    --  half way: (-1, 0)
      C0 : constant Point := Vertex (A, 0, 0, True);
      Last : constant Point := Vertex (A, 17, Geo_Sides (17), False);
   begin
      Check (P0.X = 1.0 and then P0.Y = 0.0, "vertex 0 at (1, 0)");
      Check (abs (P1.X - 0.5) < 1.0E-15, "hexagon vertex 1 at 60 degrees");
      Check (abs (Q.X + 1.0) < 1.0E-14 and then abs (Q.Y) < 1.0E-14, "786,432-gon vertex 393,216 at (-1, 0)");
      Check (abs (C0.X ** 2 + C0.Y ** 2 - 4.0 / 3.0) < 1.0E-14, "outer hexagon corner radius 2/sqrt 3");
      Check (Last.Y < 0.0 and then Last.X > 0.99999, "last vertex just below (1, 0)");
      Check (Nearest_Index (A, 17, -1.0, 1.0E-9) = 393_216, "Nearest_Index finds (-1, 0)");
      Check (Nearest_Index (A, 0, 0.5, 0.8) = 1, "Nearest_Index hexagon");
      Check (Nearest_Index (A, 3, 1.0, -0.01) = 0, "Nearest_Index wraps to 0");
   end;

   --  Gap between the polygons
   Check (abs (Edge_Gap (A, 0) - (2.0 / Sqrt (3.0) - Sqrt (3.0) / 2.0)) < 1.0E-15,
          "hexagon gap 2/sqrt 3 - sqrt 3/2");
   for K in 1 .. Max_Level loop
      Check (Edge_Gap (A, K - 1) / Edge_Gap (A, K) in 3.9 .. 4.2,
             "gap shrinks about 4x at level" & K'Image);
   end loop;
   Check (Edge_Gap (A, Max_Level) < 1.0E-10, "786,432-gon gap under 1E-10 of the radius");

   --  Pi_Sound
   Check (Pitch (440.0, 12) = 880.0 and then Pitch (55.0, 0) = 55.0, "Pitch octave");
   Check (Note_Step (0) = 0 and then Note_Step (5) = 12 and then Note_Step (17) = 40, "pentatonic steps");
   Check (Note_Millihertz (0) = 195_998 and then Note_Millihertz (17) in 1_975_000 .. 1_976_000,
          "notes G3 .. B6");
   Check (Beat_Millihertz (1.0) = 8_000 and then Beat_Millihertz (1.0E-8) = 800, "beat 8 Hz to 0.8 Hz");
   Check (Drone_Millihertz (0) = 55_000 and then Drone_Millihertz (Max_Zoom) in 174_000 .. 175_000, "drone A1 .. F3");

   --  Polygon_View
   declare
      V : View := Default_View (390, 700);
      S : Segment_Array;
      R : Trace_Result;
   begin
      Check (Pow2 (16) = 2.0 and then Pow2 (32 + 8) > 5.656 and then Pow2 (0) = 1.0, "Pow2");
      Check (abs (Scale (V) - 0.42 * 390.0) < 1.0E-9, "Scale at zoom 0");
      Trace (A, V, 0, Inner, S, R);
      Check (R.Count = 6 and then R.Stride = 1, "whole hexagon: 6 segments");
      Trace (A, V, 17, Inner, S, R);
      Check (R.Count = Max_Segments and then R.Stride = 192 and then R.Error_Mpx <= 1,
             "786,432-gon whole: 4096 segments, stride 192, error <= 1 millipixel");
      Trace (A, V, 0, Circle, S, R);
      Check (R.Level > 3 and then R.Count > 90, "circle traced finer than a pixel");
      Zoom_To_Edge (V, A, 17);
      Check (V.Zoom > 500 and then V.Zoom < Max_Zoom, "edge zoom for 786,432 sides in range");
      Trace (A, V, 17, Inner, S, R);
      Check (R.Count >= 1 and then R.Stride = 1, "zoomed 786,432-gon: real edges, stride 1");
      Trace (A, V, 17, Outer, S, R);
      Check (R.Count >= 1, "zoomed outer polygon visible");
      Trace (A, V, 17, Circle, S, R);
      Check (R.Count >= 1 and then R.Level > 17, "zoomed circle drawn finer than level 17");
      declare
         X, Y : Screen_Coord;
         Vis  : Boolean;
      begin
         Edge_Mark (A, V, 17, X, Y, Vis);
         Check (Vis and then abs (X - 195) <= 400 and then Y in 0 .. 700, "Edge_Mark on screen at the edge zoom");
      end;
      Pan (V, 10, 10);
      Zoom_At (V, 195, 350, -16);
      Check (V.Zoom > 400, "Pan and Zoom_At");
   end;

   --  Host_API (the wasm exports, natively)
   Check (PP_Sides (0) = -1, "exports refuse before it_init");
   Init;
   Check (ABI_Version = 4 and then Version_Major = 0 and then Version_Minor = 2
          and then Version_Patch = 1, "versions 0.2.1, ABI 4");
   Check (PP_Levels = 18 and then PP_Sides (17) = 786_432 and then PP_Sides (18) = -1, "pp_sides");
   Check (PP_Agreed (17) = T (17).Agreed, "pp_agreed");
   Check (PP_Chunk (0, 0, 0) = 3 and then PP_Chunk (0, 1, 1) = 46410
          and then PP_Chunk (0, 1, 2) = 16151 and then PP_Chunk (0, 2, 0) = -1,
          "pp_chunk: 2 sqrt 3 = 3.46410 16151 ...");
   PP_Set_Size (390, 700);
   PP_Set_Level (5);
   Check (PP_Level = 5, "pp_set_level");
   PP_Set_Level (99);
   Check (PP_Level = 5, "pp_set_level ignores 99");
   Check (PP_Trace (1) = 192 and then PP_Stride = 1 and then PP_Error_Mpx = 0
          and then PP_Trace_Level = 5, "pp_trace 192-gon");
   Check (PP_Seg (1, 0) /= -1 or else PP_Seg (1, 1) /= -1, "pp_seg");
   Check (PP_Seg (0, 0) = -1 and then PP_Trace (3) = -1, "pp_seg/pp_trace refuse bad input");
   PP_Zoom_Edge;
   Check (PP_Zoom_Step > 0, "pp_zoom_edge");
   PP_Set_Level (17);
   PM_Set_Size (150, 150);
   Check (PM_Trace (0) >= 1 and then PM_Trace (1) >= 1 and then PM_Trace (2) >= 1
          and then PM_Zoom_Step in 500 .. Max_Zoom, "pm_trace at 786,432 sides: three curves");
   Check (PP_Gap (2, 1) = 1 and then PP_Gap (2, 0) in 100 .. 999, "magnifier gap 10 .. 100 px");
   Check (PP_Gap (0, 1) = -11, "radius gap ~ 6.4e-11");
   Check (PP_Gap (3, 1) = -11, "pi bracket ~ 2.5e-11");
   Check (PP_Gap_Ratio_Milli in 3_990 .. 4_010, "pp_gap_ratio_milli ~ 4000");
   Check (PP_Note_Mhz (17) = Note_Millihertz (17) and then PP_Beat_Mhz (0) = 8_000
          and then PP_Beat_Mhz (17) in 300 .. 500 and then PP_Note_Mhz (18) = -1, "pp_note_mhz, pp_beat_mhz");
   Check (PP_Drone_Mhz >= 55_000 and then PP_Mark (2) in 0 .. 1 and then PP_Mark (3) = -1, "pp_drone_mhz, pp_mark");
   PP_Set_Level (5);
   PP_Pan (5, 5);
   PP_Zoom (195, 350, 16);
   PP_Reset;
   Check (PP_Zoom_Step = 0, "pp_pan, pp_zoom, pp_reset");
   Check (PP_Centred = 1, "pp_reset centres the whole circle");
   PP_Zoom_Centred (40);
   Check (PP_Centred = 1 and then PP_Zoom_Step = 40, "pp_zoom_centred keeps the centre");
   PP_Zoom_Centred (-200);
   Check (PP_Centred = 1 and then PP_Zoom_Step = 0, "pp_zoom_centred stops at the fitted circle");
   PP_Pan (7, 0);
   Check (PP_Centred = 0, "pp_pan moves the centre (edge view)");
   PP_Reset;

   --  Real_Math trigonometry (v0.2)
   declare
      Worst : Real := 0.0;
      S, C  : Unit_Range;
   begin
      Check (Sin (0.0) = 0.0 and then Cos (0.0) = 1.0, "Sin (0) = 0, Cos (0) = 1");
      Check (abs (Sin (Pi_Reference / 6.0) - 0.5) < 1.0E-15, "Sin (pi/6) = 0.5");
      Check (abs (Cos (Pi_Reference / 3.0) - 0.5) < 1.0E-15, "Cos (pi/3) = 0.5");
      Check (abs (Sin (Pi_Reference / 4.0) - 0.70710_67811_86548) < 1.0E-15, "Sin (pi/4)");
      Check (abs (Sin (-Pi_Reference / 2.0) + 1.0) < 1.0E-15, "Sin (-pi/2) = -1");
      Check (abs (Cos (Pi_Reference) + 1.0) < 1.0E-15, "Cos (pi) = -1");
      --  sin(1000) and cos(1000), reference values to 16 digits
      Check (abs (Sin (1000.0) - 0.82687_95405_32002) < 1.0E-12, "Sin (1000) after reduction");
      Check (abs (Cos (1000.0) - 0.56237_90762_90703) < 1.0E-12, "Cos (1000) after reduction");
      for I in 0 .. 2000 loop
         Sin_Cos (Real (I) * 0.6283 - 600.0, S, C);
         Worst := Real'Max (Worst, abs (S * S + C * C - 1.0));
      end loop;
      Check (Worst < 1.0E-15, "sin^2 + cos^2 = 1 on 2001 angles");
   end;

   --  Epicycles (v0.2)
   declare
      use Epicycles;
      W : constant Twiddles := Make_Twiddles;
   begin
      Check (W (0).X = 1.0 and then W (0).Y = 0.0, "twiddle 0 = (1, 0)");
      Check (abs (W (N / 4).X - Cos (Two_Pi * Real (N / 4) / Real (N))) < 1.0E-15, "twiddle table");
      for Kind in Curve_Kind loop
         declare
            S    : constant Samples := Sample (Kind);
            C    : constant Circles := Transform (S, W);
            P0   : constant Epicycles.Point := Curve_Point (Kind, 0.0);
            Name : constant String := Curve_Kind'Image (Kind);
            Prev : Real := Real'Last;
            Mono : Boolean := True;
            Seen : array (Frequency) of Boolean := [others => False];
            All_Once : Boolean := True;
         begin
            Check (S (0) = P0, Name & ": sample 0 = curve point 0");
            for I in Circle_Count loop
               if Seen (C (I).Freq) then
                  All_Once := False;
               end if;
               Seen (C (I).Freq) := True;
            end loop;
            Check (All_Once, Name & ": every frequency -200 .. 200 is one circle");
            Check (Max_Error (C, N, S, W) < 1.0E-12, Name & ": 401 circles reproduce the samples (error"
                   & Real'Image (Max_Error (C, N, S, W)) & ")");
            for K of Count_List'[1, 3, 10, 30, 100, 401] loop
               declare
                  E : constant Real := Max_Error (C, K, S, W);
               begin
                  Mono := Mono and then E <= Prev + 1.0E-13;   --  rounding floor ~1e-15
                  Prev := E;
               end;
            end loop;
            Check (Mono, Name & ": error falls as circles are added (1, 3, 10, 30, 100, 401)");
            Check (Max_Error (C, 100, S, W) < 0.05, Name & ": 100 circles within 5 % (error"
                   & Real'Image (Max_Error (C, 100, S, W)) & ")");
            declare
               P : constant Epicycles.Point := Partial (C, N, 7.0 / Real (N));
               Q : constant Epicycles.Point := Sample_Tip (C, N, W, 7);
            begin
               Check (abs (P.X - Q.X) < 1.0E-12 and then abs (P.Y - Q.Y) < 1.0E-12
                      and then abs (P.X - S (7).X) < 1.0E-12, Name & ": Partial at t = 7/401 hits sample 7");
            end;
            Check (Partial (C, 0, 0.3) = Epicycles.Point'(0.0, 0.0) and then Reach (C, N) >= Reach (C, 10)
                   and then Reach (C, 1) = C (1).Radius, Name & ": Partial (0), Reach");
         end;
      end loop;
      Check (Tone_Millihertz (0) = 220_000 and then Tone_Millihertz (1000) = 330_000, "Tone_Millihertz (220 .. 330 Hz)");
   end;

   --  Host_API epicycles
   Check (EP_Curves = 4 and then EP_Circles = 401 and then EP_Curve = 0 and then EP_K = 401, "ep defaults: infinity, 401 circles");
   EP_Set_Size (390, 390);
   Check (EP_Frame (0) = 401 and then EP_Chain (0, 0) = 16 * 195 and then EP_Chain (0, 1) = 16 * 195, "ep chain starts at the centre");
   Check (abs (EP_Chain (401, 0) - EP_Target (0, 0)) <= 1 and then abs (EP_Chain (401, 1) - EP_Target (0, 1)) <= 1,
          "ep tip at t = 0 is sample 0");
   Check (EP_Chain (1, 2) >= EP_Chain (3, 2) and then EP_Chain (1, 2) > 0 and then EP_Chain (402, 0) = -1 and then EP_Target (401, 0) = -1, "ep radii, bounds");
   Check (EP_Error (401, 0) = 0 or else EP_Error (401, 1) <= -12, "ep error at 401 circles below 1e-12");
   Check (EP_Error (1, 1) = -1 or else EP_Error (1, 1) = 0, "ep error with 1 circle is large");
   EP_Set_K (10);
   Check (EP_K = 10 and then EP_Frame (250_000) = 10 and then EP_Tip_Ratio_Milli in 0 .. 1000
          and then EP_Tone_Mhz in 220_000 .. 330_000, "ep_set_k, ep_frame, tip ratio, tone");
   EP_Set_K (0);
   Check (EP_K = 10 and then EP_Frame (1_000_000) = -1, "ep rejects k = 0 and t = 1");
   EP_Zoom (16);
   Check (EP_Zoom_Step = 16 and then EP_Frame (0) = 10 and then EP_Chain (0, 0) = 16 * 195, "ep zoom keeps the centre");
   EP_Zoom (-100);
   Check (EP_Zoom_Step = 0, "ep zoom stops at the fitted view");
   EP_Set_Curve (2);
   Check (EP_Curve = 2 and then EP_K = 10, "ep_set_curve heart keeps k");
   EP_Set_Curve (9);
   Check (EP_Curve = 2, "ep_set_curve rejects 9");
   EP_Set_Curve (0);
   EP_Set_K (401);

   Put_Line ("smoke:" & Checks'Image & " checks passed");
end Smoke;
