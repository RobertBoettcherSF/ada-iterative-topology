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
with Mandelbrot;
with Riemann;
with Host_API.Sphere;
with Hopf;
with Host_API.Hopf;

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
   type Real_List is array (Positive range <>) of Real;
   type Int_List is array (Positive range <>) of Integer;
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
   Check (ABI_Version = 9 and then Version_Major = 0 and then Version_Minor = 7
          and then Version_Patch = 1, "versions 0.7.1, ABI 9");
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

   --  Mandelbrot (v0.5)
   declare
      use Mandelbrot;
      Pts     : Orbit_Points;
      Last    : Orbit_Index;
      Esc     : Boolean;
      Period  : Period_Count;
      Cyc     : Cycle_Points;
      Same    : Boolean := True;
      type Known is record
         X, Y : Real;
         P    : Period_Count;
      end record;
      type Known_List is array (Positive range <>) of Known;
      Loops : constant Known_List :=
        [(0.0, 0.0, 1), (-1.0, 0.0, 2), (-0.12256_11668_76653_6, 0.74486_17666_19744_2, 3), (-1.75488, 0.0, 3),
         (-1.3107, 0.0, 4), (-0.5, 0.0, 1), (0.3, 0.0, 0), (1.0, 1.0, 0)];
   begin
      Check (Mandel (0.0, 0.0, 1_000) = 0 and then Mandel (-1.0, 0.0, 1_000) = 0 and then Mandel (-2.0, 0.0, 1_000) = 0
             and then Mandel (0.25, 0.0, 1_000) = 0, "0, -1, -2 and 0.25 are inside");
      Check (Mandel (1.0, 0.0, 1_000) = 3, "1 escapes at step 3 (0, 1, 2, 5)");
      Check (Mandel (0.0, 1.0, 5_000) = 0 and then not In_Main_Bulbs (0.0, 1.0), "i is inside (0, i, -1 + i, -i, -1 + i, ...)");
      Check (Mandel (-2.0001, 0.0, 1_000) > 0 and then Mandel (0.26, 0.0, 1_000) > 0 and then Mandel (3.0, 0.0, 10) = 1
             and then Mandel (0.0, 2.1, 10) = 1, "-2.0001, 0.26, 3 and 2.1i escape");
      Check (In_Main_Bulbs (0.0, 0.0) and then In_Main_Bulbs (-1.0, 0.0) and then In_Main_Bulbs (-0.9, 0.1) and then In_Main_Bulbs (-0.5, 0.5)
             and then not In_Main_Bulbs (-0.75, 0.2) and then not In_Main_Bulbs (0.3, 0.0), "main cardioid and period-2 disc");
      for I in 0 .. 40 loop
         for J in 0 .. 30 loop
            declare
               X : constant Real := -2.2 + 3.0 * Real (I) / 40.0;
               Y : constant Real := -1.2 + 2.4 * Real (J) / 30.0;
               E : constant Escape_Count := Escape (0.0, 0.0, X, Y, 2_000);
            begin
               Same := Same and then (if In_Main_Bulbs (X, Y) then E = 0 else Mandel (X, Y, 2_000) = E);
            end;
         end loop;
      end loop;
      Check (Same, "the bulb shortcut never changes an answer (41 x 31 grid, 2,000 iterations)");
      Check (Escape (0.0, 0.0, -1.0, 0.0, 300) = 0 and then Escape (2.0, 0.0, -1.0, 0.0, 300) = 1
             and then Escape (0.99, 0.0, 0.0, 0.0, 300) = 0 and then Escape (1.01, 0.0, 0.0, 0.0, 300) > 0,
             "Julia sets: c = -1 keeps 0, loses 2; c = 0 is the unit disc");
      Orbit (0.0, 0.0, -1.0, 0.0, Pts, Last, Esc);
      Check (Last = Max_Orbit and then not Esc and then Pts (1) = (-1.0, 0.0) and then Pts (2) = (0.0, 0.0)
             and then Pts (Max_Orbit) = (0.0, 0.0), "orbit of -1: 0, -1, 0, -1, ...");
      Orbit (0.0, 0.0, 1.0, 0.0, Pts, Last, Esc);
      Check (Esc and then Last = 5 and then Pts (3) = (5.0, 0.0) and then Pts (5) = (677.0, 0.0),
             "orbit of 1 flies away: 0, 1, 2, 5, 26, 677");
      for K of Loops loop
         Find_Cycle (K.X, K.Y, Period, Cyc);
         Check (Period = K.P, "loop of" & Real'Image (K.X) & Real'Image (K.Y) & ":" & Period'Image);
      end loop;
      Find_Cycle (-1.0, 0.0, Period, Cyc);
      Check (Cyc (1) = (-1.0, 0.0) or else Cyc (1) = (0.0, 0.0), "the loop of -1 is 0, -1");
      Check (Mandelbrot.Pow2 (0) = 1.0 and then Mandelbrot.Pow2 (16) = 2.0 and then Mandelbrot.Pow2 (8) = 1.4142135623730951
             and then Mandelbrot.Pow2 (Mandelbrot.Max_Zoom) = 2.0 ** 42, "Pow2");
      Check (Iterations_For (0) = 200 and then Iterations_For (160) > Iterations_For (16)
             and then Iterations_For (Mandelbrot.Max_Zoom) = 200 + 3 * 672 + 672 * 672 / 256, "iterations grow with the zoom");
      Check (Note_Millihertz (-2.0) = 196_000 and then Note_Millihertz (2.0) = 783_991 and then Note_Millihertz (0.0) = 391_995
             and then Note_Millihertz (-9.0) = 196_000, "notes: Re z from -2 .. 2 over two pentatonic octaves");
   end;

   --  Host_API Mandelbrot
   Check (MD_Width = 390 and then MD_Zoom = 0 and then MD_Iterations = 200 and then MD_Presets = 3
          and then MD_Max_Zoom = 672, "md defaults");
   Check (MD_Period = 3 and then MD_Orbit_Escaped = 0 and then MD_Orbit_Len = 401, "md picked point: the rabbit, a loop of 3");
   MD_Set_Size (100, 80);
   Check (MD_Width = 100 and then MD_Height = 80, "md_set_size");
   MD_Set_Size (2_000, 2_000);
   MD_Set_Size (0, 10);
   Check (MD_Width = 100 and then MD_Height = 80, "md_set_size refuses more than 2,000,000 pixels");
   declare
      type Pic is array (0 .. 7_999) of Integer;
      Full, Passes : Pic;
      Total : Integer := 0;
      Iters : constant Integer := MD_Begin;
   begin
      Check (Iters = 200 and then MD_Render (0, 80, 1, 0) = 8_000, "md full render: 8,000 pixels");
      for I in Pic'Range loop
         Full (I) := MD_Pixel (I);
      end loop;
      Total := MD_Render (0, 80, 8, 0) + MD_Render (0, 80, 4, 1) + MD_Render (0, 40, 2, 1) + MD_Render (40, 80, 2, 1)
               + MD_Render (0, 80, 1, 1);
      for I in Pic'Range loop
         Passes (I) := MD_Pixel (I);
      end loop;
      Check (Total = 8_000 and then Passes = Full, "passes 8, 4, 2, 1 compute every pixel once and give the full picture");
      Check (MD_Render (0, 81, 1, 0) = -1 and then MD_Render (0, 80, 3, 0) /= -1 and then MD_Render (0, 80, 17, 0) = -1
             and then MD_Pixel (8_000) = -1, "md_render and md_pixel bounds");
      Check (Full (40 * 100 + 50) = 0 and then Full (0) > 0, "home view: centre inside, corner outside");
   end;
   --  -1 sits at x = 50 + (-1 + 0.75) / pixel with pixel = max (3.2 / 100, 2.6 / 80) = 0.0325
   MD_Pick (16 * 50 - Integer (16.0 * 0.25 / 0.0325), 16 * 40);
   Check (MD_Period = 2 and then MD_Coord (2, 3) = 1 and then MD_Coord (2, 2) = 999 and then MD_Coord (2, 1) = 843_750
          and then MD_Coord (3, 2) = 0, "md_pick near -1 (-0.99984375): a loop of 2, read back as digits");
   Check (MD_Orbit_Point (0, 0) = 16 * 50 + Integer (16.0 * 0.75 / 0.0325) and then MD_Orbit_Point (0, 1) = 16 * 40
          and then MD_Orbit_Note (1) = 293_665 and then MD_Cycle_Note (1) > 0 and then MD_Cycle_Note (3) = -1,
          "md orbit on screen, notes");
   MD_Pick (16 * 50 + Integer (16.0 * 1.75 / 0.0325), 16 * 40);
   Check (MD_Orbit_Escaped = 1 and then MD_Period = 0 and then MD_Orbit_Len = 6 and then MD_Pick_Escape = 2, "md_pick just right of 1 (|z2|^2 > 4): escapes at step 2");
   MD_Pan (160, 0);
   Check (MD_Preview (0) = 160 and then MD_Preview (1) = 0 and then MD_Preview (2) = 1_000_000, "md_pan: the old picture moves 10 px");
   MD_Home;
   Check (MD_Begin = 200 and then MD_Preview (0) = 0, "md_home");
   MD_Zoom_At (16 * 20, 16 * 30, 16);
   Check (MD_Zoom = 16 and then MD_Preview (2) = 2_000_000 and then MD_Preview (0) = 16 * 30 and then MD_Preview (1) = 16 * 10,
          "md_zoom_at doubles about the finger: the old picture scales x2 about it");
   for K in 1 .. 10 loop
      MD_Zoom_At (16 * 50, 16 * 40, 160);
   end loop;
   Check (MD_Zoom = 672 and then MD_Pixel_Size (0) = 739 and then MD_Pixel_Size (1) = -15, "md zoom stops at 2^42 (pixel 7.39e-15 at 100 px)");
   MD_Zoom_At (0, 0, 161);
   MD_Pan (2_000_000, 0);
   Check (MD_Zoom = 672, "md refuses out-of-range moves");
   MD_Preset (2);
   Check (MD_Zoom = 96 and then MD_Escape_At (16 * 50, 16 * 40) = 0, "mini-brot preset: its centre is inside");
   MD_Pick (16 * 50, 16 * 40);
   Check (MD_Period = 3, "the mini-brot's centre loops with period 3");
   MD_Preset (0);
   Check (MD_Zoom = 96 and then MD_Coord (0, 3) = 1, "Seahorse Valley preset");
   MD_Preset (3);
   Check (MD_Zoom = 96, "md_preset refuses unknown presets");
   JL_Set_Size (60, 60);
   Check (JL_Begin = 300 and then JL_Render (0, 60, 1, 0) = 3_600 and then JL_Pixel (30 * 60 + 30) = 0 and then JL_Pixel (0) > 0
          and then JL_Pixel (3_600) = -1, "Julia set of -1 (last pick: the mini-brot centre): centre inside, corner outside");
   MD_Home;
   MD_Set_Size (390, 390);


   --  Real_Math v0.6: Exp, Ln, Arctan2
   declare
      E1    : constant Real := 2.71828_18284_59045_23536;
      Worst : Real := 0.0;
      X     : Real;
   begin
      Check (Exp (0.0) = 1.0 and then abs (Exp (1.0) - E1) <= 4.5E-16 and then abs (Exp (-1.0) * Exp (1.0) - 1.0) <= 4.5E-16,
             "Exp (0) = 1, Exp (1) = e, Exp (-1) Exp (1) = 1");
      Check (abs (Exp (10.0) / 22_026.46579_48067_17 - 1.0) <= 1.0E-15 and then Exp (-200.0) > 0.0
             and then abs (Exp (200.0) / 7.225_973_768_125_749E86 - 1.0) <= 1.0E-14, "Exp (10), Exp (+-200)");
      Check (Ln (1.0) = 0.0 and then abs (Ln (E1) - 1.0) <= 2.3E-16 and then abs (Ln (2.0) - 0.69314_71805_59945_3) <= 1.2E-16
             and then abs (Ln (1.0E200) - 460.517_018_598_809_1) <= 1.0E-12 and then abs (Ln (1.0E-200) + 460.517_018_598_809_1) <= 1.0E-12,
             "Ln (1), Ln (e), Ln (2), Ln (1e+-200)");
      for K in 0 .. 108 loop
         X := -20.0 + 0.37 * Real (K);
         Worst := Real'Max (Worst, abs (Ln (Exp (X)) - X) / Real'Max (1.0, abs X));
      end loop;
      Check (Worst <= 1.0E-15, "Ln (Exp (x)) = x for x = -20 .. 20");
      Check (Arctan2 (0.0, 1.0) = 0.0 and then Arctan2 (1.0, 0.0) = Half_Pi and then Arctan2 (0.0, -1.0) = Pi
             and then Arctan2 (-1.0, 0.0) = -Half_Pi and then Arctan2 (0.0, 0.0) = 0.0,
             "Arctan2 on the axes");
      Check (abs (Arctan2 (1.0, 1.0) - Pi / 4.0) <= 2.0E-16 and then abs (Arctan2 (1.0, -1.0) - 0.75 * Pi) <= 4.5E-16
             and then abs (Arctan2 (-1.0, -1.0) + 0.75 * Pi) <= 4.5E-16
             and then abs (Arctan2 (1.0, 1.73205_08075_68877_29) - Pi / 6.0) <= 2.0E-16, "Arctan2: 45, 135, -135 and 30 degrees");
      Worst := 0.0;
      for K in 1 .. 719 loop
         X := -Pi + Pi * Real (K) / 360.0;
         Worst := Real'Max (Worst, abs (Arctan2 (Sin (X), Cos (X)) - X));
      end loop;
      Check (Worst <= 1.0E-15, "Arctan2 (sin a, cos a) = a around the circle");
   end;

   --  Riemann (item 6)
   declare
      use Riemann;
      function Pt (Re, Im : Real) return Ext is (Finite ((Re, Im)));
      function Chord (P, Q : Vec3) return Real is (Sqrt (Norm2 ((P.X - Q.X, P.Y - Q.Y, P.Z - Q.Z))));
      function Close (P, Q : Ext; Tol : Real := 1.0E-12) return Boolean is (Chord (To_Sphere (P), To_Sphere (Q)) <= Tol);
      function Cross (A, B : Vec3) return Vec3 is ((A.Y * B.Z - A.Z * B.Y, A.Z * B.X - A.X * B.Z, A.X * B.Y - A.Y * B.X));
      function Dot (A, B : Vec3) return Real is (A.X * B.X + A.Y * B.Y + A.Z * B.Z);
      function Minus (A, B : Vec3) return Vec3 is ((A.X - B.X, A.Y - B.Y, A.Z - B.Z));
      --  All points of a curve's image on one plane (a circle on the sphere); through N or not.
      type Ext_List is array (Positive range <>) of Ext;
      function Coplanar (L : Ext_List; Through_N : out Boolean) return Boolean is
         A : constant Vec3 := To_Sphere (L (L'First));
         N : constant Vec3 := Cross (Minus (To_Sphere (L (L'First + L'Length / 3)), A), Minus (To_Sphere (L (L'First + 2 * L'Length / 3)), A));
         Len : constant Real := Sqrt (Norm2 (N));
         Ok  : Boolean := Len > 1.0E-6;
      begin
         for P of L loop
            Ok := Ok and then abs (Dot (N, Minus (To_Sphere (P), A))) <= 1.0E-11 * Len;
         end loop;
         Through_N := abs (Dot (N, Minus (North, A))) <= 1.0E-11 * Len;
         return Ok;
      end Coplanar;
      Cayley : constant Mobius := ((1.0, 0.0), (0.0, -1.0), (1.0, 0.0), (0.0, 1.0));     --  (z - i) / (z + i)
      Inv    : constant Mobius := ((0.0, 0.0), (1.0, 0.0), (1.0, 0.0), (0.0, 0.0));
      S      : Vec3;
      Worst  : Real := 0.0;
      Thru   : Boolean;
      Line   : Ext_List (1 .. 40);
      Circ   : Ext_List (1 .. 40);
      Sn, Cs : Unit_Range;
   begin
      Check (To_Sphere (Pt (0.0, 0.0)) = (0.0, 0.0, -1.0) and then To_Sphere (Pt (1.0, 0.0)) = (1.0, 0.0, 0.0)
             and then To_Sphere (Pt (0.0, 1.0)) = (0.0, 1.0, 0.0) and then To_Sphere (Infinity) = North,
             "stereographic: 0 -> south pole, 1 and i -> equator, infinity -> north pole");
      for K in 0 .. 359 loop
         Sin_Cos (Real (K) * Pi / 180.0, Sn, Cs);
         Worst := Real'Max (Worst, abs To_Sphere (Pt (Cs, Sn)).Z);
      end loop;
      Check (Worst <= 1.0E-15, "the unit circle lands on the equator");
      Worst := 0.0;
      for I in -6 .. 6 loop
         for J in -6 .. 6 loop
            declare
               Z : constant Ext := Pt (0.7 * Real (I) ** 3, -0.3 * Real (J));
               B : constant Ext := To_Plane (To_Sphere (Z));
            begin
               Worst := Real'Max (Worst, Max_Norm (B.Z - Z.Z) / Real'Max (1.0, Max_Norm (Z.Z)));
            end;
         end loop;
      end loop;
      Check (Worst <= 1.0E-13, "back from the sphere: To_Plane (To_Sphere (z)) = z");
      Check (To_Plane (North).Inf and then To_Plane ((0.0, 0.0, -1.0)) = Pt (0.0, 0.0) and then Finite ((2.0E150, 0.0)).Inf,
             "To_Plane: north pole is infinity, south pole 0; beyond 1e150 counts as infinity");
      Check (abs (Pole_Distance (Pt (1.0E6, 0.0)) - 2.0E-6) <= 1.0E-18 and then Pole_Distance (Infinity) = 0.0
             and then abs (Pole_Distance (Pt (1.0, 0.0)) - Sqrt (2.0)) <= 3.0E-16
             and then Pole_Distance (Pt (10.0, 0.0)) > Pole_Distance (Pt (100.0, 0.0))
             and then Pole_Distance (Pt (100.0, 0.0)) > Pole_Distance (Pt (1.0E3, 0.0)),
             "far points come close to the north pole: 2 / sqrt (1 + |z|^2)");
      --  a line becomes a circle through N; a circle one that misses N
      for K in 1 .. 40 loop
         Line (K) := Pt (1.5, -50.0 + 2.5 * Real (K) - 0.37);
         Sin_Cos (Real (K) * 0.157, Sn, Cs);
         Circ (K) := Pt (1.2 + 0.5 * Cs, 0.9 + 0.5 * Sn);
      end loop;
      Check (Coplanar (Line, Thru) and then Thru, "the line Re z = 1.5 becomes a circle through the north pole");
      Check (Coplanar (Circ, Thru) and then not Thru, "a circle in the plane becomes a circle missing the north pole");
      --  Moebius maps
      Check (Apply (Inv, Pt (0.0, 0.0)).Inf and then Apply (Inv, Infinity) = Pt (0.0, 0.0) and then Apply (Inv, Pt (2.0, 0.0)) = Pt (0.5, 0.0),
             "1/z swaps 0 and infinity");
      Worst := 0.0;
      for K in 1 .. 40 loop
         declare
            A : constant Vec3 := To_Sphere (Circ (K));
            B : constant Vec3 := To_Sphere (Apply (Inv, Circ (K)));
         begin
            Worst := Real'Max (Worst, Chord (B, (A.X, -A.Y, -A.Z)));
         end;
      end loop;
      Check (Worst <= 1.0E-15, "1/z turns the sphere half round the real axis: (X, Y, Z) -> (X, -Y, -Z)");
      Check (Is_Map (Cayley) and then Close (Apply (Cayley, Pt (0.0, 1.0)), Pt (0.0, 0.0)) and then Apply (Cayley, Pt (0.0, -1.0)).Inf
             and then Close (Apply (Cayley, Infinity), Pt (1.0, 0.0)) and then Close (Apply (Cayley, Pt (0.0, 0.0)), Pt (-1.0, 0.0)),
             "(z - i) / (z + i): i -> 0, -i -> infinity, infinity -> 1, 0 -> -1");
      Worst := 0.0;
      for K in -20 .. 20 loop
         Worst := Real'Max (Worst, abs (Abs2 (Apply (Cayley, Pt (0.37 * Real (K), 0.0)).Z) - 1.0));
      end loop;
      Check (Worst <= 1.0E-14, "(z - i) / (z + i) sends the real line onto the unit circle");
      declare
         Img : Ext_List (1 .. 40);
      begin
         for K in 1 .. 40 loop
            Img (K) := Apply (Cayley, Circ (K));
         end loop;
         Check (Coplanar (Img, Thru), "a Moebius map keeps circles circles");
      end;
      Check (not Is_Map (((1.0, 0.0), (2.0, 0.0), (2.0, 0.0), (4.0, 0.0))), "a d - b c = 0 is not a map");
      --  the animation chains
      declare
         Maps : constant array (1 .. 5) of Mobius :=
           [Inv, ((1.0, 0.0), (1.0, 0.5), (0.0, 0.0), (1.0, 0.0)), ((1.06, 1.06), (0.0, 0.0), (0.0, 0.0), (1.0, 0.0)), Cayley,
            ((2.0, -1.0), (0.5, 3.0), (0.0, 0.0), (-1.5, 0.25))];
         Counts : constant array (1 .. 5) of Natural := [1, 1, 1, 4, 2];
         Pts : constant Ext_List := [Pt (0.0, 0.0), Pt (1.0, 0.0), Pt (-0.3, 2.2), Infinity, Pt (0.0, -1.0), Pt (40.0, -7.0)];
         Ok_Counts : Boolean := True;
         Ok_Zero   : Boolean := True;
      begin
         Worst := 0.0;
         for I in Maps'Range loop
            declare
               C : constant Chain := Chain_Of (Maps (I));
            begin
               Ok_Counts := Ok_Counts and then C.Count = Counts (I);
               for P of Pts loop
                  Worst := Real'Max (Worst, Chord (To_Sphere (Run (C, 1.0, P)), To_Sphere (Apply (Maps (I), P))));
                  Worst := Real'Max (Worst, Chord (To_Sphere (Apply (Matrix_At (C, 1.0), P)), To_Sphere (Apply (Maps (I), P))));
                  for T of Real_List'[0.3, 0.71] loop
                     Worst := Real'Max (Worst, Chord (To_Sphere (Run (C, T, P)), To_Sphere (Apply (Matrix_At (C, T), P))));
                  end loop;
                  Ok_Zero := Ok_Zero and then Run (C, 0.0, P) = P;
               end loop;
            end;
         end loop;
         Check (Ok_Counts, "chains: 1/z, z + a, a z one step each; (z - i)/(z + i) four; c = 0 two");
         Check (Worst <= 1.0E-12, "each chain ends exactly on its map, and Matrix_At agrees with Run on the way");
         Check (Ok_Zero, "at time 0 every chain is the identity");
      end;
      Check (Close (Partial (Flip_Step, 0.5, Pt (0.0, 0.0)), Pt (0.0, 1.0), 1.0E-15)
             or else Close (Partial (Flip_Step, 0.5, Pt (0.0, 0.0)), Pt (0.0, -1.0), 1.0E-15),
             "half a flip takes the south pole to the equator at +-i");
      Worst := 0.0;
      for K in 1 .. 39 loop
         Worst := Real'Max (Worst, abs (Chord (To_Sphere (Partial (Flip_Step, 0.37, Circ (K))), To_Sphere (Partial (Flip_Step, 0.37, Line (K))))
                                        - Chord (To_Sphere (Circ (K)), To_Sphere (Line (K)))));
      end loop;
      Check (Worst <= 1.0E-14, "every moment of the flip is a rigid turn of the sphere (distances kept)");
      Check (Close (Partial (Make_Turn_Scale ((4.0, 0.0)), 0.5, Pt (1.0, 0.0)), Pt (2.0, 0.0), 1.0E-15)
             and then Close (Partial (Make_Turn_Scale ((0.0, 1.0)), 0.5, Pt (1.0, 0.0)), Pt (Sqrt (0.5), Sqrt (0.5)), 1.0E-15)
             and then Partial (Make_Turn_Scale ((0.0, 1.0)), 1.0, Pt (1.0, 0.0)) = Pt (0.0, 1.0),
             "turn and scale: halfway to x4 is x2, halfway to i is e^(i pi/4), the end is exact");
      Check (Height_Note (-1.0) = 196_000 and then Height_Note (1.0) >= 783_000 and then Height_Note (0.0) > Height_Note (-0.5)
             and then Height_Note (0.5) > Height_Note (0.0), "notes rise with height on the sphere");
      S := To_Sphere (Pt (Exp (-6.0), 0.0));
      Check (S.Z < -0.9999 and then To_Sphere (Pt (Exp (6.0), 0.0)).Z > 0.9999, "the loxodrome's ends sit next to the poles");
   end;

   --  Host_API.Sphere (rs_*), natively
   declare
      use Host_API.Sphere;
      N_Before : Integer;
      Ignore   : Integer;
      Total    : Integer;
      function Layer_Count (L : Natural) return Natural is
         C : Natural := 0;
      begin
         for I in 0 .. Total - 1 loop
            if RS_Vertex (I, 2) / 4 mod 16 = L then
               C := C + 1;
            end if;
         end loop;
         return C;
      end Layer_Count;
      function Hidden_Count return Natural is
         C : Natural := 0;
      begin
         for I in 0 .. Total - 1 loop
            if RS_Vertex (I, 2) / 2 mod 2 = 1 then
               C := C + 1;
            end if;
         end loop;
         return C;
      end Hidden_Count;
   begin
      RS_Set_Size (400, 400);
      Check (RS_View (0) = -2_500 and then RS_View (1) = 2_800 and then RS_View (2) = 16 and then RS_View (5) = 16 * 200
             and then RS_View (7) = 16 * 120 and then RS_Map = 0 and then RS_Shape = 0 and then RS_Point (0) = 0,
             "rs defaults: yaw -25, pitch 28, x1, radius 120 px at 400 px, grid, no map, no point");
      Total := RS_Frame;
      Check (Total > 1_000 and then Total < 24_576 and then Layer_Count (3) > 0 and then Layer_Count (4) = 10 * 129
             and then Layer_Count (5) = 0 and then Layer_Count (7) = 0 and then Layer_Count (0) = 12 * 37 + 4 * 73
             and then Layer_Count (1) = 73 and then Layer_Count (6) = 0,
             "rs_frame: wire, equator, grid and the shape on plane and sphere");
      Check (Hidden_Count > 100 and then Hidden_Count < Total - 100, "some lines hide behind the sphere, most do not");
      Check (RS_Vertex (0, 2) mod 2 = 1 and then RS_Vertex (Total, 0) = -1, "lines start with a pen-up; past the end is -1");
      RS_Rotate (500, 7_000);
      Check (RS_View (0) = -2_000 and then RS_View (1) = 8_900, "rs_rotate: pitch stops at 89 degrees");
      RS_Rotate (-17_000, -8_900);
      Check (RS_View (0) = 17_000 and then RS_View (1) = 0, "rs_rotate: yaw wraps round");
      RS_Home;
      declare
         X0 : constant Integer := RS_Marker (0, 0);
         Y0 : constant Integer := RS_Marker (0, 1);
      begin
         RS_Zoom_At (X0, Y0, 16);
         Check (RS_View (2) = 32 and then abs (RS_Marker (0, 0) - X0) <= 1 and then abs (RS_Marker (0, 1) - Y0) <= 1
                and then RS_View (7) = 16 * 240, "rs_zoom_at: twice the size, the north pole stays under the finger");
      end;
      RS_Zoom_At (0, 0, 64);
      Check (RS_View (2) = 64, "zoom stops at x8");
      RS_Home;
      RS_Pan (160, -320);
      Check (RS_View (5) = 16 * 210 and then RS_View (6) = 16 * 180, "rs_pan moves the picture");
      RS_Home;
      --  picking
      Check (RS_Pick (RS_View (5) + 2 * RS_View (7), RS_View (6)) = 1 and then RS_Point (0) = 1
             and then RS_Point (2) = 200 and then RS_Point (3) = 0, "a tap on the plane two radii right of the centre picks |z| = 2");
      Check (RS_Pick (RS_Marker (0, 0), RS_Marker (0, 1) + 8) = 2 and then RS_Point (1) = 0 and then RS_Point (4) > 9_900,
             "a tap just below the north pole picks a point on the sphere, very far out");
      Check (RS_Pick (-1_000_000, -1_000_000) = 0 and then RS_Pick (2_000_000, 0) = -1, "taps on nothing pick nothing");
      RS_Pick_Slide (5_000);
      Check (abs (RS_Point (2) - 100) <= 1 and then abs (RS_Point (4)) <= 1 and then abs (RS_Point (5) - 14_142) <= 1
             and then RS_Point (11) = 5_000, "slide halfway: |z| = 1, on the equator, sqrt 2 from the north pole");
      N_Before := RS_Point (5);
      for Milli of Int_List'[10_000, 100_000, 1_000_000, 1_000_000_000] loop
         Check (RS_Pick_Abs (Milli) = 0 and then RS_Point (5) < N_Before and then RS_Point (4) > 0, "the readout grows towards the pole:" & Milli'Image);
         N_Before := RS_Point (5);
      end loop;
      RS_Pick_Slide (10_000);
      Check (RS_Point (1) = 1 and then RS_Point (5) = 0 and then RS_Point (4) = 10_000 and then RS_Point (12) = -1
             and then RS_Marker (2, 3) = 0 and then RS_Marker (3, 3) = 1 and then RS_Marker (3, 0) = RS_Marker (0, 0),
             "slide to the end: z = infinity, the north pole");
      Check (RS_Pick_Abs (-1) = 0 and then RS_Point (1) = 1 and then RS_Pick_Abs (-2) = -1, "rs_pick_abs: -1 is infinity, -2 refused");
      --  maps
      RS_Set_Map (1);
      Ignore := RS_Pick_Abs (0);
      Check (RS_Steps = 1 and then RS_Step_Kind (1) = 2 and then RS_Point (4) = -10_000, "1/z: one flip; 0 sits on the south pole");
      RS_Set_T (5_000);
      Check (abs (RS_Point (4)) <= 1 and then abs (RS_Point (2) - 100) <= 1, "halfway through the flip 0 is on the equator");
      RS_Set_T (10_000);
      Total := RS_Frame;
      Check (RS_Point (1) = 1 and then Layer_Count (5) = 10 * 129 and then Layer_Count (6) = 0,
             "after 1/z the point 0 is at infinity; the shape before shows faintly");
      RS_Set_T (10_001);
      Check (RS_T = 10_000, "rs_set_t refuses out of range");
      Check (RS_Set_Shift (100, 50) = 0 and then RS_Set_Shift (301, 0) = -1 and then RS_Param (0) = 100, "rs_set_shift");
      RS_Set_Map (2);
      Check (RS_T = 0 and then RS_Steps = 1 and then RS_Step_Kind (1) = 0, "z + a: one shift, time back to 0");
      RS_Set_T (10_000);
      Check (RS_Point (6) = 100 and then RS_Point (7) = 0 and then RS_Point (8) = 500 and then RS_Point (9) = -1,
             "0 + (1 + 0.5i) shows as 1.00 + 5.00e-1 i");
      Check (RS_Pick (RS_Marker (2, 0), RS_Marker (2, 1)) = 1 and then abs (RS_Point (13)) <= 30 and then abs (RS_Point (14)) <= 30,
             "a tap on the shown point picks back (about) the point before the map");
      Check (RS_Set_Turn (160, 40) = 0 and then RS_Set_Turn (20, 0) = -1 and then RS_Set_Turn (100, 181) = -1, "rs_set_turn bounds");
      RS_Set_Map (3);
      Check (RS_Steps = 1 and then RS_Step_Kind (1) = 1, "a z: one turn and scale");
      Check (RS_Set_Mobius (100, 0, 100, 0, 100, 0, 100, 0) = -1 and then RS_Set_Mobius (1_001, 0, 0, 0, 0, 0, 100, 0) = -1
             and then RS_Param (4) = 100 and then RS_Param (7) = -100, "rs_set_mobius refuses a d - b c = 0 and out of range, keeps the map");
      RS_Set_Map (4);
      Check (RS_Steps = 4 and then RS_Step_Kind (1) = 0 and then RS_Step_Kind (2) = 2 and then RS_Step_Kind (3) = 1
             and then RS_Step_Kind (4) = 0, "(z - i)/(z + i): shift, flip, turn and scale, shift");
      Ignore := RS_Pick_Abs (-1);
      RS_Set_T (10_000);
      Check (RS_Point (1) = 0 and then RS_Point (6) = 100 and then RS_Point (7) = 0 and then abs (RS_Point (8)) <= 1,
             "(z - i)/(z + i) sends infinity to 1");
      --  presets and shapes
      Check (RS_Preset (0) = 0 and then RS_Shape = 1 and then RS_Highlight = 1 and then abs (RS_Point (4)) <= 1 and then RS_Map = 0,
             "preset: unit circle to equator");
      Check (RS_Preset (1) = 0 and then RS_Shape = 2 and then RS_Highlight = 3 and then RS_Point (2) = 250, "preset: line to circle");
      Check (RS_Preset (2) = 0 and then RS_Map = 1 and then RS_Point (4) = -10_000, "preset: swap 0 and infinity starts at 0");
      RS_Set_T (10_000);
      Check (RS_Point (1) = 1, "... and ends at infinity");
      Check (RS_Preset (3) = 0 and then RS_Shape = 4 and then RS_Map = 3 and then RS_Param (2) = 160 and then RS_Param (3) = 40,
             "preset: loxodrome (spiral, a = 1.6 at 40 degrees)");
      RS_Set_T (10_000);
      Total := RS_Frame;
      Check (Total < 24_576 and then Layer_Count (4) = 481 and then Layer_Count (5) = 481 and then Layer_Count (6) = 33,
             "the loxodrome and its image fit the buffer, with the pole line");
      Check (RS_Set_Shape (5) = -1 and then RS_Shape = 4 and then RS_Preset (4) = -1, "unknown shapes and presets refused");
      for K in 0 .. 3 loop
         Check (RS_Set_Shape (K) = 0 and then RS_Frame in 1_000 .. 24_575 and then RS_Curves > 0, "shape" & K'Image & " draws");
      end loop;
      Ignore := RS_Set_Shape (0);
      RS_Set_Map (0);
      RS_Pick_Clear;
      RS_Home;
      RS_Set_Size (390, 390);
   end;

   --  Hopf (item 7)
   declare
      use Riemann;
      use Hopf;
      Worst_Map, Worst_Torus, Worst_Unit : Real := 0.0;
      Seed : Unsigned_32 := 99;
      function Rnd return Real is
      begin
         Seed := Seed * 1_103_515_245 + 12_345;
         return Real (Shift_Right (Seed, 8)) / 16_777_216.0;
      end Rnd;
      function Random_Point return Vec3 is
         Z : constant Real := 2.0 * Rnd - 1.0;
         Lon : constant Real := 2.0 * Pi * Rnd;
         R : constant Real := Sqrt (Real'Max (0.0, 1.0 - Z * Z));
      begin
         return Scale (1.0 / Sqrt (R * R + Z * Z), (R * Cos (Lon), R * Sin (Lon), Z));
      end Random_Point;
      Ones, Misses : Natural := 0;
      function Circle_Ring (Cx, Cy, Cz : Real; Axis : Natural) return Ring_Samples is
        ([for K in Sample_Index =>
            (False, (case Axis is
                       when 0 => (Cx, Cy + Cos (2.0 * Pi * Real (K) / Real (Lk_Samples)), Cz + Sin (2.0 * Pi * Real (K) / Real (Lk_Samples))),
                       when others => (Cx + Cos (2.0 * Pi * Real (K) / Real (Lk_Samples)), Cy, Cz + Sin (2.0 * Pi * Real (K) / Real (Lk_Samples)))))]);
   begin
      Check (On_S2 (From_Lat_Lon (0.3, 1.2)) and then Norm2 (From_Lat_Lon (Half_Pi, 0.0) - (0.0, 0.0, 1.0)) < 1.0E-30,
             "From_Lat_Lon: on the sphere, latitude 90 is the north pole");
      for Lat in -9 .. 9 loop
         for Lon in 0 .. 7 loop
            declare
               P : constant Vec3 := From_Lat_Lon (Real (Lat) * Pi / 18.0, Real (Lon) * Pi / 4.0);
            begin
               for K in 0 .. 23 loop
                  declare
                     Q : constant Quaternion := Fibre_Point (P, 2.0 * Pi * Real (K) / 24.0);
                  begin
                     Worst_Map := Real'Max (Worst_Map, Norm2 (Hopf_Map (Q) - P));
                     Worst_Torus := Real'Max (Worst_Torus, abs (Q.W * Q.W + Q.X * Q.X - (1.0 + P.Z) / 2.0));
                     Worst_Unit := Real'Max (Worst_Unit, abs (Norm2 (Q) - 1.0));
                  end;
               end loop;
            end;
         end loop;
      end loop;
      Check (Worst_Map < 1.0E-28 and then Worst_Unit < 1.0E-15, "every fibre lies on S3 and maps back to its base point");
      Check (Worst_Torus < 1.0E-15, "fibres over a latitude z lie on the torus |z1|^2 = (1 + z)/2");
      Check (abs (Fibre_Point ((1.0, 0.0, 0.0), 0.7).W ** 2 + Fibre_Point ((1.0, 0.0, 0.0), 0.7).X ** 2 - 0.5) < 1.0E-15,
             "the equator's fibres: the Clifford torus |z1|^2 = 1/2");
      Check (Fibre_Point ((0.0, 0.0, -1.0), 1.0).W = 0.0 and then Fibre_Point ((0.0, 0.0, -1.0), 1.0).X = 0.0,
             "the south pole's fibre has z1 = 0");
      declare
         Q : constant Quaternion := (0.5, 0.5, 0.5, 0.5);
         R : constant Quaternion := Turn_WY (Q, 1.1);
      begin
         Check (abs (Norm2 (R) - 1.0) < 1.0E-15 and then R.X = 0.5 and then R.Z = 0.5 and then Turn_WY (R, -1.1).W - 0.5 < 1.0E-15,
                "Turn_WY turns only W and Y, and back");
      end;
      Check (Project ((1.0, 0.0, 0.0, 0.0)).Inf and then not Project ((0.0, 1.0, 0.0, 0.0)).Inf
             and then Project ((0.0, 1.0, 0.0, 0.0)).V = (1.0, 0.0, 0.0) and then Project ((-1.0, 0.0, 0.0, 0.0)).V = (0.0, 0.0, 0.0),
             "stereographic projection from (1, 0, 0, 0): the pole is infinity, (-1, 0, 0, 0) the origin");
      Check (Ring_Point ((0.0, 0.0, 1.0), 0.0, 0.0).Inf and then abs Ring_Point ((0.0, 0.0, 1.0), 2.0, 0.0).V.Y < 1.0E-15
             and then abs Ring_Point ((0.0, 0.0, 1.0), 2.0, 0.0).V.Z < 1.0E-15 and then Pole_Reach ((0.0, 0.0, 1.0), 0.0) = 1.0,
             "the north pole's fibre is the x axis, through infinity");
      Check (abs (Norm2 (Ring_Point ((0.0, 0.0, -1.0), 0.9, 0.0).V) - 1.0) < 1.0E-15 and then Pole_Reach ((0.0, 0.0, -1.0), 0.0) < 1.0E-15,
             "the south pole's fibre is the unit circle in the yz plane");
      Check (Pole_Reach ((0.0, 0.0, 1.0), 0.5) < 1.0 and then Pole_Reach (From_Lat_Lon (0.0, 0.0), 0.75 * Pi) > 1.0 - 1.0E-12,
             "turning S3 moves which fibre runs through infinity");
      for K in 1 .. 400 loop
         declare
            L : constant Integer := Linking (Random_Point, Random_Point, Real (K mod 5) * 1.25);
         begin
            if L = 1 then
               Ones := Ones + 1;
            elsif L /= Too_Close then
               Misses := Misses + 1;
            end if;
         end;
      end loop;
      Check (Ones >= 395 and then Misses = 0, "any two Hopf fibres link once (400 random pairs, five turns):" & Ones'Image);
      Check (Linking ((0.0, 0.0, 1.0), (0.0, 0.0, -1.0), 0.0) = 1 and then Linking ((0.0, 0.0, -1.0), (0.0, 0.0, 1.0), 0.0) = 1,
             "the line through infinity and the unit circle link once, either way round");
      Check (Linking ((1.0, 0.0, 0.0), (1.0, 0.0, 0.0), 0.0) = Too_Close
             and then Linking ((1.0, 0.0, 0.0), From_Lat_Lon (0.01, 0.0), 0.0) = Too_Close,
             "the same point, or one too near, cannot tell");
      Check (Disc_Linking ((1.0, 0.0, 0.0), (0.0, 1.0, 0.0), (-1.0, 0.0, 0.0), Circle_Ring (3.0, 0.0, 0.0, 1)) = 0,
             "circles side by side do not link");
      Check (abs Disc_Linking ((1.0, 0.0, 0.0), (0.0, 1.0, 0.0), (-1.0, 0.0, 0.0), Circle_Ring (1.0, 0.0, 0.0, 1)) = 1,
             "a circle through the disc links once");
      Check (Disc_Linking ((1.0, 0.0, 0.0), (0.0, 1.0, 0.0), (-1.0, 0.0, 0.0), Circle_Ring (1.0, 0.0, 0.0, 1))
             = -Disc_Linking ((-1.0, 0.0, 0.0), (0.0, 1.0, 0.0), (1.0, 0.0, 0.0), Circle_Ring (1.0, 0.0, 0.0, 1)),
             "turning one circle round changes the sign");
      Check (Norm2 (Turn_X ((0.0, 0.6, 0.8), Pi) - (0.0, -0.6, -0.8)) < 1.0E-30, "the flow turns half round the x axis");
   end;

   --  Host_API.Hopf (hf_*), natively
   declare
      use Host_API.Hopf;
      Ignore : Integer;
      N, Rings, Gaps, Band3, Band0 : Integer;
      Seen : array (0 .. 63) of Natural := [others => 0];
   begin
      Check (HF_Count = 16 and then HF_Last_Preset = 0 and then HF_Latitude = 30 and then HF_Per_Latitude = 16
             and then HF_Pair (0) = 0 and then HF_Pair (1) = 8 and then HF_Turn = 0 and then HF_T = 0 and then HF_Max = 64,
             "hf defaults: 16 rings round latitude 30, pair 1 and 9");
      Check (HF_View (0) = -2_500 and then HF_View (1) = 2_000 and then HF_View (2) = 16 and then HF_View (7) = 749
             and then HF_Base_View (2) = 1_075, "hf views: one unit is 46.8 px at 390 px, the base sphere 67.2 px in a 160 px square");
      Check (HF_Linking = 1 and then HF_All_Links (0) = 120 and then HF_All_Links (1) = 120 and then HF_All_Links (2) = 0,
             "the latitude's 120 pairs of rings all link once");
      N := HF_Frame;
      Rings := 0;
      Gaps := 0;
      Band0 := 0;
      Band3 := 0;
      for I in 0 .. N - 1 loop
         if HF_Vertex (I, 2) / 8 mod 8 = 1 then
            Rings := Rings + 1;
            Seen (HF_Vertex (I, 2) / 256) := Seen (HF_Vertex (I, 2) / 256) + 1;
            Band0 := Band0 + (if HF_Vertex (I, 2) / 2 mod 4 = 0 then 1 else 0);
            Band3 := Band3 + (if HF_Vertex (I, 2) / 2 mod 4 = 3 then 1 else 0);
            if HF_Vertex (I, 2) mod 2 = 1 then
               Gaps := Gaps + 1;
            end if;
         end if;
      end loop;
      Check (N = 195 + 16 * 161 and then Rings = 16 * 161 and then Gaps = 16 and then (for all K in 0 .. 15 => Seen (K) = 161),
             "hf_frame: the unit sphere and 16 closed rings of 161 points");
      Check (Band0 > 0 and then Band3 > 0 and then HF_Vertex (N, 0) = -1, "rings have parts in front and behind; past the end is -1");
      Check (HF_Base_Frame = 12 * 65 and then HF_Base_Vertex (0, 2) = 1, "hf_base_frame: wire, equator and the latitude circle");
      --  presets
      Check (HF_Preset (1) = 0 and then HF_Count = 48 and then HF_Pair (1) = 12 and then HF_Linking = 1, "preset: nested tori, 48 rings");
      Check (HF_Preset (2) = 0 and then HF_Count = 16 and then HF_All_Links (0) = 120 and then HF_All_Links (1) = 120,
             "preset: a great circle, its 16 rings (a Clifford torus) all linked");
      Check (HF_Preset (3) = 0 and then HF_Count = 8 and then HF_All_Links (0) = 28 and then HF_All_Links (1) = 28,
             "preset: 8 random points, all 28 pairs linked");
      Check (HF_Preset (4) = 0 and then HF_Count = 5 and then HF_Point (0, 10) = 10_000 and then HF_Point (4, 10) = 0
             and then HF_Linking = 1, "preset: the north pole's ring runs through infinity, the south pole's does not");
      N := HF_Frame;
      Rings := 0;
      for I in 0 .. N - 1 loop
         if HF_Vertex (I, 2) / 256 = 0 and then HF_Vertex (I, 2) / 8 mod 8 = 1 then
            Rings := Rings + 1;
         end if;
      end loop;
      Check (Rings > 100 and then Rings < 161, "... drawn as a line, cut where it leaves for infinity");
      Check (HF_Preset (5) = -1 and then HF_Last_Preset = 4, "unknown presets refused");
      --  settings
      Check (HF_Set_Latitude (47, 10) = -1 and then HF_Set_Latitude (90, 10) = -1 and then HF_Set_Latitude (45, 49) = -1
             and then HF_Set_Latitude (45, 0) = -1 and then HF_Count = 5, "latitude: multiples of 5 within 85, 1 .. 48 rings");
      Check (HF_Set_Latitude (-45, 12) = 0 and then HF_Count = 12 and then HF_Latitude = -45 and then HF_Point (3, 4) = -4_500
             and then HF_Point (3, 3) = 9_000 and then HF_Pair (1) = 6, "latitude -45 with 12 rings");
      Check (HF_Set_Latitude (0, 1) = 0 and then HF_Count = 1 and then HF_Linking = -99, "one ring has no pair");
      Check (HF_Set_Turn (360) = -1 and then HF_Set_Turn (-5) = -1 and then HF_Set_Turn (135) = 0 and then HF_Turn = 135,
             "turn of S3: 0 .. 359 degrees");
      Check (HF_Point (0, 10) >= 9_999, "a turn of 135 degrees sends the ring over (1, 0, 0) through infinity");
      Ignore := HF_Set_Turn (0);
      Ignore := HF_Preset (0);
      HF_Set_T (10_000);
      Check (HF_Point (0, 2) = -5_000 and then HF_Point (0, 4) = 3_000 and then HF_Linking = 1,
             "the flow turns the points half round (latitude 30 shows at -30), still linked");
      HF_Set_T (20_000);
      Check (HF_T = 10_000, "flow time out of range refused");
      HF_Set_T (0);
      --  placing and moving points on the base sphere
      HF_Base_Size (200);
      Check (HF_Add (16 * 100, 16 * 100) = 16 and then HF_Count = 17 and then HF_Pair (0) = 15 and then HF_Pair (1) = 16,
             "a tap on the base sphere adds a ring and pairs it with the last one");
      Check (HF_Add (16 * 2, 16 * 2) = -1 and then HF_Count = 17, "a tap beside the sphere adds nothing");
      Check (HF_Hit (HF_Point (16, 6), HF_Point (16, 7), 16 * 4) = 16 and then HF_Hit (16 * 2, 16 * 2, 16 * 4) = -1,
             "hf_hit finds the point under the finger");
      declare
         Lat0 : constant Integer := HF_Point (16, 4);
      begin
         Check (HF_Move (16, 16 * 100, 16 * 60) = 0 and then HF_Point (16, 4) > Lat0 + 1_000 and then HF_Last_Preset = -1,
                "dragging a point up moves it north");
      end;
      Check (HF_Move (16, 0, 0) = -1 and then HF_Move (40, 1_600, 1_600) = -1, "moves off the sphere or of no point refused");
      HF_Clear;
      Check (HF_Count = 0 and then HF_Linking = -99 and then HF_Frame = 195, "cleared: only the unit sphere");
      for K in 1 .. 64 loop
         Ignore := HF_Add_LL (100 * K - 3_000, 500 * K);
      end loop;
      Check (HF_Count = 64 and then HF_Add_LL (0, 0) = -2 and then HF_Add (1_600, 1_600) = -2 and then HF_Frame <= 11_000,
             "64 rings at most, and they fit the buffer");
      Check (HF_Set_Pair (3, 3) = -1 and then HF_Set_Pair (3, 64) = -1 and then HF_Set_Pair (3, 40) = 0 and then HF_Pair (1) = 40,
             "pairs: two different rings");
      --  view
      HF_Rotate (0, 10_000);
      Check (HF_View (1) = 8_900, "pitch stops at 89 degrees");
      HF_Zoom_At (16 * 195, 16 * 195, 16);
      Check (HF_View (2) = 32 and then HF_View (7) = 1_498, "zoom in an octave");
      HF_Pan (160, -320);
      Check (HF_View (3) = 160 and then HF_View (4) = -320, "pan");
      HF_Base_Rotate (4_000, 0);
      Check (HF_Base_View (0) = 1_000, "the base sphere turns too");
      HF_Home;
      Check (HF_View (0) = -2_500 and then HF_View (2) = 16 and then HF_Base_View (0) = -3_000, "home");
      HF_Base_Size (160);
      Ignore := HF_Preset (0);
   end;

   Put_Line ("smoke:" & Checks'Image & " checks passed");
end Smoke;
