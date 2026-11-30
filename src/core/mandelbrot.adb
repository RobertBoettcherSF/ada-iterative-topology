package body Mandelbrot is

   function Escape (Z0x, Z0y, Cx, Cy : Plane; Max : Iter_Count) return Escape_Count is
      X  : Real := Z0x;
      Y  : Real := Z0y;
      Xn : Real;
   begin
      for N in 1 .. Max loop
         Xn := X * X - Y * Y + Cx;
         Y := 2.0 * X * Y + Cy;
         X := Xn;
         if X * X + Y * Y > 4.0 then
            return N;
         end if;
      end loop;
      return 0;
   end Escape;

   function Mandel (Cx, Cy : Plane; Max : Iter_Count) return Escape_Count is
     (if In_Main_Bulbs (Cx, Cy) then 0 else Escape (0.0, 0.0, Cx, Cy, Max));

   type Octave_Fraction is array (0 .. 15) of Real;
   Fraction : constant Octave_Fraction :=
     [1.0, 1.0442737824274138, 1.0905077326652577, 1.1387886347566916,
      1.189207115002721, 1.241857812073484, 1.2968395546510096,
      1.3542555469368927, 1.4142135623730951, 1.4768261459394993,
      1.5422108254079407, 1.6104903319492543, 1.681792830507429,
      1.7562521603732995, 1.8340080864093424, 1.9152065613971474];

   function Pow2 (Z : Zoom_Step) return Real is
      R : Real := Fraction (Z mod 16);
   begin
      for Octave in 1 .. Z / 16 loop
         R := R * 2.0;
      end loop;
      return R;
   end Pow2;

   procedure Orbit (Z0x, Z0y, Cx, Cy : Plane; Pts : out Orbit_Points; Last : out Orbit_Index; Escaped : out Boolean) is
   begin
      Pts := [others => (0.0, 0.0)];
      Pts (0) := (Z0x, Z0y);
      Last := 0;
      Escaped := Abs2 (Z0x, Z0y) > 4.0;
      while Last < Max_Orbit and then Abs2 (Pts (Last).X, Pts (Last).Y) <= 10_000.0 loop
         declare
            P : constant Point := Pts (Last);
         begin
            Last := Last + 1;
            Pts (Last) := (P.X * P.X - P.Y * P.Y + Cx, 2.0 * P.X * P.Y + Cy);
         end;
         if Abs2 (Pts (Last).X, Pts (Last).Y) > 4.0 then
            Escaped := True;
         end if;
      end loop;
      --  Report the escape at the last point shown.
      if Escaped and then Abs2 (Pts (Last).X, Pts (Last).Y) <= 4.0 then
         Escaped := False;
      end if;
   end Orbit;

   procedure Find_Cycle (Cx, Cy : Plane; Period : out Period_Count; Cycle : out Cycle_Points) is
      X, Y : Real := 0.0;
      Xn   : Real;
   begin
      Period := 0;
      Cycle := [others => (0.0, 0.0)];
      for N in 1 .. Settle loop
         Xn := X * X - Y * Y + Cx;
         Y := 2.0 * X * Y + Cy;
         X := Xn;
         if X * X + Y * Y > 4.0 then
            return;
         end if;
      end loop;
      declare
         Sx : constant Real := X;
         Sy : constant Real := Y;
      begin
         for P in 1 .. Max_Period loop
            Xn := X * X - Y * Y + Cx;
            Y := 2.0 * X * Y + Cy;
            X := Xn;
            if X * X + Y * Y > 4.0 then
               return;
            end if;
            Cycle (P) := (X, Y);
            if Abs2 (X - Sx, Y - Sy) < 1.0E-18 then
               Period := P;
               return;
            end if;
         end loop;
      end;
   end Find_Cycle;

   type Semitones is array (0 .. 24) of Positive;
   --  Equal-tempered G3 .. G5 in millihertz.
   Freq : constant Semitones :=
     [196_000, 207_652, 220_000, 233_082, 246_942, 261_626, 277_183, 293_665, 311_127, 329_628,
      349_228, 369_994, 391_995, 415_305, 440_000, 466_164, 493_883, 523_251, 554_365, 587_330,
      622_254, 659_255, 698_456, 739_989, 783_991];
   type Scale_Steps is array (0 .. 10) of Natural;
   Penta : constant Scale_Steps := [0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24];

   function Note_Millihertz (X : Real) return Positive is
      T    : constant Real := (Real'Max (-2.0, Real'Min (2.0, X)) + 2.0) / 4.0 * 24.0;   --  0 .. 24
      Best : Natural := 0;
   begin
      for S of Penta loop
         if abs (Real (S) - T) < abs (Real (Best) - T) then
            Best := S;
         end if;
      end loop;
      return Freq (Best);
   end Note_Millihertz;

end Mandelbrot;
