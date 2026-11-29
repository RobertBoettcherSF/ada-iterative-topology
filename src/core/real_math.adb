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

end Real_Math;
