with Ada.Text_IO; use Ada.Text_IO;
with Host_API;    use Host_API;

package body Raw_Report is

   function Img (N : Integer) return String is
      S : constant String := Integer'Image (N);
   begin
      return (if N < 0 then S else S (S'First + 1 .. S'Last));
   end Img;

   function LImg (N : Long_Long_Integer) return String is
      S : constant String := Long_Long_Integer'Image (N);
   begin
      return (if N < 0 then S else S (S'First + 1 .. S'Last));
   end LImg;

   procedure Trace_Line (Name : String) is
   begin
      for Shape in 0 .. 2 loop
         declare
            N   : constant Integer := PP_Trace (Shape);
            Sum : Long_Long_Integer := 0;
         begin
            for I in 1 .. N loop
               for F in 0 .. 3 loop
                  Sum := Sum + Long_Long_Integer (PP_Seg (I, F)) * Long_Long_Integer (I + F);
               end loop;
            end loop;
            Put_Line ("trace " & Name & " shape " & Img (Shape) & " count " & Img (N)
                      & " level " & Img (PP_Trace_Level) & " stride " & Img (PP_Stride)
                      & " err " & Img (PP_Error_Mpx)
                      & " sum " & LImg (Sum));
         end;
      end loop;
   end Trace_Line;

   type Level_List is array (Positive range <>) of Integer;
   Scenario_Levels : constant Level_List := [0, 3, 9, 17];

   procedure Print is
   begin
      for K in 0 .. PP_Levels - 1 loop
         Put ("row " & Img (K) & " sides " & Img (PP_Sides (K)) & " agreed " & Img (PP_Agreed (K)));
         for Which in 0 .. 1 loop
            for C in 0 .. 3 loop
               Put (" " & Img (PP_Chunk (K, Which, C)));
            end loop;
         end loop;
         New_Line;
      end loop;
      --  Fixed scenarios, mirrored step by step in tests/wasm_raw.js.
      for K of Scenario_Levels loop
         PP_Set_Size (390, 700);
         PP_Set_Level (K);
         PP_Reset;
         Trace_Line ("level" & Img (K) & "-whole");
         PP_Zoom_Edge;
         Trace_Line ("level" & Img (K) & "-edge zoom " & Img (PP_Zoom_Step));
         PP_Pan (37, -11);
         PP_Zoom (100, 600, -23);
         Trace_Line ("level" & Img (K) & "-moved zoom " & Img (PP_Zoom_Step));
      end loop;
   end Print;

end Raw_Report;
