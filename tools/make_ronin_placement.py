"""Queue 66: where each 재야 (ronin) officer waits. Writes data/worldmap/ronin_placement.json.

    python -X utf8 tools/make_ronin_placement.py           # write
    python -X utf8 tools/make_ronin_placement.py --check   # fail if the committed file differs

Rule (임시, data/worldmap/officer_actions_tuning.json "ronin"):
  1. the roster faction owns a city now -> that faction's base city (its first city in placement A)
  2. otherwise -> the unclaimed cities of the same region group, in name order, one after another
The officers: data/heroes/source/roster_ronin_66_20261208.json (48) and the three who left their garrison in
queue 60 (EXTRA). Nothing here is hand-placed.
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TUNING = ROOT / "data/worldmap/officer_actions_tuning.json"
ROSTER = ROOT / "data/heroes/source/roster_ronin_66_20261208.json"
RUNTIME = ROOT / "data/worldmap/placement_a_runtime.json"
MAIN = ROOT / "scripts/worldmap/worldmap_main.gd"
OUT = ROOT / "data/worldmap/ronin_placement.json"
# hero_id, name, roster faction: registered before queue 66, out of their garrison since queue 60
EXTRA = [("g255_200", "완안은술가", "금"), ("g255_238", "임득경", "서하"), ("kim_in_mun", "김인문", "신라")]
CITY_ROW = re.compile(r'^\t"([a-z_0-9]+)": \{"id": "\1", "name": "([^"]+)", "owner": "[^"]*", "nation": "[^"]*", "region": "([^"]+)"', re.M)


def build() -> str:
    rule = json.loads(TUNING.read_text(encoding="utf-8"))["ronin"]
    group_of_city_region = {region: group for group, regions in rule["region_groups"].items() for region in regions}
    runtime = json.loads(RUNTIME.read_text(encoding="utf-8"))
    faction_id_by_name = {name: faction_id for faction_id, name in runtime["faction_names"].items()}
    base_city: dict[str, dict] = {}
    for city in runtime["cities"]:
        base_city.setdefault(city["faction_id"], city)
    cities = {city_id: (name, region) for city_id, name, region in CITY_ROW.findall(MAIN.read_text(encoding="utf-8"))}
    owned = {city["city_id"] for city in runtime["cities"]}
    for city_id, (_name, region) in cities.items():
        assert region in group_of_city_region, f"city region without a group: {city_id} {region}"
    unclaimed: dict[str, list[tuple[str, str]]] = {group: [] for group in rule["region_groups"]}
    for city_id, (name, region) in cities.items():
        if city_id not in owned:
            unclaimed[group_of_city_region[region]].append((name, city_id))
    for group in unclaimed:
        unclaimed[group].sort()
    officers = [(h["hero_id"], h["name"], h["faction"], rule["roster_region_group"][h["region"]]) for h in json.loads(ROSTER.read_text(encoding="utf-8"))["heroes"]]
    for hero_id, name, faction in EXTRA:
        assert faction in faction_id_by_name, f"{name}: {faction} owns no city"
        officers.append((hero_id, name, faction, group_of_city_region[cities[base_city[faction_id_by_name[faction]]["city_id"]][1]]))
    turn = {group: 0 for group in unclaimed}
    rows = []
    for hero_id, name, faction, group in officers:
        faction_id = faction_id_by_name.get(faction, "")
        if faction_id:
            city = base_city[faction_id]
            rows.append({"hero_id": hero_id, "name": name, "roster_faction": faction, "group": group, "rule": 1, "city_id": city["city_id"], "city_name": city["name"]})
            continue
        assert unclaimed[group], f"{name}: no unclaimed city in {group}"
        city_name, city_id = unclaimed[group][turn[group] % len(unclaimed[group])]
        turn[group] += 1
        rows.append({"hero_id": hero_id, "name": name, "roster_faction": faction, "group": group, "rule": 2, "city_id": city_id, "city_name": city_name})
    assert len({row["hero_id"] for row in rows}) == len(rows)
    doc = {
        "_note": "임시 규칙 — 아크니멀스 뒤 김작 점검. tools/make_ronin_placement.py 가 만든 파일이다(손으로 고치지 않는다).",
        "schema": "eastwar_ronin_placement_v1",
        "count": len(rows),
        "ronin": rows,
        # Queue 68: every city's region group (등용 needs the city's group = the officer's group)
        "city_groups": {city_id: group_of_city_region[region] for city_id, (_name, region) in sorted(cities.items())},
    }
    return json.dumps(doc, ensure_ascii=False, indent="\t") + "\n"


def main() -> int:
    text = build()
    if "--check" in sys.argv:
        if not OUT.is_file() or OUT.read_text(encoding="utf-8") != text:
            print(f"RONIN PLACEMENT FAILED: {OUT.relative_to(ROOT)} differs from the build; run tools/make_ronin_placement.py", file=sys.stderr)
            return 1
        print(f"RONIN PLACEMENT PASS: {OUT.relative_to(ROOT)} is byte-identical to the build")
        return 0
    OUT.write_text(text, encoding="utf-8", newline="\n")
    print(f"RONIN PLACEMENT WRITTEN: {OUT.relative_to(ROOT)} ({json.loads(text)['count']} officers)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
