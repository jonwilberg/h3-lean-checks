import H3Lean.BaseCells

/-!
# M2: rules for the base-cell neighbor tables

`baseCellNeighbors[122][7]` says which base cell lies in each direction from
each base cell; `baseCellNeighbor60CCWRots[122][7]` says how many 60° turns the
coordinate system makes when crossing over. Each theorem below is a rule these
tables should obey, checked for **every** base cell and direction.

All proofs are `decide +kernel`: Lean's kernel evaluates the statement on the
actual table data and accepts the theorem only if it comes out true.

Where a rule mirrors something H3's C code relies on, the doc comment says where.
-/

namespace H3Lean.Checks.BaseCellNeighbors

open H3Lean H3Lean.Direction

/-! ## Sanity of our own helper definitions

Before trusting rules stated with `opposite` and `rotate60cw`, check that these
helpers behave like the H3 functions they copy. -/

/-- Opposite directions add up to 7 (K ↔ IJ, J ↔ IK, JK ↔ I). -/
theorem opposite_sum_seven : ∀ d : Direction, d ≠ 0 → (opposite d).val + d.val = 7 := by
  decide +kernel

/-- Turning clockwise undoes turning counter-clockwise. -/
theorem rotate_cw_ccw : ∀ d : Direction, rotate60cw (rotate60ccw d) = d := by decide +kernel

/-- Six 60° turns make a full circle. -/
theorem rotate_six : ∀ d : Direction, rotateCw 6 d = d := by decide +kernel

/-! ## Values are in range -/

/-- Every neighbor entry is a real base cell (0–121) or `INVALID_BASE_CELL` (127). -/
theorem neighbor_in_range : ∀ (b : BaseCell) (d : Direction),
    rawNeighbor b d = 127 ∨ (0 ≤ rawNeighbor b d ∧ rawNeighbor b d < 122) := by
  decide +kernel

/-- Every rotation entry is 0–5, or `-1` for "no neighbor". -/
theorem rotation_in_range : ∀ (b : BaseCell) (d : Direction),
    -1 ≤ rawRotation b d ∧ rawRotation b d ≤ 5 := by
  decide +kernel

/-- The two tables agree on where there is no neighbor: `-1` exactly where `127`. -/
theorem rotation_missing_iff_neighbor_missing : ∀ (b : BaseCell) (d : Direction),
    rawRotation b d = -1 ↔ rawNeighbor b d = 127 := by
  decide +kernel

/-! ## The center direction -/

/-- A base cell's "center" neighbor is itself, with no rotation. -/
theorem center_is_self : ∀ b : BaseCell, neighbor b center = some b ∧ rotation b center = 0 := by
  decide +kernel

/-! ## Pentagons -/

/-- The pentagon flag in `baseCellData` is always 0 or 1. -/
theorem isPentagon_flag_boolean : ∀ b : BaseCell,
    (Tables.baseCellData[b.val]!).isPentagon = 0 ∨ (Tables.baseCellData[b.val]!).isPentagon = 1 := by
  decide +kernel

/-- Exactly 12 base cells are pentagons. -/
theorem twelve_pentagons : ((List.finRange 122).filter isPentagon).length = 12 := by
  decide +kernel

/-- A neighbor is missing **exactly** in the K direction of a pentagon: nowhere
else, and for every pentagon. This ties `baseCellNeighbors` to the pentagon flag
in `baseCellData`. (`algos.c:486` relies on this: the only `INVALID_BASE_CELL`
it can meet is a pentagon's deleted K direction.) -/
theorem missing_iff_pentagon_k : ∀ (b : BaseCell) (d : Direction),
    neighbor b d = none ↔ (isPentagon b = true ∧ d = k) := by
  decide +kernel

/-! ## Neighbors are distinct -/

/-- No base cell lists the same neighbor in two directions. (Otherwise
`_getBaseCellDirection`, which returns the *first* matching direction, could
return the wrong one.) -/
theorem neighbors_distinct : ∀ (b : BaseCell) (d e : Direction),
    d ≠ e → neighbor b d ≠ none → neighbor b d ≠ neighbor b e := by
  decide +kernel

/-! ## Rules about pairs of neighbors

The remaining rules talk about a cell `a`, its neighbor `b` and the way back.
Stated naively ("for every `a`, `d` and **every** `b` …") Lean would test all
122 × 7 × 122 combinations, which takes minutes. Instead, each rule gets a
private `…_check` that only follows the neighbors that exist (122 × 7 cases),
and `of_neighbor_all` turns that check into the readable statement. -/

/-- If property `P` holds for whatever neighbor `a` has in direction `d`
(checked with `Option.all`), then it holds for any `b` with `neighbor a d = some b`. -/
private theorem of_neighbor_all {a : BaseCell} {d : Direction} {P : BaseCell → Prop}
    [DecidablePred P] (h : (neighbor a d).all (fun b => decide (P b)) = true)
    {b : BaseCell} (hb : neighbor a d = some b) : P b := by
  rw [hb] at h
  simpa using h

private theorem symmetric_check : ∀ (a : BaseCell) (d : Direction),
    (neighbor a d).all (fun b => decide (∃ e : Direction, neighbor b e = some a)) = true := by
  decide +kernel

private theorem reverse_check : ∀ (a : BaseCell) (d : Direction), d ≠ center →
    (neighbor a d).all (fun b => decide (∀ e : Direction, directionTo b a = some e →
      (if isPentagon b then rotateCwSkipK (rotation a d) e else rotateCw (rotation a d) e)
        = opposite d)) = true := by
  decide +kernel

private theorem hexagon_check : ∀ (a : BaseCell) (d : Direction),
    (neighbor a d).all (fun b => decide (∀ e : Direction, neighbor b e = some a →
      isPentagon a = false → isPentagon b = false →
      (rotation a d + rotation b e) % 6 = 0)) = true := by
  decide +kernel

private theorem pentagon_check : ∀ (a : BaseCell) (d : Direction),
    (neighbor a d).all (fun b => decide (∀ e : Direction, neighbor b e = some a →
      (rotation a d + rotation b e) % 6 = 0 ∨ (rotation a d + rotation b e) % 6 = 5)) = true := by
  decide +kernel

/-! ## Symmetry -/

/-- If `b` is a neighbor of `a`, then `a` is a neighbor of `b`.

`localij.c:163-164` looks up this reverse direction and `assert`s it exists;
this theorem shows that assertion can never fail. -/
theorem neighbors_symmetric : ∀ (a : BaseCell) (d : Direction) (b : BaseCell),
    neighbor a d = some b → ∃ e : Direction, neighbor b e = some a := by
  intro a d b h
  exact of_neighbor_all (symmetric_check a d) h

/-! ## Crossing back points the opposite way

When `localij.c:174-187` crosses from base cell `a` to neighbor `b`, it turns
the reverse direction clockwise once per rotation in the table (skipping the
missing K direction when `b` is a pentagon). For the coordinate systems to fit
together, the result must point exactly opposite to the way we came. -/

/-- The reverse direction, turned back by the table's rotation, is opposite to
the original direction. Holds for every crossing, hexagon or pentagon. -/
theorem reverse_direction_opposite : ∀ (a : BaseCell) (d : Direction) (b : BaseCell)
    (e : Direction), d ≠ center → neighbor a d = some b → directionTo b a = some e →
    (if isPentagon b then rotateCwSkipK (rotation a d) e else rotateCw (rotation a d) e)
      = opposite d := by
  intro a d b e hd hb he
  exact of_neighbor_all (reverse_check a d hd) hb e he

/-! ## Rotations cancel out -/

/-- Between two hexagon base cells, crossing over and back again turns the
coordinate system a whole number of full circles: the rotations cancel. -/
theorem rotations_cancel_between_hexagons : ∀ (a : BaseCell) (d : Direction) (b : BaseCell)
    (e : Direction), neighbor a d = some b → neighbor b e = some a →
    isPentagon a = false → isPentagon b = false →
    (rotation a d + rotation b e) % 6 = 0 := by
  intro a d b e hb he
  exact of_neighbor_all (hexagon_check a d) hb e he

/-- When a pentagon is involved, the round trip either cancels or comes up one
60° step short: the width of the pentagon's missing K wedge. (H3 makes up that
step in `algos.c:494-497`.) The tables do not say in which crossings this
happens, so this rule only pins it to those two cases. -/
theorem rotations_near_pentagons : ∀ (a : BaseCell) (d : Direction) (b : BaseCell)
    (e : Direction), neighbor a d = some b → neighbor b e = some a →
    (rotation a d + rotation b e) % 6 = 0 ∨ (rotation a d + rotation b e) % 6 = 5 := by
  intro a d b e hb he
  exact of_neighbor_all (pentagon_check a d) hb e he

end H3Lean.Checks.BaseCellNeighbors
