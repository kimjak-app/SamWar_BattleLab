#!/usr/bin/env python3
"""Validate generated hero design JSON against the protected legacy registry."""

from __future__ import annotations

import argparse
import json
import re
import sys
from collections import Counter
from pathlib import Path

# Queue 45: 163 = the 44 registered heroes + the 119 roster heroes (Drive 68 / 74). This validator still expected the
# 39-hero values from before the five Imjin War heroes (it failed on main 6b6bc2f); the totals below are the 44's
# (14/12/11/4/3 units, momentum 1/9/23/11) plus the 119's (58/37/18/0/6 units, momentum 1/32/79/7).
# Queue 55: + the 16 lords (5 infantry, 7 cavalry, 4 archers; momentum 2: 1, 3: 10, 4: 5) = 179.
# Queue 57: + 다테 마사무네 (cavalry, momentum 3) = 180.
# Queue 58: + 62 = 242. 33 unique officers (10 infantry, 10 cavalry, 8 archers, 5 mounted archers; momentum 2: 14,
# 3: 18, 4: 1) and 29 GENERAL officers (g255_NNN: 14 infantry, 5 cavalry, 3 archers, 1 gunner, 6 mounted archers).
# A general officer has no unique skill and no battle role (김작 11-11; 클코치 241 답 12-07): empty unique_skill_id /
# primary_role / secondary_role in its profile and no skill record. Every other hero must still have both.
EXPECTED_HERO_COUNT = 296   # queue 59: + 양만춘 (infantry, momentum 3); queue 60: + 5 (1 archer, 3 cavalry, 1 gunner; momentum 3: 4, 4: 1); queue 66: + 48 ronin (16 infantry, 12 cavalry, 17 archers, 1 gunner, 2 mounted archers; momentum 2: 22, 3: 25, 4: 1).
EXPECTED_GENERAL_COUNT = 29
GENERAL_ID_RE = re.compile(r"^g255_\d{3}$")
EXPECTED_UNIT_TYPE_COUNT = 5
EXPECTED_UNIT_DISTRIBUTION = {
    "infantry": 118,
    "cavalry": 87,
    "archer": 62,
    "gunner": 7,
    "mounted_archer": 22,
}
EXPECTED_MOMENTUM_DISTRIBUTION = {1: 2, 2: 78, 3: 161, 4: 26}
HERO_ENTRY_RE = re.compile(r'^\s*"([a-z0-9_]+)"\s*:\s*\{', re.MULTILINE)


def load_json(path: Path) -> dict:
    with path.open("r", encoding="utf-8") as handle:
        value = json.load(handle)
    if not isinstance(value, dict):
        raise ValueError(f"{path}: root must be an object")
    return value


def fail(errors: list[str], message: str) -> None:
    errors.append(message)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--registry", type=Path, default=Path("scripts/worldmap/hero_definition_registry.gd"))
    parser.add_argument("--data-dir", type=Path, default=Path("data/heroes/generated"))
    args = parser.parse_args()

    errors: list[str] = []
    registry_text = args.registry.read_text(encoding="utf-8")
    legacy_ids = HERO_ENTRY_RE.findall(registry_text)

    base = load_json(args.data_dir / "hero_base_stats.json")
    profiles = load_json(args.data_dir / "hero_battle_profiles.json")
    skills = load_json(args.data_dir / "hero_unique_skills.json")
    unit_types = load_json(args.data_dir / "unit_type_rules.json")
    roles = load_json(args.data_dir / "battle_role_rules.json")

    base_rows = base.get("heroes", [])
    profile_rows = profiles.get("profiles", [])
    skill_rows = skills.get("skills", [])
    unit_rows = unit_types.get("unit_types", [])
    role_rows = roles.get("roles", [])

    for label, rows, expected in (
        ("legacy registry", legacy_ids, EXPECTED_HERO_COUNT),
        ("base stats", base_rows, EXPECTED_HERO_COUNT),
        ("battle profiles", profile_rows, EXPECTED_HERO_COUNT),
        ("unique skills", skill_rows, EXPECTED_HERO_COUNT - EXPECTED_GENERAL_COUNT),
        ("unit types", unit_rows, EXPECTED_UNIT_TYPE_COUNT),
        ("battle roles", role_rows, 8),
    ):
        if len(rows) != expected:
            fail(errors, f"{label}: expected {expected}, found {len(rows)}")

    base_ids = [str(row.get("hero_id", "")) for row in base_rows]
    profile_ids = [str(row.get("hero_id", "")) for row in profile_rows]
    skill_hero_ids = [str(row.get("hero_id", "")) for row in skill_rows]

    if legacy_ids != base_ids:
        fail(errors, "legacy registry and base JSON hero ID order differ")
    if base_ids != profile_ids:
        fail(errors, "base JSON and profile JSON hero ID order differ")
    general_ids = [hero_id for hero_id in base_ids if GENERAL_ID_RE.match(hero_id)]
    if len(general_ids) != EXPECTED_GENERAL_COUNT:
        fail(errors, f"general officers: expected {EXPECTED_GENERAL_COUNT}, found {len(general_ids)}")
    if [hero_id for hero_id in base_ids if hero_id not in general_ids] != skill_hero_ids:
        fail(errors, "base JSON (without the general officers) and skill JSON hero ID order differ")

    allowed_units = set(EXPECTED_UNIT_DISTRIBUTION)
    allowed_roles = {"assault", "vanguard", "defender", "commander", "mobile", "ranged", "tactician", "support"}
    unit_distribution: Counter[str] = Counter()

    for row in profile_rows:
        hero_id = str(row.get("hero_id", ""))
        expected_skill_id = f"{hero_id}_unique"
        unit_type = str(row.get("unit_type", ""))
        primary_role = str(row.get("primary_role", ""))
        secondary_role = str(row.get("secondary_role", ""))

        if unit_type not in allowed_units:
            fail(errors, f"{hero_id}: unsupported unit_type {unit_type}")
        if unit_type == "support":
            fail(errors, f"{hero_id}: support is a role, never a unit_type")
        if hero_id in general_ids:
            if (row.get("unique_skill_id"), primary_role, secondary_role) != ("", "", ""):
                fail(errors, f"{hero_id}: a general officer has no unique skill and no battle role")
        else:
            if row.get("unique_skill_id") != expected_skill_id:
                fail(errors, f"{hero_id}: profile skill ID must be {expected_skill_id}")
            if primary_role not in allowed_roles or secondary_role not in allowed_roles:
                fail(errors, f"{hero_id}: unsupported role pair {primary_role}/{secondary_role}")
        unit_distribution[unit_type] += 1

    if dict(unit_distribution) != EXPECTED_UNIT_DISTRIBUTION:
        fail(errors, f"unit distribution mismatch: expected {EXPECTED_UNIT_DISTRIBUTION}, found {dict(unit_distribution)}")

    skill_ids: set[str] = set()
    momentum_distribution: Counter[int] = Counter()
    for row in skill_rows:
        hero_id = str(row.get("hero_id", ""))
        skill_id = str(row.get("skill_id", ""))
        expected_skill_id = f"{hero_id}_unique"
        momentum_cost = row.get("momentum_cost")

        if skill_id != expected_skill_id:
            fail(errors, f"{hero_id}: skill ID must be {expected_skill_id}")
        if skill_id in skill_ids:
            fail(errors, f"duplicate skill ID: {skill_id}")
        skill_ids.add(skill_id)

        if not isinstance(momentum_cost, int) or isinstance(momentum_cost, bool) or not 1 <= momentum_cost <= 4:
            fail(errors, f"{hero_id}: momentum_cost must be integer 1..4, found {momentum_cost!r}")
        else:
            momentum_distribution[momentum_cost] += 1

        if row.get("action_cost") != 1:
            fail(errors, f"{hero_id}: action_cost must remain 1")
        if row.get("hp_condition") is not None:
            fail(errors, f"{hero_id}: hp_condition must remain null")

    for hero_id in profile_ids:
        if hero_id in general_ids:
            if f"{hero_id}_unique" in skill_ids:
                fail(errors, f"{hero_id}: a general officer must not have a unique skill")
        elif f"{hero_id}_unique" not in skill_ids:
            fail(errors, f"{hero_id}: missing linked unique skill")

    if dict(momentum_distribution) != EXPECTED_MOMENTUM_DISTRIBUTION:
        fail(errors, f"momentum distribution mismatch: expected {EXPECTED_MOMENTUM_DISTRIBUTION}, found {dict(momentum_distribution)}")

    if errors:
        for error in errors:
            print(f"ERROR: {error}", file=sys.stderr)
        return 1

    units = EXPECTED_UNIT_DISTRIBUTION
    print(f"PARITY PASS: {EXPECTED_HERO_COUNT} heroes; unit distribution {units['infantry']}/{units['cavalry']}/{units['archer']}/{units['gunner']}/{units['mounted_archer']}; support role-only contract; momentum costs 1..4")
    print("MOMENTUM DISTRIBUTION PASS: " + ", ".join(f"{k}={v}" for k, v in sorted(EXPECTED_MOMENTUM_DISTRIBUTION.items())))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
