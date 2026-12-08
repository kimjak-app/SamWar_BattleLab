class_name WorldMapEmptyCityMilitia
extends RefCounted

## Queue 73 (rules only): an unclaimed city ("빈 성") is held by a leaderless militia (의병).
##   troops at full strength   empty_city.militia_troops   (임시 100)
##   after a lost attack the militia keeps what the battle left and grows back by
##   empty_city.militia_regen (임시 20) at every turn end, up to full strength.
##   A city that is no longer unclaimed has no militia.
## Numbers: data/worldmap/officer_actions_tuning.json "empty_city" (임시).
##
## Queue 73b (김작 12-08 11:52 승인): the sortie against an empty city is open. The militia fights under one
## "의병장" - a battle-only officer (LEADER_ID). He is not a hero of the world: no seed entry, no runtime state, not in
## any city roster, so he can not be recruited, captured or counted, and he is gone when the city is taken.
## The militia troops live in the empty city's own "troops" value (seeded once, kept after a lost attack, grown back at
## turn end), so the battle context, the settlement and the save use them like any garrison.


static func rule(key: String, fallback: float) -> float:
	return float(WorldMapOfficerDispatch.tuning_number("empty_city", key, fallback))


const LEADER_ID := "militia_leader"
const LEADER_NAME := "의병장"
const LEADER_UNIT_TYPE := "infantry"
const SEEDED_KEY := "militia_seeded"


static func full_troops() -> int:
	return maxi(0, int(round(rule("militia_troops", 100.0))))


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


# ---- queue 73b: the leader and the city values ----

static func is_leader(hero_id: Variant) -> bool:
	return str(hero_id) == LEADER_ID


## 의병장 stats (임시, low): empty_city.leader_leadership / _martial / _intelligence / _politics.
static func leader_stats() -> Dictionary:
	return {
		"leadership": clampi(int(round(rule("leader_leadership", 35.0))), 1, 100),
		"martial": clampi(int(round(rule("leader_martial", 40.0))), 1, 100),
		"intelligence": clampi(int(round(rule("leader_intelligence", 20.0))), 1, 100),
		"politics": clampi(int(round(rule("leader_politics", 20.0))), 1, 100),
	}


## The identity the battle context reads for the leader. Empty for any other id.
static func leader_entry(city_id: String = "") -> Dictionary:
	if not HeroDesignDataRegistry.is_battle_only_officer(LEADER_ID):
		HeroDesignDataRegistry.register_battle_only_officer(LEADER_ID, LEADER_NAME, leader_stats(), LEADER_UNIT_TYPE)
	return {
		"id": LEADER_ID, "hero_id": LEADER_ID, "display_name": LEADER_NAME, "name": LEADER_NAME, "role": "의병",
		"web_role": "melee", "faction_id": "", "force_id": "", "side": "", "nation": "", "command_rank": "officer",
		"city_id": city_id, "location_city_id": city_id, "current_city_id": city_id,
		"troops": full_troops(), "max_troops": full_troops(), "max_hp": full_troops(), "attack": 10, "defense": 10,
		"militia_leader": true,
	}


static func _owner_of(main: Node, city_id: String) -> String:
	return str(main.call("_get_city_owner_id_for_battle_context", city_id))


static func _troops_of(main: Node, city_id: String) -> int:
	return maxi(0, int(main.call("_get_city_troops_for_battle_context", city_id)))


## True for an empty city that still has militia to fight with.
static func is_militia_city(main: Node, city_id: String) -> bool:
	if main == null or city_id.is_empty() or not bool(main.call("_has_city_for_battle_context", city_id)):
		return false
	return has_militia(_owner_of(main, city_id))


## Battle roster of a city: the leader alone for an empty city, the city's own heroes otherwise.
static func battle_roster(main: Node, city_id: String, stationed_hero_ids: Array) -> Array:
	return [LEADER_ID] if is_militia_city(main, city_id) else stationed_hero_ids


## Battle-context hero entry: the leader's for LEADER_ID, the world's own entry otherwise.
static func battle_hero_entry(hero_id: String, world_entry: Dictionary) -> Dictionary:
	return leader_entry() if is_leader(hero_id) else world_entry


## The militia's own stores (임시): empty_city.militia_food rice and militia_salt salt. A battle eats 1 food per 100
## troops per battle turn (30 turns at most); with no food 10 % of the militia would desert at the first step.
static func supply_floor() -> Dictionary:
	return {"rice": maxi(0, int(round(rule("militia_food", 60.0)))), "salt": maxi(0, int(round(rule("militia_salt", 6.0))))}


## Fills an empty city's rice and salt up to the militia's stores. Never lowers a larger stock.
static func top_up_supply(main: Node, city_id: String) -> void:
	var delta := {}
	var floor_values := supply_floor()
	for resource_id in floor_values.keys():
		var missing := int(floor_values[resource_id]) - int(main.call("_get_city_supply_resource_amount", city_id, str(resource_id)))
		if missing > 0:
			delta[resource_id] = missing
	if not delta.is_empty():
		main.call("_apply_resource_delta_to_city_stock_mvp", city_id, delta)


## Gives every empty city that was never seeded its full militia. A city that already holds troops keeps them.
## Returns the seeded city ids.
static func seed_cities(main: Node) -> Array[String]:
	var seeded: Array[String] = []
	if main == null:
		return seeded
	var hud: Dictionary = main.get("CITY_HUD_DATA")
	for city_id_variant in hud.keys():
		var city_id := str(city_id_variant)
		if not is_militia_city(main, city_id):
			continue
		top_up_supply(main, city_id)
		var city: Dictionary = main.call("_get_city_hud_entry", city_id)
		if bool(city.get(SEEDED_KEY, false)) or int(city.get("troops", 0)) > 0:
			continue
		var state: Dictionary = main.call("_get_mutable_city_runtime_state", city_id)
		state["troops"] = full_troops()
		state[SEEDED_KEY] = true
		seeded.append(city_id)
	return seeded


## Turn end: every empty city's militia grows back towards full strength and refills its stores. Returns [{city_id, before, after}] of the
## cities that changed.
static func apply_turn_end(main: Node) -> Array:
	var changes: Array = []
	if main == null:
		return changes
	var hud: Dictionary = main.get("CITY_HUD_DATA")
	for city_id_variant in hud.keys():
		var city_id := str(city_id_variant)
		if not is_militia_city(main, city_id):
			continue
		top_up_supply(main, city_id)
		var before := _troops_of(main, city_id)
		var after := troops_after_turn("", before)
		if after == before:
			continue
		var state: Dictionary = main.call("_get_mutable_city_runtime_state", city_id)
		state["troops"] = after
		state[SEEDED_KEY] = true
		changes.append({"city_id": city_id, "before": before, "after": after})
	return changes
