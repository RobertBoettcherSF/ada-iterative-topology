--  Item 1: Archimedes' polygons. Start from the regular hexagon around and
--  inside a circle of radius 1, double the number of sides 17 times
--  (6 -> 786_432) and squeeze pi between the two half-perimeters.
--  Geometry needs no trigonometry: every angle is 60 degrees halved
--  repeatedly, so half-angle square roots give all cosines and sines.
with Interfaces; use Interfaces;
with Real_Math;  use Real_Math;

package Polygon_Pi with Pure is

   Max_Level : constant := 17;                      --  6 * 2**17 = 786_432
   subtype Level is Natural range 0 .. Max_Level;
   subtype Side_Count is Positive range 6 .. 786_432;

   function Sides (K : Level) return Side_Count is (6 * 2 ** K)
     with Post => Sides'Result mod 6 = 0;

   --  Correct digits of pi (counting the leading 3) on which both bounds agree.
   subtype Digit_Count is Natural range 0 .. 16;

   type Row is record
      Sides  : Side_Count := 6;
      Inner  : Real := 3.0;      --  inscribed half-perimeter  (n sin (pi/n))
      Outer  : Real := 4.0;      --  circumscribed half-perimeter (n tan (pi/n))
      Agreed : Digit_Count := 0;
   end record;

   type Table is array (Level) of Row;

   --  Borchardt-Pfaff form of Archimedes' doubling, free of cancellation:
   --  Outer' = 2 Outer Inner / (Outer + Inner),  Inner' = Sqrt (Outer' Inner).
   function Build return Table
     with Post =>
       (for all K in Level =>
          Build'Result (K).Sides = Sides (K)
          and then Build'Result (K).Inner < Pi_Reference
          and then Pi_Reference < Build'Result (K).Outer
          and then (if K > 0 then
                      Build'Result (K).Inner > Build'Result (K - 1).Inner
                      and then Build'Result (K).Outer < Build'Result (K - 1).Outer
                      and then Build'Result (K).Agreed >= Build'Result (K - 1).Agreed));

   subtype Bound is Real range 3.0 .. 3.5;

   --  floor (X * 10**15): the integer digit followed by 15 decimals.
   function Scaled (X : Bound) return Integer_64
     with Post => Scaled'Result in 3_000_000_000_000_000 .. 3_500_000_000_000_000;

   function Agreed_Digits (Inner, Outer : Bound) return Digit_Count
     with Pre => Inner <= Outer;

   --  Geometry. Level L means 6 * 2**L sides; levels above Max_Level serve
   --  only to draw the circle as a polygon finer than a pixel.
   Max_Geo_Level : constant := 32;
   subtype Geo_Level is Natural range 0 .. Max_Geo_Level;
   subtype Vertex_Index is Integer_64 range 0 .. 6 * 2 ** Max_Geo_Level - 1;

   function Geo_Sides (L : Geo_Level) return Vertex_Index is (6 * 2 ** L - 1)
     with Post => Geo_Sides'Result >= 5;
   --  (the last valid index; the count is Geo_Sides (L) + 1)

   type Unit_Angle is record
      C, S : Real;               --  cosine and sine
   end record;

   type Angle_Table is array (Geo_Level) of Unit_Angle;
   --  Entry L: angle 60 degrees / 2**L, the central angle of level L.

   function Make_Angles return Angle_Table
     with Post => (for all L in Geo_Level =>
                     abs (Make_Angles'Result (L).C ** 2
                          + Make_Angles'Result (L).S ** 2 - 1.0) < 1.0E-14
                     and then Make_Angles'Result (L).C >= 0.5
                     and then Make_Angles'Result (L).S > 0.0);

   --  Gap between the polygons, as a fraction of the radius: from the
   --  middle of an inner edge (radius cos (theta/2)) out to the outer corner
   --  (radius 1 / cos (theta/2)), i.e. 1/c - c = s**2 / c, free of
   --  cancellation. Each doubling shrinks it about four times.
   function Edge_Gap (A : Angle_Table; K : Level) return Real is
     (A (K + 1).S ** 2 / A (K + 1).C)
     with Post => Edge_Gap'Result > 0.0 and then Edge_Gap'Result < 0.3;

   type Point is record
      X, Y : Real;
   end record;

   --  Vertex I of the inscribed polygon of level L (radius 1), or, when
   --  Circumscribed, the vertex between edges I and I+1 of the outer polygon
   --  (angle (I + 1/2) * theta, radius 1 / cos (theta / 2)).
   function Vertex (A : Angle_Table; L : Geo_Level; I : Vertex_Index;
                    Circumscribed : Boolean) return Point
     with Pre  => I <= Geo_Sides (L)
                  and then (if Circumscribed then L < Max_Geo_Level),
          Post => abs (Vertex'Result.X) <= 1.2 and then abs (Vertex'Result.Y) <= 1.2;

   --  Index of the inscribed vertex of level L nearest in angle to (X, Y),
   --  found by bisection with cross products (no arctangent).
   function Nearest_Index (A : Angle_Table; L : Geo_Level; X, Y : Real)
                           return Vertex_Index
     with Pre  => X ** 2 + Y ** 2 > 0.0,
          Post => Nearest_Index'Result <= Geo_Sides (L);

end Polygon_Pi;
