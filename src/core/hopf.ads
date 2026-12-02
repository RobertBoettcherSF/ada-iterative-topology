--  Item 7 (v0.7): the Hopf fibration. The 3-sphere S3 is the set of pairs
--  (z1, z2) of complex numbers with |z1|^2 + |z2|^2 = 1, written here as a
--  quaternion (W + i X, Y + i Z). The Hopf map sends (z1, z2) to the point
--  (2 Re (z1 conj z2), 2 Im (z1 conj z2), |z1|^2 - |z2|^2) of the ordinary
--  sphere S2; the points of S3 over one point of S2 form a great circle,
--  its fibre, and any two fibres are linked once. To see them, S3 is turned
--  by an angle in the (W, Y) plane and projected stereographically from
--  (1, 0, 0, 0) into space: fibres become circles, and a fibre through the
--  projection point becomes a straight line through infinity.
--  IEEE binary64 with + - * / and our own Real_Math only. Pure, no heap.
with Real_Math; use Real_Math;
with Riemann;   use Riemann;

package Hopf with Pure is

   type Quaternion is record
      W, X, Y, Z : Real := 0.0;
   end record;
   function Norm2 (Q : Quaternion) return Real is (Q.W * Q.W + Q.X * Q.X + Q.Y * Q.Y + Q.Z * Q.Z);

   function "+" (A, B : Vec3) return Vec3 is ((A.X + B.X, A.Y + B.Y, A.Z + B.Z));
   function "-" (A, B : Vec3) return Vec3 is ((A.X - B.X, A.Y - B.Y, A.Z - B.Z));
   function Scale (K : Real; A : Vec3) return Vec3 is ((K * A.X, K * A.Y, K * A.Z));
   function Dot (A, B : Vec3) return Real is (A.X * B.X + A.Y * B.Y + A.Z * B.Z);
   function Cross (A, B : Vec3) return Vec3 is
     ((A.Y * B.Z - A.Z * B.Y, A.Z * B.X - A.X * B.Z, A.X * B.Y - A.Y * B.X));

   function On_S2 (P : Vec3) return Boolean is (abs (Norm2 (P) - 1.0) <= 1.0E-9);
   function On_S3 (Q : Quaternion) return Boolean is (abs (Norm2 (Q) - 1.0) <= 1.0E-9);

   --  The point at latitude Lat and longitude Lon (radians) on S2.
   function From_Lat_Lon (Lat, Lon : Angle_Arg) return Vec3
     with Post => On_S2 (From_Lat_Lon'Result);

   function Hopf_Map (Q : Quaternion) return Vec3
     with Pre  => On_S3 (Q),
          Post => abs (Norm2 (Hopf_Map'Result) - 1.0) <= 1.0E-8;

   --  The point at angle T on the fibre over P: Hopf_Map of it is P.
   function Fibre_Point (P : Vec3; T : Angle_Arg) return Quaternion
     with Pre  => On_S2 (P),
          Post => abs (Norm2 (Fibre_Point'Result) - 1.0) <= 1.0E-12;

   --  The view's turn of S3 in the (W, Y) plane, by A radians.
   function Turn_WY (Q : Quaternion; A : Angle_Arg) return Quaternion
     with Post => abs (Norm2 (Turn_WY'Result) - Norm2 (Q)) <= 1.0E-12 * (1.0 + Norm2 (Q));

   --  The flow on the base sphere: a turn about the X axis by A radians.
   function Turn_X (P : Vec3; A : Angle_Arg) return Vec3
     with Post => abs (Norm2 (Turn_X'Result) - Norm2 (P)) <= 1.0E-12 * (1.0 + Norm2 (P));

   --  A point of space, or infinity.
   Far3 : constant Real := 1.0E12;
   type Point3 is record
      Inf : Boolean := False;
      V   : Vec3;
   end record;

   --  Stereographic projection from (1, 0, 0, 0): (X, Y, Z) / (1 - W).
   function Project (Q : Quaternion) return Point3
     with Pre  => Norm2 (Q) <= 1.0 + 1.0E-9,
          Post => (if not Project'Result.Inf then Norm2 (Project'Result.V) <= Far3 * Far3);

   --  The fibre over P, turned by A and projected, at angle T.
   function Ring_Point (P : Vec3; T, A : Angle_Arg) return Point3
     with Pre => On_S2 (P);

   --  How close the turned fibre over P comes to the projection point:
   --  the largest W on it, 1 when it runs through infinity.
   function Pole_Reach (P : Vec3; A : Angle_Arg) return Real
     with Pre  => On_S2 (P),
          Post => Pole_Reach'Result in 0.0 .. 1.0 + 1.0E-9;

   --  Linking numbers. A closed polygon (the samples, joined in order and
   --  back to the first) crosses the flat disc bounded by the circle
   --  through P0, P1, P2; the signed count of crossings is the linking
   --  number of polygon and circle (the circle runs P0 -> P1 -> P2).
   Lk_Samples : constant := 720;
   subtype Sample_Index is Natural range 0 .. Lk_Samples - 1;
   type Ring_Samples is array (Sample_Index) of Point3;

   function Disc_Linking (P0, P1, P2 : Vec3; Ring : Ring_Samples) return Integer
     with Pre  => Norm2 (Cross (P1 - P0, P2 - P0)) > 1.0E-12
                  and then Norm2 (P0) <= 1.0E12 and then Norm2 (P1) <= 1.0E12 and then Norm2 (P2) <= 1.0E12,
          Post => abs Disc_Linking'Result <= Lk_Samples;

   --  The linking number of the fibres over P and Q in the view turned by A
   --  (orientation chosen so that Hopf fibres link +1). Base points closer
   --  than Min_Gap give Too_Close: their rings run too near each other for
   --  720 samples to tell.
   Min_Gap   : constant Real := 0.035;
   Too_Close : constant := -98;
   function Linking (P, Q : Vec3; A : Angle_Arg) return Integer
     with Pre  => On_S2 (P) and then On_S2 (Q),
          Post => Linking'Result = Too_Close or else abs Linking'Result <= Lk_Samples;

end Hopf;
