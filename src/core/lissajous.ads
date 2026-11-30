--  Item 3 (v0.3): Lissajous curves. A pen at x = sin (a' t + delta),
--  y = sin (b t) with a' = a + detune. For a whole-number ratio a : b the
--  curve closes after t = 2 pi / gcd (a, b); detuned it never closes and
--  slowly fills the box. Time crosses the integer interface as Tq,
--  millionths of the base period 2 pi. Pure, no heap (SPARK-ready).
with Real_Math; use Real_Math;

package Lissajous with Pure is

   subtype Ratio_Part is Positive range 1 .. 8;
   type Ratio is record
      A, B : Ratio_Part := 1;
   end record;

   subtype Ratio_Index is Natural range 0 .. 5;
   type Ratio_Table is array (Ratio_Index) of Ratio;
   Ratios : constant Ratio_Table := [(1, 1), (1, 2), (2, 3), (3, 4), (3, 5), (5, 4)];

   function Gcd (A, B : Ratio_Part) return Ratio_Part
     with Post => A mod Gcd'Result = 0 and then B mod Gcd'Result = 0
                  and then (for all D in Gcd'Result + 1 .. Integer'Min (A, B) =>
                              A mod D /= 0 or else B mod D /= 0);

   subtype Phase_Degrees is Integer range 0 .. 180;
   subtype Detune_Milli is Integer range -100 .. 100;     --  a' = a + detune / 1000
   Loop_Q    : constant := 1_000_000;                     --  Tq per base period 2 pi
   Max_Loops : constant := 2_000;
   subtype Time_Q is Integer range 0 .. Max_Loops * Loop_Q;

   type Point is record
      X, Y : Real := 0.0;
   end record;

   function Point_At (R : Ratio; Phase : Phase_Degrees; Detune : Detune_Milli; Tq : Time_Q) return Point
     with Post => abs Point_At'Result.X <= 1.0 and then abs Point_At'Result.Y <= 1.0;

   --  Base periods until the pen is back at the start: 1 when the ratio is
   --  whole (the curve repeats after 2 pi / gcd (a, b)), 0 = never.
   function Closing_Loops (Detune : Detune_Milli) return Natural
     with Post => (if Detune /= 0 then Closing_Loops'Result = 0 else Closing_Loops'Result >= 1);

   --  Returns to the start so far, or -1 when the curve does not close.
   function Returns (Detune : Detune_Milli; Tq : Time_Q) return Integer
     with Post => (if Detune /= 0 then Returns'Result = -1
                   else Returns'Result = Tq / (Loop_Q * Closing_Loops (Detune)));

   --  The two tones: 110 Hz times a' (Which = 0) or b (Which = 1), so the
   --  ratio is heard; detuned, nearby partials beat.
   subtype Which_Tone is Natural range 0 .. 1;
   function Tone_Millihertz (R : Ratio; Detune : Detune_Milli; Which : Which_Tone) return Positive
     with Post => Tone_Millihertz'Result in 99_000 .. 900_000;

end Lissajous;
