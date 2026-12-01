with Mandelbrot;

package body Riemann is

   function "/" (A, B : Complex) return Complex is
      R, Den : Real;
   begin
      if abs B.Re >= abs B.Im then
         R := B.Im / B.Re;
         Den := B.Re + B.Im * R;
         return ((A.Re + A.Im * R) / Den, (A.Im - A.Re * R) / Den);
      else
         R := B.Re / B.Im;
         Den := B.Re * R + B.Im;
         return ((A.Re * R + A.Im) / Den, (A.Im * R - A.Re) / Den);
      end if;
   end "/";

   function To_Sphere (P : Ext) return Vec3 is
   begin
      if P.Inf then
         return North;
      end if;
      declare
         R2 : constant Real := Abs2 (P.Z);
         D  : constant Real := 1.0 + R2;
         V  : constant Vec3 := (2.0 * P.Z.Re / D, 2.0 * P.Z.Im / D, (R2 - 1.0) / D);
         N  : constant Real := Sqrt (Real'Max (Norm2 (V), 0.25));      --  1 up to rounding
      begin
         return (V.X / N, V.Y / N, V.Z / N);
      end;
   end To_Sphere;

   function To_Plane (S : Vec3) return Ext is
      H2  : constant Real := S.X * S.X + S.Y * S.Y;
      --  1 - Z, and near N as (X^2 + Y^2) / (1 + Z), which keeps its digits
      Gap : constant Real := (if S.Z > 0.0 then H2 / (1.0 + S.Z) else 1.0 - S.Z);
   begin
      --  z = (X + i Y) / (1 - Z); next to N (or past it numerically) is infinity.
      if Gap <= 0.0 or else Real'Max (abs S.X, abs S.Y) > Far * Gap then
         return Infinity;
      end if;
      return Finite ((S.X / Gap, S.Y / Gap));
   end To_Plane;

   function Pole_Distance (P : Ext) return Real is
   begin
      if P.Inf then
         return 0.0;
      end if;
      return Real'Min (2.0, 2.0 / Sqrt (Real'Min (1.0E30, 1.0 + Abs2 (P.Z))));
   end Pole_Distance;

   --  N / D for the extended plane: infinity when D is 0 or the ratio too big.
   function Ratio (N, D : Complex) return Ext is
   begin
      if Max_Norm (D) = 0.0 or else Max_Norm (N) > 1.0E140 * Max_Norm (D) then
         return Infinity;
      end if;
      return Finite (N / D);
   end Ratio;

   function Apply (M : Mobius; P : Ext) return Ext is
   begin
      if P.Inf then
         return (if Max_Norm (M.C) = 0.0 then Infinity else Ratio (M.A, M.C));
      end if;
      return Ratio (M.A * P.Z + M.B, M.C * P.Z + M.D);
   end Apply;

   function Make_Turn_Scale (A : Complex) return Step is
     ((Kind => Turn_Scale, A => A, Ln_R => 0.5 * Ln (Abs2 (A)), Theta => Arctan2 (A.Im, A.Re)));

   function Chain_Of (M : Mobius) return Chain is
      C : Chain;
      procedure Add (S : Step) is
      begin
         if C.Count < Max_Steps then
            C.Count := C.Count + 1;
            C.Steps (C.Count) := S;
         end if;
      end Add;
      function Is_One (A : Complex) return Boolean is (A.Re = 1.0 and then A.Im = 0.0);
      function Is_Zero (A : Complex) return Boolean is (Max_Norm (A) = 0.0);
      function Safe_Factor (A : Complex) return Complex is
        (if Max_Norm (A) < 1.0E-9 then (1.0E-9, 0.0) elsif Max_Norm (A) > 1.0E9 then (1.0E9, 0.0) else A);
   begin
      if Is_Zero (M.C) then
         --  a / d z + b / d (d is not 0: det = a d)
         declare
            K : constant Complex := M.A / M.D;
            T : constant Complex := M.B / M.D;
         begin
            if not Is_One (K) then
               Add (Make_Turn_Scale (Safe_Factor (K)));
            end if;
            if not Is_Zero (T) or else C.Count = 0 then
               Add (Make_Shift (T));
            end if;
         end;
      else
         --  a/c - (det / c^2) / (z + d/c)
         declare
            T1 : constant Complex := M.D / M.C;
            K  : constant Complex := (0.0, 0.0) - Det (M) / (M.C * M.C);
            T2 : constant Complex := M.A / M.C;
         begin
            if not Is_Zero (T1) then
               Add (Make_Shift (T1));
            end if;
            Add (Flip_Step);
            if not Is_One (K) then
               Add (Make_Turn_Scale (Safe_Factor (K)));
            end if;
            if not Is_Zero (T2) then
               Add (Make_Shift (T2));
            end if;
         end;
      end if;
      return C;
   end Chain_Of;

   function Flip_Map (T : Unit_Time) return Mobius is
      S, Co : Unit_Range;
   begin
      if T = 1.0 then
         return ((0.0, 0.0), (1.0, 0.0), (1.0, 0.0), (0.0, 0.0));     --  1 / z exactly
      end if;
      Sin_Cos (T * Half_Pi, S, Co);
      --  [[cos h, i sin h], [i sin h, cos h]], h = T pi / 2: a turn about the real axis
      return ((Co, 0.0), (0.0, S), (0.0, S), (Co, 0.0));
   end Flip_Map;

   function Partial (S : Step; T : Unit_Time; P : Ext) return Ext is
   begin
      if T = 0.0 then
         return P;
      end if;
      case S.Kind is
         when Shift =>
            return (if P.Inf then Infinity else Finite (P.Z + Scale (T, S.A)));
         when Turn_Scale =>
            if P.Inf then
               return Infinity;
            end if;
            declare
               F     : Complex;
               Sn, C : Unit_Range;
            begin
               if T = 1.0 then
                  F := S.A;
               else
                  Sin_Cos (T * S.Theta, Sn, C);
                  F := Scale (Exp (Real'Max (-200.0, Real'Min (200.0, T * S.Ln_R))), (C, Sn));
               end if;
               return Finite (P.Z * F);
            end;
         when Flip =>
            return Apply (Flip_Map (T), P);
      end case;
   end Partial;

   function Run (C : Chain; T : Unit_Time; P : Ext) return Ext is
      Q : Ext := P;
      U : constant Real := T * Real (C.Count);
   begin
      for I in 1 .. C.Count loop
         declare
            L : constant Real := Real'Max (0.0, Real'Min (1.0, U - Real (I - 1)));
         begin
            exit when L = 0.0;
            Q := Partial (C.Steps (I), L, Q);
         end;
      end loop;
      return Q;
   end Run;

   function Step_Map (S : Step; T : Unit_Time) return Mobius is
   begin
      case S.Kind is
         when Shift =>
            return ((1.0, 0.0), Scale (T, S.A), (0.0, 0.0), (1.0, 0.0));
         when Turn_Scale =>
            if T = 1.0 then
               return (S.A, (0.0, 0.0), (0.0, 0.0), (1.0, 0.0));
            elsif T = 0.0 then
               return Identity;
            end if;
            declare
               Sn, C : Unit_Range;
            begin
               Sin_Cos (T * S.Theta, Sn, C);
               return (Scale (Exp (Real'Max (-200.0, Real'Min (200.0, T * S.Ln_R))), (C, Sn)),
                       (0.0, 0.0), (0.0, 0.0), (1.0, 0.0));
            end;
         when Flip =>
            return Flip_Map (T);
      end case;
   end Step_Map;

   function Matrix_At (C : Chain; T : Unit_Time) return Mobius is
      M : Mobius := Identity;
      U : constant Real := T * Real (C.Count);
   begin
      for I in 1 .. C.Count loop
         declare
            L : constant Real := Real'Max (0.0, Real'Min (1.0, U - Real (I - 1)));
         begin
            exit when L = 0.0;
            M := Compose (Step_Map (C.Steps (I), L), M);
         end;
      end loop;
      return M;
   end Matrix_At;

   function Height_Note (H : Real) return Positive is (Mandelbrot.Note_Millihertz (2.0 * H));

end Riemann;
