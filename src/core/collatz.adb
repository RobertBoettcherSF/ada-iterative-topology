package body Collatz is

   function Next (N : Value) return Value is
     (if Is_Even (N) then N / 2 else 3 * N + 1);

   procedure Trace (Start : Start_Value; O : out Orbit) is
      N : Value := Start;
   begin
      O := (Start => Start, Result => Reached_One, Steps => 0, Path => [others => 1], Peak => Start, Peak_Step => 0);
      O.Path (0) := Start;
      while N /= 1 loop
         if not Can_Step (N) then
            O.Result := Overflow;
            return;
         end if;
         if O.Steps = Max_Steps then
            O.Result := Gave_Up;
            return;
         end if;
         N := Next (N);
         O.Steps := O.Steps + 1;
         O.Path (O.Steps) := N;
         if N > O.Peak then
            O.Peak := N;
            O.Peak_Step := O.Steps;
         end if;
      end loop;
   end Trace;

   function Steps_Of (N : Start_Value) return Integer is
      V : Value := N;
      K : Natural := 0;
   begin
      while V /= 1 loop
         if not Can_Step (V) or else K = Max_Steps then
            return -1;
         end if;
         V := Next (V);
         K := K + 1;
      end loop;
      return K;
   end Steps_Of;

   function Digits_Of (N : Start_Value) return Digit_Count is
      D : Digit_Count := 1;
      P : Unsigned_64 := 10;
   begin
      while N >= P loop
         D := D + 1;
         P := P * 10;
      end loop;
      return D;
   end Digits_Of;

   function Record_Below (D : Digit_Count) return Record_Index is
      Best : Record_Index := Record_Index'First;
   begin
      for I in Record_Index loop
         if Records (I).Start < Pow10 (D) then
            Best := I;
         end if;
      end loop;
      return Best;
   end Record_Below;

end Collatz;
