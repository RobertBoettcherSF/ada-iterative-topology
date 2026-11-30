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
with Lissajous;
with Collatz;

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
   type Phase_List is array (Positive range <>) of Lissajous.Phase_Degrees;
   function To_Sub_Check (V : Long_Float) return Integer is (Integer (Floor (16.0 * V + 0.5)));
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
   Check (ABI_Version = 6 and then Version_Major = 0 and then Version_Minor = 4
          and then Version_Patch = 0, "versions 0.4, ABI 6");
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

   --  Lissajous (v0.3)
   declare
      use Lissajous;
      function Dist (P, Q : Lissajous.Point) return Real is
        (Sqrt (Real'Min (Max_Sqrt_Arg, (P.X - Q.X) ** 2 + (P.Y - Q.Y) ** 2)));
      Worst : Real := 0.0;
   begin
      Check (Gcd (2, 3) = 1 and then Gcd (4, 6) = 2 and then Gcd (8, 8) = 8 and then Gcd (1, 7) = 1, "Gcd");
      for I in Ratio_Index loop
         declare
            R    : constant Ratio := Ratios (I);
            Name : constant String := Integer'Image (R.A) & " :" & Integer'Image (R.B);
         begin
            Check (Gcd (R.A, R.B) = 1, Name & ": coprime");
            for Ph of Phase_List'[0, 45, 90, 180, 270, 360] loop
               Worst := Real'Max (Worst, Dist (Point_At (R, Ph, 0, 0), Point_At (R, Ph, 0, Loop_Q)));
               Worst := Real'Max (Worst, Dist (Point_At (R, Ph, 0, 123_456), Point_At (R, Ph, 0, 7 * Loop_Q + 123_456)));
            end loop;
            Check (Dist (Point_At (R, 90, 30, 0), Point_At (R, 90, 30, Loop_Q)) > 1.0E-3,
                   Name & ": detuned by 0.03 it does not close after one period");
            Check (Tone_Millihertz (R, 0, 0) * R.B = Tone_Millihertz (R, 0, 1) * R.A,
                   Name & ": tones in the ratio a : b");
         end;
      end loop;
      Check (Worst < 1.0E-12, "every ratio closes after each period (max gap" & Real'Image (Worst) & ")");
      --  1:1: phase 0 is a line, 90 a circle, 45 an ellipse x^2 - 2xy cos d + y^2 = sin^2 d
      declare
         L, C, E : Real := 0.0;
      begin
         for K in 0 .. 200 loop
            declare
               Tq : constant Time_Q := K * 4_999;
               P0 : constant Lissajous.Point := Point_At (Ratios (0), 0, 0, Tq);
               P9 : constant Lissajous.Point := Point_At (Ratios (0), 90, 0, Tq);
               P4 : constant Lissajous.Point := Point_At (Ratios (0), 45, 0, Tq);
               Cd : constant Real := Cos (Pi_Reference / 4.0);
            begin
               L := Real'Max (L, abs (P0.X - P0.Y));
               C := Real'Max (C, abs (P9.X ** 2 + P9.Y ** 2 - 1.0));
               E := Real'Max (E, abs (P4.X ** 2 - 2.0 * P4.X * P4.Y * Cd + P4.Y ** 2 - 0.5));
            end;
         end loop;
         Check (L < 1.0E-12 and then C < 1.0E-12 and then E < 1.0E-12, "1:1 at phase 0, 45, 90: line, ellipse, circle");
      end;
      Check (Closing_Loops (0) = 1 and then Closing_Loops (5) = 0, "Closing_Loops");
      Check (Returns (0, 3_500_000) = 3 and then Returns (-7, 3_500_000) = -1, "Returns");
      Check (Tone_Millihertz (Ratios (5), 0, 0) = 550_000 and then Tone_Millihertz (Ratios (0), 10, 0) = 111_100,
             "Tone_Millihertz 5 x 110 Hz, detuned 1.01 x 110 Hz");
   end;

   --  Host_API Lissajous
   Check (LI_Ratios = 6 and then LI_Ratio = 2 and then LI_Phase = 90 and then LI_Detune = 0, "li defaults: 2:3, 90 degrees, in tune");
   Check (LI_Part (2, 0) = 2 and then LI_Part (2, 1) = 3 and then LI_Part (6, 0) = -1, "li_part");
   LI_Set_Size (390, 390);
   Check (LI_Box = To_Sub_Check (0.42 * 390.0), "li_box");
   Check (LI_Point (0, 0) = 16 * 195 + LI_Box and then LI_Point (0, 1) = 16 * 195, "li pen starts at (sin 90, 0)");
   Check (LI_Point (-1, 0) = -1 and then LI_Point (0, 2) = -1, "li_point rejects bad input");
   Check (LI_Returns (2_500_000) = 2 and then LI_Tone_Mhz (0) = 220_000 and then LI_Tone_Mhz (1) = 330_000, "li returns, tones");
   LI_Set_Detune (25);
   Check (LI_Detune = 25 and then LI_Returns (2_500_000) = -1 and then LI_Tone_Mhz (0) = 222_750, "li detuned: open");
   LI_Set_Detune (101);
   LI_Set_Phase (361);
   LI_Set_Ratio (-1);
   Check (LI_Detune = 25 and then LI_Phase = 90 and then LI_Ratio = 2, "li setters reject out-of-range values");
   LI_Set_Detune (0);

   --  Collatz (v0.4)
   declare
      use Collatz;
      O : Orbit;
      type Known is record
         Start : Start_Value;
         Steps : Step_Count;
         Peak  : Value;
      end record;
      type Known_List is array (Positive range <>) of Known;
      Table : constant Known_List :=
        [(1, 0, 1), (2, 1, 2), (3, 7, 16), (7, 16, 52), (27, 111, 9_232), (97, 118, 9_232), (871, 178, 190_996),
         (837_799, 524, 2_974_984_576), (63_728_127, 949, 966_616_035_460),
         (8_528_817_511, 726, 18_144_594_937_356_598_024),
         (999_999_999_999_999, 567, 1_477_891_880_035_400_392),
         (942_488_749_153_153, 1_862, 1)];
      --  Starts in the record table whose path passes an odd n > Limit:
      --  their 3n + 1 needs more than 64 bits, so the run stops there.
      Too_Big : constant array (Positive range <>) of Start_Value :=
        [2_081_751_768_559, 2_775_669_024_745, 3_700_892_032_993, 3_743_559_068_799, 7_487_118_137_598,
         7_887_663_552_367, 10_516_884_736_489, 14_022_512_981_985, 26_262_557_464_201, 27_667_550_250_351];
      Best  : Integer := -1;
      Count : Natural := 0;
      Same  : Boolean := True;
      Steps_Ok : Boolean := True;
   begin
      Check (Next (27) = 82 and then Next (82) = 41 and then Next (Limit - 1) = 3 * (Limit - 1) + 1
             and then not Can_Step (Limit + 1) and then Can_Step (Limit + 2), "Next and the 64-bit limit");
      Trace (27, O);
      Check (O.Result = Reached_One and then O.Steps = 111 and then O.Peak = 9_232 and then O.Peak_Step = 77
             and then O.Path (O.Steps - 2) = 4 and then O.Path (O.Steps - 1) = 2 and then O.Path (O.Steps) = 1,
             "27: 111 steps, peak 9,232 at step 77, ends 4, 2, 1");
      Trace (1, O);
      Check (O.Result = Reached_One and then O.Steps = 0 and then O.Peak = 1, "1: already there (0 steps)");
      for K of Table loop
         if K.Steps /= Max_Steps then
            Trace (K.Start, O);
            Check (O.Result = Reached_One and then O.Steps = K.Steps and then (K.Peak = 1 or else O.Peak = K.Peak)
                   and then Steps_Of (K.Start) = K.Steps,
                   Unsigned_64'Image (K.Start) & ":" & K.Steps'Image & " steps, peak" & Unsigned_64'Image (O.Peak));
         end if;
      end loop;
      Trace (1_410_123_943, O);
      Check (O.Result = Reached_One and then O.Peak = 7_125_885_122_794_452_160,
             "1,410,123,943 climbs to 7.1e18 and still fits in 64 bits");
      Trace (12_327_829_503, O);
      Check (O.Result = Overflow and then O.Steps = 201 and then O.Path (201) = 6_907_466_304_801_683_909
             and then O.Path (201) > Limit and then Steps_Of (12_327_829_503) = -1,
             "12,327,829,503 stops at step 201: 3n + 1 would need more than 64 bits");
      for S of Too_Big loop
         Trace (S, O);
         Same := Same and then O.Result = Overflow and then Steps_Of (S) = -1;
      end loop;
      Check (Same, "the 10 record starts whose path exceeds 64 bits stop with Overflow, never a wrong count");
      for R of Records loop
         if not (for some S of Too_Big => S = R.Start) then
            Steps_Ok := Steps_Ok and then Steps_Of (R.Start) = R.Steps;
            Count := Count + 1;
         end if;
      end loop;
      Check (Steps_Ok and then Count = 106, "the other 106 record starts take exactly their OEIS step counts");
      --  Brute force: below 10^6 the delay records are exactly the table's.
      Same := True;
      Count := 0;
      for N in Unsigned_64 range 1 .. 1_000_000 loop
         declare
            S : constant Integer := Steps_Of (N);
         begin
            if S > Best then
               Best := S;
               Count := Count + 1;
               Same := Same and then Records (Count).Start = N and then Records (Count).Steps = S and then Is_Record (N);
            elsif Is_Record (N) then
               Same := False;
            end if;
         end;
      end loop;
      Check (Same and then Count = 44 and then Records (45).Start > 1_000_000, "delay records below 10^6 match a brute-force scan (44)");
      Check (Digits_Of (1) = 1 and then Digits_Of (9) = 1 and then Digits_Of (10) = 2 and then Digits_Of (Max_Start) = 15, "Digits_Of");
      Check (Records (Record_Below (2)).Start = 97 and then Records (Record_Below (6)).Start = 837_799
             and then Records (Record_Below (15)) = (942_488_749_153_153, 1_862), "record holder for each size");
      Trace (Max_Start, O);
      Check (O.Steps = 567 and then O.Result = Reached_One, "the largest allowed start, 999,999,999,999,999: 567 steps");
   end;

   --  Host_API Collatz
   Check (CZ_Start (0) = 27 and then CZ_Steps = 111 and then CZ_Result = 0 and then CZ_Peak (0) = 9_232
          and then CZ_Peak_Step = 77, "cz defaults: 27");
   Check (CZ_Digits = 2 and then CZ_Record_Start (0) = 97 and then CZ_Record_Steps = 118 and then CZ_Is_Record = 1,
          "cz record: 27 is one, 97 holds the record below 100");
   Check (CZ_Value (111, 0) = 1 and then CZ_Value (112, 0) = -1 and then CZ_Value (0, 3) = -1, "cz_value bounds");
   Check (CZ_Set_Start (999, 999_999, 999_999) = 0 and then CZ_Start (2) = 999 and then CZ_Start (1) = 999_999
          and then CZ_Steps = 567 and then CZ_Peak (2) = 1_477_891 and then CZ_Peak (1) = 880_035 and then CZ_Peak (0) = 400_392,
          "cz parts carry 999,999,999,999,999 and its peak 1,477,891,880,035,400,392");
   Check (CZ_Set_Start (1_000, 0, 0) = -1 and then CZ_Set_Start (0, 0, 0) = -1 and then CZ_Set_Start (0, 0, 1_000_000) = -1
          and then CZ_Set_Start (0, -1, 5) = -1 and then CZ_Start (2) = 999, "cz_set_start refuses out-of-range starts, keeps the last");
   Check (CZ_Set_Start (0, 12_327, 829_503) = 0 and then CZ_Result = 1 and then CZ_Steps = 201
          and then CZ_Value (201, 2) = 6_907_466 and then CZ_Value (201, 1) = 304_801 and then CZ_Value (201, 0) = 683_909,
          "cz overflow: stops at step 201");
   Check (CZ_Max_Start (2) = 999 and then CZ_Max_Start (0) = 999_999, "cz_max_start");
   Check (CZ_Next32 (27) = 82 and then CZ_Next32 (82) = 41 and then CZ_Next32 (0) = -1
          and then CZ_Next32 (Integer'Last) = -1 and then CZ_Next32 (1_000_000_000) = 500_000_000, "cz_next32");
   Check (CZ_Steps32 (27) = 111 and then CZ_Steps32 (1) = 0 and then CZ_Steps32 (0) = -1, "cz_steps32");
   Check (CZ_Set_Start (0, 0, 27) = 0 and then CZ_Steps = 111, "cz back to 27");

   Put_Line ("smoke:" & Checks'Image & " checks passed");
end Smoke;
