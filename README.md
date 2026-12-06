# h3-lean-checks

Machine-checked consistency checks for the lookup tables hard-coded in
[uber/h3](https://github.com/uber/h3), written in Lean 4.

> **Independent project.** This repository is not affiliated with, endorsed by,
> or maintained by Uber or the H3 maintainers. "H3" refers to the open-source
> [H3 geospatial indexing system](https://h3geo.org/).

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

## Status

- [x] M0 — project skeleton, H3 pinned
- [x] M1 — table extraction, shape and spot checks
- [ ] M2 — base-cell neighbor rules
- [ ] M3 — base-cell location rules
- [ ] M4 — icosahedron face rules
- [ ] M5 — neighbor-digit tables against lattice arithmetic
- [ ] M6 — results write-up
