#!/usr/bin/env python3
"""Queue 62: OKLab x100 distances between the faction colours of the map palette.

  python -X utf8 tools/faction_color_distance.py

Prints, as markdown tables for the report: the closest pairs over all 47 colours, the closest pairs that contain one of
the 34 colours confirmed in queue 62, and the closest neighbour pairs of placement A. Neighbours (the rule of Drive 310):
for every owned city its 4 nearest owned cities (markers.json km) and the cities it is linked to by a road or sea route;
pairs of the same faction and unclaimed cities are left out. Read-only.
"""
import itertools
import json
import math
import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
FIRST_13 = ["goguryeo", "player", "baekje_faction", "silla", "tokugawa", "oda", "toyotomi", "kyushu_faction", "wei", "chu",
            "wu", "shu", "mongol_faction"]


def load(path):
    return json.loads((ROOT / path).read_text(encoding="utf-8"))


def oklab(hex_color):
    def linear(c):
        c /= 255.0
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    r, g, b = (linear(int(hex_color[i:i + 2], 16)) for i in (1, 3, 5))
    l = 0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b
    m = 0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b
    s = 0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b
    l, m, s = (v ** (1.0 / 3.0) for v in (l, m, s))
    return (0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
            1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
            0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s)


def distance(a, b):
    return 100.0 * math.dist(oklab(a), oklab(b))


def neighbour_pairs():
    markers = load("worldmap3d/maps/eastasia/markers.json")["markers"]
    rules = load("worldmap3d/maps/eastasia/rule_data_eastasia.json")
    owner = {c["city_id"]: c["faction_id"] for c in load("data/worldmap/placement_a_runtime.json")["cities"]
             if c.get("faction_id") and c["city_id"] in markers}
    at = {c: (markers[c]["x_km"], markers[c]["z_km"]) for c in owner}
    pairs = set()
    for city in owner:
        near = sorted((c for c in owner if c != city), key=lambda c: math.dist(at[c], at[city]))[:4]
        linked = [b if a == city else a for a, b in rules["roads"] + rules.get("sea_routes", []) if city in (a, b)]
        for other in near + [c for c in linked if c in owner]:
            if owner[other] != owner[city]:
                pairs.add(tuple(sorted((owner[city], owner[other]))))
    return sorted(pairs)


def table(title, rows, limit=8):
    print("\n%s (%d쌍, 낮은 순 %d개)\n" % (title, len(rows), min(limit, len(rows))))
    print("| 세력 A | 세력 B | 거리 |\n|---|---|---|")
    for value, a, b in sorted(rows)[:limit]:
        print("| %s | %s | %.2f |" % (a, b, value))


def main():
    palette = load("worldmap3d/maps/eastasia/map_config.json")["territory"]["faction_palette"]
    every = [(distance(palette[a], palette[b]), a, b) for a, b in itertools.combinations(sorted(palette), 2)]
    changed = [row for row in every if row[1] not in FIRST_13 or row[2] not in FIRST_13]
    fixed = [row for row in every if row[1] in FIRST_13 and row[2] in FIRST_13]
    near = [(distance(palette[a], palette[b]), a, b) for a, b in neighbour_pairs()]
    print("colours %d, distinct %d" % (len(palette), len({v.upper() for v in palette.values()})))
    table("47색 전체", every)
    table("새 34색이 들어간 쌍", changed)
    table("고정 13색끼리", fixed, 4)
    table("기본 배치 이웃", near)
    print("\nmin all %.2f, min with a confirmed colour %.2f, min neighbours %.2f, all pairs under 8: %s"
          % (min(every)[0], min(changed)[0], min(near)[0], ["%s-%s %.2f" % (a, b, v) for v, a, b in sorted(every) if v < 8.0]))


if __name__ == "__main__":
    main()
