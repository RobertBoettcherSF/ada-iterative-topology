--  Native runner (not the core: Text_IO is fine here).
--    it --version   version line
--    it pi          Archimedes' table, human readable
--    it collatz [n] steps, peak and record holder for some starts (or for n)
--    it mandelbrot  a text picture of the set and some known points
--    it riemann     stereographic projection and Moebius maps, checked
--    it hopf        Hopf fibres: tori, the line through infinity, linking, checked
--    it raw         the same numbers and traced views through Host_API,
--                   compared line by line with tests/wasm_raw.js
with Ada.Command_Line;   use Ada.Command_Line;
with Ada.Text_IO;        use Ada.Text_IO;
with Host_API;           use Host_API;
with Iterative_Topology;
with Mandelbrot;
with Raw_Report;
with Real_Math;
with Riemann;
with Hopf;
with Ada.Long_Float_Text_IO;

procedure It_Cli is

   function Img (N : Integer) return String is
      S : constant String := Integer'Image (N);
   begin
      return (if N < 0 then S else S (S'First + 1 .. S'Last));
   end Img;

   function Pad5 (N : Integer) return String is
      S : constant String := Img (N);
   begin
      return [1 .. 5 - S'Length => '0'] & S;
   end Pad5;

   function Value (K, Which : Integer) return String is
     (Img (PP_Chunk (K, Which, 0)) & "." & Pad5 (PP_Chunk (K, Which, 1))
      & Pad5 (PP_Chunk (K, Which, 2)) & Pad5 (PP_Chunk (K, Which, 3)));

   function Pad6 (N : Integer) return String is
      S : constant String := Img (N);
   begin
      return [1 .. 6 - S'Length => '0'] & S;
   end Pad6;

   Ignore : Integer;

   procedure Usage is
   begin
      Put_Line ("usage: it --version | pi | epicycles | lissajous | collatz [n] | mandelbrot | riemann | hopf | raw");
      Set_Exit_Status (Failure);
   end Usage;

begin
   if Argument_Count not in 1 .. 2 or else (Argument_Count = 2 and then Argument (1) /= "collatz") then
      Usage;
      return;
   end if;
   Init;
   if Argument (1) = "--version" then
      Put_Line ("ada-iterative-topology v" & Img (Iterative_Topology.Version_Major)
                & "." & Img (Iterative_Topology.Version_Minor)
                & (if Host_API.Version_Patch = 0 then ""      --  D-005: vX.Y when the patch is 0
                   else "." & Img (Host_API.Version_Patch)));
   elsif Argument (1) = "pi" then
      Put_Line ("Archimedes: polygons inside and outside a circle of radius 1");
      Put_Line ("level      sides  inside (n sin pi/n)  outside (n tan pi/n)  agreed digits");
      for K in 0 .. PP_Levels - 1 loop
         declare
            L : constant String := Img (K);
            N : constant String := Img (PP_Sides (K));
         begin
            Put_Line ([1 .. 5 - L'Length => ' '] & L & [1 .. 11 - N'Length => ' '] & N
                      & "  " & Value (K, 0) & "    " & Value (K, 1)
                      & "    " & Img (PP_Agreed (K)));
         end;
      end loop;
      Put_Line ("pi = 3.141592653589793... (the agreed digits are pi's: pi lies between the bounds)");
   elsif Argument (1) = "epicycles" then
      Put_Line ("Epicycles: largest distance from the drawing of k circles to the 401 samples");
      Put_Line ("(fraction of the half-size of the drawing)");
      Put_Line ("curve      k=1        k=3        k=10       k=30       k=100      k=401");
      for Curve in 0 .. EP_Curves - 1 loop
         EP_Set_Curve (Curve);
         declare
            Names : constant array (0 .. 3) of String (1 .. 8) :=
              ["infinity", "square  ", "heart   ", "star    "];
            Ks    : constant array (1 .. 6) of Integer := [1, 3, 10, 30, 100, 401];
         begin
            Put (Names (Curve));
            for K of Ks loop
               declare
                  M : constant Integer := EP_Error (K, 0);
                  E : constant Integer := EP_Error (K, 1);
                  S : constant String := Img (M / 100) & "." & Img (M / 10 mod 10) & Img (M mod 10) & "e" & Img (E);
               begin
                  Put ("   " & (if M = 0 then "0       " else S & (1 .. Integer'Max (0, 8 - S'Length) => ' ')));
               end;
            end loop;
            New_Line;
         end;
      end loop;
      EP_Set_Curve (0);
   elsif Argument (1) = "lissajous" then
      Put_Line ("Lissajous: x = sin (a t + 90 deg), y = sin (b t); pen position in 1/16 px (box half-side "
                & Img (LI_Box) & ")");
      Put_Line ("ratio  tones (mHz)          start          after 1 period   after 1 period, detuned +0.03");
      for R in 0 .. LI_Ratios - 1 loop
         LI_Set_Ratio (R);
         LI_Set_Detune (0);
         declare
            Line : constant String :=
              Img (LI_Part (R, 0)) & ":" & Img (LI_Part (R, 1)) & "    " & Img (LI_Tone_Mhz (0)) & " " & Img (LI_Tone_Mhz (1))
              & "    " & Img (LI_Point (0, 0)) & "," & Img (LI_Point (0, 1))
              & "    " & Img (LI_Point (1_000_000, 0)) & "," & Img (LI_Point (1_000_000, 1));
         begin
            LI_Set_Detune (30);
            Put_Line (Line & "        " & Img (LI_Point (1_000_000, 0)) & "," & Img (LI_Point (1_000_000, 1)));
         end;
      end loop;
      LI_Set_Ratio (2);
      LI_Set_Detune (0);
   elsif Argument (1) = "collatz" then
      Put_Line ("Collatz: halve an even n, else 3n + 1, until 1 (64-bit; stops rather than overflow)");
      Put_Line ("start                 steps  peak (at step)                       record below 10^digits");
      declare
         function Big (P2, P1, P0 : Integer) return String is
           (if P2 > 0 then Img (P2) & Pad6 (P1) & Pad6 (P0) elsif P1 > 0 then Img (P1) & Pad6 (P0) else Img (P0));
         procedure Show (P2, P1, P0 : Integer) is
         begin
            if CZ_Set_Start (P2, P1, P0) /= 0 then
               Put_Line ("refused: starts are 1 .. " & Big (CZ_Max_Start (2), CZ_Max_Start (1), CZ_Max_Start (0)));
               Set_Exit_Status (Failure);
               return;
            end if;
            declare
               S : constant String := Big (CZ_Start (2), CZ_Start (1), CZ_Start (0));
               P : constant String := Big (CZ_Peak (2), CZ_Peak (1), CZ_Peak (0)) & " (" & Img (CZ_Peak_Step) & ")";
               R : constant String := Big (CZ_Record_Start (2), CZ_Record_Start (1), CZ_Record_Start (0))
                 & " (" & Img (CZ_Record_Steps) & " steps)" & (if CZ_Is_Record = 1 then ", a record itself" else "");
            begin
               if CZ_Result = 0 then
                  Put_Line (S & [1 .. Integer'Max (1, 22 - S'Length) => ' '] & Img (CZ_Steps)
                            & [1 .. 7 - Img (CZ_Steps)'Length => ' '] & P
                            & [1 .. Integer'Max (1, 37 - P'Length) => ' '] & R);
               else
                  Put_Line (S & [1 .. Integer'Max (1, 22 - S'Length) => ' '] & "stopped at step " & Img (CZ_Steps)
                            & (if CZ_Result = 1 then ": the next 3n + 1 would need more than 64 bits"
                               else ": step limit reached"));
               end if;
            end;
         end Show;
      begin
         if Argument_Count = 2 then
            declare
               A : constant String := Argument (2);
               V : Long_Long_Integer := 0;
            begin
               if A'Length = 0 or else A'Length > 15 or else (for some C of A => C not in '0' .. '9') then
                  Put_Line ("refused: give a whole number 1 .. 999999999999999");
                  Set_Exit_Status (Failure);
                  return;
               end if;
               for C of A loop
                  V := V * 10 + Long_Long_Integer (Character'Pos (C) - Character'Pos ('0'));
               end loop;
               Show (Integer (V / 10 ** 12), Integer (V / 10 ** 6 mod 10 ** 6), Integer (V mod 10 ** 6));
            end;
         else
            Show (0, 0, 1);
            Show (0, 0, 27);
            Show (0, 0, 97);
            Show (0, 0, 871);
            Show (0, 0, 837_799);
            Show (0, 63, 728_127);
            Show (0, 8_528, 817_511);
            Show (0, 12_327, 829_503);
            Show (942, 488_749, 153_153);
            Show (999, 999_999, 999_999);
         end if;
         Ignore := CZ_Set_Start (0, 0, 27);
      end;
   elsif Argument (1) = "mandelbrot" then
      Put_Line ("Mandelbrot: z -> z^2 + c from z = 0; '#' never escapes (200 steps), else . : + * by escape time");
      declare
         use Real_Math;
         Cols : constant := 72;
         Rows : constant := 28;
      begin
         for R in 0 .. Rows - 1 loop
            for C in 0 .. Cols - 1 loop
               declare
                  Cx : constant Real := -2.2 + 3.0 * (Real (C) + 0.5) / Real (Cols);
                  Cy : constant Real := 1.2 - 2.4 * (Real (R) + 0.5) / Real (Rows);
                  N  : constant Mandelbrot.Escape_Count := Mandelbrot.Mandel (Cx, Cy, 200);
               begin
                  Put (if N = 0 then '#' elsif N <= 2 then ' ' elsif N <= 4 then '.' elsif N <= 8 then ':'
                       elsif N <= 20 then '+' else '*');
               end;
            end loop;
            New_Line;
         end loop;
         Put_Line ("c                      escapes at step   loop it settles into");
         declare
            type Known is record
               X, Y : Real;
               Name : String (1 .. 22);
            end record;
            List : constant array (1 .. 8) of Known :=
              [(0.0, 0.0, "0                     "), (-1.0, 0.0, "-1                    "),
               (-0.1225611668766536, 0.7448617666197442, "rabbit -0.1226+0.7449i"),
               (-1.75488, 0.0, "mini-brot -1.75488    "), (-1.3107, 0.0, "-1.3107               "),
               (0.25, 0.0, "0.25 (cusp)           "), (1.0, 0.0, "1                     "),
               (0.0, 1.0, "i                     ")];
            P   : Mandelbrot.Period_Count;
            Cyc : Mandelbrot.Cycle_Points;
         begin
            for K of List loop
               declare
                  N : constant Mandelbrot.Escape_Count := Mandelbrot.Mandel (K.X, K.Y, 20_000);
               begin
                  Mandelbrot.Find_Cycle (K.X, K.Y, P, Cyc);
                  Put_Line (K.Name & " " & (if N = 0 then "never (inside)    " else Img (N) & [1 .. 18 - Img (N)'Length => ' '])
                            & (if P > 0 then Img (P) & " point" & (if P = 1 then "" else "s")
                               elsif N > 0 then "-" else "none found (slow near the edge)"));
               end;
            end loop;
         end;
      end;
   elsif Argument (1) = "riemann" then
      declare
         use Real_Math;
         use Riemann;
         function F (X : Real; Aft : Natural := 4) return String is
            S : String (1 .. 30);
         begin
            Ada.Long_Float_Text_IO.Put (S, X, Aft => Aft, Exp => 0);
            for I in S'Range loop
               if S (I) /= ' ' then
                  return S (I .. S'Last);
               end if;
            end loop;
            return S;
         end F;
         function E (X : Real) return String is
            S : String (1 .. 30);
         begin
            Ada.Long_Float_Text_IO.Put (S, X, Aft => 2, Exp => 3);
            for I in S'Range loop
               if S (I) /= ' ' then
                  return S (I .. S'Last);
               end if;
            end loop;
            return S;
         end E;
         function Pad (S : String; N : Positive) return String is
           (S & [1 .. Integer'Max (1, N - S'Length) => ' ']);
         type Row is record
            Name : String (1 .. 8);
            P    : Ext;
         end record;
         Rows : constant array (1 .. 8) of Row :=
           [("0       ", Finite ((0.0, 0.0))), ("1       ", Finite ((1.0, 0.0))), ("i       ", Finite ((0.0, 1.0))),
            ("2       ", Finite ((2.0, 0.0))), ("10      ", Finite ((10.0, 0.0))), ("100     ", Finite ((100.0, 0.0))),
            ("10^6    ", Finite ((1.0E6, 0.0))), ("infinity", Infinity)];
         Inv    : constant Mobius := ((0.0, 0.0), (1.0, 0.0), (1.0, 0.0), (0.0, 0.0));
         Cayley : constant Mobius := ((1.0, 0.0), (0.0, -1.0), (1.0, 0.0), (0.0, 1.0));
         Worst  : Real := 0.0;
      begin
         Put_Line ("Riemann sphere: z = x + iy -> (2x, 2y, |z|^2 - 1) / (1 + |z|^2); the north pole is infinity");
         Put_Line ("z         on the sphere (X, Y, Z)              distance to the north pole");
         for R of Rows loop
            declare
               S : constant Vec3 := To_Sphere (R.P);
            begin
               Put_Line (R.Name & "  " & Pad ("(" & F (S.X) & ", " & F (S.Y) & ", " & F (S.Z) & ")", 36)
                         & E (Pole_Distance (R.P)));
            end;
         end loop;
         for K in 1 .. 200 loop          --  1/z is the half turn (X, Y, Z) -> (X, -Y, -Z)
            declare
               Z : constant Ext := Finite ((0.37 * Real (K mod 17) - 3.0, 0.21 * Real (K mod 23) - 2.0));
               A : constant Vec3 := To_Sphere (Z);
               B : constant Vec3 := To_Sphere (Apply (Inv, Z));
            begin
               Worst := Real'Max (Worst, Real'Max (abs (B.X - A.X), Real'Max (abs (B.Y + A.Y), abs (B.Z + A.Z))));
            end;
         end loop;
         Put_Line ("1/z swaps 0 and infinity: 1/0 = " & (if Apply (Inv, Finite ((0.0, 0.0))).Inf then "infinity" else "?")
                   & ", 1/infinity = " & F (Apply (Inv, Infinity).Z.Re, 1)
                   & "; it turns the sphere half round the real axis (largest miss " & E (Worst) & ")");
         declare
            C : constant Chain := Chain_Of (Cayley);
            Names : constant array (Step_Kind) of String (1 .. 15) := ["shift          ", "turn and scale ", "flip 1/z       "];
         begin
            Put ("(z - i) / (z + i) is animated as" & C.Count'Image & " steps:");
            for I in 1 .. C.Count loop
               Put (" " & Names (C.Steps (I).Kind) (1 .. (if C.Steps (I).Kind = Turn_Scale then 14 elsif C.Steps (I).Kind = Flip then 8 else 5))
                    & (if I < C.Count then "," else ""));
            end loop;
            New_Line;
            Worst := 0.0;
            for K in -20 .. 20 loop
               declare
                  P : constant Ext := Finite ((0.5 * Real (K), 0.0));
                  A : constant Vec3 := To_Sphere (Run (C, 1.0, P));
                  B : constant Vec3 := To_Sphere (Apply (Cayley, P));
               begin
                  Worst := Real'Max (Worst, Sqrt (Norm2 ((A.X - B.X, A.Y - B.Y, A.Z - B.Z))));
               end;
            end loop;
            Put_Line ("the steps end on the map (largest miss on the sphere " & E (Worst) & "); it sends i -> 0, -i -> infinity, "
                      & "infinity -> " & F (Apply (Cayley, Infinity).Z.Re, 1) & " and the real line onto the unit circle");
         end;
      end;
   elsif Argument (1) = "hopf" then
      declare
         use Real_Math;
         use Riemann;
         use Hopf;
         function E (X : Real) return String is
            S : String (1 .. 30);
         begin
            Ada.Long_Float_Text_IO.Put (S, X, Aft => 2, Exp => 3);
            for I in S'Range loop
               if S (I) /= ' ' then
                  return S (I .. S'Last);
               end if;
            end loop;
            return S;
         end E;
         Miss_Map, Miss_Torus, Miss_Clifford, Miss_Line, Miss_Circle : Real := 0.0;
         Lk_One, Lk_Other, Lk_Close : Natural := 0;
         Seed : Long_Long_Integer := 7;
         function Rnd return Real is
         begin
            Seed := (Seed * 1_103_515_245 + 12_345) mod 2_147_483_648;
            return Real (Seed) / 2_147_483_648.0;
         end Rnd;
         function Random_Point return Vec3 is
            Z : constant Real := 2.0 * Rnd - 1.0;
            R : constant Real := Sqrt (Real'Max (0.0, 1.0 - Z * Z));
            Lon : constant Real := 2.0 * Pi * Rnd;
         begin
            return Scale (1.0 / Sqrt (R * R + Z * Z), (R * Cos (Lon), R * Sin (Lon), Z));
         end Random_Point;
         N_Inf : constant Boolean := Ring_Point ((0.0, 0.0, 1.0), 0.0, 0.0).Inf;
      begin
         Put_Line ("Hopf fibration: (z1, z2) on S3 -> (2 z1 conj z2, |z1|^2 - |z2|^2) on S2; each fibre is a great circle");
         for Lat in -6 .. 6 loop
            for Lon in 0 .. 11 loop
               declare
                  P : constant Vec3 := From_Lat_Lon (Real (Lat) * Pi / 12.5, Real (Lon) * Pi / 6.0);
               begin
                  for K in 0 .. 47 loop
                     declare
                        Q : constant Quaternion := Fibre_Point (P, 2.0 * Pi * Real (K) / 48.0);
                        H : constant Vec3 := Hopf_Map (Q);
                     begin
                        Miss_Map := Real'Max (Miss_Map, Sqrt (Norm2 (H - P)));
                        Miss_Torus := Real'Max (Miss_Torus, abs (Q.W * Q.W + Q.X * Q.X - (1.0 + P.Z) / 2.0));
                        if Lat = 0 then
                           Miss_Clifford := Real'Max (Miss_Clifford, abs (Q.W * Q.W + Q.X * Q.X - 0.5) + abs (Q.Y * Q.Y + Q.Z * Q.Z - 0.5));
                        end if;
                     end;
                  end loop;
               end;
            end loop;
         end loop;
         Put_Line ("the fibre over every point maps back to it (largest miss " & E (Miss_Map) & ")");
         Put_Line ("fibres over a latitude z lie on the torus |z1|^2 = (1 + z)/2 (largest miss " & E (Miss_Torus)
                   & "); over the equator on the Clifford torus |z1|^2 = |z2|^2 = 1/2 (" & E (Miss_Clifford) & ")");
         for K in 1 .. 95 loop
            declare
               L : constant Point3 := Ring_Point ((0.0, 0.0, 1.0), 2.0 * Pi * Real (K) / 96.0, 0.0);
               C : constant Point3 := Ring_Point ((0.0, 0.0, -1.0), 2.0 * Pi * Real (K) / 96.0, 0.0);
            begin
               Miss_Line := Real'Max (Miss_Line, abs L.V.Y + abs L.V.Z);
               Miss_Circle := Real'Max (Miss_Circle, abs (Norm2 (C.V) - 1.0) + abs C.V.X);
            end;
         end loop;
         Put_Line ("projected from (1, 0, 0, 0): the north pole's fibre is the x axis, a line through infinity (off it by "
                   & E (Miss_Line) & ", at infinity at t = 0: " & (if N_Inf then "yes" else "no")
                   & "); the south pole's is the unit circle in the yz plane (" & E (Miss_Circle) & ")");
         for K in 1 .. 300 loop
            declare
               L : constant Integer := Linking (Random_Point, Random_Point, Real (K mod 3) * 1.3);
            begin
               if L = 1 then
                  Lk_One := Lk_One + 1;
               elsif L = Too_Close then
                  Lk_Close := Lk_Close + 1;
               else
                  Lk_Other := Lk_Other + 1;
               end if;
            end;
         end loop;
         Put_Line ("linking numbers of 300 random pairs of fibres (turns 0, 74.5 and 149 degrees): 1 for" & Lk_One'Image
                   & ", too close to tell" & Lk_Close'Image & ", anything else" & Lk_Other'Image);
         Put_Line ("two circles side by side: linking number"
                   & Integer'Image (Disc_Linking ((1.0, 0.0, 0.0), (0.0, 1.0, 0.0), (-1.0, 0.0, 0.0),
                                                  [for K in Sample_Index => (False, (3.0 + Cos (2.0 * Pi * Real (K) / Real (Lk_Samples)), 0.0,
                                                                                    Sin (2.0 * Pi * Real (K) / Real (Lk_Samples))))])));
      end;
   elsif Argument (1) = "raw" then
      Raw_Report.Print;
   else
      Usage;
   end if;
end It_Cli;
