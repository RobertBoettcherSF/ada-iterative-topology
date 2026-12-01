with System.Storage_Elements;
with Real_Math; use Real_Math;
with Riemann;   use Riemann;
with Mandelbrot;

package body Host_API.Sphere is

   --  The plane is drawn as the square |x|, |y| <= Half_Side.
   Half_Side : constant Real := 2.5;
   --  Plane segments whose ends are both this far are not drawn (the curve
   --  went round through infinity between them).
   Far_Plane : constant Real := 25.0;
   Max_Zoom  : constant := 64;
   Home_Zoom : constant := 16;
   Max_Vertices : constant := 24_576;

   subtype Shape_Index is Integer range 0 .. 4;
   subtype Map_Kind is Integer range 0 .. 4;
   subtype Time_Step is Integer range 0 .. 10_000;
   type Mobius_Parts is array (0 .. 7) of Integer;

   type State is record
      W, H      : Positive := 390;
      Yaw       : Integer := -2_500;        --  centidegrees
      Pitch     : Integer := 2_800;
      Zoom      : Integer range 0 .. Max_Zoom := Home_Zoom;
      Pan_X     : Real := 0.0;              --  px
      Pan_Y     : Real := 0.0;
      Shape     : Shape_Index := 0;
      Highlight : Integer := -1;
      Map       : Map_Kind := 0;
      Shift_Re  : Integer := 100;
      Shift_Im  : Integer := 50;
      Turn_Mod  : Integer := 150;
      Turn_Deg  : Integer := 45;
      Mob       : Mobius_Parts := [100, 0, 0, -100, 100, 0, 0, 100];   --  (z - i) / (z + i)
      Steps     : Chain;
      T         : Time_Step := 0;
      Picked    : Boolean := False;
      Base      : Ext;
      Arg       : Real := 0.523_598_775_598_298_9;   --  30 degrees, for 0 and infinity
      Count     : Natural := 0;
   end record;

   Ready : Boolean := False;
   St    : State;
   Buf   : array (0 .. 3 * Max_Vertices - 1) of Integer;

   function To_Int (V : Real) return Integer is
     (Integer (Floor (Real'Max (-2.0E9, Real'Min (2.0E9, V)) + 0.5)));

   function Hundredths (Re, Im : Integer) return Complex is ((Real (Re) / 100.0, Real (Im) / 100.0));

   function Matrix_Of (Kind : Map_Kind) return Mobius is
   begin
      case Kind is
         when 0 => return Identity;
         when 1 => return ((0.0, 0.0), (1.0, 0.0), (1.0, 0.0), (0.0, 0.0));
         when 2 => return ((1.0, 0.0), Hundredths (St.Shift_Re, St.Shift_Im), (0.0, 0.0), (1.0, 0.0));
         when 3 =>
            declare
               S, C : Unit_Range;
            begin
               Sin_Cos (Real (St.Turn_Deg) * Pi / 180.0, S, C);
               return (Scale (Real (St.Turn_Mod) / 100.0, (C, S)), (0.0, 0.0), (0.0, 0.0), (1.0, 0.0));
            end;
         when 4 =>
            return (Hundredths (St.Mob (0), St.Mob (1)), Hundredths (St.Mob (2), St.Mob (3)),
                    Hundredths (St.Mob (4), St.Mob (5)), Hundredths (St.Mob (6), St.Mob (7)));
      end case;
   end Matrix_Of;

   procedure Rebuild is
      M : constant Mobius := Matrix_Of (St.Map);
   begin
      if St.Map = 0 or else not Is_Map (M) then
         St.Steps := (others => <>);
      else
         St.Steps := Chain_Of (M);
      end if;
   end Rebuild;

   function Now return Mobius is
     (if St.Steps.Count = 0 then Identity else Matrix_At (St.Steps, Real (St.T) / 10_000.0));

   function Shown (P : Ext) return Ext is
      M : constant Mobius := Now;
   begin
      return (if Is_Map (M) then Apply (M, P) else P);
   end Shown;

   procedure Reset is
   begin
      St := (others => <>);
      St.Base := (Inf => False, Z => (0.0, 0.0));
      Ready := True;
   end Reset;

   procedure RS_Set_Size (W, H : Integer) is
   begin
      if Ready and then W in 1 .. 8192 and then H in 1 .. 8192 then
         St.W := W;
         St.H := H;
      end if;
   end RS_Set_Size;

   --  The view, once per frame.
   type View_Cache is record
      Cy, Sy, Cp, Sp : Real := 0.0;
      S, Cx, Cz      : Real := 1.0;   --  sphere radius and centre in px
   end record;

   function Zoom_Factor (Z : Integer) return Real is
     (Mandelbrot.Pow2 (Integer'Max (0, Integer'Min (Max_Zoom, Z))) / 2.0);

   function Cache return View_Cache is
      V : View_Cache;
      S, C : Unit_Range;
   begin
      Sin_Cos (Real (St.Yaw) * Pi / 18_000.0, S, C);
      V.Cy := C;
      V.Sy := S;
      Sin_Cos (Real (St.Pitch) * Pi / 18_000.0, S, C);
      V.Cp := C;
      V.Sp := S;
      V.S := 0.3 * Real (Integer'Min (St.W, St.H)) * Zoom_Factor (St.Zoom);
      V.Cx := Real (St.W) / 2.0 + St.Pan_X;
      V.Cz := Real (St.H) / 2.0 + St.Pan_Y;
      return V;
   end Cache;

   --  World -> view: U right, V up, W towards the viewer (orthographic).
   procedure To_View (P : Vec3; C : View_Cache; U, V, W : out Real) is
      Xr : constant Real := P.X * C.Cy - P.Y * C.Sy;
      Yr : constant Real := P.X * C.Sy + P.Y * C.Cy;
   begin
      U := Xr;
      V := Yr * C.Sp + P.Z * C.Cp;
      W := -Yr * C.Cp + P.Z * C.Sp;
   end To_View;

   --  View -> world (the rotation is orthonormal).
   function To_World (U, V, W : Real; C : View_Cache) return Vec3 is
      Yr : constant Real := V * C.Sp - W * C.Cp;
      Z  : constant Real := V * C.Cp + W * C.Sp;
   begin
      return (U * C.Cy + Yr * C.Sy, -U * C.Sy + Yr * C.Cy, Z);
   end To_World;

   --  Behind the sphere: on it and facing away, or off it and behind its front.
   function Hidden (U, V, W : Real; On_Sphere : Boolean) return Boolean is
      R2 : constant Real := U * U + V * V;
   begin
      if On_Sphere then
         return W < -1.0E-9;
      end if;
      return R2 < 1.0 and then W < Sqrt (1.0 - R2);
   end Hidden;

   procedure Screen (P : Vec3; C : View_Cache; On_Sphere : Boolean; X, Y : out Integer; Behind : out Boolean) is
      U, V, W : Real;
   begin
      To_View (P, C, U, V, W);
      X := To_Int (16.0 * (C.Cx + C.S * U));
      Y := To_Int (16.0 * (C.Cz - C.S * V));
      Behind := Hidden (U, V, W, On_Sphere);
   end Screen;

   procedure Emit (P : Vec3; C : View_Cache; On_Sphere : Boolean; Layer, Curve : Natural; New_Line : Boolean) is
      X, Y   : Integer;
      Behind : Boolean;
   begin
      if St.Count >= Max_Vertices then
         return;
      end if;
      Screen (P, C, On_Sphere, X, Y, Behind);
      Buf (3 * St.Count) := X;
      Buf (3 * St.Count + 1) := Y;
      Buf (3 * St.Count + 2) := (if New_Line then 1 else 0) + (if Behind then 2 else 0)
                                + 4 * (Layer mod 16) + 256 * (Curve mod 256);
      St.Count := St.Count + 1;
   end Emit;

   ---------------------------------------------------------------- shapes

   type Curve_Kind is (Circle, Line, Polyline, Spiral);
   type Curve is record
      Kind : Curve_Kind := Circle;
      C    : Complex;            --  centre, or a point on the line
      R    : Real := 1.0;        --  radius, or the line's angle (radians)
      Poly : Natural := 0;
   end record;

   function Curve_Count (Shape : Shape_Index) return Positive is
     (case Shape is when 0 => 10, when 1 => 5, when 2 => 5, when 3 => 5, when 4 => 1);

   Deg : constant Real := Pi / 180.0;

   function Curve_Of (Shape : Shape_Index; I : Natural) return Curve is
   begin
      case Shape is
         when 0 =>      --  the grid: Re z = -2 .. 2, then Im z = -2 .. 2
            if I < 5 then
               return (Line, (Real (I) - 2.0, 0.0), 90.0 * Deg, 0);
            else
               return (Line, (0.0, Real (I - 5) - 2.0), 0.0, 0);
            end if;
         when 1 =>
            case I is
               when 0 => return (Circle, (0.0, 0.0), 0.5, 0);
               when 1 => return (Circle, (0.0, 0.0), 1.0, 0);      --  the unit circle
               when 2 => return (Circle, (0.0, 0.0), 2.0, 0);
               when 3 => return (Circle, (1.2, 0.9), 0.5, 0);
               when others => return (Circle, (-1.0, -1.0), 0.6, 0);
            end case;
         when 2 =>
            case I is
               when 0 => return (Line, (0.0, 0.0), 0.0, 0);
               when 1 => return (Line, (0.0, 0.0), 60.0 * Deg, 0);
               when 2 => return (Line, (0.0, 0.0), 120.0 * Deg, 0);
               when 3 => return (Line, (1.5, 0.0), 90.0 * Deg, 0);  --  Re z = 1.5
               when others => return (Line, (0.0, -1.2), 20.0 * Deg, 0);
            end case;
         when 3 =>
            return (Polyline, (0.0, 0.0), 0.0, I);
         when 4 =>
            return (Spiral, (0.0, 0.0), 0.2, 0);
      end case;
   end Curve_Of;

   --  The picture: a small house (walls, roof, door, chimney, window).
   function Poly_Points (K : Natural) return Positive is
     (case K is when 0 => 5, when 1 => 3, when 2 => 4, when 3 => 4, when others => 5);

   function Poly_Point (K, J : Natural) return Complex is
      type Pair is array (0 .. 1) of Real;
      P : Pair;
   begin
      case K is
         when 0 =>
            P := (case J is when 0 | 4 => [0.0, 0.0], when 1 => [1.0, 0.0], when 2 => [1.0, 0.8], when others => [0.0, 0.8]);
         when 1 =>
            P := (case J is when 0 => [-0.1, 0.75], when 1 => [0.5, 1.3], when others => [1.1, 0.75]);
         when 2 =>
            P := (case J is when 0 => [0.2, 0.0], when 1 => [0.2, 0.5], when 2 => [0.45, 0.5], when others => [0.45, 0.0]);
         when 3 =>
            P := (case J is when 0 => [0.72, 1.02], when 1 => [0.72, 1.25], when 2 => [0.88, 1.25], when others => [0.88, 0.87]);
         when others =>
            P := (case J is when 0 | 4 => [0.6, 0.3], when 1 => [0.85, 0.3], when 2 => [0.85, 0.55], when others => [0.6, 0.55]);
      end case;
      return (0.25 + 1.2 * P (0), 0.15 + 1.2 * P (1));
   end Poly_Point;

   Per_Edge : constant := 12;

   function Samples (Cv : Curve) return Positive is
     (case Cv.Kind is
         when Circle | Line => 128,
         when Polyline => Per_Edge * (Poly_Points (Cv.Poly) - 1),
         when Spiral => 480);

   function Sample (Cv : Curve; K : Natural) return Ext is
      N : constant Positive := Samples (Cv);
      S, C : Unit_Range;
   begin
      case Cv.Kind is
         when Circle =>
            Sin_Cos (Two_Pi * Real (K) / Real (N), S, C);
            return Finite ((Cv.C.Re + Cv.R * C, Cv.C.Im + Cv.R * S));
         when Line =>
            if K = 0 or else K >= N then
               return Infinity;
            end if;
            declare
               Ts, Tc : Unit_Range;
               T      : Real;
            begin
               Sin_Cos (-Half_Pi + Pi * Real (K) / Real (N), Ts, Tc);
               T := Ts / Tc;                    --  tan, so the samples spread evenly on the sphere
               Sin_Cos (Cv.R, S, C);
               return Finite ((Cv.C.Re + T * C, Cv.C.Im + T * S));
            end;
         when Polyline =>
            declare
               E : constant Natural := Integer'Min (K / Per_Edge, Poly_Points (Cv.Poly) - 2);
               F : constant Real := Real (K - E * Per_Edge) / Real (Per_Edge);
               A : constant Complex := Poly_Point (Cv.Poly, E);
               B : constant Complex := Poly_Point (Cv.Poly, E + 1);
            begin
               return Finite (A + Scale (F, B - A));
            end;
         when Spiral =>                      --  e^((k + i) s), s = -30 .. 30: a loxodrome on the sphere
            declare
               Sv : constant Real := -30.0 + 60.0 * Real (K) / Real (N);
            begin
               Sin_Cos (Sv, S, C);
               return Finite (Scale (Exp (Cv.R * Sv), (C, S)));
            end;
      end case;
   end Sample;

   function On_Plane (Z : Complex) return Vec3 is ((Z.Re, Z.Im, 0.0));

   --  The curve on the plane, cut to the drawn square.
   procedure Plane_Curve (Cv : Curve; M : Mobius; C : View_Cache; Layer, Index : Natural) is
      Prev, P   : Ext;
      Have_Prev : Boolean := False;
      Open      : Boolean := False;
   begin
      for K in 0 .. Samples (Cv) loop
         P := Apply (M, Sample (Cv, K));
         if Have_Prev and then not Prev.Inf and then not P.Inf
           and then not (Max_Norm (Prev.Z) > Far_Plane and then Max_Norm (P.Z) > Far_Plane)
         then
            declare
               D     : constant Complex := P.Z - Prev.Z;
               T0    : Real := 0.0;
               T1    : Real := 1.0;
               Ok    : Boolean := True;
               type Four is array (1 .. 4) of Real;
               Pv    : constant Four := [-D.Re, D.Re, -D.Im, D.Im];
               Qv    : constant Four := [Prev.Z.Re + Half_Side, Half_Side - Prev.Z.Re,
                                         Prev.Z.Im + Half_Side, Half_Side - Prev.Z.Im];
            begin
               for J in Four'Range loop
                  if Pv (J) = 0.0 then
                     if Qv (J) < 0.0 then
                        Ok := False;
                     end if;
                  elsif Pv (J) < 0.0 then
                     T0 := Real'Max (T0, Qv (J) / Pv (J));
                  else
                     T1 := Real'Min (T1, Qv (J) / Pv (J));
                  end if;
               end loop;
               if Ok and then T0 <= T1 then
                  if not (Open and then T0 = 0.0) then
                     Emit (On_Plane (Prev.Z + Scale (T0, D)), C, False, Layer, Index, True);
                  end if;
                  Emit (On_Plane (Prev.Z + Scale (T1, D)), C, False, Layer, Index, False);
                  Open := T1 = 1.0;
               else
                  Open := False;
               end if;
            end;
         else
            Open := False;
         end if;
         Prev := P;
         Have_Prev := True;
      end loop;
   end Plane_Curve;

   procedure Sphere_Curve (Cv : Curve; M : Mobius; C : View_Cache; Layer, Index : Natural) is
   begin
      for K in 0 .. Samples (Cv) loop
         Emit (To_Sphere (Apply (M, Sample (Cv, K))), C, True, Layer, Index, K = 0);
      end loop;
   end Sphere_Curve;

   procedure Wire (C : View_Cache) is
      S, Co, Sl, Cl : Unit_Range;
   begin
      for K in 0 .. 11 loop                  --  meridians every 30 degrees
         Sin_Cos (Real (K) * 30.0 * Deg, S, Co);
         for J in 0 .. 36 loop
            Sin_Cos (Real (J * 5 - 90) * Deg, Sl, Cl);
            Emit ((Cl * Co, Cl * S, Sl), C, True, 0, K, J = 0);
         end loop;
      end loop;
      for L in -2 .. 2 loop                  --  parallels every 30 degrees; the equator
         Sin_Cos (Real (L) * 30.0 * Deg, Sl, Cl);
         for J in 0 .. 72 loop
            Sin_Cos (Real (J) * 5.0 * Deg, S, Co);
            Emit ((Cl * Co, Cl * S, Sl), C, True, (if L = 0 then 1 else 0), L + 2, J = 0);
         end loop;
      end loop;
   end Wire;

   procedure Grid (C : View_Cache) is
      V : Real;
   begin
      for I in 0 .. 10 loop
         V := -Half_Side + 0.5 * Real (I);
         for J in 0 .. 20 loop
            Emit ((V, -Half_Side + 0.25 * Real (J), 0.0), C, False, 2, I, J = 0);
         end loop;
         for J in 0 .. 20 loop
            Emit ((-Half_Side + 0.25 * Real (J), V, 0.0), C, False, 2, I, J = 0);
         end loop;
      end loop;
   end Grid;

   --  From the north pole through the point to the far one of its plane
   --  point and its sphere point (beyond 60 the plane point is pulled in).
   procedure Pole_Line (C : View_Cache) is
      Q : constant Ext := Shown (St.Base);
   begin
      if not St.Picked or else Q.Inf then
         return;
      end if;
      declare
         R2  : constant Real := Abs2 (Q.Z);
         Pz  : constant Complex := (if R2 > 3600.0 then Scale (60.0 / Sqrt (Real'Min (R2, 1.0E30)), Q.Z) else Q.Z);
         S   : constant Vec3 := To_Sphere (Q);
         E   : constant Vec3 := (if R2 < 1.0 then S else On_Plane (Pz));
      begin
         for K in 0 .. 32 loop
            declare
               F : constant Real := Real (K) / 32.0;
            begin
               Emit ((F * E.X, F * E.Y, 1.0 + F * (E.Z - 1.0)), C, False, 6, 0, K = 0);
            end;
         end loop;
      end;
   end Pole_Line;

   function RS_Frame return Integer is
   begin
      if not Ready then
         return -1;
      end if;
      St.Count := 0;
      declare
         C : constant View_Cache := Cache;
         M : constant Mobius := Now;
         Moved : constant Boolean := St.Steps.Count > 0 and then St.T > 0;
      begin
         Grid (C);
         Wire (C);
         for I in 0 .. Curve_Count (St.Shape) - 1 loop
            if Moved then
               Plane_Curve (Curve_Of (St.Shape, I), Identity, C, 7, I);
               Sphere_Curve (Curve_Of (St.Shape, I), Identity, C, 5, I);
            end if;
            Plane_Curve (Curve_Of (St.Shape, I), M, C, 3, I);
            Sphere_Curve (Curve_Of (St.Shape, I), M, C, 4, I);
         end loop;
         Pole_Line (C);
      end;
      return St.Count;
   end RS_Frame;

   function RS_Buffer return Integer is
      use System.Storage_Elements;
      V : constant Integer_Address := To_Integer (Buf'Address);
   begin
      if not Ready then
         return -1;
      end if;
      return (if V <= Integer_Address (Integer'Last) then Integer (V) else -1);   --  wasm32: always fits
   end RS_Buffer;

   function RS_Vertex (I, Field : Integer) return Integer is
     (if Ready and then I in 0 .. St.Count - 1 and then Field in 0 .. 2 then Buf (3 * I + Field) else -1);

   ---------------------------------------------------------------- view

   function RS_View (Field : Integer) return Integer is
   begin
      if not Ready then
         return -1;
      end if;
      declare
         C : constant View_Cache := Cache;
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
   end RS_View;

   procedure RS_Home is
   begin
      if Ready then
         St.Yaw := -2_500;
         St.Pitch := 2_800;
         St.Zoom := Home_Zoom;
         St.Pan_X := 0.0;
         St.Pan_Y := 0.0;
      end if;
   end RS_Home;

   procedure RS_Rotate (D_Yaw, D_Pitch : Integer) is
   begin
      if Ready and then abs D_Yaw <= 36_000 and then abs D_Pitch <= 36_000 then
         St.Yaw := St.Yaw + D_Yaw;
         if St.Yaw > 18_000 then
            St.Yaw := St.Yaw - 36_000;
         elsif St.Yaw <= -18_000 then
            St.Yaw := St.Yaw + 36_000;
         end if;
         St.Pitch := Integer'Max (-8_900, Integer'Min (8_900, St.Pitch + D_Pitch));
      end if;
   end RS_Rotate;

   Max_Pan : constant Real := 20_000.0;

   procedure RS_Pan (Dx, Dy : Integer) is
   begin
      if Ready and then abs Dx <= 1_000_000 and then abs Dy <= 1_000_000 then
         St.Pan_X := Real'Max (-Max_Pan, Real'Min (Max_Pan, St.Pan_X + Real (Dx) / 16.0));
         St.Pan_Y := Real'Max (-Max_Pan, Real'Min (Max_Pan, St.Pan_Y + Real (Dy) / 16.0));
      end if;
   end RS_Pan;

   procedure RS_Zoom_At (Px, Py, Steps : Integer) is
   begin
      if not Ready or else abs Steps > 64 or else abs Px > 1_000_000 or else abs Py > 1_000_000 then
         return;
      end if;
      declare
         Z_New : constant Integer := Integer'Max (0, Integer'Min (Max_Zoom, St.Zoom + Steps));
         F     : constant Real := Zoom_Factor (Z_New) / Zoom_Factor (St.Zoom);
         X     : constant Real := Real (Px) / 16.0;
         Y     : constant Real := Real (Py) / 16.0;
         Cx    : constant Real := Real (St.W) / 2.0 + St.Pan_X;
         Cy    : constant Real := Real (St.H) / 2.0 + St.Pan_Y;
      begin
         --  keep the point under the finger in place
         St.Pan_X := Real'Max (-Max_Pan, Real'Min (Max_Pan, X - F * (X - Cx) - Real (St.W) / 2.0));
         St.Pan_Y := Real'Max (-Max_Pan, Real'Min (Max_Pan, Y - F * (Y - Cy) - Real (St.H) / 2.0));
         St.Zoom := Z_New;
      end;
   end RS_Zoom_At;

   ---------------------------------------------------------------- shapes, maps

   function RS_Shapes return Integer is (4);

   function RS_Set_Shape (K : Integer) return Integer is
   begin
      if not Ready or else K not in Shape_Index then
         return -1;
      end if;
      St.Shape := K;
      St.Highlight := -1;
      return 0;
   end RS_Set_Shape;

   function RS_Shape return Integer is (if Ready then St.Shape else -1);
   function RS_Curves return Integer is (if Ready then Curve_Count (St.Shape) else -1);
   function RS_Highlight return Integer is (if Ready then St.Highlight else -2);

   procedure RS_Set_Map (Kind : Integer) is
   begin
      if Ready and then Kind in Map_Kind then
         St.Map := Kind;
         St.T := 0;
         Rebuild;
      end if;
   end RS_Set_Map;

   function RS_Map return Integer is (if Ready then St.Map else -1);

   function RS_Set_Shift (Re, Im : Integer) return Integer is
   begin
      if not Ready or else Re not in -300 .. 300 or else Im not in -300 .. 300 then
         return -1;
      end if;
      St.Shift_Re := Re;
      St.Shift_Im := Im;
      Rebuild;
      return 0;
   end RS_Set_Shift;

   function RS_Set_Turn (Modulus, Degrees : Integer) return Integer is
   begin
      if not Ready or else Modulus not in 25 .. 400 or else Degrees not in -180 .. 180 then
         return -1;
      end if;
      St.Turn_Mod := Modulus;
      St.Turn_Deg := Degrees;
      Rebuild;
      return 0;
   end RS_Set_Turn;

   function RS_Set_Mobius (Ar, Ai, Br, Bi, Cr, Ci, Dr, Di : Integer) return Integer is
      P : constant Mobius_Parts := [Ar, Ai, Br, Bi, Cr, Ci, Dr, Di];
   begin
      if not Ready or else (for some V of P => V not in -1_000 .. 1_000) then
         return -1;
      end if;
      declare
         M : constant Mobius := (Hundredths (Ar, Ai), Hundredths (Br, Bi), Hundredths (Cr, Ci), Hundredths (Dr, Di));
      begin
         if not Is_Map (M) then
            return -1;                       --  a d - b c = 0: not a Moebius map
         end if;
      end;
      St.Mob := P;
      Rebuild;
      return 0;
   end RS_Set_Mobius;

   function RS_Param (I : Integer) return Integer is
   begin
      if not Ready then
         return -1;
      end if;
      case I is
         when 0 => return St.Shift_Re;
         when 1 => return St.Shift_Im;
         when 2 => return St.Turn_Mod;
         when 3 => return St.Turn_Deg;
         when 4 .. 11 => return St.Mob (I - 4);
         when others => return -1;
      end case;
   end RS_Param;

   function RS_Steps return Integer is (if Ready then St.Steps.Count else -1);

   function RS_Step_Kind (I : Integer) return Integer is
     (if Ready and then I in 1 .. St.Steps.Count then Step_Kind'Pos (St.Steps.Steps (I).Kind) else -1);

   procedure RS_Set_T (T : Integer) is
   begin
      if Ready and then T in Time_Step then
         St.T := T;
      end if;
   end RS_Set_T;

   function RS_T return Integer is (if Ready then St.T else -1);

   function RS_Preset (K : Integer) return Integer is
   begin
      if not Ready or else K not in 0 .. 3 then
         return -1;
      end if;
      RS_Home;
      St.T := 0;
      St.Picked := True;
      case K is
         when 0 =>
            St.Shape := 1;
            St.Highlight := 1;
            St.Map := 0;
            St.Base := Finite ((0.866_025_403_784_438_6, 0.5));
         when 1 =>
            St.Shape := 2;
            St.Highlight := 3;
            St.Map := 0;
            St.Base := Finite ((1.5, 2.0));
         when 2 =>
            St.Shape := 1;
            St.Highlight := 1;
            St.Map := 1;
            St.Base := Finite ((0.0, 0.0));
         when others =>
            St.Shape := 4;
            St.Highlight := 0;
            St.Map := 3;
            St.Turn_Mod := 160;
            St.Turn_Deg := 40;
            St.Base := Finite ((1.0, 0.0));
      end case;
      Rebuild;
      return 0;
   end RS_Preset;

   ---------------------------------------------------------------- the point

   procedure Set_Base (P : Ext) is
   begin
      St.Base := P;
      St.Picked := True;
      if not P.Inf and then Abs2 (P.Z) > 1.0E-24 then
         St.Arg := Arctan2 (P.Z.Im, P.Z.Re);
      end if;
   end Set_Base;

   function RS_Pick (Px, Py : Integer) return Integer is
   begin
      if not Ready or else abs Px > 1_000_000 or else abs Py > 1_000_000 then
         return -1;
      end if;
      declare
         C      : constant View_Cache := Cache;
         U      : constant Real := (Real (Px) / 16.0 - C.Cx) / C.S;
         V      : constant Real := (C.Cz - Real (Py) / 16.0) / C.S;
         R2     : constant Real := U * U + V * V;
         Ws     : Real := -1.0E30;           --  depth of the sphere's front there
         Wp     : Real := -1.0E30;           --  depth of the plane there
         Plane  : Complex;
         Hit    : Ext;
         Kind   : Integer := 0;
         M      : constant Mobius := Now;
      begin
         if R2 <= 1.0 then
            Ws := Sqrt (1.0 - R2);
         end if;
         if abs C.Sp > 0.05 then
            Wp := -V * C.Cp / C.Sp;
            declare
               P : constant Vec3 := To_World (U, V, Wp, C);
            begin
               Plane := (P.X, P.Y);
               if Max_Norm (Plane) > 4.0 * Half_Side then          --  only near the drawn square
                  Wp := -1.0E30;
               end if;
            end;
         end if;
         if Ws > -1.0E29 and then Ws >= Wp then
            Hit := To_Plane (To_World (U, V, Ws, C));
            Kind := 2;
         elsif Wp > -1.0E29 then
            Hit := Finite (Plane);
            Kind := 1;
         else
            return 0;
         end if;
         --  keep the point as it was before the map
         Set_Base ((if Is_Map (M) then Apply (Inverse (M), Hit) else Hit));
         return Kind;
      end;
   end RS_Pick;

   procedure RS_Pick_Slide (S : Integer) is
   begin
      if not Ready or else S not in 0 .. 10_000 then
         return;
      end if;
      if S = 10_000 then
         St.Base := Infinity;
         St.Picked := True;
         return;
      end if;
      declare
         Half : constant Real := 0.5 * Pi * (1.0 - Real (S) / 10_000.0);   --  half the angle from N
         Sh, Ch, Sa, Ca : Unit_Range;
         R    : Real;
      begin
         Sin_Cos (Half, Sh, Ch);
         R := Ch / Sh;                       --  |z| = cot (angle / 2)
         Sin_Cos (St.Arg, Sa, Ca);
         St.Base := Finite ((R * Ca, R * Sa));
         St.Picked := True;
      end;
   end RS_Pick_Slide;

   function RS_Pick_Abs (Milli : Integer) return Integer is
   begin
      if not Ready or else Milli not in -1 .. 1_000_000_000 then
         return -1;
      end if;
      if Milli = -1 then
         St.Base := Infinity;
      else
         declare
            Sa, Ca : Unit_Range;
            R      : constant Real := Real (Milli) / 1000.0;
         begin
            Sin_Cos (St.Arg, Sa, Ca);
            St.Base := Finite ((R * Ca, R * Sa));
         end;
      end if;
      St.Picked := True;
      return 0;
   end RS_Pick_Abs;

   procedure RS_Pick_Clear is
   begin
      if Ready then
         St.Picked := False;
      end if;
   end RS_Pick_Clear;

   procedure Sci (X : Real; M, E : out Integer) is
      A : constant Real := abs X;
      Mm : Mantissa_3;
   begin
      if A < 1.0E-30 then
         M := 0;
         E := -99;
         return;
      end if;
      To_Scientific (Real'Min (A, 1.0E30), Mm, E);
      M := (if X < 0.0 then -Mm else Mm);
   end Sci;

   function RS_Point (Field : Integer) return Integer is
   begin
      if not Ready or else Field not in 0 .. 14 then
         return -1;
      end if;
      if Field = 0 then
         return (if St.Picked then 1 else 0);
      end if;
      declare
         Q : constant Ext := Shown (St.Base);
         S : constant Vec3 := To_Sphere (Q);
         M, E : Integer;
         B : constant Ext := St.Base;
      begin
         case Field is
            when 1 => return (if Q.Inf then 1 else 0);
            when 2 | 3 =>
               if Q.Inf then
                  return -1;
               end if;
               Sci (Sqrt (Real'Min (Abs2 (Q.Z), 1.0E30)), M, E);
               return (if Field = 2 then M else E);
            when 4 => return To_Int (10_000.0 * S.Z);
            when 5 => return To_Int (10_000.0 * Pole_Distance (Q));
            when 6 .. 9 =>
               if Q.Inf then
                  return 0;
               end if;
               Sci ((if Field <= 7 then Q.Z.Re else Q.Z.Im), M, E);
               return (if Field mod 2 = 0 then M else E);
            when 10 => return Height_Note (S.Z);
            when 11 =>
               if B.Inf then
                  return 10_000;
               end if;
               return To_Int (10_000.0 * (1.0 - 2.0 * Arctan2 (1.0, Sqrt (Real'Min (Abs2 (B.Z), 1.0E30))) / Pi));
            when 12 =>
               if B.Inf then
                  return -1;
               end if;
               return To_Int (Real'Min (1.0E9, 1000.0 * Sqrt (Real'Min (Abs2 (B.Z), 1.0E30))));
            when 13 => return (if B.Inf then 0 else To_Int (1000.0 * B.Z.Re));
            when others => return (if B.Inf then 0 else To_Int (1000.0 * B.Z.Im));
         end case;
      end;
   end RS_Point;

   function RS_Marker (Which, Field : Integer) return Integer is
   begin
      if not Ready or else Which not in 0 .. 3 or else Field not in 0 .. 3 then
         return -1;
      end if;
      declare
         C : constant View_Cache := Cache;
         Q : constant Ext := Shown (St.Base);
         P : Vec3;
         On_Sphere : Boolean := True;
         Show : Boolean := True;
         X, Y : Integer;
         Behind : Boolean;
      begin
         case Which is
            when 0 => P := North;
            when 1 => P := (0.0, 0.0, -1.0);
            when 2 =>
               Show := St.Picked and then not Q.Inf;
               P := (if Q.Inf then North else On_Plane (Q.Z));
               On_Sphere := False;
            when others =>
               Show := St.Picked;
               P := To_Sphere (Q);
         end case;
         Screen (P, C, On_Sphere, X, Y, Behind);
         case Field is
            when 0 => return X;
            when 1 => return Y;
            when 2 => return (if Behind then 1 else 0);
            when others => return (if Show then 1 else 0);
         end case;
      end;
   end RS_Marker;

end Host_API.Sphere;
