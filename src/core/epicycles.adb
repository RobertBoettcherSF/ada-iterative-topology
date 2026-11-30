package body Epicycles is

   function Make_Twiddles return Twiddles is
      W : Twiddles;
   begin
      for M in Sample_Index loop
         declare
            S, C : Unit_Range;
         begin
            Sin_Cos (Two_Pi * Real (M) / Real (N), S, C);
            W (M) := (X => C, Y => S);
         end;
      end loop;
      return W;
   end Make_Twiddles;

   function Clamp1 (X : Real) return Real is (Real'Max (-1.0, Real'Min (1.0, X)));

   function Lerp (A, B : Point; F : Real) return Point is
     ((X => A.X + (B.X - A.X) * F, Y => A.Y + (B.Y - A.Y) * F));

   function Curve_Point (Kind : Curve_Kind; U : Unit_Interval) return Point is
      P : Point;
   begin
      case Kind is
         when Infinity =>
            --  Lemniscate of Bernoulli: x = cos t / (1 + sin^2 t), y = x sin t.
            declare
               S, C : Unit_Range;
            begin
               Sin_Cos (Two_Pi * U, S, C);
               P := (X => 0.95 * C / (1.0 + S * S), Y => 0.95 * S * C / (1.0 + S * S));
            end;
         when Square =>
            declare
               Corners : constant array (0 .. 4) of Point :=
                 [(0.8, 0.8), (-0.8, 0.8), (-0.8, -0.8), (0.8, -0.8), (0.8, 0.8)];
               V : constant Real := 4.0 * (U + 0.125 - Real (Floor (U + 0.125)));   --  start mid right
               E : constant Integer := Integer'Min (3, Integer (Floor (V)));
            begin
               P := Lerp (Corners (E), Corners (E + 1), V - Real (E));
               P := (X => P.Y, Y => -P.X);       --  rotate so the walk starts at the right
            end;
         when Heart =>
            --  x = 16 sin^3 t, y = 13 cos t - 5 cos 2t - 2 cos 3t - cos 4t, scaled.
            declare
               T : constant Real := Two_Pi * U;
               S : constant Real := Sin (T);
            begin
               P := (X => 0.9 * 16.0 * S * S * S / 17.0,
                     Y => 0.9 * (13.0 * Cos (T) - 5.0 * Cos (2.0 * T) - 2.0 * Cos (3.0 * T) - Cos (4.0 * T)) / 17.0
                          + 0.05);
            end;
         when Star =>
            --  Five points: ten corners alternating radius 0.95 and 0.38.
            declare
               V : constant Real := 10.0 * U;
               E : constant Integer := Integer'Min (9, Integer (Floor (V)));
               function Corner (J : Integer) return Point is
                  R : constant Real := (if J mod 2 = 0 then 0.95 else 0.38);
                  A : constant Real := Two_Pi * (0.25 + Real (J) / 10.0);
               begin
                  return (X => R * Cos (A), Y => R * Sin (A));
               end Corner;
            begin
               P := Lerp (Corner (E), Corner (E + 1), V - Real (E));
            end;
      end case;
      return (X => Clamp1 (P.X), Y => Clamp1 (P.Y));
   end Curve_Point;

   function Sample (Kind : Curve_Kind) return Samples is
      S : Samples;
   begin
      for I in Sample_Index loop
         S (I) := Curve_Point (Kind, Real (I) / Real (N));
      end loop;
      return S;
   end Sample;

   function Before (A, B : Circle) return Boolean is
     (A.Radius > B.Radius
      or else (A.Radius = B.Radius
               and then (abs A.Freq < abs B.Freq
                         or else (abs A.Freq = abs B.Freq and then A.Freq > B.Freq))));

   function Transform (S : Samples; W : Twiddles) return Circles is
      C : Circles;
   begin
      for F in Frequency loop
         declare
            Re, Im : Real := 0.0;
         begin
            for I in Sample_Index loop
               declare
                  M  : constant Sample_Index := (F * I) mod N;
                  Cs : constant Real := W (M).X;
                  Sn : constant Real := W (M).Y;
               begin
                  --  (x + iy)(cos - i sin)
                  Re := Re + S (I).X * Cs + S (I).Y * Sn;
                  Im := Im + S (I).Y * Cs - S (I).X * Sn;
               end;
            end loop;
            Re := Re / Real (N);
            Im := Im / Real (N);
            C (F + Max_Freq + 1) := (Freq => F, Re => Re, Im => Im,
                                     Radius => Sqrt (Re * Re + Im * Im));
         end;
      end loop;
      --  Insertion sort (stable, 401 entries).
      for I in 2 .. N loop
         declare
            Key : constant Circle := C (I);
            J   : Natural := I - 1;
         begin
            while J >= 1 and then Before (Key, C (J)) loop
               C (J + 1) := C (J);
               J := J - 1;
            end loop;
            C (J + 1) := Key;
         end;
      end loop;
      return C;
   end Transform;

   function Partial (C : Circles; K : Chain_Length; T : Unit_Interval) return Point is
      P : Point := (0.0, 0.0);
   begin
      for I in 1 .. K loop
         declare
            S, Co : Unit_Range;
         begin
            Sin_Cos (Two_Pi * Real (C (I).Freq) * T, S, Co);
            P := (X => P.X + C (I).Re * Co - C (I).Im * S,
                  Y => P.Y + C (I).Re * S + C (I).Im * Co);
         end;
      end loop;
      return P;
   end Partial;

   function Sample_Tip (C : Circles; K : Chain_Length; W : Twiddles; I : Sample_Index) return Point is
      P : Point := (0.0, 0.0);
   begin
      for J in 1 .. K loop
         declare
            M  : constant Sample_Index := (C (J).Freq * I) mod N;
            Co : constant Real := W (M).X;
            S  : constant Real := W (M).Y;
         begin
            P := (X => P.X + C (J).Re * Co - C (J).Im * S,
                  Y => P.Y + C (J).Re * S + C (J).Im * Co);
         end;
      end loop;
      return P;
   end Sample_Tip;

   function Max_Error (C : Circles; K : Chain_Length; S : Samples; W : Twiddles) return Nonneg is
      E : Nonneg := 0.0;
   begin
      for I in Sample_Index loop
         declare
            P  : constant Point := Sample_Tip (C, K, W, I);
            Dx : constant Real := P.X - S (I).X;
            Dy : constant Real := P.Y - S (I).Y;
            D2 : constant Real := Real'Min (Max_Sqrt_Arg, Dx * Dx + Dy * Dy);
         begin
            E := Real'Max (E, Sqrt (D2));
         end;
      end loop;
      return E;
   end Max_Error;

   function Reach (C : Circles; K : Chain_Length) return Nonneg is
      R : Nonneg := 0.0;
   begin
      for I in 1 .. K loop
         R := R + C (I).Radius;
      end loop;
      return R;
   end Reach;

   function Tone_Millihertz (R : Ratio_Milli) return Positive is (220_000 + 110 * R);

end Epicycles;
