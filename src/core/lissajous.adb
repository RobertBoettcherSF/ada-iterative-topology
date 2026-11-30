package body Lissajous is

   function Gcd (A, B : Ratio_Part) return Ratio_Part is
      X : Natural := A;
      Y : Natural := B;
   begin
      while Y /= 0 loop
         declare
            R : constant Natural := X mod Y;
         begin
            X := Y;
            Y := R;
         end;
      end loop;
      return X;
   end Gcd;

   function Point_At (R : Ratio; Phase : Phase_Degrees; Detune : Detune_Milli; Tq : Time_Q) return Point is
      T     : constant Real := Two_Pi * (Real (Tq) / Real (Loop_Q));
      A     : constant Real := Real (R.A) + Real (Detune) / 1000.0;
      Shift : constant Real := Two_Pi * Real (Phase) / 360.0;
   begin
      return (X => Sin (A * T + Shift), Y => Sin (Real (R.B) * T));
   end Point_At;

   --  The curve repeats after 2 pi / gcd (a, b), which divides the base
   --  period 2 pi, so it is back at the start after every base period.
   function Closing_Loops (Detune : Detune_Milli) return Natural is
     (if Detune /= 0 then 0 else 1);

   function Returns (Detune : Detune_Milli; Tq : Time_Q) return Integer is
     (if Detune /= 0 then -1 else Tq / (Loop_Q * Closing_Loops (Detune)));

   function Tone_Millihertz (R : Ratio; Detune : Detune_Milli; Which : Which_Tone) return Positive is
     (if Which = 0 then 110 * (1000 * R.A + Detune) else 110_000 * R.B);

end Lissajous;
