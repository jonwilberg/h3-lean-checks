/-
GENERATED FILE — do not edit by hand.
Produced by scripts/extract_tables.py from uber/h3
  release v4.6.0, commit 33ec62807261311a26eb59f8a1c95163c988efff
  source: src/h3lib/lib/algos.c
Values are copied verbatim from the C source (raw integers).
-/
import H3Lean.Raw

namespace H3Lean.Tables

open H3Lean.Raw

/-- `static const Direction NEW_DIGIT_II[7][7]` from `src/h3lib/lib/algos.c:77`.

Indexed `[currentDigit][direction]`; digits use H3's `Direction` numbering (0 = center, 1 = K, 2 = J, 3 = JK, 4 = I, 5 = IK, 6 = IJ). -/
def newDigitII : Array (Array Int) := #[
  #[0, 1, 2, 3, 4, 5, 6],  -- digit 0
  #[1, 4, 3, 6, 5, 2, 0],  -- digit 1
  #[2, 3, 1, 4, 6, 0, 5],  -- digit 2
  #[3, 6, 4, 5, 0, 1, 2],  -- digit 3
  #[4, 5, 6, 0, 2, 3, 1],  -- digit 4
  #[5, 2, 0, 1, 3, 6, 4],  -- digit 5
  #[6, 0, 5, 2, 1, 4, 3]  -- digit 6
]

/-- `static const Direction NEW_ADJUSTMENT_II[7][7]` from `src/h3lib/lib/algos.c:98`.

Indexed `[currentDigit][direction]`; digits use H3's `Direction` numbering (0 = center, 1 = K, 2 = J, 3 = JK, 4 = I, 5 = IK, 6 = IJ). -/
def newAdjustmentII : Array (Array Int) := #[
  #[0, 0, 0, 0, 0, 0, 0],  -- digit 0
  #[0, 1, 0, 1, 0, 5, 0],  -- digit 1
  #[0, 0, 2, 3, 0, 0, 2],  -- digit 2
  #[0, 1, 3, 3, 0, 0, 0],  -- digit 3
  #[0, 0, 0, 0, 4, 4, 6],  -- digit 4
  #[0, 5, 0, 0, 4, 5, 0],  -- digit 5
  #[0, 0, 2, 0, 6, 0, 6]  -- digit 6
]

/-- `static const Direction NEW_DIGIT_III[7][7]` from `src/h3lib/lib/algos.c:119`.

Indexed `[currentDigit][direction]`; digits use H3's `Direction` numbering (0 = center, 1 = K, 2 = J, 3 = JK, 4 = I, 5 = IK, 6 = IJ). -/
def newDigitIII : Array (Array Int) := #[
  #[0, 1, 2, 3, 4, 5, 6],  -- digit 0
  #[1, 2, 3, 4, 5, 6, 0],  -- digit 1
  #[2, 3, 4, 5, 6, 0, 1],  -- digit 2
  #[3, 4, 5, 6, 0, 1, 2],  -- digit 3
  #[4, 5, 6, 0, 1, 2, 3],  -- digit 4
  #[5, 6, 0, 1, 2, 3, 4],  -- digit 5
  #[6, 0, 1, 2, 3, 4, 5]  -- digit 6
]

/-- `static const Direction NEW_ADJUSTMENT_III[7][7]` from `src/h3lib/lib/algos.c:140`.

Indexed `[currentDigit][direction]`; digits use H3's `Direction` numbering (0 = center, 1 = K, 2 = J, 3 = JK, 4 = I, 5 = IK, 6 = IJ). -/
def newAdjustmentIII : Array (Array Int) := #[
  #[0, 0, 0, 0, 0, 0, 0],  -- digit 0
  #[0, 1, 0, 3, 0, 1, 0],  -- digit 1
  #[0, 0, 2, 2, 0, 0, 6],  -- digit 2
  #[0, 3, 2, 3, 0, 0, 0],  -- digit 3
  #[0, 0, 0, 0, 4, 5, 4],  -- digit 4
  #[0, 1, 0, 0, 5, 5, 0],  -- digit 5
  #[0, 0, 6, 0, 4, 0, 6]  -- digit 6
]

end H3Lean.Tables
