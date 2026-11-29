--  Item 1 soundscape: the numbers behind the sounds, so the page's audio
--  follows the mathematics. JavaScript only plays these frequencies.
--  * A note per doubling: a major pentatonic step up from G3 (196 Hz), so 18
--    levels climb musically to B6 (about 1976 Hz) instead of 18 octaves.
--  * Beating: two tones apart by Beat_Millihertz, which follows the gap
--    between the pi bounds: 8 Hz at the hexagon, slowing to about 0.4 Hz at
--    786,432 sides as the bounds merge (eighth root of the shrink ratio, so
--    the change stays audible across ten orders of magnitude).
--  * A soft drone while dragging or zooming, a semitone higher for every two
--    octaves of zoom (A1, 55 Hz, up to F3).
with Real_Math;    use Real_Math;
with Polygon_Pi;   use Polygon_Pi;
with Polygon_View; use Polygon_View;

package Pi_Sound with Pure is

   subtype Semitones is Natural range 0 .. 48;

   --  F0 * 2 ** (N / 12), from a table of the twelve semitone ratios.
   function Pitch (F0 : Real; N : Semitones) return Real
     with Pre  => F0 in 20.0 .. 1_000.0,
          Post => Pitch'Result >= F0 and then Pitch'Result <= F0 * 16.01;

   function Note_Step (K : Level) return Semitones
     with Post => (if K > 0 then Note_Step'Result > Note_Step (K - 1));

   subtype Millihertz is Positive range 1 .. 20_000_000;

   function Note_Millihertz (K : Level) return Millihertz
     with Post => Note_Millihertz'Result in 195_000 .. 2_000_000;

   --  R = (Outer - Inner) at this level / (Outer - Inner) for the hexagon.
   subtype Shrink is Real range 1.0E-30 .. 1.0;
   function Beat_Millihertz (R : Shrink) return Millihertz
     with Post => Beat_Millihertz'Result <= 8_000;

   function Drone_Millihertz (Z : Zoom_Step) return Millihertz
     with Post => Drone_Millihertz'Result in 55_000 .. 175_000;

end Pi_Sound;
