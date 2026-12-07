#!/usr/bin/env python3
from __future__ import annotations

import json
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PROFILE_PATH = ROOT / "data/heroes/generated/hero_battle_profiles.json"
BASE_STATS_PATH = ROOT / "data/heroes/generated/hero_base_stats.json"
UNIT_RULE_PATH = ROOT / "data/heroes/generated/unit_type_rules.json"

ALLOWED_UNITS = {"infantry", "cavalry", "archer", "gunner", "mounted_archer"}
# 39-hero distribution (5f4e943) plus the five Imjin War heroes (315c31b: three infantry, two cavalry).
EXPECTED_DISTRIBUTION = {"infantry": 14, "cavalry": 12, "archer": 11, "gunner": 4, "mounted_archer": 3}
# Queue 45: the 119 roster heroes appended after the 44 (Drive 68 / 74): 58 infantry, 37 cavalry, 18 archers, 6 mounted
# archers. The 44 above stay locked on the first 44 profiles; the appended ones are checked on their own.
REGISTERED_44 = 44
# Queue 55: + the 16 lords (15 new + 서희): 5 infantry, 7 cavalry, 4 archers -> 63 / 44 / 22 / 0 / 6.
# Queue 57: + 다테 마사무네 (cavalry) -> 63 / 45 / 22 / 0 / 6.
# Queue 58: + 62 (33 unique: 10 infantry, 10 cavalry, 8 archers, 5 mounted archers; 29 general: 14 infantry,
# 5 cavalry, 3 archers, 1 gunner, 6 mounted archers) -> 87 / 60 / 33 / 1 / 17. Queue 59: + 양만춘 (infantry) -> 88. Queue 60: + 3 cavalry, 1 archer, 1 gunner.
# Queue 66: + 48 ronin (16 infantry, 12 cavalry, 17 archers, 1 gunner, 2 mounted archers) -> 104 / 75 / 51 / 3 / 19.
EXPECTED_APPENDED_DISTRIBUTION = {"infantry": 104, "cavalry": 75, "archer": 51, "gunner": 3, "mounted_archer": 19}
EXPECTED_FINAL = {
    "kim_chun_chu": "infantry",
    "uija_wang": "infantry",
    "toyotomi_hideyoshi": "infantry",
    "konishi_yukinaga": "gunner",
    "honda_masanobu": "gunner",
}


def load_json(path: Path) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def main() -> None:
    profiles = load_json(PROFILE_PATH).get("profiles", [])
    rules = load_json(UNIT_RULE_PATH).get("unit_types", [])
    by_hero = {str(row.get("hero_id", "")): str(row.get("unit_type", "")) for row in profiles}
    rule_ids = {str(row.get("unit_type", "")) for row in rules}
    distribution = Counter(str(row.get("unit_type", "")) for row in profiles[:REGISTERED_44])
    appended = Counter(str(row.get("unit_type", "")) for row in profiles[REGISTERED_44:])

    hero_count = len(load_json(BASE_STATS_PATH).get("heroes", []))
    assert len(profiles) == hero_count, f"profile count={len(profiles)} heroes={hero_count}"
    assert rule_ids == ALLOWED_UNITS, f"unit rules={sorted(rule_ids)}"
    assert "support" not in by_hero.values(), "support remains in hero profiles"
    assert dict(distribution) == EXPECTED_DISTRIBUTION, f"distribution={dict(distribution)}"
    assert dict(appended) == EXPECTED_APPENDED_DISTRIBUTION, f"appended distribution={dict(appended)}"
    for hero_id, expected_unit in EXPECTED_FINAL.items():
        actual = by_hero.get(hero_id)
        assert actual == expected_unit, f"{hero_id}: {actual} != {expected_unit}"

    print(f"FIVE UNIT ASSIGNMENT PASS: {len(profiles)} profiles - first 44 14/12/11/4/3, appended {len(profiles) - REGISTERED_44} 104/75/51/3/19; final infantry corrections locked; support role-only")


if __name__ == "__main__":
    main()
