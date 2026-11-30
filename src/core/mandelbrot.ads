--  Item 5 (v0.5): the Mandelbrot set and its Julia sets. c belongs to the
--  Mandelbrot set when the orbit of 0 under z -> z^2 + c stays bounded;
--  the picture colours every other c by its escape time (the first n with
--  |z_n| > 2). A Julia set fixes c and starts the orbit at the pixel.
--  IEEE binary64 with only + - * /, so native = WebAssembly. Pure, no heap.
with Real_Math; use Real_Math;

package Mandelbrot with Pure is

   --  The plane we look at; orbits are followed only while |z| <= 100.
   subtype Plane is Real range -4.0 .. 4.0;

   Max_Iter_Limit : constant := 20_000;
   subtype Iter_Count is Positive range 1 .. Max_Iter_Limit;
   subtype Escape_Count is Natural range 0 .. Max_Iter_Limit;   --  0 = never escaped

   function Abs2 (X, Y : Real) return Real is (X * X + Y * Y);

   --  The main cardioid and the period-2 disc: inside, no iteration needed.
   function In_Main_Bulbs (Cx, Cy : Plane) return Boolean is
     ((Abs2 (Cx - 0.25, Cy) * (Abs2 (Cx - 0.25, Cy) + (Cx - 0.25)) <= 0.25 * Cy * Cy)
      or else Abs2 (Cx + 1.0, Cy) <= 0.0625);

   --  First n in 1 .. Max with |z_n|^2 > 4 for z_0 = Z0, z_{k+1} = z_k^2 + c;
   --  0 when none (the point counts as inside).
   function Escape (Z0x, Z0y, Cx, Cy : Plane; Max : Iter_Count) return Escape_Count
     with Post => (if Escape'Result = 1 then Abs2 (Z0x * Z0x - Z0y * Z0y + Cx, 2.0 * Z0x * Z0y + Cy) > 4.0);

   --  The Mandelbrot escape time (z_0 = 0); the bulbs are skipped.
   function Mandel (Cx, Cy : Plane; Max : Iter_Count) return Escape_Count
     with Post => (if In_Main_Bulbs (Cx, Cy) then Mandel'Result = 0)
                  and then (if Abs2 (Cx, Cy) > 4.0 then Mandel'Result = 1);

   --  Zoom in sixteenths of an octave; past 2^42 binary64 runs out of digits
   --  (a pixel would be a few units in the last place).
   Max_Zoom : constant := 16 * 42;
   subtype Zoom_Step is Integer range 0 .. Max_Zoom;
   function Pow2 (Z : Zoom_Step) return Real          --  2 ** (Z / 16)
     with Post => Pow2'Result >= 1.0 and then Pow2'Result <= 2.0 ** 42;

   --  Iterations grow with the zoom so deep views keep their detail.
   function Iterations_For (Z : Zoom_Step) return Iter_Count is
     (Integer'Min (Max_Iter_Limit, 200 + 3 * Z + Z * Z / 256));

   --  The orbit of z_0 (0 for the Mandelbrot set) under c, until it passes
   --  |z| = 100 (that point included) or Max_Orbit steps.
   Max_Orbit : constant := 400;
   subtype Orbit_Index is Natural range 0 .. Max_Orbit;
   type Point is record
      X, Y : Real := 0.0;
   end record;
   type Orbit_Points is array (Orbit_Index) of Point;
   procedure Orbit (Z0x, Z0y, Cx, Cy : Plane; Pts : out Orbit_Points; Last : out Orbit_Index; Escaped : out Boolean)
     with Post => Pts (0) = (Z0x, Z0y)
                  and then (for all I in 1 .. Last =>
                              Pts (I) = (Pts (I - 1).X * Pts (I - 1).X - Pts (I - 1).Y * Pts (I - 1).Y + Cx,
                                         2.0 * Pts (I - 1).X * Pts (I - 1).Y + Cy))
                  and then (if Escaped then Abs2 (Pts (Last).X, Pts (Last).Y) > 4.0)
                  and then (for all I in 0 .. Last - 1 => Abs2 (Pts (I).X, Pts (I).Y) <= 10_000.0);

   --  The loop an inside orbit settles into: after Settle steps, the smallest
   --  p <= Max_Period with |z_{n+p} - z_n| < 1e-9; 0 when it escapes or no
   --  short loop shows (near the boundary orbits settle slowly).
   Settle     : constant := 5_000;
   Max_Period : constant := 64;
   subtype Period_Count is Natural range 0 .. Max_Period;
   type Cycle_Points is array (1 .. Max_Period) of Point;
   procedure Find_Cycle (Cx, Cy : Plane; Period : out Period_Count; Cycle : out Cycle_Points)
     with Post => (if Period > 0 then
                     (for all I in 1 .. Period => Abs2 (Cycle (I).X, Cycle (I).Y) <= 4.0));

   --  A note for an orbit point: Re z from -2 .. 2 over two octaves of a
   --  pentatonic scale from G3 (196 Hz), in millihertz.
   function Note_Millihertz (X : Real) return Positive
     with Post => Note_Millihertz'Result in 196_000 .. 784_000;

end Mandelbrot;
