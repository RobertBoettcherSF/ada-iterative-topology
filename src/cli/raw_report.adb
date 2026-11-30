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

   procedure Extra_Line (Name : String) is
   begin
      Put ("extra " & Name & " mark " & Img (PP_Mark (0)) & " " & Img (PP_Mark (1)) & " " & Img (PP_Mark (2))
           & " ratio " & Img (PP_Gap_Ratio_Milli) & " drone " & Img (PP_Drone_Mhz)
           & " magzoom " & Img (PM_Zoom_Step) & " gap");
      for W in 0 .. 3 loop
         Put (" " & Img (PP_Gap (W, 0)) & "e" & Img (PP_Gap (W, 1)));
      end loop;
      for Shape in 0 .. 2 loop
         declare
            N   : constant Integer := PM_Trace (Shape);
            Sum : Long_Long_Integer := 0;
         begin
            for I in 1 .. N loop
               for F in 0 .. 3 loop
                  Sum := Sum + Long_Long_Integer (PP_Seg (I, F)) * Long_Long_Integer (I + F);
               end loop;
            end loop;
            Put (" mag" & Img (Shape) & " " & Img (N) & " " & LImg (Sum));
         end;
      end loop;
      New_Line;
   end Extra_Line;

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
   Count_Levels    : constant Level_List := [1, 3, 10, 30, 100, 401];
   Chain_Counts    : constant Level_List := [1, 25, 401];
   Times           : constant Level_List := [0, 123_457, 500_000, 876_543];
   Detunes         : constant Level_List := [0, -37, 100];
   Phases          : constant Level_List := [0, 45, 90, 180];

   procedure Print is
   begin
      for K in 0 .. PP_Levels - 1 loop
         Put ("row " & Img (K) & " sides " & Img (PP_Sides (K)) & " agreed " & Img (PP_Agreed (K)));
         for Which in 0 .. 1 loop
            for C in 0 .. 3 loop
               Put (" " & Img (PP_Chunk (K, Which, C)));
            end loop;
         end loop;
         Put (" note " & Img (PP_Note_Mhz (K)) & " beat " & Img (PP_Beat_Mhz (K)));
         New_Line;
      end loop;
      --  Fixed scenarios, mirrored step by step in tests/wasm_raw.js.
      for K of Scenario_Levels loop
         PP_Set_Size (390, 700);
         PP_Set_Level (K);
         PP_Reset;
         Trace_Line ("level" & Img (K) & "-whole");
         PM_Set_Size (150, 150);
         Extra_Line ("level" & Img (K));
         PP_Zoom_Edge;
         Trace_Line ("level" & Img (K) & "-edge zoom " & Img (PP_Zoom_Step));
         PP_Pan (37, -11);
         PP_Zoom (100, 600, -23);
         Trace_Line ("level" & Img (K) & "-moved zoom " & Img (PP_Zoom_Step));
      end loop;
      --  Epicycles (v0.2): errors and chain checksums for every curve.
      EP_Set_Size (390, 520);
      for Curve in 0 .. EP_Curves - 1 loop
         EP_Set_Curve (Curve);
         Put ("epi curve " & Img (Curve) & " err");
         for K of Count_Levels loop
            Put (" " & Img (K) & ":" & Img (EP_Error (K, 0)) & "e" & Img (EP_Error (K, 1)));
         end loop;
         New_Line;
         for K of Chain_Counts loop
            EP_Set_K (K);
            for Tq of Times loop
               declare
                  N   : constant Integer := EP_Frame (Tq);
                  Sum : Long_Long_Integer := 0;
               begin
                  for I in 0 .. N loop
                     for F in 0 .. 2 loop
                        Sum := Sum + Long_Long_Integer (EP_Chain (I, F)) * Long_Long_Integer (I + F + 1);
                     end loop;
                  end loop;
                  Put_Line ("epi chain curve " & Img (Curve) & " k " & Img (K) & " t " & Img (Tq)
                            & " tip " & Img (EP_Chain (N, 0)) & " " & Img (EP_Chain (N, 1))
                            & " ratio " & Img (EP_Tip_Ratio_Milli) & " tone " & Img (EP_Tone_Mhz)
                            & " sum " & LImg (Sum));
               end;
            end loop;
         end loop;
         declare
            Sum : Long_Long_Integer := 0;
         begin
            for I in 0 .. EP_Circles - 1 loop
               Sum := Sum + Long_Long_Integer (EP_Target (I, 0)) * Long_Long_Integer (I + 1)
                          + Long_Long_Integer (EP_Target (I, 1)) * Long_Long_Integer (I + 2);
            end loop;
            Put_Line ("epi target curve " & Img (Curve) & " sum " & LImg (Sum));
         end;
      end loop;
      EP_Set_Curve (0);
      EP_Set_K (EP_Circles);
      --  Lissajous (v0.3): pen checksums for every ratio, in tune and detuned.
      LI_Set_Size (390, 520);
      for R in 0 .. LI_Ratios - 1 loop
         LI_Set_Ratio (R);
         for D of Detunes loop
            LI_Set_Detune (D);
            for Ph of Phases loop
               LI_Set_Phase (Ph);
               declare
                  Sum : Long_Long_Integer := 0;
               begin
                  for I in 0 .. 400 loop
                     Sum := Sum + Long_Long_Integer (LI_Point (I * 1_234_567, 0)) * Long_Long_Integer (I + 1)
                                + Long_Long_Integer (LI_Point (I * 1_234_567, 1)) * Long_Long_Integer (I + 2);
                  end loop;
                  Put_Line ("lis ratio " & Img (R) & " detune " & Img (D) & " phase " & Img (Ph)
                            & " start " & Img (LI_Point (0, 0)) & " " & Img (LI_Point (0, 1))
                            & " returns " & Img (LI_Returns (1_999_999_999))
                            & " tones " & Img (LI_Tone_Mhz (0)) & " " & Img (LI_Tone_Mhz (1))
                            & " sum " & LImg (Sum));
               end;
            end loop;
         end loop;
      end loop;
      LI_Set_Ratio (2);
      LI_Set_Detune (0);
      LI_Set_Phase (90);
   end Print;

end Raw_Report;
