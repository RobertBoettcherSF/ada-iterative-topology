--  Item 2 (v0.2): a closed curve as a chain of rotating circles. N points
--  of the curve go through a discrete Fourier transform; each frequency is
--  a circle (its radius is the size of the coefficient), sorted largest
--  first; the tip of the first K circles at time T traces the curve.
--  Pure functions with contracts, no heap, no access types (SPARK-ready).
with Real_Math; use Real_Math;

package Epicycles with Pure is

   N        : constant := 401;            --  samples per curve = circles
   Max_Freq : constant := (N - 1) / 2;    --  frequencies -200 .. 200

   subtype Sample_Index is Natural range 0 .. N - 1;
   subtype Frequency is Integer range -Max_Freq .. Max_Freq;
   subtype Circle_Count is Positive range 1 .. N;
   subtype Chain_Length is Natural range 0 .. N;
   subtype Unit_Interval is Real range 0.0 .. 1.0;

   type Point is record
      X, Y : Real := 0.0;
   end record;

   --  W (M) = (cos, sin) of 2 pi M / N.
   type Twiddles is array (Sample_Index) of Point;
   function Make_Twiddles return Twiddles
     with Post => (for all M in Sample_Index =>
                     abs (Make_Twiddles'Result (M).X ** 2 + Make_Twiddles'Result (M).Y ** 2 - 1.0) <= 1.0E-14);

   type Curve_Kind is (Infinity, Square, Heart, Star);

   --  A point of the curve at parameter U (one loop for U in 0 .. 1); every
   --  curve fits in the square -1 .. 1.
   function Curve_Point (Kind : Curve_Kind; U : Unit_Interval) return Point
     with Post => abs Curve_Point'Result.X <= 1.0 and then abs Curve_Point'Result.Y <= 1.0;

   type Samples is array (Sample_Index) of Point;
   function Sample (Kind : Curve_Kind) return Samples
     with Post => (for all I in Sample_Index =>
                     abs Sample'Result (I).X <= 1.0 and then abs Sample'Result (I).Y <= 1.0);

   type Circle is record
      Freq   : Frequency := 0;
      Re, Im : Real := 0.0;        --  the coefficient: start point of the arm
      Radius : Nonneg := 0.0;
   end record;
   type Circles is array (Circle_Count) of Circle;

   --  c_f = 1/N * sum z_n e^(-2 pi i f n / N), f = -200 .. 200, sorted by
   --  radius (largest first; ties: smaller |f|, then positive f first).
   function Transform (S : Samples; W : Twiddles) return Circles
     with Post => (for all I in 1 .. N - 1 =>
                     Transform'Result (I).Radius >= Transform'Result (I + 1).Radius);

   --  The point reached after the first K circles at time T (K = 0: centre).
   function Partial (C : Circles; K : Chain_Length; T : Unit_Interval) return Point;

   --  The same at the sample times T = I / N, with exact table angles.
   function Sample_Tip (C : Circles; K : Chain_Length; W : Twiddles; I : Sample_Index) return Point;

   --  Largest distance between the K-circle tip and the samples.
   function Max_Error (C : Circles; K : Chain_Length; S : Samples; W : Twiddles) return Nonneg
     with Pre => (for all I in Sample_Index => abs S (I).X <= 1.0 and then abs S (I).Y <= 1.0);

   --  Sum of the first K radii: how far the tip can reach.
   function Reach (C : Circles; K : Chain_Length) return Nonneg;

   --  Tone for the tip (v0.2.1, a narrow sweep): 220 Hz (A3) at the centre
   --  to 330 Hz (E4, a fifth up) at full reach.
   subtype Ratio_Milli is Integer range 0 .. 1000;
   function Tone_Millihertz (R : Ratio_Milli) return Positive
     with Post => Tone_Millihertz'Result in 220_000 .. 330_000;

end Epicycles;
