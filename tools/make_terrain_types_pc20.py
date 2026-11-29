#!/usr/bin/env python3
"""Queue 49: build assets/battle3d/terrain_types_pc20.json (the PC 20x20 board) from terrain_types.json.

    python tools/make_terrain_types_pc20.py          # write the file
    python tools/make_terrain_types_pc20.py --check  # exit 1 unless the committed file is byte-identical

terrain_types.json (the 18x10 board's data) is read and never written. The pc20 file is that grid with 시안 B
(Drive 128, order 49 sections 2 / 8) laid on it:
  - fords: row 0 at column 9, row 16 at columns 8-9 (the river cells of those rows)
  - castle 3x3 at columns 3-5, rows 3-5: 7 castle_wall, castle_gate at (5, 4) (east side), castle_keep at (4, 4)
  - the forest north of the castle (columns 4-6, rows 1-2) stays
plus what only the pc20 board needs: the castle marker's anchor and size, the cells the castle can hide, the start
cells (ally south-east, enemy north-west - candidates of the 시안, not final) and the paddy cells (display only).
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "assets/battle3d/terrain_types.json"
OUTPUT = ROOT / "assets/battle3d/terrain_types_pc20.json"
FORDS = [(9, 0), (8, 16), (9, 16)]
CASTLE_COLUMNS = (3, 4, 5)
CASTLE_ROWS = (3, 4, 5)
GATE = (5, 4)
KEEP = (4, 4)


def build() -> str:
    data = json.loads(SOURCE.read_text(encoding="utf-8"))
    cells = data["cells"]
    changes = []

    def put(x: int, y: int, kind: str, must_be: tuple[str, ...]) -> None:
        assert cells[y][x] in must_be, (x, y, cells[y][x], must_be)
        changes.append({"cell": [x, y], "from": cells[y][x], "to": kind})
        cells[y][x] = kind

    for x, y in FORDS:
        put(x, y, "ford", ("river",))
    for y in CASTLE_ROWS:
        for x in CASTLE_COLUMNS:
            kind = "castle_gate" if (x, y) == GATE else "castle_keep" if (x, y) == KEEP else "castle_wall"
            put(x, y, kind, ("plain", "hill"))
    data["profile"] = "pc20"
    data["source"] = "terrain_types.json + 시안 B (Drive 128), order 49 sections 2 and 8"
    data["changed_cells"] = changes
    data["castle"] = {
        "columns": [CASTLE_COLUMNS[0], CASTLE_COLUMNS[-1]],
        "rows": [CASTLE_ROWS[0], CASTLE_ROWS[-1]],
        "gate": list(GATE),
        "gate_side": "east",
        "keep": list(KEEP),
        # where a castle picture stands: the middle of the 3x3's south edge (world metres), its width
        "anchor_m": [(CASTLE_COLUMNS[0] + 1.5) * 3.0, (CASTLE_ROWS[-1] + 1) * 3.0],
        "size_m": 9.0,
        "marker_height_m": 3.0,
        "occlusion_cells": [[x, y] for y in (1, 2) for x in CASTLE_COLUMNS],
        "occlusion_alpha": 0.35,
    }
    data["start_cells"] = {
        "note": "candidates of 시안 B (Drive 128), not final: main units first, then the two reinforcements",
        "ally": [[16, 19], [17, 19], [18, 19], [15, 18], [17, 18]],
        "enemy": [[0, 0], [1, 0], [2, 0], [0, 1], [1, 1]],
    }
    data["paddy_cells"] = {
        "note": "display only (plain for movement), read from the 시안 picture; not drawn in stage 1",
        "cells": [[x, y] for y in (18, 19) for x in range(0, 8)] + [[0, 17], [1, 17], [5, 17], [7, 17]],
    }
    for x, y in data["start_cells"]["ally"] + data["start_cells"]["enemy"]:
        assert cells[y][x] in ("plain", "hill"), (x, y, cells[y][x])
    return json.dumps(data, ensure_ascii=False, indent=2)


def main() -> int:
    text = build()
    if "--check" in sys.argv:
        same = OUTPUT.exists() and OUTPUT.read_text(encoding="utf-8") == text
        print("TERRAIN PC20 %s: %s" % ("PASS" if same else "FAIL", OUTPUT.relative_to(ROOT)))
        return 0 if same else 1
    OUTPUT.write_text(text, encoding="utf-8", newline="\n")
    print("TERRAIN PC20 WRITTEN: %s" % OUTPUT.relative_to(ROOT))
    return 0


if __name__ == "__main__":
    sys.exit(main())
