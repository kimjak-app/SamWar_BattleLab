extends SceneTree

# Queue 48 [STRATEGIC_INCOME]: wood / iron / horses turn income by the city's resource seed (김작 11-28 22:31, Drive 111).
# Real WorldMap.tscn, new game as 조선 ("player").
#  1. INCOME_RULES holds the three coefficients, option ㉮: wood 10, iron 6, horses 3 per seed per turn
#  2. the four older resources (rice, barley, seafood, gold) of calculate_city_income equal main 3c0a224 on the whole
#     snapshot grid (tools/make_strategic_income_snapshot.gd: 864 seed x rating x season x tax x multiplier cases)
#  3. new resources: seed 0 / 1 / 2 / 4 give seed x coefficient in spring, summer, autumn and winter alike; a
#     multiplier nobody defines is 1.0; the supply / policy multipliers reach them on the same path as the older four
#  4. warehouse capacity: RECORDED, and the same for old and new resources. The order expected "790 -> stops at 800";
#     the code has no stock cap for any resource (WAREHOUSE_CAPACITY is the display denominator only), so wood behaves
#     as rice does - checked as "the same handling", with the numbers printed for 김작 / 클코치
#  5. 성도 (wood seed 4) as a test-owned player city: wood after 8 real turns, and what the siege research
#     (mil_siege_unit) start check says before and after. RECORDED too: the research service charges gold + food by
#     tier and never reads the catalogue's wood 300, so wood is not what blocks or opens it
#  6. AI cities: wood / iron / horses stock before and after three turns, as a table ("미적용" where the AI income path
#     does not run) - information, not a pass condition
#  7. save, then load in a fresh WorldMap: wood / iron / horses stock kept
#  8. display: the warehouse rows and the city storage summary show the real stock; the turn result line names wood
#     and iron and leaves out a resource whose delta is 0
#  9. (order section 7, 김작 11-29 08:25) the 26 new cities' horses seed = the type table (fortress 중성 2 / 소성 1,
#     production 1 / 1, commerce-capital, river-trade and coast-trade 0), the 13 legacy cities keep theirs; a fortress
#     중성 (고후) earns 6 horses a turn, a production 중성 (전주) 3
# Regression (PLACEMENT_A, HERO_REG119, CITIES65, P0-P2, HUD, trade P2) runs as the rest of the C-track list.

const Economy := preload("res://scripts/worldmap/turn/world_turn_economy_service.gd")
const Snapshot := preload("res://tools/make_strategic_income_snapshot.gd")
const OldSave := preload("res://tools/make_placement_a_old_save_baseline.gd")
const Placement := preload("res://scripts/worldmap/worldmap_placement_a.gd")
const SNAPSHOT_PATH := "res://tests/fixtures/strategic_income/income_snapshot_3c0a224.json"
const WORLDMAP_SCENE_PATH := "res://WorldMap.tscn"
const MANUAL_SAVE := "user://worldmap_manual_save.json"
const CHECKPOINT_SAVE := "user://worldmap_left_panel_state.json"
const COEFFICIENTS := {"wood": 10, "iron": 6, "horses": 3}   # option ㉮
const NEW_IDS := ["wood", "iron", "horses"]
const SEASONS := ["spring", "summer", "autumn", "winter"]
## Order 48 section 7: horses seed of the 26 new cities, typed from the order's table and Drive 104's city types.
const NEW_CITY_HORSES := {
	"gungnaeseong": 1, "longxi": 1, "ansiseong": 1,   # 요새형 소성 (queue 59: 안시성)
	"cheorwon": 2, "kofu": 2, "echigo": 2, "odawara": 2, "xiangyang": 2, "hetuala": 2, "orkhon": 2, "lhasa": 2,   # 요새형 중성
	"xuchang": 1, "aizu": 1,   # 생산 도시형 소성 (queue 57b: 아이즈)
	"jeonju": 1, "goryeong": 1, "sendai": 1, "jizhou": 1, "puyang": 1,   # 생산 도시형 중성
	"gaeseong": 0, "sanggyeong_yongcheonbu": 0, "kaifeng": 0, "dadu": 0, "changan": 0,   # 상업 수도형
	"jiangdong": 0, "pengcheng": 0, "yangzhou": 0,   # 강 무역형
	"hiroshima": 0, "bungo": 0,   # 해안 무역형
	# queue 58 (211안): the 15 new owned cities take the horses seed of their city type
	"hexi": 2, "huining": 2, "shangjing": 2, "xingqing": 2, "ordubaliq": 2, "liaodong": 2, "wuguo": 2,   # 요새형 중성
	"yunnan": 1,   # 생산 도시형 소성
	"nanzhong": 1,   # 생산 도시형 중성
	"xianyang": 0,   # 상업 수도형
	"jeju": 0, "tosa": 0, "lingnan": 0, "kagoshima": 0, "nagoya": 0,   # 해안 무역형
}
const LEGACY_HORSES := {"pyeongyang": 3, "hanseong": 0, "sabi": 1, "gyeongju": 1, "edo": 2, "kyoto": 0, "osaka": 0, "kyushu": 0, "yecheng": 4, "luoyang": 2, "jianye": 0, "chengdu": 1, "karakorum": 5}
const SIEGE_TECH := "mil_siege_unit"
const SIEGE_CITY := "chengdu"
## The 8 factions blocked by siege research only (order 48 section 2: 촉, 도쿠가와, 다테, 발해, 동탁, 호조, 다케다, 토번), each one's fastest city.
const SIEGE_BLOCKED_CITIES := ["chengdu", "edo", "sendai", "sanggyeong_yongcheonbu", "changan", "odawara", "kofu", "lhasa"]

var _checks := 0
var _failures: Array[String] = []
var _main: Node
var _session: Node
var _saved_files := {}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	_check_rules()
	_check_old_resources_snapshot()
	_check_new_resources()
	_session = root.get_node("/root/GameSession")
	for path in [MANUAL_SAVE, CHECKPOINT_SAVE]:
		_saved_files[path] = FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else null
	await _new_game_world()
	_print_seed_table()
	_check_new_city_horses()
	_check_capacity()
	_check_display()
	_check_ai_cities()
	await _new_game_world()
	_check_siege_city()
	await _check_save_load()
	for path in _saved_files:
		if _saved_files[path] == null:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		else:
			var file := FileAccess.open(path, FileAccess.WRITE)
			file.store_string(_saved_files[path])
	_finish()


# ---------------------------------------------------------------- 1
func _check_rules() -> void:
	var rules: Dictionary = Economy.INCOME_RULES
	for resource_id in COEFFICIENTS:
		var key := "%s_per_rating_per_turn" % resource_id
		_expect(rules.has(key) and int(rules[key]) == int(COEFFICIENTS[resource_id]), "1. INCOME_RULES.%s = %d (option ㉮) - got %s" % [key, COEFFICIENTS[resource_id], str(rules.get(key))])
	_expect(int(rules.get("seafood_per_rating_per_turn")) == 2 and int(rules.get("barley_per_rating_in_spring")) == 5 and int(rules.get("rice_per_rating_in_autumn")) == 5 and rules.size() == 6,
		"1. the three older keys keep their values (2 / 5 / 5), six keys in all")


# ---------------------------------------------------------------- 2
func _check_old_resources_snapshot() -> void:
	var snapshot: Variant = JSON.parse_string(FileAccess.get_file_as_string(SNAPSHOT_PATH))
	_expect(snapshot is Dictionary and str((snapshot as Dictionary).get("base_commit", "")).begins_with("3c0a224"), "2. the snapshot fixture is main 3c0a224's")
	if not snapshot is Dictionary:
		return
	var economy := Economy.new()
	var cases: Array = Snapshot.cases()
	var rows: Array = snapshot.income
	var bad: Array = []
	for index in cases.size():
		var now: Array = Snapshot.old_income(economy, cases[index])
		var want: Array = (rows[index] as Array).map(func(v): return int(v)) if index < rows.size() else []
		if now != want:
			bad.append("%s now %s was %s" % [str(cases[index]), str(now), str(want)])
	_expect(cases.size() == rows.size() and cases.size() == 864 and bad.is_empty(), "2. rice / barley / seafood / gold equal 3c0a224 on %d cases (seed x rating x season x tax x multipliers) %s" % [cases.size(), str(bad.slice(0, 3))])
	# the totals the turn adds up with: the four older keys first and unchanged, then the new three
	_expect(economy.empty_income_totals().keys() == ["rice", "barley", "seafood", "gold", "wood", "iron", "horses"], "2. income totals: the four older keys in their order, then wood / iron / horses")
	var policy := {"income_multiplier": 1.1, "rice_multiplier": 1.15, "gold_multiplier": 0.95}
	var after_policy: Dictionary = economy.apply_chancellor_policy({"rice": 100, "barley": 100, "seafood": 100, "gold": 100}, policy)
	_expect(int(after_policy.rice) == 127 and int(after_policy.barley) == 110 and int(after_policy.seafood) == 110 and int(after_policy.gold) == 105, "2. the chancellor policy on the older four is as before (127 / 110 / 110 / 105) %s" % str(after_policy))


# ---------------------------------------------------------------- 3
func _check_new_resources() -> void:
	var economy := Economy.new()
	var bad: Array = []
	for rating in [0, 1, 2, 4]:
		for season in SEASONS:
			var city := {"resource_seed": {"wood": rating, "iron": rating, "horses": rating, "rice": 3}, "population_rating": 2, "commerce_rating": 2}
			var income: Dictionary = economy.calculate_city_income(city, {"season": season}, 30)
			for resource_id in NEW_IDS:
				if int(income.get(resource_id, -1)) != rating * int(COEFFICIENTS[resource_id]):
					bad.append("%s seed %d %s -> %s" % [resource_id, rating, season, str(income.get(resource_id))])
	_expect(bad.is_empty(), "3. seed 0 / 1 / 2 / 4 x four seasons: wood = seed x 10, iron = seed x 6, horses = seed x 3 %s" % str(bad.slice(0, 4)))
	var no_seed: Dictionary = economy.calculate_city_income({"resource_seed": {"rice": 2}}, {"season": "summer"}, 30)
	_expect(int(no_seed.wood) == 0 and int(no_seed.iron) == 0 and int(no_seed.horses) == 0, "3. a city without the seed keys earns none (horses only where the seed is)")
	# the same multiplier path as the older four; an undefined multiplier is 1.0
	var seeded := {"resource_seed": {"wood": 4, "iron": 2, "horses": 1, "seafood": 5}, "population_rating": 2, "commerce_rating": 2}
	var plain: Dictionary = economy.calculate_city_income(seeded, {"season": "winter"}, 30, {"rice_multiplier": 1.3, "gold_multiplier": 1.2})
	_expect(int(plain.wood) == 40 and int(plain.iron) == 12 and int(plain.horses) == 3, "3. multipliers of other resources leave the new three alone (40 / 12 / 3) %s" % str(plain))
	var supplied := {}
	economy.apply_supply_income_effect(supplied, {"income_multiplier": Economy.SUPPLY_INCOME_BONUS})
	var with_supply: Dictionary = economy.calculate_city_income(seeded, {"season": "winter"}, 30, supplied)
	_expect(int(with_supply.wood) == 44 and int(with_supply.iron) == 13 and int(with_supply.horses) == 3 and int(with_supply.seafood) == 11,
		"3. the supply bonus x1.10 reaches wood / iron / horses as it reaches seafood (44 / 13 / 3, seafood 11) %s" % str(with_supply))
	var policy_totals: Dictionary = economy.apply_chancellor_policy({"wood": 40, "iron": 12, "horses": 3, "gold": 100}, {"income_multiplier": 1.5, "gold_multiplier": 2.0})
	_expect(int(policy_totals.wood) == 60 and int(policy_totals.iron) == 18 and int(policy_totals.horses) == 5 and int(policy_totals.gold) == 300,
		"3. the chancellor policy: income_multiplier applies, a missing wood / iron / horses multiplier is 1.0 %s" % str(policy_totals))
	var national: Dictionary = economy.apply_income_multipliers({"wood": 40, "iron": 12, "horses": 3}, economy.default_chancellor_national_effects())
	_expect(int(national.wood) == 40 and int(national.iron) == 12 and int(national.horses) == 3, "3. the default national effects leave them unchanged")


# ---------------------------------------------------------------- report table
func _print_seed_table() -> void:
	var hud: Dictionary = _main.get("CITY_HUD_DATA")
	var placement: Dictionary = Placement.load_placement(HeroDefinitionRegistry.HERO_DATA, hud)
	var lines: Array[String] = ["[STRATEGIC_INCOME] 39 cities, income per turn at option ㉮ (city | owner | wood seed | iron seed | horses seed | wood | iron | horses | turns to wood 300):"]
	var horse_cities := 0
	for city_id in placement.city_order:
		var entry: Dictionary = _main.call("_get_city_hud_entry", city_id)
		var resource_seed: Dictionary = entry.get("resource_seed", {})
		var wood := int(resource_seed.get("wood", 0))
		var iron := int(resource_seed.get("iron", 0))
		var horses := int(resource_seed.get("horses", 0))
		horse_cities += 1 if horses > 0 else 0
		lines.append("  %s | %s | %d | %d | %d | %d | %d | %d | %s" % [city_id, str(entry.get("owner", "")), wood, iron, horses, wood * 10, iron * 6, horses * 3, str(ceili(300.0 / (wood * 10))) if wood > 0 else "-"])
	lines.append("[STRATEGIC_INCOME] cities with a horses seed: %d of %d" % [horse_cities, placement.city_order.size()])
	print("\n".join(lines))


# ---------------------------------------------------------------- 9
func _check_new_city_horses() -> void:
	var hud: Dictionary = _main.get("CITY_HUD_DATA")
	var placement: Dictionary = Placement.load_placement(HeroDefinitionRegistry.HERO_DATA, hud)
	var new_ids: Array = placement.city_order.filter(func(c): return not bool(placement.cities[c].legacy))
	var table_ids: Array = NEW_CITY_HORSES.keys()
	new_ids.sort()
	table_ids.sort()
	_expect(new_ids == table_ids and NEW_CITY_HORSES.size() == 43, "9. the horses table covers exactly the 43 new cities (27 + queue 58's 15 + queue 59's 안시성) (%d / %d)" % [table_ids.size(), new_ids.size()])
	var bad: Array = []
	for city_id in NEW_CITY_HORSES:
		var resource_seed: Dictionary = (_main.call("_get_city_hud_entry", city_id) as Dictionary).get("resource_seed", {})
		if not resource_seed.has("horses") or int(resource_seed.horses) != int(NEW_CITY_HORSES[city_id]):
			bad.append("%s %s want %d" % [city_id, str(resource_seed.get("horses")), NEW_CITY_HORSES[city_id]])
	_expect(bad.is_empty(), "9. the new cities' horses seed equals order 48 section 7 (queue 58's 15: the same city-type rows) %s" % str(bad.slice(0, 6)))
	var legacy_bad: Array = []
	for city_id in LEGACY_HORSES:
		var have := int(((_main.call("_get_city_hud_entry", city_id) as Dictionary).get("resource_seed", {}) as Dictionary).get("horses", -1))
		if have != int(LEGACY_HORSES[city_id]) or int((hud[city_id].get("resource_seed", {}) as Dictionary).get("horses", -1)) != have:
			legacy_bad.append("%s %d" % [city_id, have])
	_expect(legacy_bad.is_empty(), "9. the 13 legacy cities keep their horses seed (worldmap_main.gd's) %s" % str(legacy_bad))
	var economy := Economy.new()
	var kofu: Dictionary = economy.calculate_city_income(_main.call("_get_city_hud_entry", "kofu"), {"season": "winter"}, 30)
	var jeonju: Dictionary = economy.calculate_city_income(_main.call("_get_city_hud_entry", "jeonju"), {"season": "summer"}, 30)
	_expect(int(kofu.horses) == 6 and int(jeonju.horses) == 3, "9. 고후 (fortress 중성) earns 6 horses a turn, 전주 (production 중성) 3 (%d, %d)" % [int(kofu.horses), int(jeonju.horses)])


# ---------------------------------------------------------------- 4
func _check_capacity() -> void:
	var capacity: Dictionary = _main.get_script().get_script_constant_map()["WAREHOUSE_CAPACITY"]
	_expect(int(capacity.wood) == 800 and int(capacity.iron) == 500 and int(capacity.horses) == 300, "4. WAREHOUSE_CAPACITY unchanged: wood 800, iron 500, horses 300")
	var city_id := _capital()
	var entry: Dictionary = _main.call("_get_city_hud_entry", city_id)
	var resource_seed: Dictionary = (entry.get("resource_seed", {}) as Dictionary)
	# both resources just under their capacity, then one turn of income
	var income: Dictionary = _production_income(city_id)
	var states: Dictionary = _main.get("_city_runtime_states")
	var stock: Dictionary = (states[city_id] as Dictionary)["resource_stock"]
	stock["wood"] = int(capacity.wood) - 5
	stock["seafood"] = int(capacity.seafood) - 1
	var before := stock.duplicate()
	_apply_production()
	var after: Dictionary = (_main.call("_get_city_hud_entry", city_id) as Dictionary).get("resource_stock", {})
	var wood_gain := int(after.get("wood", 0)) - int(before.wood)
	var seafood_gain := int(after.get("seafood", 0)) - int(before.seafood)
	print("[STRATEGIC_INCOME] capacity (recorded): %s seed wood %d seafood %d; wood %d -> %d (income %d, capacity %d); seafood %d -> %d (income %d, capacity %d). No resource is capped by the stock code." % [
		city_id, int(resource_seed.get("wood", 0)), int(resource_seed.get("seafood", 0)), int(before.wood), int(after.get("wood", 0)), int(income.get("wood", 0)), int(capacity.wood),
		int(before.seafood), int(after.get("seafood", 0)), int(income.get("seafood", 0)), int(capacity.seafood)])
	_expect(int(income.get("wood", 0)) > 5 and int(after.get("wood", 0)) > int(capacity.wood) and int(after.get("seafood", 0)) > int(capacity.seafood) and wood_gain == int(income.get("wood", 0)) and seafood_gain == int(income.get("seafood", 0)),
		"4. over the capacity, wood is handled exactly as seafood is: the whole income is stored for both (wood +%d of %d, seafood +%d of %d)" % [wood_gain, int(income.get("wood", 0)), seafood_gain, int(income.get("seafood", 0))])


# ---------------------------------------------------------------- 8 (display)
func _check_display() -> void:
	var city_id := _capital()
	var national: Dictionary = _main.call("_get_player_national_resource_stock_mvp")
	var rows: Array = _main.call("_build_warehouse_hud_rows")
	var bad: Array = []
	for row in rows:
		var resource_id := str(row.get("resource_id", ""))
		if NEW_IDS.has(resource_id) and int(str(row.get("amount", "")).split(" / ")[0]) != int(national.get(resource_id, -1)):
			bad.append("%s row %s stock %s" % [resource_id, row.get("amount"), str(national.get(resource_id))])
	_expect(bad.is_empty(), "8. the national warehouse rows show the real wood / iron / horses stock %s" % str(bad))
	var storage: Dictionary = _main.call("_get_city_storage", city_id)
	var stock: Dictionary = (_main.call("_get_city_hud_entry", city_id) as Dictionary).get("resource_stock", {})
	var summary := str(_main.call("_format_city_storage_summary", storage))
	_expect(int(storage.get("wood", -1)) == int(stock.get("wood", -2)) and int(storage.get("iron", -1)) == int(stock.get("iron", -2)) and int(storage.get("horses", -1)) == int(stock.get("horses", -2))
		and summary.contains(str(int(stock.get("wood", 0)))), "8. the city window's storage is the city's resource_stock (wood %d) - %s" % [int(stock.get("wood", 0)), summary.replace("\n", " / ")])
	# the turn result line: a real end of turn
	_end_turn()
	var last: Dictionary = (_main.get("_player_state") as Dictionary).get("last_domestic_apply_result", {})
	var income: Dictionary = last.get("income_delta", {})
	var delta: Dictionary = last.get("resource_delta", {})
	var line := str(_main.call("_format_domestic_apply_summary", delta, 0))
	var labels: Dictionary = _main.get("RESOURCE_LABELS")
	print("[STRATEGIC_INCOME] turn result (player, real end of turn): income %s -> line \"%s\"" % [str(income), line])
	_expect(int(income.get("wood", 0)) > 0 and int(income.get("iron", 0)) > 0, "8. the turn's income has wood and iron (%s)" % str(income))
	for resource_id in NEW_IDS:
		var shown := line.contains("%s +" % str(labels.get(resource_id, resource_id)))
		_expect(shown == (int(delta.get(resource_id, 0)) > 0), "8. turn result line: %s is %s (delta %d)" % [str(labels.get(resource_id, resource_id)), "named" if shown else "left out", int(delta.get(resource_id, 0))])


# ---------------------------------------------------------------- 6
func _check_ai_cities() -> void:
	var hud: Dictionary = _main.get("CITY_HUD_DATA")
	var placement: Dictionary = Placement.load_placement(HeroDefinitionRegistry.HERO_DATA, hud)
	var before := {}
	for city_id in placement.city_order:
		before[city_id] = ((_main.call("_get_city_hud_entry", city_id) as Dictionary).get("resource_stock", {}) as Dictionary).duplicate()
	for i in 3:
		_end_turn()
	var lines: Array[String] = ["[STRATEGIC_INCOME] AI cities after 3 turns (city | owner | wood | iron | horses | AI income path):"]
	var applied := 0
	var untouched := 0
	for city_id in placement.city_order:
		var entry: Dictionary = _main.call("_get_city_hud_entry", city_id)
		var owner := str(entry.get("owner", ""))
		if owner == "player":
			continue
		var stock: Dictionary = entry.get("resource_stock", {})
		var moved := NEW_IDS.any(func(r): return int(stock.get(r, 0)) != int((before[city_id] as Dictionary).get(r, 0)))
		applied += 1 if moved else 0
		untouched += 0 if moved else 1
		lines.append("  %s | %s | %d -> %d | %d -> %d | %d -> %d | %s" % [city_id, owner, int(before[city_id].get("wood", 0)), int(stock.get("wood", 0)), int(before[city_id].get("iron", 0)), int(stock.get("iron", 0)),
			int(before[city_id].get("horses", 0)), int(stock.get("horses", 0)), "적용" if moved else "미적용"])
	lines.append("[STRATEGIC_INCOME] AI cities with the new income: %d, 미적용: %d (AI research: 미적용 - the AI does not research; enemy_research_advanced = %s)" % [
		applied, untouched, str(((_main.get("_player_state") as Dictionary).get("last_ai_domestic_apply_result", {}) as Dictionary).get("enemy_research_advanced", "?"))])
	print("\n".join(lines))
	_expect(true, "6. AI table printed (information only)")


# ---------------------------------------------------------------- 5
func _check_siege_city() -> void:
	var service = _main.call("_ensure_domestic_tech_research_service")
	var hud: Dictionary = _main.get("CITY_HUD_DATA")
	_main.call("_set_city_runtime_owner", SIEGE_CITY, "player")
	var entry: Dictionary = _main.call("_get_city_hud_entry", SIEGE_CITY)
	var wood_seed := int((entry.get("resource_seed", {}) as Dictionary).get("wood", 0))
	_expect(str(entry.get("owner", "")) == "player" and wood_seed == 4, "5. 성도 is the player's in this test state, wood seed 4 (%d)" % wood_seed)
	var definition: Dictionary = _main.call("_ensure_domestic_tech_catalog").call("get_definition", SIEGE_TECH)
	var plan: Dictionary = service.build_actual_charge_plan(SIEGE_TECH, "city", SIEGE_CITY)
	var start_before: Dictionary = service.validate_start(SIEGE_TECH, SIEGE_CITY)
	var wood_start := int((entry.get("resource_stock", {}) as Dictionary).get("wood", 0))
	var per_turn: Array = []
	var wood_300_turn := -1
	for turn in range(1, 9):
		_end_turn()
		var wood_now := int(((_main.call("_get_city_hud_entry", SIEGE_CITY) as Dictionary).get("resource_stock", {}) as Dictionary).get("wood", 0))
		per_turn.append(wood_now)
		if wood_300_turn < 0 and wood_now >= 300:
			wood_300_turn = turn
	var wood_end: int = per_turn[-1]
	var start_after: Dictionary = service.validate_start(SIEGE_TECH, SIEGE_CITY)
	var missing: Dictionary = (start_after.get("charge_validation", {}) as Dictionary).get("missing", {})
	print("[STRATEGIC_INCOME] siege research on 성도 (recorded): catalogue cost %s; what the research service charges %s; start check before the 8 turns: %s (%s); after: %s (%s) missing %s" % [
		str(definition.get("cost", definition.get("resource_cost", "?"))), str(plan.get("implemented_costs", {})), str(start_before.get("ok")), str(start_before.get("reason")), str(start_after.get("ok")), str(start_after.get("reason")), str(missing)])
	print("[STRATEGIC_INCOME] 성도 wood: start %d, after each of 8 turns %s; first turn with wood >= 300: %s" % [wood_start, str(per_turn), str(wood_300_turn)])
	_expect(wood_end - wood_start == 8 * 4 * 10, "5. 성도 gains seed 4 x 10 = 40 wood a turn for 8 real turns (+%d)" % (wood_end - wood_start))
	_expect(wood_end >= 300, "5. after 8 turns 성도 holds wood >= 300 (%d)" % wood_end)
	_expect(bool(start_after.get("ok", false)) and not missing.has("wood"), "5. after the 8 turns the siege research start check passes, nothing missing (%s, missing %s)" % [str(start_after.get("reason")), str(missing)])
	# the eight siege-blocked factions' fastest cities: measured wood income per turn and turns to 300
	var lines: Array[String] = ["[STRATEGIC_INCOME] siege-blocked factions, materials only (city | owner | wood seed | wood per turn | turns to 300 | AI research):"]
	for city_id in SIEGE_BLOCKED_CITIES:
		if not hud.has(city_id):
			lines.append("  %s | (not in CITY_HUD_DATA)" % city_id)
			continue
		var city: Dictionary = _main.call("_get_city_hud_entry", city_id)
		var income: Dictionary = Economy.new().calculate_city_income(city, {"season": "spring"}, 30)
		var wood := int(income.get("wood", 0))
		lines.append("  %s | %s | %d | %d | %s | 미적용" % [city_id, str(city.get("owner", "")), int((city.get("resource_seed", {}) as Dictionary).get("wood", 0)), wood, str(ceili(300.0 / wood)) if wood > 0 else "-"])
	print("\n".join(lines))


# ---------------------------------------------------------------- 7
func _check_save_load() -> void:
	var city_id := _capital()
	var states: Dictionary = _main.get("_city_runtime_states")
	var stock: Dictionary = (states[city_id] as Dictionary)["resource_stock"]
	stock["wood"] = 123
	stock["iron"] = 45
	stock["horses"] = 6
	var siege_wood := int(((_main.call("_get_city_hud_entry", SIEGE_CITY) as Dictionary).get("resource_stock", {}) as Dictionary).get("wood", 0))
	_expect(bool(_main.call("_save_worldmap_manual_slot_mvp")), "7. manual slot saved")
	await OldSave.load_through_system_menu(self, FileAccess.get_file_as_string(MANUAL_SAVE))
	_main = current_scene
	var loaded: Dictionary = (_main.call("_get_city_hud_entry", city_id) as Dictionary).get("resource_stock", {})
	var loaded_siege := int(((_main.call("_get_city_hud_entry", SIEGE_CITY) as Dictionary).get("resource_stock", {}) as Dictionary).get("wood", 0))
	_expect(int(loaded.get("wood", -1)) == 123 and int(loaded.get("iron", -1)) == 45 and int(loaded.get("horses", -1)) == 6,
		"7. after save + load %s keeps wood 123 / iron 45 / horses 6 (%s / %s / %s)" % [city_id, str(loaded.get("wood")), str(loaded.get("iron")), str(loaded.get("horses"))])
	_expect(loaded_siege == siege_wood and siege_wood >= 300, "7. 성도's earned wood is kept through save + load (%d -> %d)" % [siege_wood, loaded_siege])


# ---------------------------------------------------------------- helpers
func _capital() -> String:
	var ordered: Array = _main.call("_query_city_resource_service", "ordered_player_city_ids", [])
	return str(ordered[0]) if not ordered.is_empty() else ""


func _turn_args() -> Array:
	var state: Dictionary = _main.get("_player_state")
	return [int(state.get("turn_number", 1)), int(_main.call("_normalize_tax_level", state.get("tax_level", 30))),
		str(_main.call("_normalize_chancellor_policy_id", str(state.get("chancellor_policy_id", "balanced")))), _main.call("_calculate_active_chancellor_national_effects")]


func _production_income(city_id: String) -> Dictionary:
	var args := _turn_args()
	return _main.call("_calculate_player_city_production_income_mvp", city_id, args[0], args[1], args[2], args[3], {})


func _apply_production() -> void:
	var args := _turn_args()
	_main.call("_apply_player_city_production_for_world_turn_mvp", args[0], args[1], args[2], args[3], {})


func _new_game_world() -> void:
	_session.call("request_new_game", "player")
	change_scene_to_file(WORLDMAP_SCENE_PATH)
	for i in 20:
		await process_frame
	_main = current_scene


func _end_turn() -> void:
	var turn_controller = _main.call("_ensure_turn_controller")
	(_main.get("_player_state") as Dictionary)["pending_invasion_event"] = {}
	turn_controller.call("request_end_turn")
	turn_controller.call("finish_enemy_turn")
	(_main.get("_player_state") as Dictionary)["pending_invasion_event"] = {}
	_main.call("_clear_pending_invasion_event_mvp")


func _expect(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(label)
		push_error("[STRATEGIC_INCOME] FAIL: " + label)


func _finish() -> void:
	print("[STRATEGIC_INCOME] checks=%d failures=%s" % [_checks, str(_failures)])
	quit(0 if _failures.is_empty() else 1)
