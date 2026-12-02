package body Hopf is

   function From_Lat_Lon (Lat, Lon : Angle_Arg) return Vec3 is
      Sa, Ca, So, Co : Unit_Range;
      P : Vec3;
   begin
      Sin_Cos (Lat, Sa, Ca);
      Sin_Cos (Lon, So, Co);
      P := (Ca * Co, Ca * So, Sa);
      return Scale (1.0 / Sqrt (Norm2 (P)), P);
   end From_Lat_Lon;

   function Hopf_Map (Q : Quaternion) return Vec3 is
     ((2.0 * (Q.W * Q.Y + Q.X * Q.Z), 2.0 * (Q.X * Q.Y - Q.W * Q.Z),
       Q.W * Q.W + Q.X * Q.X - Q.Y * Q.Y - Q.Z * Q.Z));

   function Fibre_Point (P : Vec3; T : Angle_Arg) return Quaternion is
      L  : constant Real := Sqrt (Norm2 (P));
      Px : constant Real := P.X / L;
      Py : constant Real := P.Y / L;
      Pz : constant Real := Real'Max (-1.0, Real'Min (1.0, P.Z / L));
      S, C : Unit_Range;
      Q  : Quaternion;
   begin
      Sin_Cos (T, S, C);
      if Pz >= 0.0 then
         declare
            R : constant Real := Sqrt ((1.0 + Pz) / 2.0);      --  at least 1 / sqrt 2
         begin
            --  z1 = R e^(iT), z2 = (Px - i Py) / (2 R) e^(iT)
            Q := (R * C, R * S, (Px * C + Py * S) / (2.0 * R), (Px * S - Py * C) / (2.0 * R));
         end;
      else
         declare
            R : constant Real := Sqrt ((1.0 - Pz) / 2.0);
         begin
            --  z2 = R e^(iT), z1 = (Px + i Py) / (2 R) e^(iT)
            Q := ((Px * C - Py * S) / (2.0 * R), (Px * S + Py * C) / (2.0 * R), R * C, R * S);
         end;
      end if;
      return Q;
   end Fibre_Point;

   function Turn_WY (Q : Quaternion; A : Angle_Arg) return Quaternion is
      S, C : Unit_Range;
   begin
      Sin_Cos (A, S, C);
      return (C * Q.W - S * Q.Y, Q.X, S * Q.W + C * Q.Y, Q.Z);
   end Turn_WY;

   function Turn_X (P : Vec3; A : Angle_Arg) return Vec3 is
      S, C : Unit_Range;
   begin
      Sin_Cos (A, S, C);
      return (P.X, C * P.Y - S * P.Z, S * P.Y + C * P.Z);
   end Turn_X;

   function Project (Q : Quaternion) return Point3 is
      D : constant Real := 1.0 - Q.W;
      V : Vec3;
   begin
      if D < 1.0E-12 then
         return (Inf => True, V => (0.0, 0.0, 0.0));
      end if;
      V := (Q.X / D, Q.Y / D, Q.Z / D);
      if Real'Max (abs V.X, Real'Max (abs V.Y, abs V.Z)) > 0.5 * Far3 then
         return (Inf => True, V => (0.0, 0.0, 0.0));
      end if;
      return (Inf => False, V => V);
   end Project;

   function Ring_Point (P : Vec3; T, A : Angle_Arg) return Point3 is
     (Project (Turn_WY (Fibre_Point (P, T), A)));

   function Pole_Reach (P : Vec3; A : Angle_Arg) return Real is
      --  W on the turned fibre is a cos T + b sin T.
      W0 : constant Real := Turn_WY (Fibre_Point (P, 0.0), A).W;
      W1 : constant Real := Turn_WY (Fibre_Point (P, Half_Pi), A).W;
   begin
      return Real'Min (1.0, Sqrt (Real'Min (2.0, W0 * W0 + W1 * W1)));
   end Pole_Reach;

   function Disc_Linking (P0, P1, P2 : Vec3; Ring : Ring_Samples) return Integer is
      Av : constant Vec3 := P1 - P0;
      Bv : constant Vec3 := P2 - P0;
      N  : constant Vec3 := Cross (Av, Bv);
      N2 : constant Real := Norm2 (N);
      C  : constant Vec3 := P0 + Scale (1.0 / (2.0 * N2), Scale (Norm2 (Av), Cross (Bv, N)) + Scale (Norm2 (Bv), Cross (N, Av)));
      R2 : constant Real := Norm2 (P0 - C);
      Sum : Integer := 0;
   begin
      for I in Sample_Index loop
         declare
            J : constant Sample_Index := (I + 1) mod Lk_Samples;
         begin
            if not Ring (I).Inf and then not Ring (J).Inf then
               declare
                  S0 : constant Real := Dot (Ring (I).V - C, N);
                  S1 : constant Real := Dot (Ring (J).V - C, N);
               begin
                  if (S0 <= 0.0 and then S1 > 0.0) or else (S0 > 0.0 and then S1 <= 0.0) then
                     declare
                        X : constant Vec3 := Ring (I).V + Scale (S0 / (S0 - S1), Ring (J).V - Ring (I).V);
                     begin
                        if Norm2 (X - C) < R2 then
                           Sum := Sum + (if S1 > S0 then 1 else -1);
                        end if;
                     end;
                  end if;
               end;
            end if;
         end;
         pragma Loop_Invariant (abs Sum <= I + 1);
      end loop;
      return Sum;
   end Disc_Linking;

   function Linking (P, Q : Vec3; A : Angle_Arg) return Integer is
      Third : constant Real := 2.0 * Pi / 3.0;
   begin
      if Norm2 (P - Q) < Min_Gap * Min_Gap then
         return Too_Close;
      end if;
      declare
         --  The disc is spanned by the ring that stays farther from infinity.
         Swap : constant Boolean := Pole_Reach (Q, A) < Pole_Reach (P, A);
         D    : constant Vec3 := (if Swap then Q else P);
         O    : constant Vec3 := (if Swap then P else Q);
         P0   : constant Point3 := Ring_Point (D, 0.0, A);
         P1   : constant Point3 := Ring_Point (D, Third, A);
         P2   : constant Point3 := Ring_Point (D, 2.0 * Third, A);
         Ring : Ring_Samples;
      begin
         if P0.Inf or else P1.Inf or else P2.Inf
           or else Norm2 (Cross (P1.V - P0.V, P2.V - P0.V)) <= 1.0E-12
           or else Real'Max (Norm2 (P0.V), Real'Max (Norm2 (P1.V), Norm2 (P2.V))) > 1.0E12
         then
            return Too_Close;          --  only when both rings pass (next to) infinity
         end if;
         for K in Sample_Index loop
            Ring (K) := Ring_Point (O, -2.0 * Pi * Real (K) / Real (Lk_Samples), A);
         end loop;
         return Disc_Linking (P0.V, P1.V, P2.V, Ring);
      end;
   end Linking;

end Hopf;
