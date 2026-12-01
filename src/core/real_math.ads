--  Real arithmetic for the browser core. AdaWebPack has no
--  Ada.Numerics.Elementary_Functions, so square root is ours (Newton), built
--  only from + - * /, which IEEE binary64 rounds the same way natively and in
--  WebAssembly. No Float'Floor (an undefined symbol at wasm-ld) either.
with Interfaces;

package Real_Math with Pure is

   subtype Real is Long_Float;
   subtype Nonneg is Real range 0.0 .. Real'Last;

   --  Used only by checks and tests; the kernels never read it.
   Pi_Reference : constant Real := 3.14159_26535_89793_23846_26433;

   Max_Sqrt_Arg : constant Real := 1.0E30;

   function Sqrt (X : Nonneg) return Nonneg
     with Pre  => X <= Max_Sqrt_Arg,
          Post => abs (Sqrt'Result * Sqrt'Result - X) <= 1.0E-15 * X;

   subtype Floorable is Real range -1.0E17 .. 1.0E17;

   --  Largest integer not above X.
   function Floor (X : Floorable) return Interfaces.Integer_64
     with Post => Real (Floor'Result) <= X
                  and then X < Real (Floor'Result) + 1.0;

   --  X = Mantissa / 100 * 10 ** Exponent, three significant digits, for
   --  showing very small or very large values through the integer interface.
   subtype Mantissa_3 is Natural range 100 .. 999;
   procedure To_Scientific (X : Real; Mantissa : out Mantissa_3; Exponent : out Integer)
     with Pre  => X >= 1.0E-30 and then X <= 1.0E30,
          Post => Exponent in -31 .. 30;

   --  Sine and cosine (v0.2), our own: argument reduction by pi/2 in two
   --  parts (Cody-Waite, fdlibm constants), then fdlibm's kernel polynomials
   --  on [-pi/4, pi/4]. Only + - * / and Floor, so native = WebAssembly.
   Two_Pi : constant Real := 6.28318_53071_79586_47692_52867;
   subtype Angle_Arg is Real range -1.0E6 .. 1.0E6;
   subtype Unit_Range is Real range -1.0 .. 1.0;

   procedure Sin_Cos (X : Angle_Arg; S, C : out Unit_Range)
     with Post => abs (S * S + C * C - 1.0) <= 1.0E-14;

   function Sin (X : Angle_Arg) return Unit_Range;
   function Cos (X : Angle_Arg) return Unit_Range;

   --  v0.6: exponential, natural logarithm and arctangent, our own too,
   --  again from + - * / only (series after exact reductions), for the
   --  smooth Moebius animations and the loxodrome of item 6.
   Pi      : constant Real := 3.14159_26535_89793_23846_26433;
   Half_Pi : constant Real := Pi / 2.0;

   subtype Exp_Arg is Real range -200.0 .. 200.0;
   function Exp (X : Exp_Arg) return Real
     with Post => Exp'Result > 0.0
                  and then (if X = 0.0 then Exp'Result = 1.0)
                  and then (if X > 0.0 then Exp'Result >= 1.0 else Exp'Result <= 1.0);

   subtype Ln_Arg is Real range 1.0E-200 .. 1.0E200;
   function Ln (X : Ln_Arg) return Real
     with Post => abs Ln'Result <= 461.0
                  and then (if X = 1.0 then Ln'Result = 0.0)
                  and then (if X > 1.0 then Ln'Result >= 0.0 else Ln'Result <= 0.0);

   --  The angle of (X, Y) in -pi .. pi; 0 for (0, 0).
   function Arctan2 (Y, X : Real) return Real
     with Post => abs Arctan2'Result <= Pi + 1.0E-15
                  and then (if Y = 0.0 and then X >= 0.0 then Arctan2'Result = 0.0);

end Real_Math;
