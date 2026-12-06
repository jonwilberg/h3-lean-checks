import H3Lean.Tables.Source
import H3Lean.Tables.BaseCellNeighbors
import H3Lean.Tables.BaseCellData
import H3Lean.Tables.FaceIjkBaseCells
import H3Lean.Tables.FaceNeighbors
import H3Lean.Tables.NeighborDigits

/-!
# Sanity checks on the extracted tables (milestone M1)

Two kinds of check, both proved at build time:

* **Shape**: every table has exactly the dimensions declared in C.
* **Spot checks**: selected entries equal values typed in by hand from the C
  source (uber/h3 v4.6.0). These do not go through the extraction script, so
  they catch a script that parses the wrong thing. They favour unusual rows:
  pentagons, sentinel values (`127`, `-1`), first and last rows.

Not edited by the generator — this file is maintained by hand.
-/

namespace H3Lean.Tables.SpotChecks

open H3Lean.Raw H3Lean.Tables

/-! ## Provenance -/

theorem version : h3Version = "v4.6.0" := rfl

/-! ## Shapes

`Array.all` does not unfold during `decide`, so these go through `toList`
(for an array literal this is just the underlying list). -/

theorem shape_baseCellNeighbors :
    baseCellNeighbors.size = 122 ∧ baseCellNeighbors.toList.all (·.size = 7) := by decide +kernel

theorem shape_baseCellNeighbor60CCWRots :
    baseCellNeighbor60CCWRots.size = 122 ∧
      baseCellNeighbor60CCWRots.toList.all (·.size = 7) := by
  decide +kernel

theorem shape_baseCellData : baseCellData.size = 122 := by decide +kernel

theorem shape_faceIjkBaseCells :
    faceIjkBaseCells.size = 20 ∧
      faceIjkBaseCells.toList.all (fun f => f.size = 3 ∧
        f.toList.all (fun p => p.size = 3 ∧ p.toList.all (·.size = 3))) := by decide +kernel

theorem shape_faceNeighbors :
    faceNeighbors.size = 20 ∧ faceNeighbors.toList.all (·.size = 4) := by decide +kernel

theorem shape_adjacentFaceDir :
    adjacentFaceDir.size = 20 ∧ adjacentFaceDir.toList.all (·.size = 20) := by decide +kernel

theorem shape_neighborDigits :
    [newDigitII, newAdjustmentII, newDigitIII, newAdjustmentIII].all
      (fun t => t.size = 7 ∧ t.toList.all (·.size = 7)) := by decide +kernel

/-! ## Spot checks against the C source -/

-- baseCells.c, baseCellNeighbors
theorem bcn_0 : baseCellNeighbors[0]! = #[0, 1, 5, 2, 4, 3, 8] := by decide +kernel
theorem bcn_4 : baseCellNeighbors[4]! = #[4, 127, 15, 8, 3, 0, 12] := by decide +kernel  -- pentagon
theorem bcn_14 : baseCellNeighbors[14]! = #[14, 127, 17, 27, 9, 20, 6] := by decide +kernel  -- pentagon
theorem bcn_21 : baseCellNeighbors[21]! = #[21, 38, 19, 34, 13, 29, 7] := by decide +kernel

-- baseCells.c, baseCellNeighbor60CCWRots
theorem rot_4 : baseCellNeighbor60CCWRots[4]! = #[0, -1, 1, 0, 3, 4, 2] := by decide +kernel
theorem rot_17 : baseCellNeighbor60CCWRots[17]! = #[0, 3, 3, 3, 3, 0, 3] := by decide +kernel
theorem rot_22 : baseCellNeighbor60CCWRots[22]! = #[0, 0, 1, 0, 1, 0, 1] := by decide +kernel

-- baseCells.c, baseCellData
theorem bcd_0 : baseCellData[0]! = ⟨⟨1, ⟨1, 0, 0⟩⟩, 0, (0, 0)⟩ := by decide +kernel
theorem bcd_4 : baseCellData[4]! = ⟨⟨0, ⟨2, 0, 0⟩⟩, 1, (-1, -1)⟩ := by decide +kernel
theorem bcd_14 : baseCellData[14]! = ⟨⟨11, ⟨2, 0, 0⟩⟩, 1, (2, 6)⟩ := by decide +kernel
theorem bcd_20 : baseCellData[20]! = ⟨⟨7, ⟨0, 0, 1⟩⟩, 0, (0, 0)⟩ := by decide +kernel

-- baseCells.c, faceIjkBaseCells[face][i][j][k]
theorem fbc_0_0_1_2 : faceIjkBaseCells[0]![0]![1]![2]! = ⟨32, 3⟩ := by decide +kernel
theorem fbc_0_2_0_0 : faceIjkBaseCells[0]![2]![0]![0]! = ⟨4, 0⟩ := by decide +kernel
theorem fbc_1_0_2_0 : faceIjkBaseCells[1]![0]![2]![0]! = ⟨24, 1⟩ := by decide +kernel
theorem fbc_19_2_0_1 : faceIjkBaseCells[19]![2]![0]![1]! = ⟨121, 5⟩ := by decide +kernel

-- faceijk.c, faceNeighbors[face][quadrant]
theorem fn_0_2 : faceNeighbors[0]![2]! = ⟨1, ⟨2, 2, 0⟩, 5⟩ := by decide +kernel
theorem fn_5_1 : faceNeighbors[5]![1]! = ⟨10, ⟨2, 2, 0⟩, 3⟩ := by decide +kernel
theorem fn_19_3 : faceNeighbors[19]![3]! = ⟨14, ⟨0, 2, 2⟩, 3⟩ := by decide +kernel

-- faceijk.c, adjacentFaceDir: row 0 is {0, KI, -1, -1, IJ, JK, -1 × 14}
theorem afd_0 : adjacentFaceDir[0]! =
    #[0, 2, -1, -1, 1, 3, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1] := by
  decide +kernel

-- algos.c, NEW_DIGIT_* / NEW_ADJUSTMENT_* (0 center, 1 K, 2 J, 3 JK, 4 I, 5 IK, 6 IJ)
theorem nd2_1 : newDigitII[1]! = #[1, 4, 3, 6, 5, 2, 0] := by decide +kernel
theorem na2_6 : newAdjustmentII[6]! = #[0, 0, 2, 0, 6, 0, 6] := by decide +kernel
theorem nd3_6 : newDigitIII[6]! = #[6, 0, 1, 2, 3, 4, 5] := by decide +kernel
theorem na3_2 : newAdjustmentIII[2]! = #[0, 0, 2, 2, 0, 0, 6] := by decide +kernel

end H3Lean.Tables.SpotChecks
