# H3 Lean Checks

Hobby project exploring the use of Claude to generate code correctness proofs in Lean 4. The proofs are focused on the excellent H3 geospatial indexing system [uber/h3](https://github.com/uber/h3).

## License and attribution

This project is licensed under the [Apache License 2.0](LICENSE).

The files in `H3Lean/Tables/` are generated from H3's source code, copyright
Uber Technologies, Inc., also licensed under the
[Apache License 2.0](https://github.com/uber/h3/blob/master/LICENSE).
H3 itself is included as a git submodule (`vendor/h3`) and is not modified.

## Layout

| Path | What it is |
|---|---|
| `vendor/h3/` | H3 source, a git submodule pinned to a release tag (currently v4.6.0) |
| `scripts/extract_tables.py` | Copies the C tables into Lean, verbatim |
| `H3Lean/Raw.lean` | Lean mirrors of H3's C structs (all fields raw `Int`) |
| `H3Lean/Tables/*.lean` | **Generated** tables — never edit by hand |
| `H3Lean/Tables/SpotChecks.lean` | Shape checks + entries typed by hand from the C source |
| `H3Lean/BaseCells.lean` | Typed view: base cells as `Fin 122`, directions as `Fin 7`, `neighbor`, `rotation`, … |
| `H3Lean/Checks/BaseCellNeighbors.lean` | The rules the base-cell neighbor tables obey |

## Usage

```sh
git submodule update --init           # fetch H3 at the pinned tag
python scripts/extract_tables.py      # regenerate H3Lean/Tables/*
python scripts/extract_tables.py --check   # fail if tables are stale
lake build                            # check every proof
```

On Windows with a long checkout path, run `git config core.longpaths true`
before fetching the submodule.

## Checking a newer H3 release

```sh
git -C vendor/h3 fetch --tags
git -C vendor/h3 checkout vX.Y.Z
python scripts/extract_tables.py
lake build
```

Then update the expected version in `SpotChecks.lean`.

## Results so far (H3 v4.6.0)

`baseCellNeighbors` and `baseCellNeighbor60CCWRots` (`baseCells.c`) satisfy all
of the following, proved for every base cell and direction:

| Rule | Status |
|---|---|
| Every neighbor is a base cell 0–121 or `INVALID_BASE_CELL` (127) | ✅ proved |
| Every rotation is 0–5, or −1 exactly where there is no neighbor | ✅ proved |
| A cell's center neighbor is itself, with no rotation | ✅ proved |
| Exactly 12 pentagons; a neighbor is missing exactly in a pentagon's K direction, matching `baseCellData` | ✅ proved |
| No cell lists the same neighbor twice | ✅ proved |
| Symmetry: if A lists B, B lists A (the `assert` in `localij.c:164` can never fail) | ✅ proved |
| Crossing back, turned by the table's rotation, points exactly opposite (as `localij.c:174-187` assumes) | ✅ proved |
| Rotations cancel (sum ≡ 0 mod 6) between two hexagons | ✅ proved |
| With a pentagon involved, rotations sum to 0 or 5 mod 6 (one 60° wedge short) | ✅ proved |

The naive expectation, that rotations cancel for *every* crossing, does not
hold: 36 of the 720 crossings, all involving a pentagon, come up one 60° step
short. This is consistent with H3's own correction in `algos.c:494-497`, but
H3's source does not document which crossings this applies to.
