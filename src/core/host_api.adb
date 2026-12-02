with Interfaces;         use Interfaces;
with Iterative_Topology;
with Polygon_Pi;         use Polygon_Pi;
with Polygon_View;       use Polygon_View;
with Pi_Sound;
with Epicycles;
with Lissajous;
with Collatz;
with Mandelbrot;
with System.Storage_Elements;
with Real_Math;          use Real_Math;

with Host_API.Sphere;
with Host_API.Hopf;
package body Host_API is

   type Page_State is record
      Angles : Angle_Table;
      Rows   : Table;
      View   : Polygon_View.View;
      Mag    : Polygon_View.View;
      Level  : Polygon_Pi.Level;
      Segs   : Segment_Array;
      Last   : Trace_Result;
   end record;

   Ready : Boolean := False;
   State : Page_State;

   --  Epicycles page state (v0.2).
   Ep_Max_Zoom : constant := 64;
   type Chain_Points is array (Epicycles.Chain_Length) of Epicycles.Point;
   type Epicycle_State is record
      Kind  : Epicycles.Curve_Kind := Epicycles.Infinity;
      W     : Epicycles.Twiddles;
      S     : Epicycles.Samples;
      C     : Epicycles.Circles;
      K     : Epicycles.Circle_Count := Epicycles.N;
      Wd    : Pixels := 390;
      Ht    : Pixels := 390;
      Zoom  : Integer range 0 .. Ep_Max_Zoom := 0;
      Chain : Chain_Points;            --  model coordinates, 0 .. K
   end record;
   Ep : Epicycle_State;

   --  Lissajous page state (v0.3).
   type Lissajous_State is record
      Index  : Lissajous.Ratio_Index := 2;
      Phase  : Lissajous.Phase_Degrees := 90;
      Detune : Lissajous.Detune_Milli := 0;
      Wd, Ht : Pixels := 390;
   end record;
   Li : Lissajous_State;

   --  Collatz page state (v0.4).
   Cz : Collatz.Orbit;

   --  Mandelbrot page state (v0.5).
   Md_Max_Pixels : constant := 2_000_000;
   Jl_Max_Pixels : constant := 1_000_000;
   subtype Render_Side is Positive range 1 .. 4_096;
   type Md_Buffer_Type is array (0 .. Md_Max_Pixels - 1) of Integer;
   type Jl_Buffer_Type is array (0 .. Jl_Max_Pixels - 1) of Integer;
   Md_Buf : Md_Buffer_Type := [others => 0];
   Jl_Buf : Jl_Buffer_Type := [others => 0];
   Rabbit_X : constant Real := -0.12256_11668_76653_6;
   Rabbit_Y : constant Real := 0.74486_17666_19744_2;
   type Md_State_Type is record
      W, H     : Render_Side := 390;
      Cx       : Real := -0.75;
      Cy       : Real := 0.0;
      Zoom     : Mandelbrot.Zoom_Step := 0;
      R_Cx     : Real := -0.75;            --  the view of the render in progress
      R_Cy     : Real := 0.0;
      R_Pixel  : Real := 0.01;
      R_Iter   : Mandelbrot.Iter_Count := 200;
      Pick_X   : Real := Rabbit_X;
      Pick_Y   : Real := Rabbit_Y;
      Orb      : Mandelbrot.Orbit_Points;
      Last     : Mandelbrot.Orbit_Index := 0;
      Escaped  : Boolean := False;
      Period   : Mandelbrot.Period_Count := 0;
      Cycle    : Mandelbrot.Cycle_Points;
      Jw, Jh   : Render_Side := 390;
      J_Cx     : Real := Rabbit_X;          --  c of the Julia render in progress
      J_Cy     : Real := Rabbit_Y;
   end record;
   Md : Md_State_Type;

   procedure Md_Pick_Update;   --  orbit and loop of the picked point

   function ABI_Version return Integer is (9);
   function Version_Major return Integer is (Iterative_Topology.Version_Major);
   function Version_Minor return Integer is (Iterative_Topology.Version_Minor);
   function Version_Patch return Integer is (Iterative_Topology.Version_Patch);

   procedure Init is
   begin
      State.Angles := Make_Angles;
      State.Rows := Build;
      State.View := Default_View (390, 390);
      State.Mag := Default_View (140, 140);
      State.Level := 0;
      State.Segs := [others => (others => 0)];
      State.Last := (Count => 0, Level => 0, Stride => 1, Error_Mpx => 0);
      Ep.Kind := Epicycles.Infinity;
      Ep.W := Epicycles.Make_Twiddles;
      Ep.S := Epicycles.Sample (Ep.Kind);
      Ep.C := Epicycles.Transform (Ep.S, Ep.W);
      Ep.K := Epicycles.N;
      Ep.Wd := 390;
      Ep.Ht := 390;
      Ep.Zoom := 0;
      Ep.Chain := [others => (0.0, 0.0)];
      Li := (Index => 2, Phase => 90, Detune => 0, Wd => 390, Ht => 390);
      Collatz.Trace (27, Cz);
      Md := (others => <>);
      Md_Pick_Update;
      Host_API.Sphere.Reset;
      Host_API.Hopf.Reset;
      Ready := True;
   end Init;

   function Valid_Level (K : Integer) return Boolean is
     (Ready and then K in Polygon_Pi.Level);

   function PP_Levels return Integer is (Max_Level + 1);

   function PP_Sides (K : Integer) return Integer is
     (if Valid_Level (K) then State.Rows (K).Sides else -1);

   function PP_Agreed (K : Integer) return Integer is
     (if Valid_Level (K) then State.Rows (K).Agreed else -1);

   function PP_Chunk (K, Which, Chunk : Integer) return Integer is
   begin
      if not Valid_Level (K) or else Which not in 0 .. 1 or else Chunk not in 0 .. 3 then
         return -1;
      end if;
      declare
         V : constant Integer_64 :=
           Scaled (if Which = 0 then State.Rows (K).Inner else State.Rows (K).Outer);
         Below : constant Integer_64 :=
           (case Chunk is
               when 0 => 1_000_000_000_000_000,
               when 1 => 10_000_000_000,
               when 2 => 100_000,
               when others => 1);
      begin
         return Integer ((V / Below) mod (if Chunk = 0 then 10 else 100_000));
      end;
   end PP_Chunk;

   procedure PP_Set_Size (W, H : Integer) is
   begin
      if Ready and then W in Pixels and then H in Pixels then
         State.View.W := W;
         State.View.H := H;
      end if;
   end PP_Set_Size;

   procedure PP_Set_Level (K : Integer) is
   begin
      if Valid_Level (K) then
         State.Level := K;
      end if;
   end PP_Set_Level;

   function PP_Level return Integer is (if Ready then State.Level else -1);

   procedure PP_Pan (Dx, Dy : Integer) is
   begin
      if Ready and then Dx in Drag and then Dy in Drag then
         Pan (State.View, Dx, Dy);
      end if;
   end PP_Pan;

   procedure PP_Zoom (Px, Py, D : Integer) is
   begin
      if Ready and then Px in Drag and then Py in Drag and then D in Zoom_Delta then
         Zoom_At (State.View, Px, Py, D);
      end if;
   end PP_Zoom;

   procedure PP_Reset is
   begin
      if Ready then
         State.View := Default_View (State.View.W, State.View.H);
      end if;
   end PP_Reset;

   procedure PP_Zoom_Centred (D : Integer) is
   begin
      if Ready and then D in Zoom_Delta then
         Zoom_Centred (State.View, D);
      end if;
   end PP_Zoom_Centred;

   function PP_Centred return Integer is
     (if Ready and then State.View.Cx = 0.0 and then State.View.Cy = 0.0
      then 1 else 0);

   procedure PP_Zoom_Edge is
   begin
      if Ready then
         Zoom_To_Edge (State.View, State.Angles, State.Level);
      end if;
   end PP_Zoom_Edge;

   function PP_Zoom_Step return Integer is (if Ready then State.View.Zoom else -1);

   function PP_Trace (Shape : Integer) return Integer is
   begin
      if not Ready or else Shape not in 0 .. 2 then
         return -1;
      end if;
      Trace (State.Angles, State.View, State.Level,
             Polygon_View.Shape'Val (Shape), State.Segs, State.Last);
      return State.Last.Count;
   end PP_Trace;

   function PP_Seg (I, Field : Integer) return Integer is
   begin
      if not Ready or else I not in 1 .. State.Last.Count or else Field not in 0 .. 3 then
         return -1;
      end if;
      declare
         S : constant Segment := State.Segs (I);
      begin
         case Field is
            when 0 => return S.X1;
            when 1 => return S.Y1;
            when 2 => return S.X2;
            when others => return S.Y2;
         end case;
      end;
   end PP_Seg;

   function PP_Stride return Integer is
     (if Ready then Integer (Integer_64'Min (State.Last.Stride, Integer_64 (Integer'Last))) else -1);

   function PP_Error_Mpx return Integer is (if Ready then State.Last.Error_Mpx else -1);

   function PP_Trace_Level return Integer is (if Ready then State.Last.Level else -1);

   procedure PM_Set_Size (W, H : Integer) is
   begin
      if Ready and then W in Pixels and then H in Pixels then
         State.Mag.W := W;
         State.Mag.H := H;
      end if;
   end PM_Set_Size;

   procedure Lock_Magnifier is
   begin
      Zoom_To_Edge (State.Mag, State.Angles, State.Level);
   end Lock_Magnifier;

   function PM_Trace (Shape : Integer) return Integer is
   begin
      if not Ready or else Shape not in 0 .. 2 then
         return -1;
      end if;
      Lock_Magnifier;
      Trace (State.Angles, State.Mag, State.Level,
             Polygon_View.Shape'Val (Shape), State.Segs, State.Last);
      return State.Last.Count;
   end PM_Trace;

   function PM_Zoom_Step return Integer is
   begin
      if not Ready then
         return -1;
      end if;
      Lock_Magnifier;
      return State.Mag.Zoom;
   end PM_Zoom_Step;

   function PP_Mark (Field : Integer) return Integer is
      X, Y : Screen_Coord;
      Visible : Boolean;
   begin
      if not Ready or else Field not in 0 .. 2 then
         return -1;
      end if;
      Edge_Mark (State.Angles, State.View, State.Level, X, Y, Visible);
      return (case Field is when 0 => X, when 1 => Y, when others => Boolean'Pos (Visible));
   end PP_Mark;

   function Gap_Value (Which : Integer) return Real is
      G : constant Real := Edge_Gap (State.Angles, State.Level);
   begin
      case Which is
         when 0 => return G;
         when 1 => return G * Scale (State.View);
         when 2 =>
            Lock_Magnifier;
            return G * Scale (State.Mag);
         when others =>
            return State.Rows (State.Level).Outer - State.Rows (State.Level).Inner;
      end case;
   end Gap_Value;

   function PP_Gap (Which, Part : Integer) return Integer is
      M : Mantissa_3;
      E : Integer;
   begin
      if not Ready or else Which not in 0 .. 3 or else Part not in 0 .. 1 then
         return -1;
      end if;
      declare
         G : constant Real := Gap_Value (Which);
      begin
         To_Scientific ((if G < 1.0E-30 then 1.0E-30 elsif G > 1.0E30 then 1.0E30 else G), M, E);
      end;
      return (if Part = 0 then M else E);
   end PP_Gap;

   function PP_Gap_Ratio_Milli return Integer is
   begin
      if not Ready or else State.Level = 0 then
         return (if Ready then 0 else -1);
      end if;
      return Integer (Floor (1000.0 * Edge_Gap (State.Angles, State.Level - 1)
                             / Edge_Gap (State.Angles, State.Level) + 0.5));
   end PP_Gap_Ratio_Milli;

   function PP_Note_Mhz (K : Integer) return Integer is
     (if Valid_Level (K) then Pi_Sound.Note_Millihertz (K) else -1);

   function PP_Beat_Mhz (K : Integer) return Integer is
   begin
      if not Valid_Level (K) then
         return -1;
      end if;
      declare
         R : constant Real := (State.Rows (K).Outer - State.Rows (K).Inner)
                              / (State.Rows (0).Outer - State.Rows (0).Inner);
      begin
         return Pi_Sound.Beat_Millihertz ((if R < 1.0E-30 then 1.0E-30 elsif R > 1.0 then 1.0 else R));
      end;
   end PP_Beat_Mhz;

   function PP_Drone_Mhz return Integer is
     (if Ready then Pi_Sound.Drone_Millihertz (State.View.Zoom) else -1);

   ---------------------------------------------------------------------
   --  Epicycles
   ---------------------------------------------------------------------

   function EP_Curves return Integer is
     (Epicycles.Curve_Kind'Pos (Epicycles.Curve_Kind'Last) + 1);

   procedure EP_Set_Curve (Kind : Integer) is
   begin
      if Ready and then Kind in 0 .. EP_Curves - 1 then
         Ep.Kind := Epicycles.Curve_Kind'Val (Kind);
         Ep.S := Epicycles.Sample (Ep.Kind);
         Ep.C := Epicycles.Transform (Ep.S, Ep.W);
      end if;
   end EP_Set_Curve;

   function EP_Curve return Integer is
     (if Ready then Epicycles.Curve_Kind'Pos (Ep.Kind) else -1);

   function EP_Circles return Integer is (Epicycles.N);

   procedure EP_Set_K (K : Integer) is
   begin
      if Ready and then K in Epicycles.Circle_Count then
         Ep.K := K;
      end if;
   end EP_Set_K;

   function EP_K return Integer is (if Ready then Ep.K else -1);

   procedure EP_Set_Size (W, H : Integer) is
   begin
      if Ready and then W in Pixels and then H in Pixels then
         Ep.Wd := W;
         Ep.Ht := H;
      end if;
   end EP_Set_Size;

   procedure EP_Zoom (D : Integer) is
   begin
      if Ready and then D in -10_000 .. 10_000 then
         Ep.Zoom := Integer'Max (0, Integer'Min (Ep_Max_Zoom, Ep.Zoom + D));
      end if;
   end EP_Zoom;

   function EP_Zoom_Step return Integer is (if Ready then Ep.Zoom else -1);

   --  Pixels per unit: the square -1 .. 1 fills 76 % of the shorter side.
   function Ep_Scale return Real is
     (0.38 * Real (Integer'Min (Ep.Wd, Ep.Ht)) * Pow2 (Ep.Zoom));

   function To_Sub (V : Real) return Integer is
     (Integer (Floor (Real'Max (-1.0E7, Real'Min (1.0E7, 16.0 * V)) + 0.5)));

   function Screen (P : Epicycles.Point; Field : Integer) return Integer is
     (if Field = 0 then To_Sub (Real (Ep.Wd) / 2.0 + P.X * Ep_Scale)
      else To_Sub (Real (Ep.Ht) / 2.0 - P.Y * Ep_Scale));

   function EP_Frame (Tq : Integer) return Integer is
   begin
      if not Ready or else Tq not in 0 .. 999_999 then
         return -1;
      end if;
      declare
         T : constant Real := Real (Tq) / 1_000_000.0;
         P : Epicycles.Point := (0.0, 0.0);
      begin
         Ep.Chain (0) := P;
         for I in 1 .. Ep.K loop
            declare
               Sn, Co : Unit_Range;
               Ci     : Epicycles.Circle renames Ep.C (I);
            begin
               Sin_Cos (Two_Pi * Real (Ci.Freq) * T, Sn, Co);
               P := (X => P.X + Ci.Re * Co - Ci.Im * Sn, Y => P.Y + Ci.Re * Sn + Ci.Im * Co);
               Ep.Chain (I) := P;
            end;
         end loop;
      end;
      return Ep.K;
   end EP_Frame;

   function EP_Chain (I, Field : Integer) return Integer is
   begin
      if not Ready or else I not in 0 .. Ep.K or else Field not in 0 .. 2 then
         return -1;
      elsif Field = 2 then
         return (if I = 0 then 0 else To_Sub (Ep.C (I).Radius * Ep_Scale));
      else
         return Screen (Ep.Chain (I), Field);
      end if;
   end EP_Chain;

   function EP_Target (I, Field : Integer) return Integer is
     (if Ready and then I in Epicycles.Sample_Index and then Field in 0 .. 1
      then Screen (Ep.S (I), Field) else -1);

   function EP_Error (K, Part : Integer) return Integer is
   begin
      if not Ready or else K not in Epicycles.Circle_Count or else Part not in 0 .. 1 then
         return -1;
      end if;
      declare
         E : constant Real := Real'Min (1.0E30, Epicycles.Max_Error (Ep.C, K, Ep.S, Ep.W));
         M : Mantissa_3;
         X : Integer;
      begin
         if E < 1.0E-30 then
            return (if Part = 0 then 0 else -99);
         end if;
         To_Scientific (E, M, X);
         return (if Part = 0 then M else X);
      end;
   end EP_Error;

   function EP_Tip_Ratio_Milli return Integer is
   begin
      if not Ready then
         return -1;
      end if;
      declare
         R   : constant Real := Epicycles.Reach (Ep.C, Ep.K);
         Tip : constant Epicycles.Point := Ep.Chain (Ep.K);
         D   : constant Real := Sqrt (Real'Min (Max_Sqrt_Arg, Tip.X * Tip.X + Tip.Y * Tip.Y));
      begin
         return (if R <= 0.0 then 0
                 else Integer (Floor (1000.0 * Real'Min (1.0, D / R) + 0.5)));
      end;
   end EP_Tip_Ratio_Milli;

   function EP_Tone_Mhz return Integer is
     (if Ready then Epicycles.Tone_Millihertz (EP_Tip_Ratio_Milli) else -1);

   ---------------------------------------------------------------------
   --  Lissajous
   ---------------------------------------------------------------------

   function LI_Ratios return Integer is (Lissajous.Ratio_Index'Last + 1);

   function LI_Part (I, Which : Integer) return Integer is
     (if I in Lissajous.Ratio_Index and then Which in 0 .. 1
      then (if Which = 0 then Lissajous.Ratios (I).A else Lissajous.Ratios (I).B)
      else -1);

   procedure LI_Set_Ratio (I : Integer) is
   begin
      if Ready and then I in Lissajous.Ratio_Index then
         Li.Index := I;
      end if;
   end LI_Set_Ratio;

   function LI_Ratio return Integer is (if Ready then Li.Index else -1);

   procedure LI_Set_Phase (Degrees : Integer) is
   begin
      if Ready and then Degrees in Lissajous.Phase_Degrees then
         Li.Phase := Degrees;
      end if;
   end LI_Set_Phase;

   function LI_Phase return Integer is (if Ready then Li.Phase else -1);

   procedure LI_Set_Detune (Milli : Integer) is
   begin
      if Ready and then Milli in Lissajous.Detune_Milli then
         Li.Detune := Milli;
      end if;
   end LI_Set_Detune;

   function LI_Detune return Integer is (if Ready then Li.Detune else -1);

   procedure LI_Set_Size (W, H : Integer) is
   begin
      if Ready and then W in Pixels and then H in Pixels then
         Li.Wd := W;
         Li.Ht := H;
      end if;
   end LI_Set_Size;

   --  The box -1 .. 1 fills 84 % of the shorter side.
   function Li_Scale return Real is (0.42 * Real (Integer'Min (Li.Wd, Li.Ht)));

   function LI_Point (Tq, Field : Integer) return Integer is
   begin
      if not Ready or else Tq not in Lissajous.Time_Q or else Field not in 0 .. 1 then
         return -1;
      end if;
      declare
         P : constant Lissajous.Point :=
           Lissajous.Point_At (Lissajous.Ratios (Li.Index), Li.Phase, Li.Detune, Tq);
      begin
         return (if Field = 0 then To_Sub (Real (Li.Wd) / 2.0 + P.X * Li_Scale)
                 else To_Sub (Real (Li.Ht) / 2.0 - P.Y * Li_Scale));
      end;
   end LI_Point;

   function LI_Box return Integer is (if Ready then To_Sub (Li_Scale) else -1);

   function LI_Returns (Tq : Integer) return Integer is
     (if Ready and then Tq in Lissajous.Time_Q then Lissajous.Returns (Li.Detune, Tq) else -2);

   function LI_Tone_Mhz (Which : Integer) return Integer is
     (if Ready and then Which in Lissajous.Which_Tone
      then Lissajous.Tone_Millihertz (Lissajous.Ratios (Li.Index), Li.Detune, Which) else -1);

   --  Collatz (v0.4)
   Base : constant Unsigned_64 := 1_000_000;

   function Part_Of (V : Unsigned_64; Part : Integer) return Integer is
     (case Part is
         when 0      => Integer (V mod Base),
         when 1      => Integer ((V / Base) mod Base),
         when 2      => Integer (V / (Base * Base)),      --  at most 18_446_744
         when others => -1);

   function CZ_Set_Start (P2, P1, P0 : Integer) return Integer is
   begin
      if not Ready or else P2 not in 0 .. 999_999 or else P1 not in 0 .. 999_999 or else P0 not in 0 .. 999_999 then
         return -1;
      end if;
      declare
         V : constant Unsigned_64 :=
           (Unsigned_64 (P2) * Base + Unsigned_64 (P1)) * Base + Unsigned_64 (P0);
      begin
         if V not in Collatz.Start_Value then
            return -1;
         end if;
         Collatz.Trace (V, Cz);
         return 0;
      end;
   end CZ_Set_Start;

   function CZ_Start (Part : Integer) return Integer is (if Ready then Part_Of (Cz.Start, Part) else -1);
   function CZ_Max_Start (Part : Integer) return Integer is (Part_Of (Collatz.Max_Start, Part));
   function CZ_Result return Integer is (if Ready then Collatz.Outcome'Pos (Cz.Result) else -1);
   function CZ_Steps return Integer is (if Ready then Cz.Steps else -1);

   function CZ_Value (I, Part : Integer) return Integer is
     (if Ready and then I in 0 .. Cz.Steps then Part_Of (Cz.Path (I), Part) else -1);

   function CZ_Peak (Part : Integer) return Integer is (if Ready then Part_Of (Cz.Peak, Part) else -1);
   function CZ_Peak_Step return Integer is (if Ready then Cz.Peak_Step else -1);
   function CZ_Digits return Integer is (if Ready then Collatz.Digits_Of (Cz.Start) else -1);

   function CZ_Record_Start (Part : Integer) return Integer is
     (if Ready then Part_Of (Collatz.Records (Collatz.Record_Below (Collatz.Digits_Of (Cz.Start))).Start, Part)
      else -1);

   function CZ_Record_Steps return Integer is
     (if Ready then Collatz.Records (Collatz.Record_Below (Collatz.Digits_Of (Cz.Start))).Steps else -1);

   function CZ_Is_Record return Integer is
     (if Ready and then Collatz.Is_Record (Cz.Start) then 1 elsif Ready then 0 else -1);

   function CZ_Next32 (N : Integer) return Integer is
   begin
      if N < 1 then
         return -1;
      end if;
      declare
         V : constant Unsigned_64 := Collatz.Next (Unsigned_64 (N));   --  3n + 1 < 2^33: always fits
      begin
         return (if V <= Unsigned_64 (Integer'Last) then Integer (V) else -1);
      end;
   end CZ_Next32;

   function CZ_Steps32 (N : Integer) return Integer is
     (if N >= 1 then Collatz.Steps_Of (Unsigned_64 (N)) else -1);

   --  Mandelbrot (v0.5)
   function Clamp4 (V : Real) return Mandelbrot.Plane is (Real'Max (-4.0, Real'Min (4.0, V)));

   function Home_Pixel (W, H : Render_Side) return Real is
     (Real'Max (3.2 / Real (W), 2.6 / Real (H)));

   function Md_Pixel_Now return Real is (Home_Pixel (Md.W, Md.H) / Mandelbrot.Pow2 (Md.Zoom));

   procedure Md_Pick_Update is
   begin
      Mandelbrot.Orbit (0.0, 0.0, Clamp4 (Md.Pick_X), Clamp4 (Md.Pick_Y), Md.Orb, Md.Last, Md.Escaped);
      Mandelbrot.Find_Cycle (Clamp4 (Md.Pick_X), Clamp4 (Md.Pick_Y), Md.Period, Md.Cycle);
   end Md_Pick_Update;

   procedure MD_Set_Size (W, H : Integer) is
   begin
      if Ready and then W in Render_Side and then H in Render_Side and then W * H <= Md_Max_Pixels then
         Md.W := W;
         Md.H := H;
      end if;
   end MD_Set_Size;

   function MD_Width return Integer is (if Ready then Md.W else -1);
   function MD_Height return Integer is (if Ready then Md.H else -1);

   procedure MD_Home is
   begin
      if Ready then
         Md.Cx := -0.75;
         Md.Cy := 0.0;
         Md.Zoom := 0;
      end if;
   end MD_Home;

   type Preset is record
      X, Y : Real;
      Zoom : Mandelbrot.Zoom_Step;
   end record;
   type Preset_Table is array (0 .. 2) of Preset;
   Presets : constant Preset_Table :=
     [(-0.7480, 0.1000, 16 * 6),             --  Seahorse Valley
      (0.3000, 0.0200, 16 * 6),              --  Elephant Valley
      (-1.7590, 0.0, 16 * 6)];                   --  the period-3 mini-brot on the real axis

   function MD_Presets return Integer is (Presets'Length);

   procedure MD_Preset (I : Integer) is
   begin
      if Ready and then I in Presets'Range then
         Md.Cx := Presets (I).X;
         Md.Cy := Presets (I).Y;
         Md.Zoom := Presets (I).Zoom;
      end if;
   end MD_Preset;

   function Clamp_X (V : Real) return Real is (Real'Max (-2.5, Real'Min (1.5, V)));
   function Clamp_Y (V : Real) return Real is (Real'Max (-2.0, Real'Min (2.0, V)));

   procedure MD_Pan (Dx, Dy : Integer) is
   begin
      if Ready and then Dx in -1_000_000 .. 1_000_000 and then Dy in -1_000_000 .. 1_000_000 then
         Md.Cx := Clamp_X (Md.Cx - Real (Dx) / 16.0 * Md_Pixel_Now);
         Md.Cy := Clamp_Y (Md.Cy + Real (Dy) / 16.0 * Md_Pixel_Now);
      end if;
   end MD_Pan;

   --  Zoom by D sixteenths of an octave, keeping the point under (Px, Py) still.
   procedure MD_Zoom_At (Px, Py, D : Integer) is
   begin
      if not Ready or else D not in -160 .. 160 or else Px not in -100_000 .. 100_000 or else Py not in -100_000 .. 100_000 then
         return;
      end if;
      declare
         Ox : constant Real := Real (Px) / 16.0 - Real (Md.W) / 2.0;
         Oy : constant Real := Real (Py) / 16.0 - Real (Md.H) / 2.0;
         P0 : constant Real := Md_Pixel_Now;
         Ux : constant Real := Md.Cx + Ox * P0;
         Uy : constant Real := Md.Cy - Oy * P0;
      begin
         Md.Zoom := Integer'Max (0, Integer'Min (Mandelbrot.Max_Zoom, Md.Zoom + D));
         Md.Cx := Clamp_X (Ux - Ox * Md_Pixel_Now);
         Md.Cy := Clamp_Y (Uy + Oy * Md_Pixel_Now);
      end;
   end MD_Zoom_At;

   function MD_Zoom return Integer is (if Ready then Md.Zoom else -1);
   function MD_Max_Zoom return Integer is (Mandelbrot.Max_Zoom);
   function MD_Iterations return Integer is (if Ready then Mandelbrot.Iterations_For (Md.Zoom) else -1);

   function MD_Begin return Integer is
   begin
      if not Ready then
         return -1;
      end if;
      Md.R_Cx := Md.Cx;
      Md.R_Cy := Md.Cy;
      Md.R_Pixel := Md_Pixel_Now;
      Md.R_Iter := Mandelbrot.Iterations_For (Md.Zoom);
      return Md.R_Iter;
   end MD_Begin;

   subtype Pass_Step is Integer range 1 .. 16;

   --  One band of rows of a pass: every Step-th point, filling its block.
   function Render_Band (Julia : Boolean; Y0, Y1, Step, Skip : Integer) return Integer is
      W     : constant Render_Side := (if Julia then Md.Jw else Md.W);
      H     : constant Render_Side := (if Julia then Md.Jh else Md.H);
      Count : Natural := 0;
   begin
      if not Ready or else Step not in Pass_Step or else Skip not in 0 .. 1
        or else Y0 not in 0 .. H or else Y1 not in Y0 .. H
      then
         return -1;
      end if;
      for Y in Y0 .. Y1 - 1 loop
         if Y mod Step = 0 then
            for X in 0 .. (W - 1) / Step loop
               declare
                  Px : constant Natural := X * Step;
               begin
                  if Skip = 0 or else Px mod (2 * Step) /= 0 or else Y mod (2 * Step) /= 0 then
                     declare
                        E : Mandelbrot.Escape_Count;
                     begin
                        if Julia then
                           declare
                              P  : constant Real := Real'Max (3.3 / Real (W), 3.3 / Real (H));
                              Zx : constant Real := Clamp4 ((Real (Px) + 0.5 - Real (W) / 2.0) * P);
                              Zy : constant Real := Clamp4 ((Real (H) / 2.0 - Real (Y) - 0.5) * P);
                           begin
                              E := Mandelbrot.Escape (Zx, Zy, Clamp4 (Md.J_Cx), Clamp4 (Md.J_Cy), 300);
                           end;
                        else
                           E := Mandelbrot.Mandel
                             (Clamp4 (Md.R_Cx + (Real (Px) + 0.5 - Real (W) / 2.0) * Md.R_Pixel),
                              Clamp4 (Md.R_Cy + (Real (H) / 2.0 - Real (Y) - 0.5) * Md.R_Pixel), Md.R_Iter);
                        end if;
                        Count := Count + 1;
                        for By in Y .. Integer'Min (Y + Step, H) - 1 loop
                           for Bx in Px .. Integer'Min (Px + Step, W) - 1 loop
                              if Julia then
                                 Jl_Buf (By * W + Bx) := E;
                              else
                                 Md_Buf (By * W + Bx) := E;
                              end if;
                           end loop;
                        end loop;
                     end;
                  end if;
               end;
            end loop;
         end if;
      end loop;
      return Count;
   end Render_Band;

   function MD_Render (Y0, Y1, Step, Skip : Integer) return Integer is (Render_Band (False, Y0, Y1, Step, Skip));

   function Address_Int (A : System.Address) return Integer is
      use System.Storage_Elements;
      V : constant Integer_Address := To_Integer (A);
   begin
      return (if V <= Integer_Address (Integer'Last) then Integer (V) else -1);   --  wasm32: always fits
   end Address_Int;

   function MD_Buffer return Integer is (if Ready then Address_Int (Md_Buf'Address) else -1);

   function MD_Pixel (I : Integer) return Integer is
     (if Ready and then I in 0 .. Md.W * Md.H - 1 then Md_Buf (I) else -1);

   function Bounded (V : Real) return Integer is
     (Integer (Floor (Real'Max (-2.0E9, Real'Min (2.0E9, V)))));

   function MD_Preview (Field : Integer) return Integer is
   begin
      if not Ready or else Field not in 0 .. 2 then
         return -1;
      end if;
      declare
         P : constant Real := Md_Pixel_Now;
      begin
         return (case Field is
                    when 0 => Bounded (16.0 * (Md.R_Cx - Md.Cx) / P + 0.5),
                    when 1 => Bounded (16.0 * (Md.Cy - Md.R_Cy) / P + 0.5),
                    when others => Bounded (1.0E6 * Md.R_Pixel / P + 0.5));
      end;
   end MD_Preview;

   function MD_Coord (Which, Part : Integer) return Integer is
   begin
      if not Ready or else Which not in 0 .. 3 or else Part not in 0 .. 3 then
         return -1;
      end if;
      declare
         V : constant Real := Clamp4 ((case Which is
                                          when 0 => Md.Cx, when 1 => Md.Cy,
                                          when 2 => Md.Pick_X, when others => Md.Pick_Y));
         D : constant Interfaces.Integer_64 := Floor (abs V * 1.0E15 + 0.5);   --  at most 4e15 (Floor is exact there)
      begin
         return (case Part is
                    when 0 => Integer (D mod 1_000_000),
                    when 1 => Integer ((D / 1_000_000) mod 1_000_000),
                    when 2 => Integer (D / 1_000_000_000_000),
                    when others => (if V < 0.0 then 1 else 0));
      end;
   end MD_Coord;

   function MD_Pixel_Size (Part : Integer) return Integer is
      M : Mantissa_3;
      E : Integer;
   begin
      if not Ready or else Part not in 0 .. 1 then
         return -1;
      end if;
      To_Scientific (Md_Pixel_Now, M, E);
      return (if Part = 0 then M else E);
   end MD_Pixel_Size;

   function Pick_Point (Px, Py : Integer; X, Y : out Real) return Boolean is
   begin
      if Px not in -100_000 .. 100_000 or else Py not in -100_000 .. 100_000 then
         return False;
      end if;
      X := Clamp4 (Md.Cx + (Real (Px) / 16.0 - Real (Md.W) / 2.0) * Md_Pixel_Now);
      Y := Clamp4 (Md.Cy - (Real (Py) / 16.0 - Real (Md.H) / 2.0) * Md_Pixel_Now);
      return True;
   end Pick_Point;

   function MD_Escape_At (Px, Py : Integer) return Integer is
      X, Y : Real;
   begin
      if not Ready or else not Pick_Point (Px, Py, X, Y) then
         return -1;
      end if;
      return Mandelbrot.Mandel (X, Y, Mandelbrot.Iterations_For (Md.Zoom));
   end MD_Escape_At;

   procedure MD_Pick (Px, Py : Integer) is
      X, Y : Real;
   begin
      if Ready and then Pick_Point (Px, Py, X, Y) then
         Md.Pick_X := X;
         Md.Pick_Y := Y;
         Md_Pick_Update;
      end if;
   end MD_Pick;

   function MD_Orbit_Len return Integer is (if Ready then Md.Last + 1 else -1);
   function MD_Orbit_Escaped return Integer is (if not Ready then -1 elsif Md.Escaped then 1 else 0);

   function MD_Orbit_Point (I, Field : Integer) return Integer is
   begin
      if not Ready or else I not in 0 .. Md.Last or else Field not in 0 .. 1 then
         return -1;
      end if;
      declare
         P  : constant Real := Md_Pixel_Now;
         Pt : constant Mandelbrot.Point := Md.Orb (I);
      begin
         return (if Field = 0 then To_Sub (Real (Md.W) / 2.0 + (Pt.X - Md.Cx) / P)
                 else To_Sub (Real (Md.H) / 2.0 - (Pt.Y - Md.Cy) / P));
      end;
   end MD_Orbit_Point;

   function MD_Orbit_Note (I : Integer) return Integer is
     (if Ready and then I in 0 .. Md.Last then Mandelbrot.Note_Millihertz (Md.Orb (I).X) else -1);

   function MD_Pick_Escape return Integer is
     (if Ready then Mandelbrot.Mandel (Clamp4 (Md.Pick_X), Clamp4 (Md.Pick_Y), Mandelbrot.Iterations_For (Md.Zoom)) else -1);

   function MD_Period return Integer is (if Ready then Md.Period else -1);

   function MD_Cycle_Note (I : Integer) return Integer is
     (if Ready and then I in 1 .. Md.Period then Mandelbrot.Note_Millihertz (Md.Cycle (I).X) else -1);

   procedure JL_Set_Size (W, H : Integer) is
   begin
      if Ready and then W in Render_Side and then H in Render_Side and then W * H <= Jl_Max_Pixels then
         Md.Jw := W;
         Md.Jh := H;
      end if;
   end JL_Set_Size;

   function JL_Begin return Integer is
   begin
      if not Ready then
         return -1;
      end if;
      Md.J_Cx := Md.Pick_X;
      Md.J_Cy := Md.Pick_Y;
      return 300;
   end JL_Begin;

   function JL_Render (Y0, Y1, Step, Skip : Integer) return Integer is (Render_Band (True, Y0, Y1, Step, Skip));
   function JL_Buffer return Integer is (if Ready then Address_Int (Jl_Buf'Address) else -1);

   function JL_Pixel (I : Integer) return Integer is
     (if Ready and then I in 0 .. Md.Jw * Md.Jh - 1 then Jl_Buf (I) else -1);

end Host_API;
