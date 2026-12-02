with Ada.Text_IO; use Ada.Text_IO;
with Host_API;    use Host_API;
with Host_API.Sphere; use Host_API.Sphere;
with Host_API.Hopf;   use Host_API.Hopf;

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
   type Parts is array (1 .. 3) of Integer;     --  millions of millions, millions, units
   type Parts_List is array (Positive range <>) of Parts;
   Collatz_Starts  : constant Parts_List :=
     [[0, 0, 1], [0, 0, 2], [0, 0, 27], [0, 0, 97], [0, 0, 871], [0, 0, 837_799],
      [0, 63, 728_127], [0, 1_410, 123_943], [0, 8_528, 817_511], [0, 12_327, 829_503],
      [7, 887_663, 552_367], [942, 488_749, 153_153], [999, 999_999, 999_999],
      [1_000, 0, 0], [0, 0, 0], [0, 0, 1_000_000]];
   Ignore          : Integer;
   Pass_Steps      : constant Level_List := [8, 4, 2, 1];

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
      --  Collatz (v0.4): whole paths for chosen starts, then small starts.
      for S of Collatz_Starts loop
         declare
            Ok  : constant Integer := CZ_Set_Start (S (1), S (2), S (3));
            Sum : Long_Long_Integer := 0;
         begin
            for I in 0 .. CZ_Steps loop
               Sum := Sum + Long_Long_Integer (CZ_Value (I, 0)) * Long_Long_Integer (I + 1)
                          + Long_Long_Integer (CZ_Value (I, 1)) * Long_Long_Integer (I + 2)
                          + Long_Long_Integer (CZ_Value (I, 2)) * Long_Long_Integer (I + 3);
            end loop;
            Put_Line ("cz start " & Img (S (1)) & " " & Img (S (2)) & " " & Img (S (3)) & " set " & Img (Ok)
                      & " now " & Img (CZ_Start (2)) & " " & Img (CZ_Start (1)) & " " & Img (CZ_Start (0))
                      & " result " & Img (CZ_Result) & " steps " & Img (CZ_Steps)
                      & " peak " & Img (CZ_Peak (2)) & " " & Img (CZ_Peak (1)) & " " & Img (CZ_Peak (0))
                      & " at " & Img (CZ_Peak_Step) & " digits " & Img (CZ_Digits)
                      & " record " & Img (CZ_Record_Start (2)) & " " & Img (CZ_Record_Start (1)) & " "
                      & Img (CZ_Record_Start (0)) & " " & Img (CZ_Record_Steps) & " is " & Img (CZ_Is_Record)
                      & " sum " & LImg (Sum));
         end;
      end loop;
      declare
         Steps_Sum, Next_Sum : Long_Long_Integer := 0;
      begin
         for N in 0 .. 10_000 loop
            Steps_Sum := Steps_Sum + Long_Long_Integer (CZ_Steps32 (N)) * Long_Long_Integer (N + 1);
            Next_Sum := Next_Sum + Long_Long_Integer (CZ_Next32 (N)) * Long_Long_Integer (N + 1);
         end loop;
         Put_Line ("cz small steps " & LImg (Steps_Sum) & " next " & LImg (Next_Sum)
                   & " edge " & Img (CZ_Next32 (715_827_882)) & " " & Img (CZ_Next32 (715_827_883))
                   & " " & Img (CZ_Next32 (Integer'Last)) & " " & Img (CZ_Steps32 (Integer'Last)));
      end;
      Ignore := CZ_Set_Start (0, 0, 27);
      --  Mandelbrot (v0.5): small renders (in passes) of several views, orbits, loops.
      MD_Set_Size (64, 48);
      for View in 0 .. 5 loop
         case View is
            when 0 => MD_Home;
            when 1 .. 3 => MD_Preset (View - 1);
            when 4 => MD_Preset (2); MD_Zoom_At (16 * 40, 16 * 20, 160); MD_Zoom_At (16 * 30, 16 * 25, 160);
            when others => MD_Home; MD_Pan (-337, 211); MD_Zoom_At (16 * 10, 16 * 7, 37);
         end case;
         declare
            Iters : constant Integer := MD_Begin;
            Count : Integer := 0;
            Sum   : Long_Long_Integer := 0;
         begin
            for Step of Pass_Steps loop
               Count := Count + MD_Render (0, 48, Step, (if Step = 8 then 0 else 1));
            end loop;
            for I in 0 .. 64 * 48 - 1 loop
               Sum := Sum + Long_Long_Integer (MD_Pixel (I)) * Long_Long_Integer (I + 1);
            end loop;
            MD_Pick (16 * 21 + 5, 16 * 17 + 3);
            declare
               Orbit_Sum : Long_Long_Integer := 0;
            begin
               for I in 0 .. MD_Orbit_Len - 1 loop
                  Orbit_Sum := Orbit_Sum + Long_Long_Integer (MD_Orbit_Point (I, 0)) * Long_Long_Integer (I + 1)
                               + Long_Long_Integer (MD_Orbit_Point (I, 1)) * Long_Long_Integer (I + 2)
                               + Long_Long_Integer (MD_Orbit_Note (I));
               end loop;
               Put_Line ("md view " & Img (View) & " zoom " & Img (MD_Zoom) & " iters " & Img (Iters)
                         & " pixels " & Img (Count) & " sum " & LImg (Sum)
                         & " centre " & Img (MD_Coord (0, 3)) & ":" & Img (MD_Coord (0, 2)) & "." & Img (MD_Coord (0, 1)) & "." & Img (MD_Coord (0, 0))
                         & " " & Img (MD_Coord (1, 3)) & ":" & Img (MD_Coord (1, 2)) & "." & Img (MD_Coord (1, 1)) & "." & Img (MD_Coord (1, 0))
                         & " pixel " & Img (MD_Pixel_Size (0)) & "e" & Img (MD_Pixel_Size (1))
                         & " preview " & Img (MD_Preview (0)) & " " & Img (MD_Preview (1)) & " " & Img (MD_Preview (2))
                         & " pick " & Img (MD_Coord (2, 3)) & ":" & Img (MD_Coord (2, 2)) & "." & Img (MD_Coord (2, 1)) & "." & Img (MD_Coord (2, 0))
                         & " orbit " & Img (MD_Orbit_Len) & " esc " & Img (MD_Orbit_Escaped) & " period " & Img (MD_Period)
                         & " osum " & LImg (Orbit_Sum));
            end;
         end;
      end loop;
      JL_Set_Size (48, 48);
      declare
         Sum : Long_Long_Integer := 0;
      begin
         Ignore := JL_Begin;
         for Step of Pass_Steps loop
            Ignore := JL_Render (0, 48, Step, (if Step = 8 then 0 else 1));
         end loop;
         for I in 0 .. 48 * 48 - 1 loop
            Sum := Sum + Long_Long_Integer (JL_Pixel (I)) * Long_Long_Integer (I + 1);
         end loop;
         Put_Line ("jl last pick sum " & LImg (Sum));
      end;
      MD_Home;
      MD_Set_Size (390, 390);
      --  Riemann sphere (v0.6): frames for every shape, map and three times; presets; picks.
      RS_Set_Size (360, 300);
      Ignore := RS_Set_Mobius (150, -50, 20, 100, -30, 40, 100, 0);
      for Line_No in 0 .. 63 loop
         declare
            Shape : constant Integer := Line_No / 15;
            Map   : constant Integer := Line_No / 3 mod 5;
            T     : constant Integer := (case Line_No mod 3 is when 0 => 0, when 1 => 4_321, when others => 10_000);
            Sum   : Long_Long_Integer := 0;
            N     : Integer;
            Point : Long_Long_Integer := 0;
         begin
            if Line_No < 60 then
               Ignore := RS_Set_Shape (Shape);
               RS_Set_Map (Map);
               RS_Set_T (T);
               Ignore := RS_Pick_Abs (1_234 + 977 * Line_No);
            else
               Ignore := RS_Preset (Line_No - 60);
               RS_Set_T (6_789);
               RS_Rotate (1_234 * (Line_No - 59), -567);
               RS_Zoom_At (16 * 100, 16 * 80, 5 * (Line_No - 58));
            end if;
            N := RS_Frame;
            for I in 0 .. N - 1 loop
               Sum := Sum + Long_Long_Integer (RS_Vertex (I, 0)) * Long_Long_Integer (I mod 977 + 1)
                          + Long_Long_Integer (RS_Vertex (I, 1)) * Long_Long_Integer (I mod 991 + 2)
                          + Long_Long_Integer (RS_Vertex (I, 2));
            end loop;
            for F in 0 .. 14 loop
               Point := Point * 7 mod 1_000_000_007 + Long_Long_Integer (RS_Point (F));
            end loop;
            for W in 0 .. 3 loop
               for F in 0 .. 3 loop
                  Point := Point * 7 mod 1_000_000_007 + Long_Long_Integer (RS_Marker (W, F));
               end loop;
            end loop;
            Put_Line ("rs " & Img (Line_No) & " shape " & Img (RS_Shape) & " map " & Img (RS_Map) & " steps " & Img (RS_Steps)
                      & " t " & Img (RS_T) & " verts " & Img (N) & " sum " & LImg (Sum)
                      & " point " & Img (RS_Point (1)) & " " & Img (RS_Point (2)) & "e" & Img (RS_Point (3))
                      & " h " & Img (RS_Point (4)) & " pole " & Img (RS_Point (5)) & " note " & Img (RS_Point (10))
                      & " check " & LImg (Point));
         end;
      end loop;
      RS_Home;
      RS_Rotate (-4_321, 1_111);
      RS_Set_Map (4);
      RS_Set_T (5_555);
      declare
         Kinds : Long_Long_Integer := 0;
      begin
         for Y in 0 .. 14 loop
            for X in 0 .. 17 loop
               Kinds := Kinds * 3 mod 1_000_000_007 + Long_Long_Integer (RS_Pick (16 * 20 * X + 7, 16 * 20 * Y + 3));
               Kinds := Kinds * 11 mod 1_000_000_007 + Long_Long_Integer (RS_Point (13)) + 3 * Long_Long_Integer (RS_Point (14))
                        + 5 * Long_Long_Integer (RS_Point (11));
            end loop;
         end loop;
         Put_Line ("rs picks " & LImg (Kinds) & " view " & Img (RS_View (0)) & " " & Img (RS_View (1)) & " " & Img (RS_View (7)));
      end;
      RS_Set_Map (0);
      Ignore := RS_Set_Shape (0);
      RS_Pick_Clear;
      RS_Home;
      --  Hopf fibration (v0.7): every preset at three turns and three flow times; base taps; views.
      HF_Set_Size (360, 300);
      HF_Base_Size (150);
      for Line_No in 0 .. 44 loop
         declare
            Turn  : constant Integer := (case Line_No / 3 mod 3 is when 0 => 0, when 1 => 45, when others => 170);
            T     : constant Integer := (case Line_No mod 3 is when 0 => 0, when 1 => 3_333, when others => 10_000);
            Sum, Base_Sum, Point : Long_Long_Integer := 0;
            N, NB : Integer;
         begin
            Ignore := HF_Preset (Line_No / 9);
            Ignore := HF_Set_Turn (Turn);
            HF_Set_T (T);
            N := HF_Frame;
            for I in 0 .. N - 1 loop
               Sum := Sum + Long_Long_Integer (HF_Vertex (I, 0)) * Long_Long_Integer (I mod 977 + 1)
                          + Long_Long_Integer (HF_Vertex (I, 1)) * Long_Long_Integer (I mod 991 + 2)
                          + Long_Long_Integer (HF_Vertex (I, 2));
            end loop;
            NB := HF_Base_Frame;
            for I in 0 .. NB - 1 loop
               Base_Sum := Base_Sum + Long_Long_Integer (HF_Base_Vertex (I, 0)) * Long_Long_Integer (I mod 977 + 1)
                                    + Long_Long_Integer (HF_Base_Vertex (I, 1)) * Long_Long_Integer (I mod 991 + 2)
                                    + Long_Long_Integer (HF_Base_Vertex (I, 2));
            end loop;
            for I in 0 .. HF_Count - 1 loop
               for F in 0 .. 10 loop
                  Point := Point * 7 mod 1_000_000_007 + Long_Long_Integer (HF_Point (I, F));
               end loop;
            end loop;
            Put_Line ("hf " & Img (Line_No) & " preset " & Img (HF_Last_Preset) & " rings " & Img (HF_Count)
                      & " turn " & Img (HF_Turn) & " t " & Img (HF_T) & " verts " & Img (N) & " sum " & LImg (Sum)
                      & " base " & Img (NB) & " " & LImg (Base_Sum) & " points " & LImg (Point)
                      & " lk " & Img (HF_Linking) & " links " & Img (HF_All_Links (0)) & " " & Img (HF_All_Links (1))
                      & " " & Img (HF_All_Links (2)));
         end;
      end loop;
      Ignore := HF_Set_Turn (0);
      HF_Set_T (0);
      HF_Clear;
      HF_Base_Rotate (-1_234, 2_345);
      declare
         Taps : Long_Long_Integer := 0;
      begin
         for Y in 0 .. 9 loop
            for X in 0 .. 9 loop
               Taps := Taps * 3 mod 1_000_000_007 + Long_Long_Integer (HF_Add (16 * 15 * X + 11, 16 * 15 * Y + 5) + 2);
            end loop;
         end loop;
         Ignore := HF_Set_Turn (77);
         for I in 0 .. HF_Count - 1 loop
            for F in 0 .. 10 loop
               Taps := Taps * 7 mod 1_000_000_007 + Long_Long_Integer (HF_Point (I, F));
            end loop;
         end loop;
         Ignore := HF_Move (3, 16 * 70, 16 * 40);
         Ignore := HF_Set_Pair (3, 9);
         Put_Line ("hf taps " & Img (HF_Count) & " " & LImg (Taps) & " hit " & Img (HF_Hit (16 * 70, 16 * 40, 64))
                   & " lk " & Img (HF_Linking) & " links " & Img (HF_All_Links (0)) & " " & Img (HF_All_Links (1))
                   & " " & Img (HF_All_Links (2)));
      end;
      HF_Rotate (4_321, -1_111);
      HF_Zoom_At (16 * 100, 16 * 80, 23);
      HF_Pan (-333, 444);
      declare
         Sum : Long_Long_Integer := 0;
         N   : constant Integer := HF_Frame;
      begin
         for I in 0 .. N - 1 loop
            Sum := Sum + Long_Long_Integer (HF_Vertex (I, 0)) * Long_Long_Integer (I mod 977 + 1)
                       + Long_Long_Integer (HF_Vertex (I, 1)) * Long_Long_Integer (I mod 991 + 2)
                       + Long_Long_Integer (HF_Vertex (I, 2));
         end loop;
         Put_Line ("hf view " & Img (HF_View (0)) & " " & Img (HF_View (1)) & " " & Img (HF_View (2)) & " "
                   & Img (HF_View (5)) & " " & Img (HF_View (6)) & " " & Img (HF_View (7))
                   & " verts " & Img (N) & " sum " & LImg (Sum));
      end;
      Ignore := HF_Set_Turn (0);
      HF_Home;
      HF_Set_Size (390, 390);
      HF_Base_Size (160);
      Ignore := HF_Preset (0);
   end Print;

end Raw_Report;
