class_name WorldMapEmptyCityMilitia
extends RefCounted

## Queue 73 (rules only): an unclaimed city ("빈 성") is held by a leaderless militia (의병).
##   troops at full strength   empty_city.militia_troops   (임시 80)
##   after a lost attack the militia keeps what the battle left and grows back by
##   empty_city.militia_regen (임시 20) at every turn end, up to full strength.
##   A city that is no longer unclaimed has no militia.
## Numbers: data/worldmap/officer_actions_tuning.json "empty_city" (임시).
##
## This file only fixes the numbers and the arithmetic. Opening the sortie, the battle against a leaderless side and the
## owner change all sit in guarded files (worldmap_main.gd, the byte-frozen battle result / settlement / transaction
## services) and wait for approval - see agent/reports/REPORT_EMPTY_CITY_73_20261208.md.


static func rule(key: String, fallback: float) -> float:
	return float(WorldMapOfficerDispatch.tuning_number("empty_city", key, fallback))


static func full_troops() -> int:
	return maxi(0, int(round(rule("militia_troops", 80.0))))


static func regen_per_turn() -> int:
	return maxi(0, int(round(rule("militia_regen", 20.0))))


## Only a city without an owner is a militia city.
static func has_militia(owner_id: Variant) -> bool:
	return WorldMapUnclaimedCityRules.is_unclaimed_owner(owner_id)


## The militia a city starts with (0 for an owned city).
static func starting_troops(owner_id: Variant) -> int:
	return full_troops() if has_militia(owner_id) else 0


## Troops after one turn end. Never above full strength, never lowers a larger value, 0 for an owned city.
static func troops_after_turn(owner_id: Variant, current_troops: int) -> int:
	if not has_militia(owner_id):
		return 0
	var current := maxi(0, current_troops)
	return current if current >= full_troops() else mini(full_troops(), current + regen_per_turn())


## Turn ends needed to be back at full strength.
static func turns_to_full(current_troops: int) -> int:
	var missing := full_troops() - maxi(0, current_troops)
	if missing <= 0:
		return 0
	return 0 if regen_per_turn() <= 0 else int(ceil(float(missing) / float(regen_per_turn())))
