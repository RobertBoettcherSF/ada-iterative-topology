--  Native runner (not the core: Text_IO is fine here).
--    it --version   version line
--    it pi          Archimedes' table, human readable
--    it collatz [n] steps, peak and record holder for some starts (or for n)
--    it mandelbrot  a text picture of the set and some known points
--    it raw         the same numbers and traced views through Host_API,
--                   compared line by line with tests/wasm_raw.js
with Ada.Command_Line;   use Ada.Command_Line;
with Ada.Text_IO;        use Ada.Text_IO;
with Host_API;           use Host_API;
with Iterative_Topology;
with Mandelbrot;
with Raw_Report;
with Real_Math;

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
      Put_Line ("usage: it --version | pi | epicycles | lissajous | collatz [n] | mandelbrot | raw");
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
   elsif Argument (1) = "raw" then
      Raw_Report.Print;
   else
      Usage;
   end if;
end It_Cli;
