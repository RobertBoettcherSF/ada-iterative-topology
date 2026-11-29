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

end Real_Math;
