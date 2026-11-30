--  Item 4 (v0.4): the Collatz loop. Halve an even number, send an odd n
--  to 3n + 1; every start tried so far ends in 4, 2, 1 (the Collatz
--  conjecture, unproved). Values are 64-bit unsigned; an odd n above
--  Limit would overflow 3n + 1, so the run stops there and says so instead
--  of wrapping round. Pure, no heap (SPARK-ready).
with Interfaces; use Interfaces;

package Collatz with Pure is

   subtype Value is Unsigned_64 range 1 .. Unsigned_64'Last;
   Limit     : constant Unsigned_64 := (Unsigned_64'Last - 1) / 3;   --  largest odd n with 3n + 1 in range
   Max_Start : constant Unsigned_64 := 999_999_999_999_999;          --  15 digits
   subtype Start_Value is Value range 1 .. Max_Start;

   function Is_Even (N : Value) return Boolean is (N mod 2 = 0);
   function Can_Step (N : Value) return Boolean is (Is_Even (N) or else N <= Limit);

   function Next (N : Value) return Value
     with Pre  => Can_Step (N),
          Post => (if Is_Even (N) then Next'Result = N / 2 else Next'Result = 3 * N + 1);

   --  Every start up to Max_Start known to reach 1 does so within 1,862
   --  steps (OEIS A006878); the bound is there so a run always ends.
   Max_Steps : constant := 3_000;
   subtype Step_Count is Natural range 0 .. Max_Steps;
   type Outcome is (Reached_One, Overflow, Gave_Up);
   type Path_Array is array (Step_Count) of Value;

   type Orbit is record
      Start     : Start_Value := 1;
      Result    : Outcome := Reached_One;
      Steps     : Step_Count := 0;        --  Path (0 .. Steps) is filled
      Path      : Path_Array := [others => 1];
      Peak      : Value := 1;
      Peak_Step : Step_Count := 0;        --  first step where Peak is reached
   end record;

   --  The path from Start until it first reaches 1, or until the next step
   --  would overflow (Overflow), or Max_Steps (Gave_Up). Never a wrong value.
   procedure Trace (Start : Start_Value; O : out Orbit)
     with Post => O.Start = Start and then O.Path (0) = Start
                  and then (for all I in 1 .. O.Steps =>
                              Can_Step (O.Path (I - 1)) and then O.Path (I) = Next (O.Path (I - 1)))
                  and then (for all I in 0 .. O.Steps - 1 => O.Path (I) /= 1)
                  and then (case O.Result is
                              when Reached_One => O.Path (O.Steps) = 1,
                              when Overflow    => not Can_Step (O.Path (O.Steps)),
                              when Gave_Up     => O.Steps = Max_Steps and then O.Path (O.Steps) /= 1)
                  and then O.Peak_Step <= O.Steps and then O.Peak = O.Path (O.Peak_Step)
                  and then (for all I in 0 .. O.Steps => O.Path (I) <= O.Peak)
                  and then (for all I in 0 .. O.Peak_Step - 1 => O.Path (I) < O.Peak);

   --  Steps from N to 1, or -1 when the run overflows or gives up (the
   --  same count Trace finds; the smoke test compares them).
   function Steps_Of (N : Start_Value) return Integer
     with Post => Steps_Of'Result in -1 .. Max_Steps;

   --  Size of a start: its number of decimal digits. Powers of ten as a
   --  table (the wasm runtime has no 64-bit "**").
   subtype Digit_Count is Positive range 1 .. 15;
   type Power_Table is array (0 .. 15) of Unsigned_64;
   Pow10 : constant Power_Table :=
     [1, 10, 100, 1_000, 10_000, 100_000, 1_000_000, 10_000_000, 100_000_000, 1_000_000_000,
      10_000_000_000, 100_000_000_000, 1_000_000_000_000, 10_000_000_000_000,
      100_000_000_000_000, 1_000_000_000_000_000];
   function Digits_Of (N : Start_Value) return Digit_Count
     with Post => N < Pow10 (Digits_Of'Result)
                  and then (Digits_Of'Result = 1 or else N >= Pow10 (Digits_Of'Result - 1));

   --  Delay records: starts that take more steps than every smaller start
   --  (OEIS A006877, steps A006878), all of them below 10^15.
   type Record_Entry is record
      Start : Start_Value;
      Steps : Step_Count;
   end record;
   subtype Record_Index is Positive range 1 .. 116;
   type Record_Table is array (Record_Index) of Record_Entry;
   Records : constant Record_Table :=
     [
      (1, 0), (2, 1), (3, 7), (6, 8), (7, 16), (9, 19), (18, 20), (25, 23), (27, 111), (54, 112),
      (73, 115), (97, 118), (129, 121), (171, 124), (231, 127), (313, 130), (327, 143), (649, 144),
      (703, 170), (871, 178), (1_161, 181), (2_223, 182), (2_463, 208), (2_919, 216), (3_711, 237),
      (6_171, 261), (10_971, 267), (13_255, 275), (17_647, 278), (23_529, 281), (26_623, 307),
      (34_239, 310), (35_655, 323), (52_527, 339), (77_031, 350), (106_239, 353), (142_587, 374),
      (156_159, 382), (216_367, 385), (230_631, 442), (410_011, 448), (511_935, 469),
      (626_331, 508), (837_799, 524), (1_117_065, 527), (1_501_353, 530), (1_723_519, 556),
      (2_298_025, 559), (3_064_033, 562), (3_542_887, 583), (3_732_423, 596), (5_649_499, 612),
      (6_649_279, 664), (8_400_511, 685), (11_200_681, 688), (14_934_241, 691), (15_733_191, 704),
      (31_466_382, 705), (36_791_535, 744), (63_728_127, 949), (127_456_254, 950),
      (169_941_673, 953), (226_588_897, 956), (268_549_803, 964), (537_099_606, 965),
      (670_617_279, 986), (1_341_234_558, 987), (1_412_987_847, 1000), (1_674_652_263, 1008),
      (2_610_744_987, 1050), (4_578_853_915, 1087), (4_890_328_815, 1131), (9_780_657_630, 1132),
      (12_212_032_815, 1153), (12_235_060_455, 1184), (13_371_194_527, 1210),
      (17_828_259_369, 1213), (31_694_683_323, 1219), (63_389_366_646, 1220),
      (75_128_138_247, 1228), (133_561_134_663, 1234), (158_294_678_119, 1242),
      (166_763_117_679, 1255), (202_485_402_111, 1307), (404_970_804_222, 1308),
      (426_635_908_975, 1321), (568_847_878_633, 1324), (674_190_078_379, 1332),
      (881_715_740_415, 1335), (989_345_275_647, 1348), (1_122_382_791_663, 1356),
      (1_444_338_092_271, 1408), (1_899_148_184_679, 1411), (2_081_751_768_559, 1437),
      (2_775_669_024_745, 1440), (3_700_892_032_993, 1443), (3_743_559_068_799, 1549),
      (7_487_118_137_598, 1550), (7_887_663_552_367, 1563), (10_516_884_736_489, 1566),
      (14_022_512_981_985, 1569), (19_536_224_150_271, 1585), (26_262_557_464_201, 1588),
      (27_667_550_250_351, 1601), (38_903_934_249_727, 1617), (48_575_069_253_735, 1638),
      (51_173_735_510_107, 1651), (60_650_353_197_163, 1659), (80_867_137_596_217, 1662),
      (100_759_293_214_567, 1820), (134_345_724_286_089, 1823), (223_656_998_090_055, 1847),
      (397_612_441_048_987, 1853), (530_149_921_398_649, 1856), (706_866_561_864_865, 1859),
      (942_488_749_153_153, 1862)];

   function Is_Record (N : Start_Value) return Boolean is
     (for some R of Records => R.Start = N);

   --  The record holder for a size: the start below 10^D with the most steps.
   function Record_Below (D : Digit_Count) return Record_Index
     with Post => Records (Record_Below'Result).Start < Pow10 (D)
                  and then (Record_Below'Result = Record_Index'Last
                            or else Records (Record_Below'Result + 1).Start >= Pow10 (D));

end Collatz;
