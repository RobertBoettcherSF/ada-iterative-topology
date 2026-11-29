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

end Real_Math;
