--  Item 1: what the page shows. A view (centre, zoom, canvas size) and the
--  polygons and circle traced into clipped screen segments, so JavaScript
--  only strokes lines. Zoom is in sixteenths of an octave, so the edge of
--  the 786_432-gon can be brought up to finger size; binary64 limits the
--  deepest zoom (about 5E-15 units per pixel).
with Interfaces; use Interfaces;
with Real_Math;  use Real_Math;
with Polygon_Pi; use Polygon_Pi;

package Polygon_View with Pure is

   subtype Pixels is Positive range 1 .. 8_192;
   Max_Zoom : constant := 16 * 40;
   subtype Zoom_Step is Natural range 0 .. Max_Zoom;
   subtype Zoom_Delta is Integer range -Max_Zoom .. Max_Zoom;
   subtype Centre_Coord is Real range -2.0 .. 2.0;

   type View is record
      Cx, Cy : Centre_Coord := 0.0;
      Zoom   : Zoom_Step := 0;
      W, H   : Pixels := 390;
   end record;

   function Default_View (W, H : Pixels) return View is
     ((Cx => 0.0, Cy => 0.0, Zoom => 0, W => W, H => H));

   --  2 ** (Z / 16)
   function Pow2 (Z : Zoom_Step) return Real
     with Post => Pow2'Result >= 1.0 and then Pow2'Result <= 2.0 ** 41;

   --  Screen pixels per unit length (the circle has radius 1).
   function Scale (V : View) return Real is
     (0.42 * Real (Integer'Min (V.W, V.H)) * Pow2 (V.Zoom))
     with Post => Scale'Result > 0.0;

   subtype Drag is Integer range -100_000 .. 100_000;

   procedure Pan (V : in out View; Dx, Dy : Drag)
     with Post => V.Zoom = V'Old.Zoom and then V.W = V'Old.W and then V.H = V'Old.H;

   --  Zoom by D sixteenths of an octave, keeping the point under the
   --  finger (Px, Py) fixed on screen.
   procedure Zoom_At (V : in out View; Px, Py : Drag; D : Zoom_Delta)
     with Post => V.W = V'Old.W and then V.H = V'Old.H;

   --  Zoom by D sixteenths of an octave about the middle of the screen: the
   --  centre stays exactly where it is (whole-circle view, v0.1.3).
   procedure Zoom_Centred (V : in out View; D : Zoom_Delta)
     with Post => V.Cx = V'Old.Cx and then V.Cy = V'Old.Cy
                  and then V.W = V'Old.W and then V.H = V'Old.H;

   --  Centre on the middle of edge 0 of level K and zoom until the inner
   --  edge, the circle and the outer corner fill most of the screen.
   procedure Zoom_To_Edge (V : in out View; A : Angle_Table; K : Level)
     with Post => V.W = V'Old.W and then V.H = V'Old.H;

   type Shape is (Circle, Inner, Outer);

   Max_Segments : constant := 4_096;
   subtype Screen_Coord is Integer range -20_000 .. 20_000;

   type Segment is record
      X1, Y1, X2, Y2 : Screen_Coord := 0;
   end record;

   type Segment_Array is array (1 .. Max_Segments) of Segment;
   subtype Segment_Count is Natural range 0 .. Max_Segments;

   type Trace_Result is record
      Count     : Segment_Count := 0;
      Level     : Geo_Level := 0;     --  polygon level actually traced
      Stride    : Integer_64 := 1;    --  every Stride-th vertex is drawn
      Error_Mpx : Natural := 0;       --  bound on what skipping costs, millipixels
   end record;

   --  Circle: traced as the coarsest polygon whose sag is under 1/4 pixel.
   procedure Trace (A : Angle_Table; V : View; K : Level; Which : Shape;
                    Segs : in out Segment_Array; R : out Trace_Result)
     with Post => R.Stride >= 1
                  and then (if Which /= Circle then R.Level = K);

   --  Where the magnifier looks: the middle of edge 0 of level K on the
   --  circle, in screen pixels of view V (clamped; Visible if on screen).
   procedure Edge_Mark (A : Angle_Table; V : View; K : Level;
                        X, Y : out Screen_Coord; Visible : out Boolean);

end Polygon_View;
