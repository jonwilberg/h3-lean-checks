#!/usr/bin/env python3
"""Extract H3's hard-coded lookup tables from its C source into Lean files.

The tables are copied verbatim (as raw integers, exactly as written in C), so
that the Lean checks reason about the very data the C library uses.  Every
symbolic name in a table (e.g. K_AXES_DIGIT, INVALID_BASE_CELL, IJ) is resolved
from H3's own headers, never from a hand-written mapping.

Usage (from the repository root):
    python scripts/extract_tables.py            # regenerate H3Lean/Tables/*
    python scripts/extract_tables.py --check    # fail if the files are stale

The output is deterministic: running it twice gives byte-identical files.
"""

from __future__ import annotations

import argparse
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
H3 = ROOT / "vendor" / "h3"
LIB = H3 / "src" / "h3lib" / "lib"
INCLUDE = H3 / "src" / "h3lib" / "include"
OUT = ROOT / "H3Lean" / "Tables"

HEADERS = ["constants.h", "coordijk.h", "baseCells.h", "faceijk.h"]


# --------------------------------------------------------------------------
# C parsing helpers
# --------------------------------------------------------------------------

def strip_comments(text: str) -> str:
    """Blank out C comments, keeping newlines so line numbers stay valid."""

    def blank(m: re.Match) -> str:
        return re.sub(r"[^\n]", " ", m.group(0))

    return re.sub(r"/\*.*?\*/|//[^\n]*", blank, text, flags=re.S)


def load_symbols() -> dict[str, int]:
    """Collect integer #defines and enum constants from H3's headers."""
    symbols: dict[str, int] = {}

    def evaluate(expr: str) -> int:
        # Enum values in coordijk.h use `A | B`; support ints, names and `|`.
        value = 0
        for part in expr.split("|"):
            part = part.strip()
            if re.fullmatch(r"-?\d+", part):
                value |= int(part)
            elif part in symbols:
                value |= symbols[part]
            else:
                raise ValueError(f"cannot evaluate {expr!r}")
        return value

    for name in HEADERS:
        text = strip_comments((INCLUDE / name).read_text(encoding="utf-8"))
        for m in re.finditer(r"^\s*#define\s+(\w+)\s+(-?\d+)\s*$", text, re.M):
            symbols[m.group(1)] = int(m.group(2))
        for body in re.findall(r"\benum\b[^{]*\{(.*?)\}", text, re.S):
            for m in re.finditer(r"(\w+)\s*=\s*([^,]+)", body):
                symbols[m.group(1)] = evaluate(m.group(2))
    return symbols


def parse_table(path: Path, name: str, symbols: dict[str, int]):
    """Return (nested list of ints, 1-based source line) for table `name`."""
    text = strip_comments(path.read_text(encoding="utf-8"))
    m = re.search(rf"\b{re.escape(name)}\s*(\[[^\]]*\]\s*)+=\s*\{{", text)
    if not m:
        raise SystemExit(f"table {name} not found in {path}")
    line = text.count("\n", 0, m.start()) + 1
    tokens = re.findall(r"[{},]|[^\s{},]+", text[m.end() - 1:])

    pos = 0

    def parse():
        nonlocal pos
        tok = tokens[pos]
        if tok == "{":
            pos += 1
            items = []
            while tokens[pos] != "}":
                items.append(parse())
                if tokens[pos] == ",":
                    pos += 1
            pos += 1
            return items
        pos += 1
        if re.fullmatch(r"-?\d+", tok):
            return int(tok)
        if tok in symbols:
            return symbols[tok]
        raise SystemExit(f"{name}: unknown symbol {tok!r}")

    return parse(), line


def check_shape(name: str, value, shape: list[int]) -> None:
    """Assert `value` is a nested list with the given dimensions."""

    def go(v, dims, where):
        if not dims:
            return
        if not isinstance(v, list) or len(v) != dims[0]:
            got = len(v) if isinstance(v, list) else "scalar"
            raise SystemExit(f"{name}{where}: expected {dims[0]} entries, got {got}")
        for i, x in enumerate(v):
            go(x, dims[1:], f"{where}[{i}]")

    go(value, shape, "")


def matches(v, pattern) -> bool:
    """Does entry `v` have the structure `pattern` (int, or list of patterns)?"""
    if pattern is int:
        return isinstance(v, int)
    return isinstance(v, list) and len(v) == len(pattern) and all(
        matches(a, b) for a, b in zip(v, pattern))


def leaves(v, depth: int) -> list:
    """The entries `depth` levels down in a nested list."""
    return [v] if depth == 0 else [x for y in v for x in leaves(y, depth - 1)]


# --------------------------------------------------------------------------
# Lean rendering helpers
# --------------------------------------------------------------------------

def git(*args: str) -> str:
    return subprocess.check_output(["git", "-C", str(H3), *args], text=True).strip()


def ijk(c) -> str:
    i, j, k = c
    return f"⟨{i}, {j}, {k}⟩"


def header(version: str, commit: str, sources: list[str]) -> str:
    srcs = ", ".join(sources)
    return (
        "/-\n"
        "GENERATED FILE — do not edit by hand.\n"
        "Produced by scripts/extract_tables.py from uber/h3\n"
        f"  release {version}, commit {commit}\n"
        f"  source: {srcs}\n"
        "Values are copied verbatim from the C source (raw integers).\n"
        "-/\n"
        "import H3Lean.Raw\n\n"
        "namespace H3Lean.Tables\n\n"
        "open H3Lean.Raw\n\n"
    )


def doc(c_decl: str, rel: str, line: int, extra: str = "") -> str:
    extra = f"\n\n{extra}" if extra else ""
    return f"/-- `{c_decl}` from `{rel}:{line}`.{extra} -/\n"


def rows(items: list[tuple[str, str]], indent: str = "  ", close: str = "]") -> str:
    """An array literal with one `(code, comment)` entry per line.

    The separating comma goes before the trailing comment, never after it."""
    lines = []
    for n, (code, comment) in enumerate(items):
        sep = "," if n < len(items) - 1 else ""
        lines.append(f"{indent}{code}{sep}  -- {comment}")
    return "#[\n" + "\n".join(lines) + "\n" + indent[:-2] + close


def int_row(r: list[int]) -> str:
    return "#[" + ", ".join(str(x) for x in r) + "]"


# --------------------------------------------------------------------------
# Main
# --------------------------------------------------------------------------

def generate() -> dict[Path, str]:
    symbols = load_symbols()
    try:
        version = git("describe", "--tags", "--exact-match")
    except subprocess.CalledProcessError:
        raise SystemExit(
            "vendor/h3 is not checked out at a release tag (or its tags were not "
            "fetched). Run: git -C vendor/h3 fetch --tags")
    commit = git("rev-parse", "HEAD")
    n_bc = symbols["NUM_BASE_CELLS"]
    n_faces = symbols["NUM_ICOSA_FACES"]

    base_cells_c = LIB / "baseCells.c"
    faceijk_c = LIB / "faceijk.c"
    algos_c = LIB / "algos.c"
    rel = lambda p: p.relative_to(H3).as_posix()

    def table(path, name, shape, leaf):
        value, line = parse_table(path, name, symbols)
        check_shape(name, value, shape)
        for x in leaves(value, len(shape)):
            if not matches(x, leaf):
                raise SystemExit(f"{name}: malformed entry {x!r}")
        return value, line

    files: dict[Path, str] = {}

    # ---- base cell neighbors and rotations --------------------------------
    nbrs, l1 = table(base_cells_c, "baseCellNeighbors", [n_bc, 7], int)
    rots, l2 = table(base_cells_c, "baseCellNeighbor60CCWRots", [n_bc, 7], int)
    src = header(version, commit, [rel(base_cells_c)])
    src += doc("const int baseCellNeighbors[NUM_BASE_CELLS][7]", rel(base_cells_c), l1,
               f"Indexed `[baseCell][direction]`. `{symbols['INVALID_BASE_CELL']}` "
               "(`INVALID_BASE_CELL`) means no neighbor.")
    src += "def baseCellNeighbors : Array (Array Int) := " + rows(
        [(int_row(r), f"base cell {i}") for i, r in enumerate(nbrs)]) + "\n\n"
    src += doc("const int baseCellNeighbor60CCWRots[NUM_BASE_CELLS][7]", rel(base_cells_c), l2,
               "Indexed `[baseCell][direction]`. `-1` means no neighbor.")
    src += "def baseCellNeighbor60CCWRots : Array (Array Int) := " + rows(
        [(int_row(r), f"base cell {i}") for i, r in enumerate(rots)]) + "\n\n"
    src += "end H3Lean.Tables\n"
    files[OUT / "BaseCellNeighbors.lean"] = src

    # ---- base cell data ----------------------------------------------------
    data, l3 = table(base_cells_c, "baseCellData", [n_bc],
                     [[int, [int, int, int]], int, [int, int]])
    src = header(version, commit, [rel(base_cells_c)])
    src += doc("const BaseCellData baseCellData[NUM_BASE_CELLS]", rel(base_cells_c), l3,
               "Home face and ijk coordinates, pentagon flag, clockwise offset faces.")
    items = []
    for i, ((face, c), pent, (a, b)) in enumerate(data):
        items.append((f"⟨⟨{face}, {ijk(c)}⟩, {pent}, ({a}, {b})⟩", f"base cell {i}"))
    src += "def baseCellData : Array BaseCellData := " + rows(items) + "\n\n"
    src += "end H3Lean.Tables\n"
    files[OUT / "BaseCellData.lean"] = src

    # ---- face ijk -> base cell ---------------------------------------------
    fbc, l4 = table(base_cells_c, "faceIjkBaseCells", [n_faces, 3, 3, 3], [int, int])
    src = header(version, commit, [rel(base_cells_c)])
    src += doc("static const BaseCellRotation faceIjkBaseCells[NUM_ICOSA_FACES][3][3][3]",
               rel(base_cells_c), l4, "Indexed `[face][i][j][k]`.")
    faces = []
    for f, face in enumerate(fbc):
        planes = []
        for i, plane in enumerate(face):
            lines = ", ".join(
                "#[" + ", ".join(f"⟨{bc}, {r}⟩" for bc, r in row) + "]" for row in plane)
            planes.append((f"#[{lines}]", f"i = {i}"))
        faces.append((rows(planes, indent="    "), f"face {f}"))
    src += "def faceIjkBaseCells : Array (Array (Array (Array BaseCellRotation))) := " + rows(
        faces) + "\n\n"
    src += "end H3Lean.Tables\n"
    files[OUT / "FaceIjkBaseCells.lean"] = src

    # ---- face neighbors ----------------------------------------------------
    fn, l5 = table(faceijk_c, "faceNeighbors", [n_faces, 4], [int, [int, int, int], int])
    adj, l6 = table(faceijk_c, "adjacentFaceDir", [n_faces, n_faces], int)
    src = header(version, commit, [rel(faceijk_c)])
    src += doc("static const FaceOrientIJK faceNeighbors[NUM_ICOSA_FACES][4]", rel(faceijk_c), l5,
               "Indexed `[face][quadrant]`: 0 = central face, "
               f"{symbols['IJ']} = IJ, {symbols['KI']} = KI, {symbols['JK']} = JK.")
    items = []
    for f, quads in enumerate(fn):
        q = ", ".join(f"⟨{face}, {ijk(c)}, {r}⟩" for face, c, r in quads)
        items.append((f"#[{q}]", f"face {f}"))
    src += "def faceNeighbors : Array (Array FaceOrientIJK) := " + rows(items) + "\n\n"
    src += doc("static const int adjacentFaceDir[NUM_ICOSA_FACES][NUM_ICOSA_FACES]",
               rel(faceijk_c), l6,
               "Indexed `[origin][destination]`: quadrant of the destination face as seen "
               "from the origin (0 = same face), or `-1` if not adjacent.")
    src += "def adjacentFaceDir : Array (Array Int) := " + rows(
        [(int_row(r), f"face {i}") for i, r in enumerate(adj)]) + "\n\n"
    src += "end H3Lean.Tables\n"
    files[OUT / "FaceNeighbors.lean"] = src

    # ---- neighbor digit tables ---------------------------------------------
    src = header(version, commit, [rel(algos_c)])
    for name in ["NEW_DIGIT_II", "NEW_ADJUSTMENT_II", "NEW_DIGIT_III", "NEW_ADJUSTMENT_III"]:
        value, line = table(algos_c, name, [7, 7], int)
        lean_name = {"NEW_DIGIT_II": "newDigitII", "NEW_ADJUSTMENT_II": "newAdjustmentII",
                     "NEW_DIGIT_III": "newDigitIII",
                     "NEW_ADJUSTMENT_III": "newAdjustmentIII"}[name]
        src += doc(f"static const Direction {name}[7][7]", rel(algos_c), line,
                   "Indexed `[currentDigit][direction]`; digits use H3's `Direction` "
                   "numbering (0 = center, 1 = K, 2 = J, 3 = JK, 4 = I, 5 = IK, 6 = IJ).")
        src += f"def {lean_name} : Array (Array Int) := " + rows(
            [(int_row(r), f"digit {i}") for i, r in enumerate(value)]) + "\n\n"
    src += "end H3Lean.Tables\n"
    files[OUT / "NeighborDigits.lean"] = src

    # ---- provenance ----------------------------------------------------------
    files[OUT / "Source.lean"] = (
        "/- GENERATED FILE — do not edit by hand. See scripts/extract_tables.py. -/\n\n"
        "namespace H3Lean.Tables\n\n"
        "/-- The uber/h3 release the tables were extracted from. -/\n"
        f'def h3Version : String := "{version}"\n\n'
        "/-- The exact uber/h3 commit the tables were extracted from. -/\n"
        f'def h3Commit : String := "{commit}"\n\n'
        "end H3Lean.Tables\n"
    )
    return files


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true",
                        help="exit non-zero if generated files are out of date")
    args = parser.parse_args()

    files = generate()
    stale = []
    for path, content in files.items():
        data = content.encode("utf-8")
        if args.check:
            if not path.exists() or path.read_bytes() != data:
                stale.append(path)
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
            print(f"wrote {path.relative_to(ROOT).as_posix()}")
    if stale:
        for p in stale:
            print(f"stale: {p.relative_to(ROOT).as_posix()}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
