#!/usr/bin/env python3
"""Queue 46 (addendum 9): the runtime placement file is exported and up to date.

- data/worldmap/placement_a_runtime.json is byte-identical to a fresh build from data/heroes/source/
  (tools/make_placement_a_runtime.py --check);
- it sits outside every .gdignore folder (a .gdignore folder is left out of the export), while data/heroes/source/
  keeps its .gdignore;
- the game reads the runtime file, not the working sources;
- queue 56: faction_names names every owner in Korean (no id-shaped / ASCII name), and the generator refuses a source
  whose faction text carries no name.
"""

from __future__ import annotations

import importlib.util
import json
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
RUNTIME = ROOT / "data/worldmap/placement_a_runtime.json"
PLACEMENT_SCRIPT = ROOT / "scripts/worldmap/worldmap_placement_a.gd"


def _generator_refuses_nameless_faction() -> bool:
    spec = importlib.util.spec_from_file_location("make_placement_a_runtime", ROOT / "tools/make_placement_a_runtime.py")
    generator = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(generator)
    source = json.loads(generator.SOURCE.read_text(encoding="utf-8"))
    entry = next(city for city in source["cities"] if city.get("faction_id") == "goryeo")
    entry["faction"] = "goryeo"   # the id alone: what the screens used to show
    with tempfile.TemporaryDirectory() as folder:
        generator.SOURCE = Path(folder) / generator.SOURCE.name
        generator.SOURCE.write_text(json.dumps(source, ensure_ascii=False), encoding="utf-8")
        _text, errors = generator.build()
    return any("goryeo" in error and "faction text" in error for error in errors)


def main() -> int:
    result = subprocess.run([sys.executable, str(ROOT / "tools/make_placement_a_runtime.py"), "--check"], capture_output=True, text=True)
    assert result.returncode == 0, result.stderr.strip() or result.stdout.strip()
    folder = RUNTIME.parent
    while folder != ROOT.parent:
        assert not (folder / ".gdignore").exists(), f"runtime file under a .gdignore folder: {folder}"
        folder = folder.parent
    assert (ROOT / "data/heroes/source/.gdignore").exists(), "data/heroes/source/ must stay out of the export"
    script = PLACEMENT_SCRIPT.read_text(encoding="utf-8")
    assert '"res://data/worldmap/placement_a_runtime.json"' in script, "WorldMapPlacementA must read the runtime file"
    assert "res://data/heroes/source/" not in script, "WorldMapPlacementA must not read the working sources at run time"
    runtime = json.loads(RUNTIME.read_text(encoding="utf-8"))
    names = runtime.get("faction_names", {})
    owners = sorted({city["faction_id"] for city in runtime["cities"]})
    assert sorted(names) == owners, f"faction_names must name exactly the owners: {sorted(set(owners) ^ set(names))}"
    not_korean = [faction_id for faction_id, name in names.items() if not name or name.isascii()]
    assert not not_korean, f"faction_names: not a Korean display name: {not_korean}"
    assert _generator_refuses_nameless_faction(), "the generator must refuse a faction text without a display name"
    print(f"PLACEMENT A RUNTIME PASS: runtime file up to date, outside .gdignore, read by WorldMapPlacementA; {len(names)} faction names")
    return 0


if __name__ == "__main__":
    sys.exit(main())
