extends SceneTree

# Queue 75 [AI_INVASION_75] (김작 12-08 11:16, Drive 314; 승인 11:25 / 11:52): the AI invasion rule of the whole map.
# Real WorldMap.tscn, new game as 조선. Numbers: officer_actions_tuning.json "ai_invasion".
#  1. the arithmetic: 199 / 200 troops, 1.29 / 1.30 times the defence, 1 / 2 free officers, turn 5 / 6,
#     the order of two targets (lower defence / own troops first, an empty city first on a tie)
#  2. the same boundaries in the world, on a real source city: troops 199 / 200 against an empty city, food and gold,
#     free officers 1 / 2 (the others dispatched), 1299 / 1300 against a garrison of 1000
#  3. the expedition is what the food carries: 2000 troops with food for 300 send 300, the rest stays at home
#  4. 남한 (영남 광주, one road) invades the empty 장사 through the existing automatic battle; the militia leader leaves
#     no trace; no faction but the old four is shut out any more
#  5. the turn: nothing on turns 1 - 5, one invasion a faction a turn at most, the report queue is folded
#  6. a seeded 10-turn run of the real turn end, printed as a table

const WORLDMAP_SCENE_PATH := "res://WorldMap.tscn"
const Policy := preload("res://scripts/worldmap/ai/ai_invasion_policy.gd")
const Militia := preload("res://scripts/worldmap/military/empty_city_militia.gd")
const SOUTHERN_HAN := "southern_han"
const SOUTHERN_HAN_CITY := "lingnan"
const CHANGSHA := "changsha"

var _checks := 0
var _failures: Array[String] = []
var _main: Node


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	_expect(bool(root.get_node("/root/GameSession").call("request_new_game", "player")), "new game requested")
	_expect(change_scene_to_file(WORLDMAP_SCENE_PATH) == OK, "WorldMap scene transition starts")
	for i in 8:
		await process_frame
	_main = current_scene
	_expect(_main != null and _main.scene_file_path == WORLDMAP_SCENE_PATH, "WorldMap scene loaded")
	if _main == null:
		_finish()
		return
	WorldMapAiOfficerTurn.set_seed(_main, 75)
	seed(75)
	_check_arithmetic()
	_check_world_boundaries()
	_check_food_cap_and_southern_han()
	_check_turn_rules()
	_simulate(10)
	_finish()


# ---------------------------------------------------------------- 1
func _check_arithmetic() -> void:
	_expect(Policy.min_source_troops() == 200 and is_equal_approx(Policy.strength_ratio(), 1.3) and Policy.min_officers() == 2
		and Policy.leave_officers() == 1 and Policy.peace_turns() == 5 and Policy.min_gold() == 100 and Policy.per_faction_per_turn() == 1,
		"1. the tuning numbers are the order's draft (200, 1.3, 2 / 1 officers, 5 turns, gold 100, one a turn)")
	_expect(not Policy.has_strength(199, 100) and Policy.has_strength(200, 100), "1. 199 troops are not enough, 200 are (empty city, militia 100)")
	_expect(Policy.troops_needed(100) == 200 and Policy.troops_needed(1000) == 1300, "1. needed: 200 against 100, 1300 against 1000")
	_expect(not Policy.has_strength(1290, 1000) and not Policy.has_strength(1299, 1000) and Policy.has_strength(1300, 1000), "1. 1.29 times is not enough, 1.30 times is")
	_expect(Policy.expedition_needed(100) == 130 and Policy.expedition_needed(1000) == 1300, "1. the expedition needs 130 against 100, 1300 against 1000")
	_expect(not Policy.has_officers(1) and Policy.has_officers(2), "1. one free officer is not enough, two are (one stays)")
	_expect(Policy.is_peace_turn(1) and Policy.is_peace_turn(5) and not Policy.is_peace_turn(6), "1. turns 1 - 5 are protected, turn 6 is not")
	var weak := {"attacker_city_id": "a", "defender_city_id": "weak", "ratio": Policy.target_ratio(400, 100), "empty": false}
	var strong := {"attacker_city_id": "a", "defender_city_id": "strong", "ratio": Policy.target_ratio(400, 300), "empty": true}
	_expect(Policy.is_better(weak, strong) and not Policy.is_better(strong, weak), "1. the lower defence / own troops is picked first")
	var owned := {"attacker_city_id": "a", "defender_city_id": "aaa", "ratio": 0.25, "empty": false}
	var empty := {"attacker_city_id": "a", "defender_city_id": "zzz", "ratio": 0.25, "empty": true}
	_expect(Policy.is_better(empty, owned) and not Policy.is_better(owned, empty), "1. on a tie the empty city is picked first")


# ---------------------------------------------------------------- 2
func _check_world_boundaries() -> void:
	# a source with an empty neighbour and at least three free officers
	var source := ""
	var empty_target := ""
	var garrison_source := ""
	var garrison_target := ""
	var player := str(_main.call("_get_current_player_faction_id"))
	for faction_id in _main.call("_get_enemy_faction_ids_for_turn_mvp"):
		for city_id in _main.call("_get_enemy_owned_city_ids_for_faction", faction_id):
			if Policy.free_officer_ids(_main, city_id).size() < 3:
				continue
			for neighbor_id in _main.call("_get_city_neighbors_mvp", city_id):
				var owner := str(_main.call("_get_city_owner_id_for_battle_context", neighbor_id))
				if source.is_empty() and Militia.is_militia_city(_main, str(neighbor_id)):
					source = city_id
					empty_target = str(neighbor_id)
				elif garrison_source.is_empty() and city_id != source and not owner.is_empty() and owner != player and owner != str(faction_id) and not (_main.call("_get_t03_eligible_city_hero_ids", neighbor_id) as Array).is_empty():
					garrison_source = city_id
					garrison_target = str(neighbor_id)
	_expect(not source.is_empty() and not garrison_source.is_empty(), "2. a source next to an empty city (%s -> %s) and one next to a garrison (%s -> %s)" % [source, empty_target, garrison_source, garrison_target])
	if source.is_empty() or garrison_source.is_empty():
		return
	_expect(Policy.defence_of(_main, empty_target) == 100, "2. an empty city counts as the full militia, 100")
	_main.call("_set_city_runtime_troops", empty_target, 40)
	_expect(Policy.defence_of(_main, empty_target) == 100, "2. a cut-down militia (40) still counts as 100")
	_main.call("_set_city_runtime_troops", empty_target, 100)
	_stock(source, 500, 500)
	_main.call("_set_city_runtime_troops", source, 199)
	_expect(Policy.block_reason(_main, source, empty_target) == Policy.REASON_TROOPS, "2. 199 troops: refused for troops (%s)" % Policy.block_reason(_main, source, empty_target))
	_main.call("_set_city_runtime_troops", source, 200)
	_expect(Policy.block_reason(_main, source, empty_target) == Policy.REASON_OK, "2. 200 troops: open (%s)" % Policy.block_reason(_main, source, empty_target))
	_stock(source, 500, 129)
	_expect(Policy.block_reason(_main, source, empty_target) == Policy.REASON_FOOD, "2. food for 129: the expedition is below 130, refused for food (%s)" % Policy.block_reason(_main, source, empty_target))
	_stock(source, 500, 130)
	_expect(Policy.block_reason(_main, source, empty_target) == Policy.REASON_OK and Policy.expedition_troops(_main, source) == 130, "2. food for 130: open, 130 go (%d)" % Policy.expedition_troops(_main, source))
	_stock(source, 99, 500)
	_expect(Policy.block_reason(_main, source, empty_target) == Policy.REASON_GOLD, "2. gold 99: refused for gold (%s)" % Policy.block_reason(_main, source, empty_target))
	_stock(source, 100, 500)
	_expect(Policy.block_reason(_main, source, empty_target) == Policy.REASON_OK, "2. gold 100: open (%s)" % Policy.block_reason(_main, source, empty_target))
	# officers: dispatch all but one, then all but two
	var free := Policy.free_officer_ids(_main, source)
	var seat := WorldMapAiOfficerTurn.chancellor_id(_main, str(_main.call("_get_city_owner_id_for_battle_context", source)))
	_expect(not free.has(seat), "2. the chancellor is not a free officer (%s)" % seat)
	_dispatch(free.slice(1))
	_expect(Policy.free_officer_ids(_main, source).size() == 1 and Policy.block_reason(_main, source, empty_target) == Policy.REASON_OFFICERS, "2. one free officer: refused for officers (%s)" % Policy.block_reason(_main, source, empty_target))
	_release(free)
	_dispatch(free.slice(2))
	_expect(Policy.free_officer_ids(_main, source).size() == 2 and Policy.block_reason(_main, source, empty_target) == Policy.REASON_OK and Policy.expedition_officer_ids(_main, source).size() == 1,
		"2. two free officers: open, one goes and one stays (%s)" % Policy.block_reason(_main, source, empty_target))
	_release(free)
	# 1.29 / 1.30 against a garrison of 1000
	_main.call("_set_city_runtime_troops", garrison_target, 1000)
	_stock(garrison_source, 5000, 5000)
	_main.call("_set_city_runtime_troops", garrison_source, 1299)
	_expect(Policy.block_reason(_main, garrison_source, garrison_target) == Policy.REASON_RATIO, "2. 1299 against 1000: refused for the ratio (%s)" % Policy.block_reason(_main, garrison_source, garrison_target))
	_main.call("_set_city_runtime_troops", garrison_source, 1301)
	var open_reason := Policy.block_reason(_main, garrison_source, garrison_target)
	var can_lead := Policy.expedition_troops(_main, garrison_source)
	_expect(open_reason == (Policy.REASON_OK if can_lead >= 1300 else Policy.REASON_FOOD), "2. 1301 against 1000 (1300 go): open when the officers can lead 1300 (%s, lead %d)" % [open_reason, can_lead])
	_expect(not Policy.is_pair_eligible(_main, garrison_source, garrison_source) and not Policy.is_pair_eligible(_main, "", garrison_target) and not Policy.is_pair_eligible(_main, "hanseong", garrison_target),
		"2. its own city, an unknown city and a player source are no pair")


# ---------------------------------------------------------------- 3, 4
func _check_food_cap_and_southern_han() -> void:
	_expect(str(_main.call("_get_city_owner_id_for_battle_context", SOUTHERN_HAN_CITY)) == SOUTHERN_HAN and Militia.is_militia_city(_main, CHANGSHA),
		"4. 남한 holds 영남 광주 and 장사 is empty")
	_expect((_main.call("_get_city_neighbors_mvp", SOUTHERN_HAN_CITY) as Array) == [CHANGSHA], "4. 영남 광주 has one road, to 장사 %s" % str(_main.call("_get_city_neighbors_mvp", SOUTHERN_HAN_CITY)))
	_main.call("_set_city_runtime_troops", SOUTHERN_HAN_CITY, 2000)
	_stock(SOUTHERN_HAN_CITY, 1000, 300)
	_expect(Policy.expedition_troops(_main, SOUTHERN_HAN_CITY) == 300, "3. 2000 troops with food for 300: 300 go (%d)" % Policy.expedition_troops(_main, SOUTHERN_HAN_CITY))
	var pick := Policy.pick_for_faction(_main, SOUTHERN_HAN)
	_expect(str(pick.get("attacker_city_id", "")) == SOUTHERN_HAN_CITY and str(pick.get("defender_city_id", "")) == CHANGSHA and bool(pick.get("empty", false)),
		"4. 남한's invasion is 영남 광주 -> 장사 %s" % str(pick))
	var pairs := Policy.invasion_pairs(_main)
	var index := -1
	var owners := {}
	for i in pairs.size():
		owners[str(pairs[i].attacker_owner)] = int(owners.get(str(pairs[i].attacker_owner), 0)) + 1
		if str(pairs[i].attacker_owner) == SOUTHERN_HAN:
			index = i
	_expect(index >= 0, "4. 남한 is in the turn's invasion list")
	_expect(owners.values().all(func(count): return int(count) == 1), "5. the turn's list holds one invasion a faction at most %s" % str(owners))
	var outside_old_four := pairs.filter(func(pair): return not ["hanseong", "pyeongyang", "sabi", "gyeongju"].has(str(pair.attacker_city_id)) or not ["hanseong", "pyeongyang", "sabi", "gyeongju"].has(str(pair.defender_city_id)))
	_expect(not outside_old_four.is_empty(), "4. invasions outside the old four cities are in the list (%d of %d)" % [outside_old_four.size(), pairs.size()])
	if index < 0:
		return
	# the battle, through the turn's own entry (turn 6 = the first turn after the protection)
	var state: Dictionary = _main.get("_player_state")
	var turn_before := int(state.get("turn_number", 1))
	state["turn_number"] = 6
	var event: Dictionary = _main.call("_roll_enemy_invasion_event_mvp", 0.0, index)
	var result := Policy.last_result(_main)
	var automatic: Array = result.get("automatic", [])
	_expect(int(result.get("planned", 0)) == 1 and automatic.size() == 1 and bool(event.get("resolved_automatically", false)), "4. 남한 -> 장사 is resolved as one automatic battle %s" % str(result))
	if automatic.size() == 1:
		_expect(str(automatic[0].attacker_city_id) == SOUTHERN_HAN_CITY and str(automatic[0].defender_city_id) == CHANGSHA and str(automatic[0].winner) == "attacker", "4. 300 against the militia of 100: the attacker wins %s" % str(automatic[0]))
	_expect(str(_main.call("_get_city_owner_id_for_battle_context", CHANGSHA)) == SOUTHERN_HAN, "4. 장사 is 남한's")
	_expect(int(_main.call("_get_city_troops_for_battle_context", SOUTHERN_HAN_CITY)) == 1700, "3. the 1700 that did not go are still at home (%d)" % int(_main.call("_get_city_troops_for_battle_context", SOUTHERN_HAN_CITY)))
	_expect(int(_main.call("_get_city_troops_for_battle_context", CHANGSHA)) > 0 and int(_main.call("_get_city_troops_for_battle_context", CHANGSHA)) <= 300, "4. the surviving expedition garrisons 장사 (%d)" % int(_main.call("_get_city_troops_for_battle_context", CHANGSHA)))
	_expect(not (_main.call("_get_t03_eligible_city_hero_ids", SOUTHERN_HAN_CITY) as Array).is_empty() and not (_main.call("_get_t03_eligible_city_hero_ids", CHANGSHA) as Array).is_empty(), "4. officers stand in both cities after the capture")
	_expect(not Militia.is_militia_city(_main, CHANGSHA), "4. 장사 has no militia any more")
	var hero_states: Dictionary = _main.get("_hero_runtime_states")
	_expect(not hero_states.has(Militia.LEADER_ID) and not JSON.stringify(state).contains(Militia.LEADER_ID), "4. the militia leader left no trace (no hero state, nowhere in the player state)")
	_expect(not bool(_main.call("_has_pending_invasion_event_mvp")), "4. an automatic battle leaves no pending defence event")
	state = _main.get("_player_state")
	state["turn_number"] = turn_before
	state["t03_automatic_battle_reports"] = []


# ---------------------------------------------------------------- 5
func _check_turn_rules() -> void:
	var state: Dictionary = _main.get("_player_state")
	var turn_before := int(state.get("turn_number", 1))
	var snapshot := _world_snapshot()
	for turn in [1, 5]:
		state["turn_number"] = turn
		var event: Dictionary = _main.call("_roll_enemy_invasion_event_mvp", 0.0, -1)
		_expect(event.is_empty() and bool(Policy.last_result(_main).get("peace", false)) and int(Policy.last_result(_main).get("planned", -1)) == 0, "5. turn %d: no invasion (protected)" % turn)
	_expect(_world_snapshot() == snapshot, "5. the protected turns change nothing in the world")
	state["turn_number"] = turn_before


# ---------------------------------------------------------------- 6
func _simulate(turns: int) -> void:
	var lines: Array[String] = ["[AI_INVASION_75] seeded run (seed 75), real turn end: turn | ms | planned | automatic | captured | empty targets | player event | skipped | empty cities left"]
	var total := 0
	var captured_total := 0
	var early := 0
	var slowest := 0
	var report_overflow := 0
	for i in turns:
		var state: Dictionary = _main.get("_player_state")
		var turn := int(state.get("turn_number", 1))
		var started := Time.get_ticks_msec()
		_end_turn()
		var ms := Time.get_ticks_msec() - started
		slowest = maxi(slowest, ms)
		var result := Policy.last_result(_main)
		var automatic: Array = result.get("automatic", [])
		var captured := automatic.filter(func(row): return str(row.winner) == "attacker").size()
		var empty_targets := automatic.filter(func(row): return str(row.defender_owner).is_empty()).size()
		var owners := {}
		for row in automatic:
			owners[str(row.attacker_owner)] = int(owners.get(str(row.attacker_owner), 0)) + 1
		_expect(owners.values().all(func(count): return int(count) == 1), "5. turn %d: one invasion a faction at most %s" % [turn, str(owners)])
		if int(result.get("reports_shown", 0)) > Policy.max_reports_per_turn():
			report_overflow += 1
		if turn <= Policy.peace_turns():
			early += int(result.get("planned", 0))
		total += automatic.size() + (0 if (result.get("player_event", {}) as Dictionary).is_empty() else 1)
		captured_total += captured
		var player_event: Dictionary = result.get("player_event", {})
		lines.append("  %d | %d | %d | %d | %d | %d | %s | %d | %d" % [turn, ms, int(result.get("planned", 0)), automatic.size(), captured, empty_targets,
			("%s -> %s" % [player_event.get("attacker_city_id", ""), player_event.get("defender_city_id", "")]) if not player_event.is_empty() else "-",
			(result.get("skipped", []) as Array).size(), _empty_city_count()])
	lines.append("[AI_INVASION_75] total invasions %d, captured %d, slowest turn %d ms" % [total, captured_total, slowest])
	print("\n".join(lines))
	_expect(early == 0, "6. no invasion is planned on a protected turn in the run (%d)" % early)
	_expect(total >= 1, "6. the AI invades within %d turns (%d invasions)" % [turns, total])
	_expect(report_overflow == 0, "5. a turn shows at most %d automatic battle reports" % Policy.max_reports_per_turn())


# ---------------------------------------------------------------- helpers
func _stock(city_id: String, gold: int, food: int) -> void:
	_main.call("_ensure_city_supply_resource_defaults", city_id)
	var city: Dictionary = _main.call("_get_mutable_city_runtime_state", city_id)
	var stock: Dictionary = (city.get("resource_stock", {}) as Dictionary).duplicate(true)
	stock["gold"] = gold
	stock["rice"] = food
	stock["barley"] = 0
	stock["seafood"] = 0
	stock["salt"] = 500
	city["resource_stock"] = stock
	_main.call("_refresh_city_hud_data_bindings")


func _dispatch(hero_ids: Array) -> void:
	var state: Dictionary = _main.get("_player_state")
	var records: Dictionary = (state.get(WorldMapOfficerDispatch.STATE_KEY, {}) as Dictionary).duplicate(true)
	for hero_id in hero_ids:
		records[str(hero_id)] = {"busy_until_turn": WorldMapOfficerDispatch.current_turn(_main) + 3, "command": "develop"}
	state[WorldMapOfficerDispatch.STATE_KEY] = records


func _release(hero_ids: Array) -> void:
	for hero_id in hero_ids:
		WorldMapOfficerDispatch.release(_main, str(hero_id))


func _world_snapshot() -> String:
	var rows: Array[String] = []
	var hud: Dictionary = _main.get("CITY_HUD_DATA")
	for city_id in hud.keys():
		rows.append("%s:%s:%d" % [city_id, _main.call("_get_city_owner_id_for_battle_context", city_id), int(_main.call("_get_city_troops_for_battle_context", city_id))])
	rows.sort()
	return ",".join(rows)


func _empty_city_count() -> int:
	var count := 0
	var hud: Dictionary = _main.get("CITY_HUD_DATA")
	for city_id in hud.keys():
		if str(_main.call("_get_city_owner_id_for_battle_context", str(city_id))).is_empty():
			count += 1
	return count


func _end_turn() -> void:
	var state: Dictionary = _main.get("_player_state")
	var turn_controller = _main.call("_ensure_turn_controller")
	state["pending_invasion_event"] = {}
	turn_controller.call("request_end_turn")
	turn_controller.call("finish_enemy_turn")
	state = _main.get("_player_state")
	state["pending_invasion_event"] = {}
	_main.call("_clear_pending_invasion_event_mvp")
	state["t03_automatic_battle_reports"] = []


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)
		push_error("[AI_INVASION_75] FAIL: %s" % message)


func _finish() -> void:
	print("[AI_INVASION_75] checks=%d failures=%s" % [_checks, str(_failures)])
	quit(0 if _failures.is_empty() else 1)
