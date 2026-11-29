package body Pi_Sound is

   type Semitone_Ratios is array (0 .. 11) of Real;
   Ratio : constant Semitone_Ratios :=
     [1.0, 1.0594630943592953, 1.122462048309373, 1.189207115002721,
      1.2599210498948732, 1.3348398541700344, 1.4142135623730951,
      1.4983070768766815, 1.5874010519681994, 1.681792830507429,
      1.7817974362806785, 1.8877486253633868];

   type Pentatonic is array (0 .. 4) of Semitones;
   Major_Pentatonic : constant Pentatonic := [0, 2, 4, 7, 9];

   function Pitch (F0 : Real; N : Semitones) return Real is
      F : Real := F0 * Ratio (N mod 12);
   begin
      for Octave in 1 .. N / 12 loop
         F := F * 2.0;
      end loop;
      return F;
   end Pitch;

   function Note_Step (K : Level) return Semitones is
     (12 * (K / 5) + Major_Pentatonic (K mod 5));

   function To_Millihertz (F : Real) return Millihertz is
     (Millihertz (Floor (F * 1000.0 + 0.5)));

   function Note_Millihertz (K : Level) return Millihertz is
     (To_Millihertz (Pitch (195.9977718, Note_Step (K))));

   function Beat_Millihertz (R : Shrink) return Millihertz is
      Root8 : constant Real := Sqrt (Sqrt (Sqrt (R)));
   begin
      return Millihertz'Max (1, To_Millihertz (8.0 * Root8));
   end Beat_Millihertz;

   function Drone_Millihertz (Z : Zoom_Step) return Millihertz is
     (To_Millihertz (Pitch (55.0, Z / 32)));

end Pi_Sound;
