/-!
# Raw mirrors of H3's C structs

These structures copy the C structs field for field, with every field kept as a
plain `Int`, so the generated tables in `H3Lean.Tables` hold exactly the values
written in the C source (including sentinels such as `127` and `-1`).

Typed views (base cells as `Fin 122`, directions, rotations mod 6, …) are built
on top of these in later modules; keeping this layer raw means the extraction
step makes no interpretation at all.
-/

namespace H3Lean.Raw

/-- `CoordIJK` from `coordijk.h`. -/
structure CoordIJK where
  i : Int
  j : Int
  k : Int
  deriving Repr, DecidableEq, Inhabited

/-- `FaceIJK` from `faceijk.h`. -/
structure FaceIJK where
  face : Int
  coord : CoordIJK
  deriving Repr, DecidableEq, Inhabited

/-- `FaceOrientIJK` from `faceijk.h`. -/
structure FaceOrientIJK where
  face : Int
  translate : CoordIJK
  ccwRot60 : Int
  deriving Repr, DecidableEq, Inhabited

/-- `BaseCellData` from `baseCells.h`. `cwOffsetPent` is the C `int[2]`. -/
structure BaseCellData where
  homeFijk : FaceIJK
  isPentagon : Int
  cwOffsetPent : Int × Int
  deriving Repr, DecidableEq, Inhabited

/-- `BaseCellRotation` from `baseCells.c`. -/
structure BaseCellRotation where
  baseCell : Int
  ccwRot60 : Int
  deriving Repr, DecidableEq, Inhabited

end H3Lean.Raw
