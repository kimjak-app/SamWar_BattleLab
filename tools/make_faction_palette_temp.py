#!/usr/bin/env python3
"""Queue 53: temporary colours for the factions of placement A that the map palette does not list.

The one colour table of the world map is worldmap3d/maps/eastasia/map_config.json territory.faction_palette
(read by the 3D map and, through worldmap_city_marker.gd OWNER_COLORS, by the 2D map). Placement A has 34 factions;
the palette had 13. This tool fills the missing ones with TEMPORARY colours and lists them in
territory.faction_palette_temporary, until the art side (록비서) proposes the real table and 김작 confirms it.

Rule (order 53 section 1.2): a colour fixed by the faction id (hue from a hash of the id), saturated and bright (never
grey - grey is the unclaimed cities' colour), and its hue at least 30 degrees away from every neighbouring faction's hue.
Neighbouring factions: the owners (placement A) of the 4 nearest cities of each of a faction's cities (markers.json km).
The 13 existing colours are never changed. Factions are filled in alphabetical order, each moving its hue in +7 degree
steps until the rule holds, so a rerun gives the same table.

    python tools/make_faction_palette_temp.py          # write map_config.json
    python tools/make_faction_palette_temp.py --check   # exit 1 when a placement faction has no colour
"""
import colorsys
import hashlib
import json
import math
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CONFIG = ROOT / "worldmap3d/maps/eastasia/map_config.json"
MARKERS = ROOT / "worldmap3d/maps/eastasia/markers.json"
PLACEMENT = ROOT / "data/worldmap/placement_a_runtime.json"
MIN_HUE_GAP = 30.0
HUE_STEP = 7.0
NEAREST = 4


def hue_of(hex_color: str) -> float:
    r, g, b = (int(hex_color[i:i + 2], 16) / 255.0 for i in (1, 3, 5))
    return colorsys.rgb_to_hsv(r, g, b)[0] * 360.0


def hue_gap(a: float, b: float) -> float:
    d = abs(a - b) % 360.0
    return min(d, 360.0 - d)


def neighbours() -> dict:
    placement = json.loads(PLACEMENT.read_text(encoding="utf-8"))
    owner = {c["city_id"]: c["faction_id"] for c in placement["cities"]}
    markers = json.loads(MARKERS.read_text(encoding="utf-8"))
    rows = markers["markers"] if isinstance(markers, dict) else markers
    if isinstance(rows, dict):
        rows = [dict(v, id=k) for k, v in rows.items()]
    at = {m["id"]: (float(m["x_km"]), float(m["z_km"])) for m in rows if m["id"] in owner}
    out = {f: set() for f in owner.values()}
    for city, here in at.items():
        near = sorted((c for c in at if c != city), key=lambda c: math.dist(here, at[c]))[:NEAREST]
        for other in near:
            if owner[other] != owner[city]:
                out[owner[city]].add(owner[other])
                out[owner[other]].add(owner[city])
    return out


def main() -> int:
    config = json.loads(CONFIG.read_text(encoding="utf-8"))
    territory = config["territory"]
    palette = territory["faction_palette"]
    temporary = list(territory.get("faction_palette_temporary", []))
    near = neighbours()
    missing = sorted(f for f in near if f not in palette)
    if "--check" in sys.argv:
        print("factions %d, palette %d, temporary %d, missing %s" % (len(near), len(palette), len(temporary), missing))
        return 1 if missing else 0
    for faction in missing:
        digest = hashlib.sha1(faction.encode("utf-8")).digest()
        hue = (int.from_bytes(digest[:2], "big") % 360) * 1.0
        saturation = 0.62 + (digest[2] % 20) / 100.0   # 0.62 .. 0.81
        value = 0.78 + (digest[3] % 14) / 100.0        # 0.78 .. 0.91
        for _ in range(60):
            if all(hue_gap(hue, hue_of(palette[n])) >= MIN_HUE_GAP + 2.0 for n in near[faction] if n in palette):   # +2: the hex rounding
                break
            hue = (hue + HUE_STEP) % 360.0
        r, g, b = colorsys.hsv_to_rgb(hue / 360.0, saturation, value)
        palette[faction] = "#%02X%02X%02X" % (round(r * 255), round(g * 255), round(b * 255))
        temporary.append(faction)
    territory["faction_palette_temporary"] = sorted(set(temporary))
    territory["_palette_temporary_note"] = ("queue 53: the factions in faction_palette_temporary carry TEMPORARY colours made by "
                                            "tools/make_faction_palette_temp.py (hue from the faction id, >= 30 degrees from neighbours); "
                                            "to be replaced by the art side's table once 김작 confirms it")
    text = json.dumps(config, ensure_ascii=False, indent=1)
    CONFIG.write_text(text, encoding="utf-8", newline="\n")   # the file has no final newline
    worst = min((hue_gap(hue_of(palette[f]), hue_of(palette[n])), f, n) for f in near for n in near[f] if f in palette and n in palette)
    print("filled %d factions %s; palette %d; smallest hue gap between neighbours %.1f (%s / %s)" % (len(missing), missing, len(palette), worst[0], worst[1], worst[2]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
