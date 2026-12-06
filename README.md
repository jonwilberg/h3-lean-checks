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
