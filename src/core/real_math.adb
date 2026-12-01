package body Real_Math is

   function Sqrt (X : Nonneg) return Nonneg is
      Y      : Real := X;
      Factor : Real := 1.0;
      R      : Real := 1.0;
   begin
      if X = 0.0 then
         return 0.0;
      end if;
      --  Bring Y into [0.25, 4.0): Sqrt (X) = Factor * Sqrt (Y). Scaling by
      --  4 and 0.25 is exact in binary64.
      while Y >= 4.0 loop
         pragma Loop_Invariant (Y > 0.0);
         Y := Y * 0.25;
         Factor := Factor * 2.0;
      end loop;
      while Y < 0.25 loop
         Y := Y * 4.0;
         Factor := Factor * 0.5;
      end loop;
      --  Newton from 1.0 converges quadratically on [0.25, 4.0); seven
      --  steps reach full binary64 precision with margin.
      for Step in 1 .. 7 loop
         R := 0.5 * (R + Y / R);
      end loop;
      return R * Factor;
   end Sqrt;

   function Floor (X : Floorable) return Interfaces.Integer_64 is
      use type Interfaces.Integer_64;
      --  Ada conversion rounds to nearest; step back when it rounded up.
      T : Interfaces.Integer_64 := Interfaces.Integer_64 (X);
   begin
      if Real (T) > X then
         T := T - 1;
      end if;
      return T;
   end Floor;

   procedure To_Scientific (X : Real; Mantissa : out Mantissa_3; Exponent : out Integer) is
      Y : Real := X;
      E : Integer := 0;
      M : Interfaces.Integer_64;
      use type Interfaces.Integer_64;
   begin
      while Y >= 10.0 and then E < 30 loop
         Y := Y / 10.0;
         E := E + 1;
      end loop;
      while Y < 1.0 and then E > -31 loop
         Y := Y * 10.0;
         E := E - 1;
      end loop;
      M := Floor (Y * 100.0 + 0.5);
      if M >= 1000 then                --  9.995 rounds up to 10.0
         M := 100;
         E := E + 1;
      end if;
      Mantissa := Mantissa_3 (Interfaces.Integer_64'Max (100, Interfaces.Integer_64'Min (999, M)));
      Exponent := Integer'Max (-31, Integer'Min (30, E));
   end To_Scientific;

   procedure Sin_Cos (X : Angle_Arg; S, C : out Unit_Range) is
      Pio2_1  : constant Real := 1.57079632673412561417E+00;  --  first 33 bits of pi/2
      Pio2_1t : constant Real := 6.07710050650619224932E-11;  --  pi/2 - Pio2_1
      Inv_Pio2 : constant Real := 6.36619772367581382433E-01;
      Q  : constant Interfaces.Integer_64 := Floor (X * Inv_Pio2 + 0.5);
      Qr : constant Real := Real (Q);
      R  : constant Real := (X - Qr * Pio2_1) - Qr * Pio2_1t;   --  |R| <= pi/4 (+ tiny)
      Z  : constant Real := R * R;
      Sr : constant Real :=
        R + R * Z * (-1.66666666666666324348E-01 + Z * (8.33333333332248946124E-03
            + Z * (-1.98412698298579493134E-04 + Z * (2.75573137070700676789E-06
            + Z * (-2.50507602534068634195E-08 + Z * 1.58969099521155010221E-10)))));
      Cr : constant Real :=
        1.0 - 0.5 * Z + Z * Z * (4.16666666666666019037E-02 + Z * (-1.38888888888741095749E-03
            + Z * (2.48015872894767294178E-05 + Z * (-2.75573143513906633035E-07
            + Z * (2.08757232129817482790E-09 + Z * (-1.13596475577881948265E-11))))));
      Sc : constant Real := Real'Max (-1.0, Real'Min (1.0, Sr));
      Cc : constant Real := Real'Max (-1.0, Real'Min (1.0, Cr));
   begin
      case Interfaces."mod" (Q, 4) is
         when 0      => S := Sc;  C := Cc;
         when 1      => S := Cc;  C := -Sc;
         when 2      => S := -Sc; C := -Cc;
         when others => S := -Cc; C := Sc;
      end case;
   end Sin_Cos;

   function Sin (X : Angle_Arg) return Unit_Range is
      S, C : Unit_Range;
   begin
      Sin_Cos (X, S, C);
      return S;
   end Sin;

   function Cos (X : Angle_Arg) return Unit_Range is
      S, C : Unit_Range;
   begin
      Sin_Cos (X, S, C);
      return C;
   end Cos;

   --  Ln 2 split (fdlibm): K * Ln2_Hi is exact for |K| < 2 ** 20.
   Ln2_Hi : constant Real := 6.93147180369123816490E-01;
   Ln2_Lo : constant Real := 1.90821492927058770002E-10;

   function Exp (X : Exp_Arg) return Real is
      use type Interfaces.Integer_64;
      K    : constant Interfaces.Integer_64 := Floor (X / (Ln2_Hi + Ln2_Lo) + 0.5);
      R    : constant Real := (X - Real (K) * Ln2_Hi) - Real (K) * Ln2_Lo;   --  |R| <= 0.35
      Term : Real := 1.0;
      Sum  : Real := 1.0;
   begin
      if X = 0.0 then
         return 1.0;
      end if;
      for N in 1 .. 22 loop                 --  0.35 ** 23 / 23! is far below 2 ** -53
         Term := Term * R / Real (N);
         Sum := Sum + Term;
      end loop;
      --  times 2 ** K (exact steps; |K| <= 289)
      for I in 1 .. abs K loop
         Sum := (if K > 0 then Sum * 2.0 else Sum * 0.5);
      end loop;
      if X > 0.0 then
         return Real'Max (1.0, Sum);
      else
         return Real'Max (Real'Min (1.0, Sum), Real'Model_Small);
      end if;
   end Exp;

   function Ln (X : Ln_Arg) return Real is
      Sqrt_2 : constant Real := 1.41421_35623_73095_04880;
      M      : Real := X;
      E      : Integer := 0;
      S, S2  : Real;
      Term   : Real;
      Sum    : Real := 0.0;
      R      : Real;
   begin
      if X = 1.0 then
         return 0.0;
      end if;
      --  X = M * 2 ** E with M in [sqrt 2 / 2, sqrt 2): halving and doubling are exact.
      for I in 1 .. 700 loop
         exit when M < Sqrt_2;
         M := M * 0.5;
         E := E + 1;
      end loop;
      for I in 1 .. 700 loop
         exit when M >= Sqrt_2 * 0.5;
         M := M * 2.0;
         E := E - 1;
      end loop;
      --  ln M = 2 atanh S, S = (M - 1) / (M + 1), |S| <= 0.172
      S := (M - 1.0) / (M + 1.0);
      S2 := S * S;
      Term := S;
      for K in 0 .. 14 loop
         Sum := Sum + Term / Real (2 * K + 1);
         Term := Term * S2;
      end loop;
      R := (Real (E) * Ln2_Hi + 2.0 * Sum) + Real (E) * Ln2_Lo;
      return (if X > 1.0 then Real'Max (0.0, R) else Real'Min (0.0, R));
   end Ln;

   --  Arctangent on [-1, 1].
   function Arctan_Unit (A0 : Unit_Range) return Real is
      Sqrt_3 : constant Real := 1.73205_08075_68877_29353;
      Tan_15 : constant Real := 0.26794_91924_31122_70647;      --  tan (pi / 12)
      A      : Real := abs A0;
      Offset : Real := 0.0;
      A2     : Real;
      Term   : Real;
      Sum    : Real := 0.0;
   begin
      if A > Tan_15 then                     --  atan A = pi / 6 + atan ((A sqrt 3 - 1) / (sqrt 3 + A))
         A := (A * Sqrt_3 - 1.0) / (Sqrt_3 + A);
         Offset := Pi / 6.0;
      end if;
      A2 := A * A;                           --  |A| <= tan (pi / 12) here
      Term := A;
      for K in 0 .. 24 loop
         Sum := Sum + (if K mod 2 = 0 then Term else -Term) / Real (2 * K + 1);
         Term := Term * A2;
      end loop;
      return (if A0 < 0.0 then -(Offset + Sum) else Offset + Sum);
   end Arctan_Unit;

   function Arctan2 (Y, X : Real) return Real is
      R : Real;
   begin
      if Y = 0.0 then
         return (if X >= 0.0 then 0.0 else Pi);
      elsif X = 0.0 then
         return (if Y > 0.0 then Half_Pi else -Half_Pi);
      elsif abs X >= abs Y then
         R := Arctan_Unit (Y / X);
         if X < 0.0 then
            R := (if Y > 0.0 then R + Pi else R - Pi);
         end if;
      else
         R := (if Y > 0.0 then Half_Pi else -Half_Pi) - Arctan_Unit (X / Y);
      end if;
      return Real'Max (-Pi, Real'Min (Pi, R));
   end Arctan2;

end Real_Math;
