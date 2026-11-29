--  Native runner (not the core: Text_IO is fine here).
--    it --version   version line
--    it pi          Archimedes' table, human readable
--    it raw         the same numbers and traced views through Host_API,
--                   compared line by line with tests/wasm_raw.js
with Ada.Command_Line;   use Ada.Command_Line;
with Ada.Text_IO;        use Ada.Text_IO;
with Host_API;           use Host_API;
with Iterative_Topology;
with Raw_Report;

procedure It_Cli is

   function Img (N : Integer) return String is
      S : constant String := Integer'Image (N);
   begin
      return (if N < 0 then S else S (S'First + 1 .. S'Last));
   end Img;

   function Pad5 (N : Integer) return String is
      S : constant String := Img (N);
   begin
      return [1 .. 5 - S'Length => '0'] & S;
   end Pad5;

   function Value (K, Which : Integer) return String is
     (Img (PP_Chunk (K, Which, 0)) & "." & Pad5 (PP_Chunk (K, Which, 1))
      & Pad5 (PP_Chunk (K, Which, 2)) & Pad5 (PP_Chunk (K, Which, 3)));

   procedure Usage is
   begin
      Put_Line ("usage: it --version | pi | raw");
      Set_Exit_Status (Failure);
   end Usage;

begin
   if Argument_Count /= 1 then
      Usage;
      return;
   end if;
   Init;
   if Argument (1) = "--version" then
      Put_Line ("ada-iterative-topology v" & Img (Iterative_Topology.Version_Major)
                & "." & Img (Iterative_Topology.Version_Minor)
                & "." & Img (Iterative_Topology.Version_Patch));
   elsif Argument (1) = "pi" then
      Put_Line ("Archimedes: polygons inside and outside a circle of radius 1");
      Put_Line ("level      sides  inside (n sin pi/n)  outside (n tan pi/n)  agreed digits");
      for K in 0 .. PP_Levels - 1 loop
         declare
            L : constant String := Img (K);
            N : constant String := Img (PP_Sides (K));
         begin
            Put_Line ([1 .. 5 - L'Length => ' '] & L & [1 .. 11 - N'Length => ' '] & N
                      & "  " & Value (K, 0) & "    " & Value (K, 1)
                      & "    " & Img (PP_Agreed (K)));
         end;
      end loop;
      Put_Line ("pi = 3.141592653589793... (the agreed digits are pi's: pi lies between the bounds)");
   elsif Argument (1) = "raw" then
      Raw_Report.Print;
   else
      Usage;
   end if;
end It_Cli;
