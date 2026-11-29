package body Polygon_Pi is

   function Build return Table is
      T : Table;
      Sqrt3 : constant Real := Sqrt (3.0);
   begin
      T (0) := (Sides => 6, Inner => 3.0, Outer => 2.0 * Sqrt3, Agreed => 0);
      T (0).Agreed := Agreed_Digits (T (0).Inner, T (0).Outer);
      for K in 1 .. Max_Level loop
         declare
            O : constant Real := T (K - 1).Outer;
            I : constant Real := T (K - 1).Inner;
            New_Outer : constant Real := 2.0 * O * I / (O + I);
            New_Inner : constant Real := Sqrt (New_Outer * I);
         begin
            pragma Assert (New_Inner <= New_Outer);
            T (K) := (Sides  => Sides (K),
                      Inner  => New_Inner,
                      Outer  => New_Outer,
                      Agreed => Agreed_Digits (New_Inner, New_Outer));
         end;
      end loop;
      return T;
   end Build;

   function Scaled (X : Bound) return Integer_64 is
     (Floor (X * 1.0E15));

   function Agreed_Digits (Inner, Outer : Bound) return Digit_Count is
      SI : constant Integer_64 := Scaled (Inner);
      SO : constant Integer_64 := Scaled (Outer);
      P  : Integer_64 := 1_000_000_000_000_000;      --  10**15
      N  : Digit_Count := 0;
   begin
      for D in 1 .. 16 loop
         exit when SI / P /= SO / P;
         N := D;
         exit when D = 16;
         P := P / 10;
      end loop;
      return N;
   end Agreed_Digits;

   function Make_Angles return Angle_Table is
      A : Angle_Table;
   begin
      A (0) := (C => 0.5, S => Sqrt (3.0) / 2.0);
      for L in 1 .. Max_Geo_Level loop
         declare
            C : constant Real := Sqrt ((1.0 + A (L - 1).C) / 2.0);
         begin
            A (L) := (C => C, S => A (L - 1).S / (2.0 * C));
         end;
      end loop;
      return A;
   end Make_Angles;

   function Rotate (P : Point; R : Unit_Angle) return Point is
     ((X => P.X * R.C - P.Y * R.S, Y => P.X * R.S + P.Y * R.C));

   --  Unit vector at Q * 60 degrees, Q in 0 .. 6.
   function Sector_Start (A : Angle_Table; Q : Integer_64) return Point is
      H : constant Real := A (0).S;                  --  sqrt (3) / 2
   begin
      case Q mod 6 is
         when 0 => return (1.0, 0.0);
         when 1 => return (0.5, H);
         when 2 => return (-0.5, H);
         when 3 => return (-1.0, 0.0);
         when 4 => return (-0.5, -H);
         when others => return (0.5, -H);
      end case;
   end Sector_Start;

   function Vertex (A : Angle_Table; L : Geo_Level; I : Vertex_Index;
                    Circumscribed : Boolean) return Point is
      Per_Sector : constant Integer_64 := 2 ** L;
      R : Integer_64 := I mod Per_Sector;
      P : Point := Sector_Start (A, I / Per_Sector);
   begin
      --  Bit J of R stands for 2**J steps of 60 / 2**L degrees, which is
      --  the angle of level L - J.
      for J in 0 .. L - 1 loop
         exit when R = 0;
         if R mod 2 = 1 then
            P := Rotate (P, A (L - J));
         end if;
         R := R / 2;
      end loop;
      if Circumscribed then
         P := Rotate (P, A (L + 1));
         P := (X => P.X / A (L + 1).C, Y => P.Y / A (L + 1).C);
      end if;
      return P;
   end Vertex;

   function Cross (U, V : Point) return Real is (U.X * V.Y - U.Y * V.X);
   function Dot (U, V : Point) return Real is (U.X * V.X + U.Y * V.Y);

   function Nearest_Index (A : Angle_Table; L : Geo_Level; X, Y : Real)
                           return Vertex_Index is
      P  : constant Point := (X, Y);
      Per_Sector : constant Integer_64 := 2 ** L;
      Q  : Integer_64 := 0;
      Lo : Integer_64 := 0;
      Hi : Integer_64 := Per_Sector;
   begin
      for S in Integer_64 range 0 .. 5 loop
         if Cross (Sector_Start (A, S), P) >= 0.0
           and then Cross (Sector_Start (A, S + 1), P) < 0.0
         then
            Q := S;
            exit;
         end if;
      end loop;
      --  Invariant: vertex Lo is at or before P, vertex Hi is after it.
      while Hi - Lo > 1 loop
         declare
            Mid : constant Integer_64 := Lo + (Hi - Lo) / 2;
         begin
            if Cross (Vertex (A, L, Q * Per_Sector + Mid, False), P) >= 0.0 then
               Lo := Mid;
            else
               Hi := Mid;
            end if;
         end;
      end loop;
      declare
         N     : constant Integer_64 := 6 * Per_Sector;
         Low_I : constant Integer_64 := (Q * Per_Sector + Lo) mod N;
         Hi_I  : constant Integer_64 := (Q * Per_Sector + Hi) mod N;
      begin
         if Dot (Vertex (A, L, Hi_I, False), P) > Dot (Vertex (A, L, Low_I, False), P) then
            return Hi_I;
         else
            return Low_I;
         end if;
      end;
   end Nearest_Index;

end Polygon_Pi;
