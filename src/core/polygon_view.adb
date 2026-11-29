package body Polygon_View is

   type Octave_Fraction is array (0 .. 15) of Real;
   Fraction : constant Octave_Fraction :=
     [1.0, 1.0442737824274138, 1.0905077326652577, 1.1387886347566916,
      1.189207115002721, 1.241857812073484, 1.2968395546510096,
      1.3542555469368927, 1.4142135623730951, 1.4768261459394993,
      1.5422108254079407, 1.6104903319492543, 1.681792830507429,
      1.7562521603732995, 1.8340080864093424, 1.9152065613971474];

   function Pow2 (Z : Zoom_Step) return Real is
      R : Real := Fraction (Z mod 16);
   begin
      for Octave in 1 .. Z / 16 loop
         R := R * 2.0;
      end loop;
      return R;
   end Pow2;

   function Clamp (X : Real) return Centre_Coord is
     (if X < -2.0 then -2.0 elsif X > 2.0 then 2.0 else X);

   procedure Pan (V : in out View; Dx, Dy : Drag) is
      S : constant Real := Scale (V);
   begin
      V.Cx := Clamp (V.Cx - Real (Dx) / S);
      V.Cy := Clamp (V.Cy + Real (Dy) / S);
   end Pan;

   procedure Zoom_At (V : in out View; Px, Py : Drag; D : Zoom_Delta) is
      S  : constant Real := Scale (V);
      Ox : constant Real := Real (Px) - Real (V.W) / 2.0;
      Oy : constant Real := Real (Py) - Real (V.H) / 2.0;
      Ux : constant Real := V.Cx + Ox / S;
      Uy : constant Real := V.Cy - Oy / S;
      Z  : constant Integer := V.Zoom + D;
   begin
      V.Zoom := (if Z < 0 then 0 elsif Z > Max_Zoom then Max_Zoom else Z);
      declare
         S2 : constant Real := Scale (V);
      begin
         V.Cx := Clamp (Ux - Ox / S2);
         V.Cy := Clamp (Uy + Oy / S2);
      end;
   end Zoom_At;

   procedure Zoom_Centred (V : in out View; D : Zoom_Delta) is
      Z : constant Integer := V.Zoom + D;
   begin
      V.Zoom := (if Z < 0 then 0 elsif Z > Max_Zoom then Max_Zoom else Z);
   end Zoom_Centred;

   procedure Zoom_To_Edge (V : in out View; A : Angle_Table; K : Level) is
      Half   : constant Unit_Angle := A (K + 1);
      Inner  : constant Real := Half.C;             --  inner edge midpoint radius
      Outer  : constant Real := 1.0 / Half.C;       --  outer corner radius
      Span   : constant Real := Outer - Inner;
      Mid    : constant Real := (Inner + Outer) / 2.0;
      Target : constant Real := 0.6 * Real (Integer'Min (V.W, V.H));
   begin
      V.Cx := Mid * Half.C;
      V.Cy := Mid * Half.S;
      V.Zoom := 0;
      while V.Zoom < Max_Zoom and then Scale (V) * Span < Target loop
         V.Zoom := V.Zoom + 1;
      end loop;
   end Zoom_To_Edge;

   --  Liang-Barsky clip of P1-P2 to the box [-W, 2W] x [-H, 2H].
   procedure Clip (V : View; X1, Y1, X2, Y2 : Real;
                   Visible : out Boolean; Seg : out Segment) is
      Xmin : constant Real := -Real (V.W);
      Xmax : constant Real := 2.0 * Real (V.W);
      Ymin : constant Real := -Real (V.H);
      Ymax : constant Real := 2.0 * Real (V.H);
      Dx : constant Real := X2 - X1;
      Dy : constant Real := Y2 - Y1;
      T0 : Real := 0.0;
      T1 : Real := 1.0;

      procedure Edge (P, Q : Real) is
      begin
         if P = 0.0 then
            if Q < 0.0 then
               Visible := False;
            end if;
         else
            declare
               R : constant Real := Q / P;
            begin
               if P < 0.0 then
                  if R > T1 then
                     Visible := False;
                  elsif R > T0 then
                     T0 := R;
                  end if;
               else
                  if R < T0 then
                     Visible := False;
                  elsif R < T1 then
                     T1 := R;
                  end if;
               end if;
            end;
         end if;
      end Edge;

      function Round (X : Real) return Screen_Coord is
         F : constant Integer_64 :=
           Floor ((if X < -20_000.0 then -20_000.0
                   elsif X > 20_000.0 then 20_000.0 else X) + 0.5);
      begin
         return Screen_Coord (Integer_64'Max (-20_000, Integer_64'Min (20_000, F)));
      end Round;
   begin
      Visible := True;
      Seg := (others => 0);
      Edge (-Dx, X1 - Xmin);
      Edge (Dx, Xmax - X1);
      Edge (-Dy, Y1 - Ymin);
      Edge (Dy, Ymax - Y1);
      if Visible then
         Seg := (X1 => Round (X1 + T0 * Dx), Y1 => Round (Y1 + T0 * Dy),
                 X2 => Round (X1 + T1 * Dx), Y2 => Round (Y1 + T1 * Dy));
      end if;
   end Clip;

   procedure Trace (A : Angle_Table; V : View; K : Level; Which : Shape;
                    Segs : in out Segment_Array; R : out Trace_Result) is
      S  : constant Real := Scale (V);
      L  : Geo_Level := K;
      Circ : constant Boolean := Which = Outer;
      Radius : Real := 1.0;            --  radius of the drawn vertices
      N  : Integer_64;
      Half_Diag : constant Real :=
        Sqrt (Real (V.W) ** 2 + Real (V.H) ** 2) / 2.0 / S;
      D  : constant Real := Sqrt (V.Cx ** 2 + V.Cy ** 2);
      First : Integer_64 := 0;
      Span  : Integer_64;              --  vertex steps to cover
      Whole : Boolean;
   begin
      if Which = Circle then
         --  Sag of a level-L polygon: 1 - cos (theta/2) = s^2 / (1 + c).
         L := 3;
         while L < Max_Geo_Level - 1
           and then S * A (L + 1).S ** 2 / (1.0 + A (L + 1).C) >= 0.25
         loop
            L := L + 1;
         end loop;
      end if;
      if Circ then
         Radius := 1.0 / A (L + 1).C;
      end if;
      N := Geo_Sides (L) + 1;
      R := (Count => 0, Level => L, Stride => 1, Error_Mpx => 0);

      --  Which vertices can be on screen? Everything when the view sees the
      --  centre region; otherwise an angular window around the direction of
      --  the view centre, widened generously (alpha >= true half-angle,
      --  sin theta < theta).
      Whole := D <= 2.0 * Half_Diag or else D < 1.0E-9;
      Span := N;
      if not Whole then
         declare
            Alpha : constant Real := Half_Diag / (D - Half_Diag);
            Steps : constant Real := Alpha / A (L).S + 2.0;
         begin
            if Steps < Real (N / 2) then
               Span := 2 * Integer_64 (Steps) + 2;
               First := (Nearest_Index (A, L, V.Cx, V.Cy) - Span / 2) mod N;
            else
               Whole := True;
            end if;
         end;
      end if;

      R.Stride := (Span + Max_Segments - 1) / Max_Segments;
      if R.Stride > 1 then
         --  Chord over Stride vertices vs the skipped ones: the sag of an
         --  arc of angle Stride * theta at this radius, in pixels.
         declare
            Arc : constant Real := Real (R.Stride) * A (L).S * 1.05;
            Err : constant Real := S * Radius * Arc ** 2 / 8.0;
         begin
            R.Error_Mpx := (if Err > 1.0E6 then 1_000_000
                            else Natural (Floor (Err * 1000.0)) + 1);
         end;
      end if;

      declare
         Steps : constant Integer_64 := (Span + R.Stride - 1) / R.Stride;
         Prev_X, Prev_Y : Real := 0.0;

         procedure Screen (I : Integer_64; X, Y : out Real) is
            P : constant Point := Vertex (A, L, I mod N, Circ);
         begin
            X := Real (V.W) / 2.0 + (P.X - V.Cx) * S;
            Y := Real (V.H) / 2.0 - (P.Y - V.Cy) * S;
         end Screen;
      begin
         Screen (First, Prev_X, Prev_Y);
         for J in 1 .. Steps loop
            exit when R.Count = Max_Segments;
            declare
               I : constant Integer_64 :=
                 (if J = Steps and then Whole then First
                  else First + Integer_64'Min (J * R.Stride, Span));
               X, Y : Real;
               Ok   : Boolean;
               Seg  : Segment;
            begin
               Screen (I, X, Y);
               Clip (V, Prev_X, Prev_Y, X, Y, Ok, Seg);
               if Ok then
                  R.Count := R.Count + 1;
                  Segs (R.Count) := Seg;
               end if;
               Prev_X := X;
               Prev_Y := Y;
            end;
         end loop;
      end;
   end Trace;

   procedure Edge_Mark (A : Angle_Table; V : View; K : Level;
                        X, Y : out Screen_Coord; Visible : out Boolean) is
      S  : constant Real := Scale (V);
      Px : constant Real := Real (V.W) / 2.0 + (A (K + 1).C - V.Cx) * S;
      Py : constant Real := Real (V.H) / 2.0 - (A (K + 1).S - V.Cy) * S;

      function Pin (Z : Real) return Screen_Coord is
        (Screen_Coord (Floor ((if Z < -20_000.0 then -20_000.0
                               elsif Z > 20_000.0 then 20_000.0 else Z) + 0.5)));
   begin
      Visible := Px >= 0.0 and then Px <= Real (V.W) and then Py >= 0.0 and then Py <= Real (V.H);
      X := Pin (Px);
      Y := Pin (Py);
   end Edge_Mark;

end Polygon_View;
