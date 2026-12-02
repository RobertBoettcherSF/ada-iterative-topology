with System.Storage_Elements;
with Interfaces; use Interfaces;
with Real_Math;  use Real_Math;
with Riemann;    use Riemann;
with Hopf;       use Hopf;
with Mandelbrot;

package body Host_API.Hopf is

   Max_Points   : constant := 64;
   Ring_Samples_Drawn : constant := 160;
   Far_Draw     : constant Real := 30.0;      --  ring parts farther out are not drawn
   Max_Zoom     : constant := 64;
   Home_Zoom    : constant := 16;
   Max_Vertices : constant := 11_000;
   Max_Base     : constant := 1_024;
   Pairs_Max    : constant := 16;              --  hf_all_links looks at the first 16 points

   subtype Point_Index is Integer range 0 .. Max_Points - 1;
   subtype Time_Step is Integer range 0 .. 10_000;
   type Point_List is array (Point_Index) of Vec3;

   type State is record
      W, H       : Positive := 390;
      Yaw        : Integer := -2_500;          --  centidegrees
      Pitch      : Integer := 2_000;
      Zoom       : Integer range 0 .. Max_Zoom := Home_Zoom;
      Pan_X      : Real := 0.0;
      Pan_Y      : Real := 0.0;
      Bs         : Positive := 160;            --  base view square
      B_Yaw      : Integer := -3_000;
      B_Pitch    : Integer := 2_500;
      Points     : Point_List;
      Count      : Natural range 0 .. Max_Points := 0;
      Lat        : Integer range -85 .. 85 := 30;
      Per        : Integer range 1 .. 48 := 16;
      Guide      : Boolean := False;           --  the points are a latitude set
      Turn       : Integer range 0 .. 359 := 0;
      T          : Time_Step := 0;
      Pair_A     : Integer := -1;
      Pair_B     : Integer := -1;
      Preset     : Integer := -1;
      N_Main     : Natural := 0;
      N_Base     : Natural := 0;
      Pairs      : Natural := 0;
      Linked     : Natural := 0;
      Close      : Natural := 0;
   end record;

   Ready : Boolean := False;
   St    : State;
   Buf   : array (0 .. 3 * Max_Vertices - 1) of Integer;
   BBuf  : array (0 .. 3 * Max_Base - 1) of Integer;

   function To_Int (V : Real) return Integer is
     (Integer (Floor (Real'Max (-2.0E9, Real'Min (2.0E9, V)) + 0.5)));

   function Radians_Cd (Cd : Integer) return Real is (Real (Cd) * Pi / 18_000.0);
   function Flow_Angle return Real is (Real (St.T) / 10_000.0 * Pi);
   function Turn_Angle return Real is (Real (St.Turn) * Pi / 180.0);
   function Shown (I : Point_Index) return Vec3 is (Turn_X (St.Points (I), Flow_Angle));

   function Unit (P : Vec3) return Vec3 is (Scale (1.0 / Sqrt (Real'Max (1.0E-30, Real'Min (1.0E30, Norm2 (P)))), P));

   procedure Reset is
   begin
      St := (others => <>);
      Buf := [others => 0];
      BBuf := [others => 0];
      Ready := True;
      declare
         Ignore : constant Integer := HF_Preset (0);
      begin
         null;
      end;
   end Reset;

   procedure Fix_Pair is
   begin
      if St.Pair_A not in 0 .. St.Count - 1 or else St.Pair_B not in 0 .. St.Count - 1 or else St.Pair_A = St.Pair_B then
         if St.Count >= 2 then
            St.Pair_A := St.Count - 2;
            St.Pair_B := St.Count - 1;
         else
            St.Pair_A := -1;
            St.Pair_B := -1;
         end if;
      end if;
   end Fix_Pair;

   ---------------------------------------------------------------- views

   type View_Cache is record
      Cy, Sy, Cp, Sp : Real := 0.0;
      S, Cx, Cz      : Real := 1.0;
   end record;

   function Make (Yaw, Pitch : Integer; S, Cx, Cz : Real) return View_Cache is
      V : View_Cache;
      Sn, Cs : Unit_Range;
   begin
      Sin_Cos (Radians_Cd (Yaw), Sn, Cs);
      V.Cy := Cs;
      V.Sy := Sn;
      Sin_Cos (Radians_Cd (Pitch), Sn, Cs);
      V.Cp := Cs;
      V.Sp := Sn;
      V.S := S;
      V.Cx := Cx;
      V.Cz := Cz;
      return V;
   end Make;

   function Zoom_Factor (Z : Integer) return Real is
     (Mandelbrot.Pow2 (Integer'Max (0, Integer'Min (Max_Zoom, Z))) / 2.0);

   function Main_View return View_Cache is
     (Make (St.Yaw, St.Pitch, 0.12 * Real (Integer'Min (St.W, St.H)) * Zoom_Factor (St.Zoom),
            Real (St.W) / 2.0 + St.Pan_X, Real (St.H) / 2.0 + St.Pan_Y));

   function Base_View return View_Cache is
     (Make (St.B_Yaw, St.B_Pitch, 0.42 * Real (St.Bs), Real (St.Bs) / 2.0, Real (St.Bs) / 2.0));

   --  Screen position (px) and depth (towards the viewer) of P.
   procedure Screen (P : Vec3; C : View_Cache; Sx, Sy, Depth : out Real) is
      Xr : constant Real := C.Cy * P.X - C.Sy * P.Y;
      Yr : constant Real := C.Sy * P.X + C.Cy * P.Y;
   begin
      Sx := C.Cx + C.S * Xr;
      Sy := C.Cz - C.S * (Yr * C.Sp + P.Z * C.Cp);
      Depth := -Yr * C.Cp + P.Z * C.Sp;
   end Screen;

   --  The front point of the unit sphere under the screen point, if any.
   procedure Unproject (Px, Py : Real; C : View_Cache; P : out Vec3; Hit : out Boolean) is
      U  : constant Real := (Px - C.Cx) / C.S;
      V  : constant Real := (C.Cz - Py) / C.S;
      R2 : constant Real := U * U + V * V;
   begin
      P := (0.0, 0.0, 1.0);
      Hit := R2 <= 1.0;
      if Hit then
         declare
            W  : constant Real := Sqrt (Real'Max (0.0, 1.0 - R2));
            Yr : constant Real := V * C.Sp - W * C.Cp;
            Z  : constant Real := V * C.Cp + W * C.Sp;
         begin
            P := Unit ((C.Cy * U + C.Sy * Yr, -C.Sy * U + C.Cy * Yr, Z));
         end;
      end if;
   end Unproject;

   procedure HF_Set_Size (W, H : Integer) is
   begin
      if Ready and then W in 16 .. 8_192 and then H in 16 .. 8_192 then
         St.W := W;
         St.H := H;
      end if;
   end HF_Set_Size;

   function HF_View (Field : Integer) return Integer is
   begin
      if not Ready then
         return -1;
      end if;
      declare
         C : constant View_Cache := Main_View;
      begin
         case Field is
            when 0 => return St.Yaw;
            when 1 => return St.Pitch;
            when 2 => return St.Zoom;
            when 3 => return To_Int (16.0 * St.Pan_X);
            when 4 => return To_Int (16.0 * St.Pan_Y);
            when 5 => return To_Int (16.0 * C.Cx);
            when 6 => return To_Int (16.0 * C.Cz);
            when 7 => return To_Int (16.0 * C.S);
            when others => return -1;
         end case;
      end;
   end HF_View;

   procedure HF_Home is
   begin
      if Ready then
         St.Yaw := -2_500;
         St.Pitch := 2_000;
         St.Zoom := Home_Zoom;
         St.Pan_X := 0.0;
         St.Pan_Y := 0.0;
         St.B_Yaw := -3_000;
         St.B_Pitch := 2_500;
      end if;
   end HF_Home;

   procedure Turn_View (Yaw, Pitch : in out Integer; D_Yaw, D_Pitch : Integer) is
   begin
      if abs D_Yaw <= 36_000 and then abs D_Pitch <= 36_000 then
         Yaw := Yaw + D_Yaw;
         if Yaw > 18_000 then
            Yaw := Yaw - 36_000;
         elsif Yaw <= -18_000 then
            Yaw := Yaw + 36_000;
         end if;
         Pitch := Integer'Max (-8_900, Integer'Min (8_900, Pitch + D_Pitch));
      end if;
   end Turn_View;

   procedure HF_Rotate (D_Yaw, D_Pitch : Integer) is
   begin
      if Ready then
         Turn_View (St.Yaw, St.Pitch, D_Yaw, D_Pitch);
      end if;
   end HF_Rotate;

   Max_Pan : constant Real := 20_000.0;

   procedure HF_Pan (Dx, Dy : Integer) is
   begin
      if Ready and then abs Dx <= 1_000_000 and then abs Dy <= 1_000_000 then
         St.Pan_X := Real'Max (-Max_Pan, Real'Min (Max_Pan, St.Pan_X + Real (Dx) / 16.0));
         St.Pan_Y := Real'Max (-Max_Pan, Real'Min (Max_Pan, St.Pan_Y + Real (Dy) / 16.0));
      end if;
   end HF_Pan;

   procedure HF_Zoom_At (Px, Py, Steps : Integer) is
   begin
      if not Ready or else abs Px > 1_000_000 or else abs Py > 1_000_000 or else abs Steps > 64 then
         return;
      end if;
      declare
         Old : constant Real := Zoom_Factor (St.Zoom);
         Z   : constant Integer := Integer'Max (0, Integer'Min (Max_Zoom, St.Zoom + Steps));
         K   : constant Real := Zoom_Factor (Z) / Old;
         Fx  : constant Real := Real (Px) / 16.0;
         Fy  : constant Real := Real (Py) / 16.0;
         Ox  : constant Real := Real (St.W) / 2.0 + St.Pan_X;
         Oy  : constant Real := Real (St.H) / 2.0 + St.Pan_Y;
      begin
         St.Zoom := Z;
         --  the point under the finger stays there
         St.Pan_X := Real'Max (-Max_Pan, Real'Min (Max_Pan, Fx + (Ox - Fx) * K - Real (St.W) / 2.0));
         St.Pan_Y := Real'Max (-Max_Pan, Real'Min (Max_Pan, Fy + (Oy - Fy) * K - Real (St.H) / 2.0));
      end;
   end HF_Zoom_At;

   procedure HF_Base_Size (S : Integer) is
   begin
      if Ready and then S in 16 .. 4_096 then
         St.Bs := S;
      end if;
   end HF_Base_Size;

   function HF_Base_View (Field : Integer) return Integer is
     (if not Ready then -1
      else (case Field is
              when 0 => St.B_Yaw,
              when 1 => St.B_Pitch,
              when 2 => To_Int (16.0 * Base_View.S),
              when others => -1));

   procedure HF_Base_Rotate (D_Yaw, D_Pitch : Integer) is
   begin
      if Ready then
         Turn_View (St.B_Yaw, St.B_Pitch, D_Yaw, D_Pitch);
      end if;
   end HF_Base_Rotate;

   ---------------------------------------------------------------- points

   function HF_Max return Integer is (Max_Points);
   function HF_Count return Integer is (if Ready then St.Count else -1);

   procedure Append (P : Vec3) is
   begin
      if St.Count < Max_Points then
         St.Points (St.Count) := Unit (P);
         St.Count := St.Count + 1;
      end if;
   end Append;

   --  A point placed where it shows now: undo the flow.
   procedure Place (P : Vec3) is
   begin
      Append (Turn_X (P, -Flow_Angle));
      St.Guide := False;
      St.Preset := -1;
      St.Pair_A := St.Count - 2;
      St.Pair_B := St.Count - 1;
      Fix_Pair;
   end Place;

   function HF_Add (Px, Py : Integer) return Integer is
      P   : Vec3;
      Hit : Boolean;
   begin
      if not Ready or else abs Px > 1_000_000 or else abs Py > 1_000_000 then
         return -1;
      end if;
      if St.Count = Max_Points then
         return -2;
      end if;
      Unproject (Real (Px) / 16.0, Real (Py) / 16.0, Base_View, P, Hit);
      if not Hit then
         return -1;
      end if;
      Place (P);
      return St.Count - 1;
   end HF_Add;

   function HF_Add_LL (Lat, Lon : Integer) return Integer is
   begin
      if not Ready or else Lat not in -9_000 .. 9_000 or else Lon not in -36_000 .. 36_000 then
         return -1;
      end if;
      if St.Count = Max_Points then
         return -2;
      end if;
      Place (Turn_X (From_Lat_Lon (Radians_Cd (Lat), Radians_Cd (Lon)), Flow_Angle));
      return St.Count - 1;
   end HF_Add_LL;

   function HF_Hit (Px, Py, R : Integer) return Integer is
      Best   : Integer := -1;
      Best_D : Real := Real'Last;
   begin
      if not Ready or else abs Px > 1_000_000 or else abs Py > 1_000_000 or else R not in 0 .. 100_000 then
         return -1;
      end if;
      declare
         C : constant View_Cache := Base_View;
      begin
         for I in 0 .. St.Count - 1 loop
            declare
               Sx, Sy, D : Real;
            begin
               Screen (Shown (I), C, Sx, Sy, D);
               if D >= 0.0 then
                  declare
                     Dx : constant Real := 16.0 * Sx - Real (Px);
                     Dy : constant Real := 16.0 * Sy - Real (Py);
                     Q  : constant Real := Dx * Dx + Dy * Dy;
                  begin
                     if Q <= Real (R) * Real (R) and then Q < Best_D then
                        Best := I;
                        Best_D := Q;
                     end if;
                  end;
               end if;
            end;
         end loop;
      end;
      return Best;
   end HF_Hit;

   function HF_Move (I, Px, Py : Integer) return Integer is
      P   : Vec3;
      Hit : Boolean;
   begin
      if not Ready or else I not in 0 .. St.Count - 1 or else abs Px > 1_000_000 or else abs Py > 1_000_000 then
         return -1;
      end if;
      Unproject (Real (Px) / 16.0, Real (Py) / 16.0, Base_View, P, Hit);
      if not Hit then
         return -1;
      end if;
      St.Points (I) := Unit (Turn_X (P, -Flow_Angle));
      St.Guide := False;
      St.Preset := -1;
      return 0;
   end HF_Move;

   procedure HF_Clear is
   begin
      if Ready then
         St.Count := 0;
         St.Guide := False;
         St.Preset := -1;
         Fix_Pair;
      end if;
   end HF_Clear;

   function Cd (X : Real) return Integer is (To_Int (X * 18_000.0 / Pi));

   function HF_Point (I, Field : Integer) return Integer is
   begin
      if not Ready or else I not in 0 .. St.Count - 1 or else Field not in 0 .. 10 then
         return -1;
      end if;
      declare
         P : constant Vec3 := St.Points (I);
         S : constant Vec3 := Shown (I);
         Lon : constant Real := Arctan2 (P.Y, P.X);
      begin
         case Field is
            when 0 => return To_Int (10_000.0 * S.X);
            when 1 => return To_Int (10_000.0 * S.Y);
            when 2 => return To_Int (10_000.0 * S.Z);
            when 3 => return (Cd (Lon) + 36_000) mod 36_000;
            when 4 => return Cd (Arctan2 (P.Z, Sqrt (Real'Min (1.0, P.X * P.X + P.Y * P.Y))));
            when 5 => return Cd (Lon);
            when 6 .. 8 =>
               declare
                  Sx, Sy, D : Real;
               begin
                  Screen (S, Base_View, Sx, Sy, D);
                  return (case Field is when 6 => To_Int (16.0 * Sx), when 7 => To_Int (16.0 * Sy),
                                        when others => (if D < 0.0 then 1 else 0));
               end;
            when 9 => return Height_Note (Real'Max (-1.0, Real'Min (1.0, S.Z)));
            when others => return To_Int (10_000.0 * Pole_Reach (S, Turn_Angle));
         end case;
      end;
   end HF_Point;

   ---------------------------------------------------------------- presets

   function HF_Presets return Integer is (5);
   function HF_Last_Preset return Integer is (if Ready then St.Preset else -2);

   procedure Latitude_Set (Lat_Deg, N : Integer) is
   begin
      for K in 0 .. N - 1 loop
         Append (From_Lat_Lon (Real (Lat_Deg) * Pi / 180.0, 2.0 * Pi * Real (K) / Real (N)));
      end loop;
   end Latitude_Set;

   function HF_Preset (K : Integer) return Integer is
   begin
      if not Ready or else K not in 0 .. 4 then
         return -1;
      end if;
      St.Count := 0;
      St.Turn := 0;
      St.T := 0;
      St.Guide := False;
      case K is
         when 0 =>
            St.Lat := 30;
            St.Per := 16;
            Latitude_Set (30, 16);
            St.Guide := True;
            St.Pair_A := 0;
            St.Pair_B := 8;
         when 1 =>
            Latitude_Set (60, 12);
            Latitude_Set (25, 12);
            Latitude_Set (-10, 12);
            Latitude_Set (-45, 12);
            St.Pair_A := 0;
            St.Pair_B := 12;
         when 2 =>
            declare
               S60, C60 : Unit_Range;
            begin
               Sin_Cos (Pi / 3.0, S60, C60);
               for J in 0 .. 15 loop
                  declare
                     S, C : Unit_Range;
                  begin
                     Sin_Cos (2.0 * Pi * Real (J) / 16.0, S, C);
                     Append ((C, S * C60, S * S60));
                  end;
               end loop;
            end;
            St.Pair_A := 0;
            St.Pair_B := 4;
         when 3 =>
            declare
               Seed : Unsigned_32 := 20_261_202;
               function Next return Real is
               begin
                  Seed := Seed * 1_103_515_245 + 12_345;
                  return Real (Shift_Right (Seed, 8)) / 16_777_216.0;
               end Next;
            begin
               for J in 0 .. 7 loop
                  declare
                     Z   : constant Real := 2.0 * Next - 1.0;
                     Lon : constant Real := 2.0 * Pi * Next;
                     R   : constant Real := Sqrt (Real'Max (0.0, 1.0 - Z * Z));
                     S, C : Unit_Range;
                  begin
                     Sin_Cos (Lon, S, C);
                     Append ((R * C, R * S, Z));
                  end;
                  pragma Loop_Invariant (St.Count = J + 1);
               end loop;
            end;
            St.Pair_A := 0;
            St.Pair_B := 1;
         when others =>
            Append ((0.0, 0.0, 1.0));
            Append (From_Lat_Lon (Pi / 3.0, 0.0));
            Append (From_Lat_Lon (Pi / 3.0, Pi));
            Append (From_Lat_Lon (Pi / 12.0, Half_Pi));
            Append ((0.0, 0.0, -1.0));
            St.Pair_A := 0;
            St.Pair_B := 4;
      end case;
      St.Preset := K;
      Fix_Pair;
      return 0;
   end HF_Preset;

   function HF_Set_Latitude (Lat, N : Integer) return Integer is
   begin
      if not Ready or else Lat not in -85 .. 85 or else Lat mod 5 /= 0 or else N not in 1 .. 48 then
         return -1;
      end if;
      St.Lat := Lat;
      St.Per := N;
      St.Count := 0;
      Latitude_Set (Lat, N);
      St.Guide := True;
      St.Preset := -1;
      St.Pair_A := 0;
      St.Pair_B := N / 2;
      Fix_Pair;
      return 0;
   end HF_Set_Latitude;

   function HF_Latitude return Integer is (if Ready then St.Lat else -999);
   function HF_Per_Latitude return Integer is (if Ready then St.Per else -1);

   function HF_Set_Turn (Degrees : Integer) return Integer is
   begin
      if not Ready or else Degrees not in 0 .. 359 then
         return -1;
      end if;
      St.Turn := Degrees;
      return 0;
   end HF_Set_Turn;

   function HF_Turn return Integer is (if Ready then St.Turn else -1);

   procedure HF_Set_T (T : Integer) is
   begin
      if Ready and then T in Time_Step then
         St.T := T;
      end if;
   end HF_Set_T;

   function HF_T return Integer is (if Ready then St.T else -1);

   ---------------------------------------------------------------- linking

   function HF_Set_Pair (A, B : Integer) return Integer is
   begin
      if not Ready or else A not in 0 .. St.Count - 1 or else B not in 0 .. St.Count - 1 or else A = B then
         return -1;
      end if;
      St.Pair_A := A;
      St.Pair_B := B;
      return 0;
   end HF_Set_Pair;

   function HF_Pair (Which : Integer) return Integer is
     (if not Ready then -1 elsif Which = 0 then St.Pair_A elsif Which = 1 then St.Pair_B else -1);

   function HF_Linking return Integer is
   begin
      if not Ready or else St.Pair_A not in 0 .. St.Count - 1 or else St.Pair_B not in 0 .. St.Count - 1
        or else St.Pair_A = St.Pair_B
      then
         return -99;
      end if;
      return Linking (Shown (St.Pair_A), Shown (St.Pair_B), Turn_Angle);
   end HF_Linking;

   function HF_All_Links (Field : Integer) return Integer is
   begin
      if not Ready or else Field not in 0 .. 2 then
         return -1;
      end if;
      if Field = 0 then
         St.Pairs := 0;
         St.Linked := 0;
         St.Close := 0;
         for I in 0 .. Integer'Min (St.Count, Pairs_Max) - 1 loop
            for J in I + 1 .. Integer'Min (St.Count, Pairs_Max) - 1 loop
               declare
                  L : constant Integer := Linking (Shown (I), Shown (J), Turn_Angle);
               begin
                  St.Pairs := St.Pairs + 1;
                  if L = 1 then
                     St.Linked := St.Linked + 1;
                  elsif L = Too_Close then
                     St.Close := St.Close + 1;
                  end if;
               end;
               pragma Loop_Invariant (St.Pairs <= Pairs_Max * Pairs_Max);
            end loop;
         end loop;
         return St.Pairs;
      end if;
      return (if Field = 1 then St.Linked else St.Close);
   end HF_All_Links;

   ---------------------------------------------------------------- drawing

   procedure Emit (P : Vec3; C : View_Cache; Layer, Ring : Natural; New_Line : Boolean) is
      Sx, Sy, D : Real;
      Band : Natural;
   begin
      if St.N_Main >= Max_Vertices then
         return;
      end if;
      Screen (P, C, Sx, Sy, D);
      Band := (if D > 0.75 then 0 elsif D > 0.0 then 1 elsif D > -0.75 then 2 else 3);
      Buf (3 * St.N_Main) := To_Int (16.0 * Sx);
      Buf (3 * St.N_Main + 1) := To_Int (16.0 * Sy);
      Buf (3 * St.N_Main + 2) := (if New_Line then 1 else 0) + 2 * Band + 8 * (Layer mod 8) + 256 * (Ring mod 256);
      St.N_Main := St.N_Main + 1;
   end Emit;

   procedure Emit_Base (P : Vec3; C : View_Cache; Layer : Natural; New_Line : Boolean) is
      Sx, Sy, D : Real;
   begin
      if St.N_Base >= Max_Base then
         return;
      end if;
      Screen (P, C, Sx, Sy, D);
      BBuf (3 * St.N_Base) := To_Int (16.0 * Sx);
      BBuf (3 * St.N_Base + 1) := To_Int (16.0 * Sy);
      BBuf (3 * St.N_Base + 2) := (if New_Line then 1 else 0) + (if D < -1.0E-9 then 2 else 0) + 4 * (Layer mod 16);
      St.N_Base := St.N_Base + 1;
   end Emit_Base;

   function HF_Frame return Integer is
   begin
      if not Ready then
         return -1;
      end if;
      St.N_Main := 0;
      declare
         C : constant View_Cache := Main_View;
         A : constant Real := Turn_Angle;
      begin
         --  the unit sphere (the image of W = 0 after the turn): three circles
         for Plane in 0 .. 2 loop
            for K in 0 .. 64 loop
               declare
                  S, Co : Unit_Range;
               begin
                  Sin_Cos (2.0 * Pi * Real (K) / 64.0, S, Co);
                  Emit ((case Plane is when 0 => (Co, S, 0.0), when 1 => (Co, 0.0, S), when others => (0.0, Co, S)),
                        C, 0, 0, K = 0);
               end;
            end loop;
         end loop;
         for I in 0 .. St.Count - 1 loop
            declare
               P   : constant Vec3 := Shown (I);
               Pen : Boolean := True;
            begin
               for K in 0 .. Ring_Samples_Drawn loop
                  declare
                     Q : constant Point3 := Ring_Point (P, 2.0 * Pi * Real (K) / Real (Ring_Samples_Drawn), A);
                  begin
                     if Q.Inf or else Norm2 (Q.V) > Far_Draw * Far_Draw then
                        Pen := True;
                     else
                        Emit (Q.V, C, 1, I, Pen);
                        Pen := False;
                     end if;
                  end;
               end loop;
            end;
         end loop;
      end;
      return St.N_Main;
   end HF_Frame;

   function HF_Base_Frame return Integer is
   begin
      if not Ready then
         return -1;
      end if;
      St.N_Base := 0;
      declare
         C : constant View_Cache := Base_View;
         procedure Circle (Lat : Real; Layer : Natural; Flow : Boolean) is
            Sl, Cl : Unit_Range;
         begin
            Sin_Cos (Lat, Sl, Cl);
            for K in 0 .. 64 loop
               declare
                  S, Co : Unit_Range;
                  P : Vec3;
               begin
                  Sin_Cos (2.0 * Pi * Real (K) / 64.0, S, Co);
                  P := (Cl * Co, Cl * S, Sl);
                  Emit_Base ((if Flow then Turn_X (P, Flow_Angle) else P), C, Layer, K = 0);
               end;
            end loop;
         end Circle;
      begin
         for M in 0 .. 5 loop                       --  meridians every 30 degrees
            declare
               Sm, Cm : Unit_Range;
            begin
               Sin_Cos (Pi * Real (M) / 6.0, Sm, Cm);
               for K in 0 .. 64 loop
                  declare
                     S, Co : Unit_Range;
                  begin
                     Sin_Cos (2.0 * Pi * Real (K) / 64.0, S, Co);
                     Emit_Base ((Co * Cm, Co * Sm, S), C, 0, K = 0);
                  end;
               end loop;
            end;
         end loop;
         for J in -2 .. 2 loop
            if J /= 0 then
               Circle (Real (J) * Pi / 6.0, 0, False);
            end if;
         end loop;
         Circle (0.0, 1, False);
         if St.Guide then
            Circle (Real (St.Lat) * Pi / 180.0, 2, True);
         end if;
      end;
      return St.N_Base;
   end HF_Base_Frame;

   function Address_Of (A : System.Address) return Integer is
      use System.Storage_Elements;
      V : constant Integer_Address := To_Integer (A);
   begin
      return (if V <= Integer_Address (Integer'Last) then Integer (V) else -1);   --  wasm32: always fits
   end Address_Of;

   function HF_Buffer return Integer is (if Ready then Address_Of (Buf'Address) else -1);
   function HF_Base_Buffer return Integer is (if Ready then Address_Of (BBuf'Address) else -1);

   function HF_Vertex (I, Field : Integer) return Integer is
     (if Ready and then I in 0 .. St.N_Main - 1 and then Field in 0 .. 2 then Buf (3 * I + Field) else -1);
   function HF_Base_Vertex (I, Field : Integer) return Integer is
     (if Ready and then I in 0 .. St.N_Base - 1 and then Field in 0 .. 2 then BBuf (3 * I + Field) else -1);

end Host_API.Hopf;
