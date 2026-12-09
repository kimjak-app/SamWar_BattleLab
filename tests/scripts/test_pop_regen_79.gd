extends SceneTree

# Queue 79 [POP_REGEN_79] (김작 12-08 17:20 "A로 가자. 인구 회복 규칙을 새로 만들어", Drive 323 -> 326).
# Real WorldMap.tscn, new game as 조선.
#  1. the numbers: regen_rate 0.02, 민심 0 / 50 / 100 -> x0.5 / x1.0 / x1.5, no 민심 value -> x1.0 (임시)
#  2. the cap: the initial population; with the "인구 정책" research (+10%) the initial population x 1.1
#  3. a city that conscripted on the turn gains nothing (the pure rule, the player's real 모병, the AI's real turn)
#  4. an empty city (1,000 people at the start) grows back to 1,000 and no further
#  5. one function for the player's and the AI's cities: the same numbers give the same gain
#  6. a real turn end: 한성 below its initial population gains round(initial x 0.02 x (0.5 + 민심 / 100));
#     a second resolution of the same turn adds nothing
#  7. the save: the population, the initial population and "conscripted this turn" survive save -> load;
#     a save from before this queue (no ledger) loads and takes the loaded population as the initial one
#  8. the text next to the population: "+N/턴", "최대" at the cap
#  9. an 8-turn run of the real turn end: no city is above its cap, no AI city that raised troops on a turn grew on it
# The 30-turn table of the report: tools/measure_ai_conscript_pop_76.gd, the queue 76 tool and its conditions
# (POP_REGEN_RATE tries another rate; not in CI - 30 real turns are too long).

const WORLDMAP_SCENE_PATH := "res://WorldMap.tscn"
const PLAYER_CITY := "hanseong"
const POLICY_TECH := "nation_population_policy"

var _checks := 0
var _failures: Array[String] = []
var _main: Node
var EMPTY_CITY := ""   # the first city without an owner (1,000 people at the start)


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
	for city_id in _main.get("CITY_HUD_DATA"):
		if str(_main.call("_get_city_owner_id_for_battle_context", str(city_id))).is_empty():
			EMPTY_CITY = str(city_id)
			break
	WorldMapAiOfficerTurn.set_seed(_main, 79)
	seed(79)
	_check_rule()
	_check_world_start()
	_check_same_function()
	_check_real_turns()
	_check_player_conscript()
	_check_save()
	_check_run(8)
	_finish()


# ---------------------------------------------------------------- 1, 2, 3, 4 (the pure rule)
func _check_rule() -> void:
	_expect(is_equal_approx(WorldMapPopulationRegen.regen_rate(), 0.02), "1. regen_rate is 0.02 (%s)" % str(WorldMapPopulationRegen.regen_rate()))
	var multipliers := [WorldMapPopulationRegen.support_multiplier(0), WorldMapPopulationRegen.support_multiplier(50), WorldMapPopulationRegen.support_multiplier(100), WorldMapPopulationRegen.support_multiplier(WorldMapPopulationRegen.NO_SUPPORT)]
	_expect(is_equal_approx(multipliers[0], 0.5) and is_equal_approx(multipliers[1], 1.0) and is_equal_approx(multipliers[2], 1.5) and is_equal_approx(multipliers[3], 1.0), "1. 민심 0 / 50 / 100 / none -> x0.5 / x1.0 / x1.5 / x1.0 %s" % str(multipliers))
	var gains := [_gain(30000, 20000, 0), _gain(30000, 20000, 50), _gain(30000, 20000, 100), _gain(30000, 20000, WorldMapPopulationRegen.NO_SUPPORT)]
	_expect(gains == [300, 600, 900, 600], "1. 30,000 people at the start: +300 / +600 / +900 a turn at 민심 0 / 50 / 100, +600 without a 민심 value %s" % str(gains))
	_expect(_gain(20000, 100, 70) == 480 and _gain(80000, 100, 70) == 1920, "1. the gain follows the initial population, not the people left (%d, %d)" % [_gain(20000, 100, 70), _gain(80000, 100, 70)])
	# 2. the cap
	var near := WorldMapPopulationRegen.plan_for(30000, 29800, 50, 0.0, false)
	var full := WorldMapPopulationRegen.plan_for(30000, 30000, 50, 0.0, false)
	var over := WorldMapPopulationRegen.plan_for(30000, 31000, 50, 0.0, false)
	_expect(int(near.gain) == 200 and int(near.after) == 30000 and not bool(near.at_cap), "2. 29,800 of 30,000: only the 200 that are missing %s" % str(near))
	_expect(int(full.gain) == 0 and bool(full.at_cap) and int(full.cap) == 30000, "2. at 30,000 of 30,000 nothing is added %s" % str(full))
	_expect(int(over.gain) == 0 and int(over.after) == 31000, "2. a city above its cap is left alone %s" % str(over))
	var researched := WorldMapPopulationRegen.plan_for(30000, 30000, 50, 0.10, false)
	var researched_near := WorldMapPopulationRegen.plan_for(30000, 32900, 50, 0.10, false)
	_expect(int(researched.cap) == 33000 and int(researched.gain) == 600 and int(researched_near.gain) == 100 and int(researched_near.after) == 33000, "2. with the research (+10%%) the cap is 33,000 %s %s" % [str(researched), str(researched_near)])
	# 3. the conscription turn
	var conscripted := WorldMapPopulationRegen.plan_for(30000, 20000, 100, 0.0, true)
	_expect(int(conscripted.gain) == 0 and int(conscripted.after) == 20000 and bool(conscripted.conscripted), "3. a city that conscripted on the turn gains nothing %s" % str(conscripted))
	# 4. an empty city
	var empty := WorldMapPopulationRegen.plan_for(1000, 400, 50, 0.0, false)
	var empty_near := WorldMapPopulationRegen.plan_for(1000, 995, 50, 0.0, false)
	var empty_full := WorldMapPopulationRegen.plan_for(1000, 1000, 50, 0.0, false)
	_expect(int(empty.gain) == 20 and int(empty_near.after) == 1000 and int(empty_full.gain) == 0 and bool(empty_full.at_cap), "4. an empty city: +20 a turn up to 1,000 %s %s %s" % [str(empty), str(empty_near), str(empty_full)])


# ---------------------------------------------------------------- the world at the start
func _check_world_start() -> void:
	var wrong: Array = []
	var cities := 0
	for city_id in _main.get("CITY_HUD_DATA"):
		cities += 1
		var plan := WorldMapPopulationRegen.city_plan(_main, str(city_id))
		if WorldMapPopulationRegen.initial_population(_main, str(city_id)) != _population(str(city_id)) or int(plan.gain) != 0 or not bool(plan.at_cap):
			wrong.append(city_id)
	_expect(cities >= 56 and wrong.is_empty(), "2. new game: every one of the %d cities starts at its initial population, at the cap %s" % [cities, str(wrong.slice(0, 3))])
	_expect(bool(_main.call("_is_city_owned_by_player_mvp", PLAYER_CITY)) and str(_main.call("_get_city_owner_id_for_battle_context", EMPTY_CITY)).is_empty() and WorldMapPopulationRegen.initial_population(_main, EMPTY_CITY) == 1000,
		"4. %s is 조선's, %s is empty with 1,000 people (%d)" % [PLAYER_CITY, EMPTY_CITY, WorldMapPopulationRegen.initial_population(_main, EMPTY_CITY)])
	_expect(WorldMapPopulationRegen.label(_main, PLAYER_CITY) == "최대", "8. at the cap the text is 최대 (%s)" % WorldMapPopulationRegen.label(_main, PLAYER_CITY))


# ---------------------------------------------------------------- 5 (and 2, 4 in the world)
func _check_same_function() -> void:
	var ai_city := _ai_city()
	_expect(not ai_city.is_empty(), "5. an AI city (%s)" % ai_city)
	var saved := {}
	for city_id in [PLAYER_CITY, ai_city, EMPTY_CITY]:
		saved[city_id] = [_population(city_id), int(_city(city_id).get("publicSupport", 0))]
		var city := _mutable(city_id)
		city["population"] = int(WorldMapPopulationRegen.initial_population(_main, city_id) * 0.5)
		city["publicSupport"] = 60
	var expected := {}
	for city_id in [PLAYER_CITY, ai_city, EMPTY_CITY]:
		expected[city_id] = roundi(WorldMapPopulationRegen.initial_population(_main, city_id) * 0.02 * 1.1)
	var result := WorldMapPopulationRegen.apply_turn_end(_main, 9001)
	var gains: Dictionary = result.get("gains", {})
	_expect(int(gains.get(PLAYER_CITY, -1)) == int(expected[PLAYER_CITY]) and int(gains.get(ai_city, -1)) == int(expected[ai_city]) and int(gains.get(EMPTY_CITY, -1)) == 22,
		"5. 민심 60, half the people: the player's, the AI's and the empty city each gain round(initial x 0.02 x 1.1) (%s, expected %s)" % [str(gains), str(expected)])
	_expect(gains.size() == 3 and int(result.total) == int(expected[PLAYER_CITY]) + int(expected[ai_city]) + 22, "5. no other city changed (%d cities, +%d)" % [gains.size(), int(result.total)])
	var again := WorldMapPopulationRegen.apply_turn_end(_main, 9001)
	_expect(bool(again.get("repeated", false)) and int(again.total) == 0 and _population(EMPTY_CITY) == 522, "6. a second resolution of the same turn adds nothing (%s, %d)" % [str(again), _population(EMPTY_CITY)])
	_expect(WorldMapPopulationRegen.label(_main, EMPTY_CITY) == "+22/턴", "8. below the cap the text is +N/턴 (%s)" % WorldMapPopulationRegen.label(_main, EMPTY_CITY))
	# 2. the research raises the player's cap, not the AI's
	(_main.get("_player_state") as Dictionary)["national_domestic_tech_completed"] = {POLICY_TECH: true}
	var bonus := WorldMapPopulationRegen.research_bonus(_main, PLAYER_CITY)
	var initial := WorldMapPopulationRegen.initial_population(_main, PLAYER_CITY)
	_mutable(PLAYER_CITY)["population"] = initial
	_mutable(ai_city)["population"] = WorldMapPopulationRegen.initial_population(_main, ai_city)
	var player_plan := WorldMapPopulationRegen.city_plan(_main, PLAYER_CITY)
	var ai_plan := WorldMapPopulationRegen.city_plan(_main, ai_city)
	_expect(is_equal_approx(bonus, 0.10) and int(player_plan.cap) == roundi(initial * 1.1) and int(player_plan.gain) == roundi(initial * 0.02 * 1.1) and not bool(player_plan.at_cap),
		"2. 인구 정책 researched: 한성's cap is initial x 1.1 and it grows past the initial %d (%s)" % [initial, str(player_plan)])
	_expect(is_zero_approx(WorldMapPopulationRegen.research_bonus(_main, ai_city)) and int(ai_plan.gain) == 0 and bool(ai_plan.at_cap), "2. the AI city has no research: its cap stays the initial population (%s)" % str(ai_plan))
	WorldMapPopulationRegen.apply_turn_end(_main, 9002)
	_expect(_population(PLAYER_CITY) == initial + roundi(initial * 0.02 * 1.1), "2. the turn end adds past the initial population (%d -> %d)" % [initial, _population(PLAYER_CITY)])
	(_main.get("_player_state") as Dictionary)["national_domestic_tech_completed"] = {}
	for city_id in saved:
		var city := _mutable(city_id)
		city["population"] = int(saved[city_id][0])
		city["publicSupport"] = int(saved[city_id][1])


# ---------------------------------------------------------------- 6 (the real turn end)
func _check_real_turns() -> void:
	var initial := WorldMapPopulationRegen.initial_population(_main, PLAYER_CITY)
	_mutable(PLAYER_CITY)["population"] = initial - 5000
	_mutable(EMPTY_CITY)["population"] = 990
	_end_turn()
	var support := int(_city(PLAYER_CITY).get("publicSupport", -1))
	var expected := roundi(initial * 0.02 * (0.5 + support / 100.0))
	_expect(support >= 0 and _population(PLAYER_CITY) == initial - 5000 + expected, "6. a real turn end: 한성 (민심 %d) gains %d (%d -> %d)" % [support, expected, initial - 5000, _population(PLAYER_CITY)])
	_expect(_population(EMPTY_CITY) == 1000, "4. a real turn end: the empty city is back at 1,000 (%d)" % _population(EMPTY_CITY))
	var ledger := WorldMapPopulationRegen.ledger(_main)
	_expect(int((ledger.current as Dictionary).get(PLAYER_CITY, 0)) == _population(PLAYER_CITY) and int((ledger.gains as Dictionary).get(PLAYER_CITY, 0)) == expected, "7. the ledger holds the new population (%s)" % str((ledger.current as Dictionary).get(PLAYER_CITY)))


# ---------------------------------------------------------------- 3 (the player's real 모병)
func _check_player_conscript() -> void:
	var military = _main.call("_ensure_military_controller")
	var before := _population(PLAYER_CITY)
	_expect(not WorldMapPopulationRegen.label(_main, PLAYER_CITY).begins_with("+0") and WorldMapPopulationRegen.label(_main, PLAYER_CITY).ends_with("/턴"), "8. before the 모병 the text promises people (%s)" % WorldMapPopulationRegen.label(_main, PLAYER_CITY))
	_expect(bool(military.call("recruit_troops", PLAYER_CITY, 100)), "3. the player's 모병 in 한성 (%s)" % str((_main.get("_player_state") as Dictionary).get("last_recruitment_result", {})))
	var after := _population(PLAYER_CITY)
	_expect(after < before and WorldMapPopulationRegen.conscripted_on(_main, PLAYER_CITY, _turn()) and WorldMapPopulationRegen.label(_main, PLAYER_CITY) == "+0/턴", "3. the 모병 took people (%d -> %d); the text is +0/턴 (%s)" % [before, after, WorldMapPopulationRegen.label(_main, PLAYER_CITY)])
	_end_turn()
	_expect(_population(PLAYER_CITY) == after, "3. the turn of the 모병 adds nothing (%d -> %d)" % [after, _population(PLAYER_CITY)])
	_end_turn()
	_expect(_population(PLAYER_CITY) > after, "3. the next turn, without a 모병, adds people again (%d -> %d)" % [after, _population(PLAYER_CITY)])


# ---------------------------------------------------------------- 7 (the save)
func _check_save() -> void:
	var military = _main.call("_ensure_military_controller")
	var initial := WorldMapPopulationRegen.initial_population(_main, PLAYER_CITY)
	var ai_city := _ai_city()
	var ai_population := _population(ai_city)
	var ai_initial := WorldMapPopulationRegen.initial_population(_main, ai_city)
	_expect(ai_population < ai_initial, "7. the AI city has fewer people than at the start by now (%d of %d)" % [ai_population, ai_initial])
	_expect(bool(military.call("recruit_troops", PLAYER_CITY, 100)), "7. a 모병 before the save (%s)" % str((_main.get("_player_state") as Dictionary).get("last_recruitment_result", {})))
	var population := _population(PLAYER_CITY)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(_main.call("_serialize_worldmap_state")))
	_mutable(PLAYER_CITY)["population"] = 1
	_expect(bool(_main.call("_apply_worldmap_state", saved.duplicate(true))), "7. the save loads")
	_expect(_population(PLAYER_CITY) == population and population < initial and _population(ai_city) == ai_population, "7. after save -> load 한성 has %d people (%d), the AI city %d (%d)" % [_population(PLAYER_CITY), population, _population(ai_city), ai_population])
	_expect(WorldMapPopulationRegen.initial_population(_main, PLAYER_CITY) == initial and WorldMapPopulationRegen.initial_population(_main, ai_city) == ai_initial, "7. the initial populations are the saved ones (%d, %d)" % [WorldMapPopulationRegen.initial_population(_main, PLAYER_CITY), WorldMapPopulationRegen.initial_population(_main, ai_city)])
	_expect(WorldMapPopulationRegen.conscripted_on(_main, PLAYER_CITY, _turn()) and int(WorldMapPopulationRegen.city_plan(_main, PLAYER_CITY).gain) == 0, "7. the loaded game still knows 한성 conscripted on this turn")
	# an old save: no ledger
	var old_save: Dictionary = saved.duplicate(true)
	(old_save.player_state as Dictionary).erase(WorldMapPopulationRegen.STATE_KEY)
	_expect(bool(_main.call("_apply_worldmap_state", old_save)), "7. a save without the ledger loads")
	var loaded := _population(PLAYER_CITY)
	_expect(not (_main.get("_player_state") as Dictionary).has(WorldMapPopulationRegen.STATE_KEY) and loaded > 0, "7. the old save has no ledger and 한성 has people (%d)" % loaded)
	var plan := WorldMapPopulationRegen.city_plan(_main, PLAYER_CITY)
	_expect(WorldMapPopulationRegen.initial_population(_main, PLAYER_CITY) == loaded and int(plan.gain) == 0 and bool(plan.at_cap), "7. the old save: the loaded population is the initial one (%d) %s" % [loaded, str(plan)])
	_end_turn()
	_expect(_population(PLAYER_CITY) == loaded, "7. the old save plays on: a turn end at the cap adds nothing (%d)" % _population(PLAYER_CITY))


# ---------------------------------------------------------------- 9 (and 3 for the AI)
func _check_run(turns: int) -> void:
	var over_cap: Array = []
	var grew_on_conscript_turn: Array = []
	var grown := 0
	var lines: Array[String] = ["[POP_REGEN_79] turn | AI cities that raised troops | cities that grew | people gained"]
	for i in turns:
		var turn := _turn()
		_end_turn()
		var result := WorldMapAiOfficerTurn.last_result(_main)
		var ledger := WorldMapPopulationRegen.ledger(_main)
		var gains: Dictionary = ledger.get("gains", {})
		var raised := 0
		for row in result.get("population", []):
			if not bool(row.blocked) and int(row.amount) > 0:
				raised += 1
				if gains.has(str(row.city_id)) or _population(str(row.city_id)) != int(row.population_after):
					grew_on_conscript_turn.append("%s turn %d" % [str(row.city_id), turn])
		var total := 0
		for city_id in gains:
			total += int(gains[city_id])
		grown += gains.size()
		for city_id in _main.get("CITY_HUD_DATA"):
			if _population(str(city_id)) > WorldMapPopulationRegen.cap_for(WorldMapPopulationRegen.initial_population(_main, str(city_id)), WorldMapPopulationRegen.research_bonus(_main, str(city_id))):
				over_cap.append("%s turn %d" % [str(city_id), turn])
		lines.append("  %d | %d | %d | %d" % [turn, raised, gains.size(), total])
	print("\n".join(lines))
	_expect(grew_on_conscript_turn.is_empty(), "3. no AI city that raised troops on a turn grew on that turn %s" % str(grew_on_conscript_turn.slice(0, 3)))
	_expect(over_cap.is_empty(), "9. no city is above its cap over %d turns %s" % [turns, str(over_cap.slice(0, 3))])
	_expect(grown > 0, "9. cities grew back over %d turns (%d city-turns)" % [turns, grown])


# ---------------------------------------------------------------- helpers
func _gain(initial: int, population: int, support: int) -> int:
	return int(WorldMapPopulationRegen.plan_for(initial, population, support, 0.0, false).gain)


## The first AI city (by the game's own order) with at least 20,000 people at the start.
func _ai_city() -> String:
	for faction_id in _main.call("_get_enemy_faction_ids_for_turn_mvp"):
		for city_id in _main.call("_get_enemy_owned_city_ids_for_faction", faction_id):
			if WorldMapPopulationRegen.initial_population(_main, str(city_id)) >= 20000:
				return str(city_id)
	return ""


func _turn() -> int:
	return maxi(1, int((_main.get("_player_state") as Dictionary).get("turn_number", 1)))


func _city(city_id: String) -> Dictionary:
	return _main.call("_get_city_hud_entry", city_id)


func _mutable(city_id: String) -> Dictionary:
	return _main.call("_get_mutable_city_runtime_state", city_id)


func _population(city_id: String) -> int:
	return int(_city(city_id).get("population", 0))


func _end_turn() -> void:
	var state: Dictionary = _main.get("_player_state")
	var turn_controller = _main.call("_ensure_turn_controller")
	state["pending_invasion_event"] = {}
	# the AI's invasions are queue 75's; here they would only change owners and make the test longer
	state["enemy_invasion_roll_turn"] = maxi(1, int(state.get("turn_number", 1)))
	turn_controller.call("request_end_turn")
	turn_controller.call("finish_enemy_turn")
	state = _main.get("_player_state")
	state["pending_invasion_event"] = {}
	_main.call("_clear_pending_invasion_event_mvp")


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)
		push_error("[POP_REGEN_79] FAIL: %s" % message)


func _finish() -> void:
	print("[POP_REGEN_79] checks=%d failures=%s" % [_checks, str(_failures)])
	quit(0 if _failures.is_empty() else 1)
