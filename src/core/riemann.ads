--  Item 6 (v0.6): the Riemann sphere. The complex plane is the equator
--  plane of the unit sphere; stereographic projection from the north pole
--  N = (0, 0, 1) sends z to the second point where the line from N through z
--  meets the sphere. The unit circle lands on the equator, 0 on the south
--  pole, and points far away approach N, which stands for infinity.
--  Moebius maps (a z + b) / (c z + d) are exactly the maps of the plane
--  that move the sphere's circles to circles; they are animated here as
--  chains of simple steps (shift, turn-and-scale, the flip z -> 1 / z).
--  IEEE binary64 with + - * / and our own Real_Math only. Pure, no heap.
with Real_Math; use Real_Math;

package Riemann with Pure is

   type Complex is record
      Re, Im : Real := 0.0;
   end record;

   function "+" (A, B : Complex) return Complex is ((A.Re + B.Re, A.Im + B.Im));
   function "-" (A, B : Complex) return Complex is ((A.Re - B.Re, A.Im - B.Im));
   function "*" (A, B : Complex) return Complex is ((A.Re * B.Re - A.Im * B.Im, A.Re * B.Im + A.Im * B.Re));
   function Scale (K : Real; A : Complex) return Complex is ((K * A.Re, K * A.Im));
   function Abs2 (A : Complex) return Real is (A.Re * A.Re + A.Im * A.Im);
   function Max_Norm (A : Complex) return Real is (Real'Max (abs A.Re, abs A.Im));

   --  Smith's division (no overflow or underflow in |B|^2).
   function "/" (A, B : Complex) return Complex
     with Pre => Max_Norm (B) > 0.0;

   --  The extended plane: a finite point or infinity. Points beyond
   --  Far count as infinity (their square would leave binary64 behind).
   Far : constant Real := 1.0E150;
   type Ext is record
      Inf : Boolean := False;
      Z   : Complex;
   end record;
   Infinity : constant Ext := (Inf => True, Z => (0.0, 0.0));
   function Finite (Z : Complex) return Ext is
     (if Max_Norm (Z) > Far then Infinity else (Inf => False, Z => Z));

   --  Points in space; the unit sphere.
   type Vec3 is record
      X, Y, Z : Real := 0.0;
   end record;
   function Norm2 (V : Vec3) return Real is (V.X * V.X + V.Y * V.Y + V.Z * V.Z);
   North : constant Vec3 := (0.0, 0.0, 1.0);

   function To_Sphere (P : Ext) return Vec3
     with Post => abs (Norm2 (To_Sphere'Result) - 1.0) <= 1.0E-12
                  and then (if P.Inf then To_Sphere'Result = North)
                  and then (if not P.Inf and then Abs2 (P.Z) < 1.0 then To_Sphere'Result.Z < 0.0);

   --  Back from the sphere: N (or numerically next to it) is infinity.
   function To_Plane (S : Vec3) return Ext
     with Pre  => abs (Norm2 (S) - 1.0) <= 1.0E-9,
          Post => (if To_Plane'Result.Inf then S.Z > 0.0);

   --  Chordal distance to N: 2 / sqrt (1 + |z|^2), 0 at infinity.
   function Pole_Distance (P : Ext) return Real
     with Post => Pole_Distance'Result in 0.0 .. 2.0 and then (if P.Inf then Pole_Distance'Result = 0.0);

   --  Moebius maps.
   type Mobius is record
      A, B, C, D : Complex;
   end record;
   Identity : constant Mobius := ((1.0, 0.0), (0.0, 0.0), (0.0, 0.0), (1.0, 0.0));
   function Det (M : Mobius) return Complex is (M.A * M.D - M.B * M.C);
   function Is_Map (M : Mobius) return Boolean is (Max_Norm (Det (M)) > 1.0E-12);

   function Apply (M : Mobius; P : Ext) return Ext
     with Pre  => Is_Map (M),
          Post => (if P.Inf and then Max_Norm (M.C) = 0.0 then Apply'Result.Inf);

   --  The animation: a chain of at most four simple steps whose end is the map.
   type Step_Kind is (Shift, Turn_Scale, Flip);
   type Step is record
      Kind  : Step_Kind := Shift;
      A     : Complex;             --  the shift, or the factor (not 0)
      Ln_R  : Real := 0.0;         --  for Turn_Scale: ln |A| and arg A
      Theta : Real := 0.0;
   end record;
   Max_Steps : constant := 4;
   subtype Step_Count is Natural range 0 .. Max_Steps;
   type Step_List is array (1 .. Max_Steps) of Step;
   type Chain is record
      Count : Step_Count := 0;
      Steps : Step_List;
   end record;

   function Make_Shift (A : Complex) return Step is ((Kind => Shift, A => A, others => <>));
   function Make_Turn_Scale (A : Complex) return Step
     with Pre => Max_Norm (A) >= 1.0E-9 and then Max_Norm (A) <= 1.0E9;
   --  A function, not a constant: WebAssembly has no elaboration, and an
   --  aggregate with defaults (others => <>) would need it.
   function Flip_Step return Step is ((Kind => Flip, A => (0.0, 0.0), Ln_R => 0.0, Theta => 0.0));

   --  Shift (z + a), turn-and-scale (a z), the flip 1 / z, or a general map
   --  as c = 0: a/d z, + b/d; else: + d/c, 1/z, * (-det / c^2), + a/c.
   function Chain_Of (M : Mobius) return Chain
     with Pre  => Is_Map (M) and then Max_Norm (M.A) <= 100.0 and then Max_Norm (M.B) <= 100.0
                  and then Max_Norm (M.C) <= 100.0 and then Max_Norm (M.D) <= 100.0,
          Post => Chain_Of'Result.Count >= 1;

   subtype Unit_Time is Real range 0.0 .. 1.0;
   --  One step at time T: T = 0 is the identity, T = 1 the step itself.
   --  Shift moves by T a; Turn_Scale multiplies by |a|^T e^(i T arg a);
   --  Flip turns the sphere by T * 180 degrees about the real axis, which
   --  at T = 1 is exactly z -> 1 / z.
   function Partial (S : Step; T : Unit_Time; P : Ext) return Ext
     with Post => (if T = 0.0 then Partial'Result = P);
   --  The whole chain at time T (each step takes an equal share).
   function Run (C : Chain; T : Unit_Time; P : Ext) return Ext
     with Pre => C.Count >= 1;

   --  The turn of the sphere in the flip at time T, as a Moebius map.
   function Flip_Map (T : Unit_Time) return Mobius
     with Post => Is_Map (Flip_Map'Result);

   --  Composition (apply N, then M) and inverse, as matrices.
   function Compose (M, N : Mobius) return Mobius is
     ((M.A * N.A + M.B * N.C, M.A * N.B + M.B * N.D, M.C * N.A + M.D * N.C, M.C * N.B + M.D * N.D));
   function Inverse (M : Mobius) return Mobius is ((M.D, (0.0, 0.0) - M.B, (0.0, 0.0) - M.C, M.A))
     with Pre => Is_Map (M);
   --  The chain at time T as one map (what Run does, in one matrix).
   function Matrix_At (C : Chain; T : Unit_Time) return Mobius;

   --  A note for a point by its height on the sphere (-1 .. 1): pentatonic
   --  over two octaves from G3, in millihertz.
   function Height_Note (H : Real) return Positive
     with Post => Height_Note'Result in 196_000 .. 784_000;

end Riemann;
