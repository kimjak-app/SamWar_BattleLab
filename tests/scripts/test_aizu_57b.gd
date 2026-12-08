extends SceneTree

# Queue 57b [AIZU_57B]: 아이즈 is 다테's second city again (Drive 242), 센다이 holds 5.
# Real WorldMap.tscn, new game as 조선 ("player") - the F6 path. The numbers below are typed from order 57b and from
# Drive 104 section 5 (소성 x 생산 도시형 = 금 210 / 식량 230, the same row as 허창), not read back from the source file.
#  1. 아이즈: owner date, governor 오니니와 쓰나모토, 1 hero, troops 120, population 20000, gold 210, food 230,
#     stock rice 153 / barley 76 / seafood 1 / salt 40, ratings 1 / 1, seeds 2 / 1 / 0 / wood 1 / iron 1 / horses 1 / salt 2
#     - and those numbers equal 허창's, the other 소성 생산 도시형 (the formula, not a hand-made value)
#  2. 센다이: owner date, governor 다테 마사무네, the 5 heroes, troops 200, gold 320, food 340; not in the 6-hero exceptions
#  3. totals (queue 58): 55 owned cities, 10 unclaimed, 47 factions, 242 stationed, 242 registered; 6-hero cities = 전주 / 철원 / 개성 / 한성 / 함양 / 허창
#  4. hero definitions: 오니니와 쓰나모토's city fields say aizu, the other four 다테 heroes and 마사무네 say sendai
#  5. sortie targets: 다테 has 아이즈 -> 에치고 (우에스기); 우에스기 has 에치고 -> 아이즈; no faction is without a direction
#  6. 센다이 -> 아이즈 internal transfer (자국 이송) as 다테: validates and moves the stock

const Placement := preload("res://scripts/worldmap/worldmap_placement_a.gd")
const WORLDMAP_SCENE_PATH := "res://WorldMap.tscn"
const SENDAI_HEROES := ["date_masamune", "rusu_masakage", "shiroishi_munenao", "harada_munetane", "date_hidemune"]
const AIZU_HERO := "oniniwa_tsunamoto"
const SIX_CITIES := ["cheorwon 6", "gaeseong 6", "hanseong 6", "jeonju 6", "xianyang 6", "xuchang 6"]   # queue 58: + 함양, 허창
## [troops, population, gold, food, rice, barley, seafood, salt, population_rating, commerce_rating,
##  seed rice, barley, seafood, wood, iron, horses, salt]
const SMALL_PRODUCTION := [120, 20000, 210, 230, 153, 76, 1, 40, 1, 1, 2, 1, 0, 1, 1, 1, 2]

var _checks := 0
var _failures: Array[String] = []
var _main: Node
var _session: Node


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	_session = root.get_node("/root/GameSession")
	_session.call("request_new_game", "player")
	change_scene_to_file(WORLDMAP_SCENE_PATH)
	for i in 20:
		await process_frame
	_main = current_scene
	_expect(Placement.start_error(_main).is_empty(), "placement A applied without an error %s" % str(Placement.start_error(_main)))
	_check_aizu()
	_check_sendai()
	_check_totals()
	_check_definitions()
	_check_sortie()
	_check_transfer()
	print("[AIZU_57B] checks=%d failures=%s" % [_checks, str(_failures)])
	quit(0 if _failures.is_empty() else 1)


func _city_values(city_id: String) -> Array:
	var city: Dictionary = _main.call("_get_city_hud_entry", city_id)
	var stock: Dictionary = _main.call("_get_city_storage", city_id)
	var seed: Dictionary = city.get("resource_seed", {})
	return [int(city.get("troops", -1)), int(city.get("population", -1)), int(city.get("gold", -1)), int(city.get("food", -1)),
		int(stock.get("rice", -1)), int(stock.get("barley", -1)), int(stock.get("seafood", -1)), int(stock.get("salt", -1)),
		int(city.get("population_rating", -1)), int(city.get("commerce_rating", -1)),
		int(seed.get("rice", -1)), int(seed.get("barley", -1)), int(seed.get("seafood", -1)), int(seed.get("wood", -1)), int(seed.get("iron", -1)), int(seed.get("horses", -1)), int(seed.get("salt", -1))]


func _hero_state_ok(hero_id: String, city_id: String) -> bool:
	var state: Dictionary = (_main.get("_hero_runtime_states") as Dictionary).get(hero_id, {})
	return str(state.get("current_city_id", "")) == city_id and str(state.get("faction_id", "")) == "date"


# ---------------------------------------------------------------- 1
func _check_aizu() -> void:
	var aizu: Dictionary = _main.call("_get_city_hud_entry", "aizu")
	_expect(str(aizu.get("owner", "")) == "date" and str(aizu.get("governor_id", "")) == AIZU_HERO and aizu.get("stationed_hero_ids", []) == [AIZU_HERO] and _hero_state_ok(AIZU_HERO, "aizu"),
		"1. 아이즈: owner date, governor 오니니와 쓰나모토, 1 hero with its runtime state there (owner '%s', governor '%s', %s)" % [str(aizu.get("owner", "")), str(aizu.get("governor_id", "")), str(aizu.get("stationed_hero_ids"))])
	var have := _city_values("aizu")
	_expect(have == SMALL_PRODUCTION, "1. 아이즈 = 소성 생산 도시형: troops 120, population 20000, gold 210, food 230, stock 153 / 76 / 1 / 40, ratings 1 / 1, seeds 2 / 1 / 0 / 1 / 1 / 1 / 2 %s" % str(have))
	_expect(str(aizu.get("type", "")) == "production_city" and str((_main.call("_get_city_hud_entry", "xuchang") as Dictionary).get("type", "")) == "production_city" and have == _city_values("xuchang"),
		"1. 아이즈 and 허창 are both production_city and hold the same 소성 values (the Drive 104 formula row) %s" % str(_city_values("xuchang")))
	_expect(str(_main.call("_format_faction_label", str(aizu.get("owner", "")))) == "다테", "1. the map's owner label for 아이즈 is 다테")


# ---------------------------------------------------------------- 2
func _check_sendai() -> void:
	var sendai: Dictionary = _main.call("_get_city_hud_entry", "sendai")
	var states_ok: bool = SENDAI_HEROES.all(func(h): return _hero_state_ok(h, "sendai"))
	var have: Array = (sendai.get("stationed_hero_ids", []) as Array).duplicate()
	var want: Array = SENDAI_HEROES.duplicate()
	have.sort()
	want.sort()
	_expect(str(sendai.get("owner", "")) == "date" and str(sendai.get("governor_id", "")) == "date_masamune" and have == want and states_ok,
		"2. 센다이: owner date, governor 다테 마사무네, exactly the order's 5 heroes (owner '%s', governor '%s', %s)" % [str(sendai.get("owner", "")), str(sendai.get("governor_id", "")), str(sendai.get("stationed_hero_ids"))])
	_expect([int(sendai.get("troops", -1)), int(sendai.get("gold", -1)), int(sendai.get("food", -1))] == [200, 320, 340],
		"2. 센다이 troops 200, gold 320, food 340 (%s / %s / %s)" % [str(sendai.get("troops")), str(sendai.get("gold")), str(sendai.get("food"))])
	var placement := Placement.load_placement(HeroDefinitionRegistry.HERO_DATA, _main.get("CITY_HUD_DATA"))
	var runtime: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/worldmap/placement_a_runtime.json"))
	var exceptions: Dictionary = (runtime.get("garrison_cap", {}) as Dictionary).get("exceptions", {})
	var keys: Array = exceptions.keys()
	keys.sort()
	_expect(bool(placement.ok) and not exceptions.has("sendai") and keys == ["cheorwon", "gaeseong", "hanseong", "jeonju", "xianyang", "xuchang"] and int(runtime.garrison_cap.default) == 5,
		"2. the 6-hero exceptions are 전주 / 철원 / 개성 / 한성 / 함양 / 허창 (queue 58) only, 센다이 is not one (%s)" % str(keys))


# ---------------------------------------------------------------- 3
func _check_totals() -> void:
	var seen := {}
	var dup: Array = []
	var six: Array = []
	var owners := {}
	var owned := 0
	var unclaimed := 0
	for city_id in _main.get("CITY_HUD_DATA"):
		var city: Dictionary = _main.call("_get_city_hud_entry", city_id)
		var heroes: Array = city.get("stationed_hero_ids", [])
		for hero_id in heroes:
			if seen.has(hero_id):
				dup.append(hero_id)
			seen[hero_id] = city_id
		if heroes.size() >= 6:
			six.append("%s %d" % [city_id, heroes.size()])
		var owner_id := str(city.get("owner", ""))
		if WorldMapUnclaimedCityRules.is_unclaimed_owner(owner_id):
			unclaimed += 1
		else:
			owned += 1
			owners[owner_id] = true
	six.sort()
	_expect([owned, unclaimed, owners.size()] == [56, 9, 47], "3. 56 owned cities, 9 unclaimed, 47 factions (queue 58: + 15 cities, + 12 factions) (%d / %d / %d)" % [owned, unclaimed, owners.size()])
	_expect(seen.size() == 245 and dup.is_empty(), "3. 245 stationed heroes, no hero in two cities %s (%d)" % [str(dup), seen.size()])
	_expect(HeroDefinitionRegistry.HERO_DATA.size() == 296 and HeroDesignDataRegistry.ensure_loaded() and HeroDesignDataRegistry.get_all_hero_ids().size() == 296,
		"3. 296 registered heroes (%d)" % HeroDefinitionRegistry.HERO_DATA.size())
	_expect(six == SIX_CITIES, "3. exactly 6 cities hold 6 heroes (전주 / 철원 / 개성 / 한성 / 함양 / 허창) %s" % str(six))
	var placement := Placement.load_placement(HeroDefinitionRegistry.HERO_DATA, _main.get("CITY_HUD_DATA"))
	_expect(placement.city_order.size() == 56 and placement.city_order.has("aizu") and placement.city_order.has("sendai") and placement.faction_ids.size() == 47 and WorldMapFactionNames.names().size() == 47,
		"3. the placement data lists 56 cities with 아이즈 and 센다이, 47 factions (%d / %d)" % [placement.city_order.size(), placement.faction_ids.size()])


# ---------------------------------------------------------------- 4
func _check_definitions() -> void:
	var wrong: Array = []
	for hero_id in SENDAI_HEROES + [AIZU_HERO]:
		var want := "aizu" if hero_id == AIZU_HERO else "sendai"
		var hero := HeroDefinitionRegistry.get_hero(hero_id)
		for field in ["assigned_city_id", "city_id", "location_city_id"]:
			if str(hero.get(field, "")) != want:
				wrong.append("%s.%s = %s" % [hero_id, field, str(hero.get(field, ""))])
	_expect(wrong.is_empty(), "4. hero definitions: 오니니와 쓰나모토 -> aizu, the other five -> sendai %s" % str(wrong))


# ---------------------------------------------------------------- 5
func _foreign_targets(faction_id: String) -> Array:
	var targets: Array = []
	for city_id in _main.get("CITY_HUD_DATA"):
		if str(_main.call("_get_city_owner_id_for_battle_context", city_id)) != faction_id:
			continue
		for neighbor_id in _main.call("_get_city_neighbors_mvp", city_id):
			var owner := str(_main.call("_get_city_owner_id_for_battle_context", neighbor_id))
			if not owner.is_empty() and owner != faction_id:
				targets.append("%s->%s" % [city_id, neighbor_id])
	return targets


## Directions of a faction into an empty city (its militia defends it; queues 73b / 75).
func _empty_targets(faction_id: String) -> Array:
	var targets: Array = []
	var cities: Dictionary = _main.get("CITY_HUD_DATA")
	for city_id in cities.keys():
		if str(_main.call("_get_city_owner_id_for_battle_context", city_id)) != faction_id:
			continue
		for neighbor_id in _main.call("_get_city_neighbors_mvp", city_id):
			if WorldMapEmptyCityMilitia.is_militia_city(_main, str(neighbor_id)):
				targets.append("%s->%s" % [city_id, neighbor_id])
	return targets


func _check_sortie() -> void:
	var date_targets := _foreign_targets("date")
	var uesugi_targets := _foreign_targets("uesugi")
	_expect(str(_main.call("_get_city_owner_id_for_battle_context", "echigo")) == "uesugi" and date_targets == ["aizu->echigo"],
		"5. 다테's sortie targets: 아이즈 -> 에치고 (우에스기), and 센다이 has none %s" % str(date_targets))
	_expect(uesugi_targets.has("echigo->aizu"), "5. 우에스기's sortie targets include 에치고 -> 아이즈 %s" % str(uesugi_targets))
	var none: Array = []
	var placement := Placement.load_placement(HeroDefinitionRegistry.HERO_DATA, _main.get("CITY_HUD_DATA"))
	for faction_id in placement.faction_ids:
		if _foreign_targets(faction_id).is_empty() and _empty_targets(faction_id).is_empty():
			none.append(faction_id)
	# queue 58 left 남한 (영남 광주, one road, to the unclaimed 장사) as the one faction without a direction; since queues
	# 73b / 75 an empty city can be attacked, so 남한 has 장사 and no faction is left without a direction
	_expect(none.is_empty(), "5. no faction is left without a direction (empty cities count, queue 75) %s" % str(none))
	_expect(_empty_targets("southern_han").any(func(t): return str(t).ends_with("->changsha")), "5. 남한's direction is the empty 장사 %s" % str(_empty_targets("southern_han")))
	# recorded, not asserted: what the attack window says for the two directions (research rules are unchanged)
	var lines: Array[String] = ["[AIZU_57B] attack window (direction | block reason, empty = open):"]
	for dir in [["date", "aizu", "echigo"], ["uesugi", "echigo", "aizu"]]:
		_as_faction(dir[0])
		var state: Dictionary = _main.get("_player_state")
		var origin_before = state.get("origin_city_id", "")
		state["origin_city_id"] = dir[1]
		lines.append("  %s %s -> %s | %s" % [dir[0], dir[1], dir[2], str(_main.call("_get_player_attack_block_reason", dir[2]))])
		state["origin_city_id"] = origin_before
	_as_faction("player")
	print("\n".join(lines))


# ---------------------------------------------------------------- 6
func _check_transfer() -> void:
	_as_faction("date")
	var before := [int((_main.call("_get_city_storage", "sendai") as Dictionary).get("rice", 0)), int((_main.call("_get_city_storage", "aizu") as Dictionary).get("rice", 0))]
	var amounts := {"rice": 10}
	var validation: Dictionary = _main.call("_validate_internal_trade_transfer", "sendai", "aizu", amounts)
	var result = _main.call("_apply_internal_trade_transfer", "sendai", "aizu", amounts) if bool(validation.get("ok", false)) else {}
	var after := [int((_main.call("_get_city_storage", "sendai") as Dictionary).get("rice", 0)), int((_main.call("_get_city_storage", "aizu") as Dictionary).get("rice", 0))]
	_as_faction("player")
	print("[AIZU_57B] 센다이 -> 아이즈 internal transfer as 다테, rice 10: validation %s; result %s; rice 센다이 / 아이즈 %s -> %s" % [str(validation), str(result), str(before), str(after)])
	_expect(bool(validation.get("ok", false)) and after == [before[0] - 10, before[1] + 10],
		"6. 센다이 -> 아이즈 internal transfer of rice 10 validates and moves the stock (%s -> %s, %s)" % [str(before), str(after), str(validation.get("reason", ""))])


func _as_faction(faction_id: String) -> void:
	_session.set("player_faction_id", faction_id)
	(_main.get("_player_state") as Dictionary)["player_faction_id"] = faction_id


func _expect(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(label)
		push_error("[AIZU_57B] FAIL: " + label)
