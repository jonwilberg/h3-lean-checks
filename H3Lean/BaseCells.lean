import H3Lean.Tables.BaseCellNeighbors
import H3Lean.Tables.BaseCellData

/-!
# Typed view of base cells and directions

The generated tables store raw `Int`s with sentinel values (`127` for "no
neighbor", `-1` for "no rotation"). This module gives them meaning:

* a base cell is a `Fin 122` (a number `0 … 121`),
* a direction is a `Fin 7`, numbered as in H3's `Direction` enum,
* `neighbor b d` is `some c` or `none` instead of a magic number.

All definitions here are plain functions on the raw tables, so a proof about
them is a proof about the C data.
-/

namespace H3Lean

open H3Lean.Tables

/-- One of H3's 122 resolution-0 base cells. -/
abbrev BaseCell := Fin 122

/-- An H3 direction (`Direction` in `coordijk.h`):
0 = center, 1 = K, 2 = J, 3 = JK, 4 = I, 5 = IK, 6 = IJ. -/
abbrev Direction := Fin 7

namespace Direction

def center : Direction := 0
def k : Direction := 1
def ik : Direction := 5

/-- `_rotate60ccw` from `coordijk.h`: K → IK → I → IJ → J → JK → K. -/
def rotate60ccw : Direction → Direction
  | 1 => 5 | 5 => 4 | 4 => 6 | 6 => 2 | 2 => 3 | 3 => 1 | d => d

/-- `_rotate60cw` from `coordijk.h`: K → JK → J → IJ → I → IK → K. -/
def rotate60cw : Direction → Direction
  | 1 => 3 | 3 => 2 | 2 => 6 | 6 => 4 | 4 => 5 | 5 => 1 | d => d

/-- The opposite direction. In H3's numbering opposite digits add up to 7
(K ↔ IJ, J ↔ IK, JK ↔ I); the center is its own opposite. -/
def opposite : Direction → Direction
  | 1 => 6 | 6 => 1 | 2 => 5 | 5 => 2 | 3 => 4 | 4 => 3 | d => d

/-- Rotate clockwise `n` times. -/
def rotateCw (n : Nat) (d : Direction) : Direction := Nat.repeat rotate60cw n d

/-- Rotate clockwise `n` times, skipping the K direction, as `localij.c` does
for a pentagon (which has no K neighbor). -/
def rotateCwSkipK (n : Nat) (d : Direction) : Direction :=
  Nat.repeat (fun d => let d' := rotate60cw d; if d' = k then rotate60cw d' else d') n d

end Direction

/-- Raw `baseCellNeighbors[b][d]`. -/
def rawNeighbor (b : BaseCell) (d : Direction) : Int := baseCellNeighbors[b.val]![d.val]!

/-- Raw `baseCellNeighbor60CCWRots[b][d]`. -/
def rawRotation (b : BaseCell) (d : Direction) : Int :=
  baseCellNeighbor60CCWRots[b.val]![d.val]!

/-- The neighbor of base cell `b` in direction `d`, or `none` where the table
holds `INVALID_BASE_CELL` (or any other out-of-range value). -/
def neighbor (b : BaseCell) (d : Direction) : Option BaseCell :=
  let v := rawNeighbor b d
  if h : 0 ≤ v ∧ v < 122 then some ⟨v.toNat, by omega⟩ else none

/-- The number of 60° counter-clockwise rotations when crossing from `b` in
direction `d`, as a natural number (`-1` becomes `0`; the range rules check
that `-1` appears exactly where there is no neighbor). -/
def rotation (b : BaseCell) (d : Direction) : Nat := (rawRotation b d).toNat

/-- `baseCellData[b].isPentagon`, read as a boolean. -/
def isPentagon (b : BaseCell) : Bool := baseCellData[b.val]!.isPentagon == 1

/-- `_getBaseCellDirection` from `baseCells.c`: the first direction in which
`a` has neighbor `b`, if any. -/
def directionTo (a b : BaseCell) : Option Direction :=
  (List.finRange 7).find? (fun d => neighbor a d == some b)

end H3Lean
