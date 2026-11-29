with Interfaces;         use Interfaces;
with Iterative_Topology;
with Polygon_Pi;         use Polygon_Pi;
with Polygon_View;       use Polygon_View;

package body Host_API is

   type Page_State is record
      Angles : Angle_Table;
      Rows   : Table;
      View   : Polygon_View.View;
      Level  : Polygon_Pi.Level;
      Segs   : Segment_Array;
      Last   : Trace_Result;
   end record;

   Ready : Boolean := False;
   State : Page_State;

   function ABI_Version return Integer is (1);
   function Version_Major return Integer is (Iterative_Topology.Version_Major);
   function Version_Minor return Integer is (Iterative_Topology.Version_Minor);

   procedure Init is
   begin
      State.Angles := Make_Angles;
      State.Rows := Build;
      State.View := Default_View (390, 390);
      State.Level := 0;
      State.Segs := [others => (others => 0)];
      State.Last := (Count => 0, Level => 0, Stride => 1, Error_Mpx => 0);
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

end Host_API;
