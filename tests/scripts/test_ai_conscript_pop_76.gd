extends SceneTree

# Queue 76 [AI_CONSCRIPT_POP_76] (김작 12-08 11:16 "AI 모병도 플레이어와 똑같이 인구 감소", Drive 314).
# Real WorldMap.tscn, new game as 조선.
#  1. the numbers: conscript.population_per_troop 10, ai_conscript.min_population 8,000 (임시)
#  2. one function for both sides: WorldMapMilitaryController.conscript_by_population; the player's 모병 plan is that
#     function's answer for the plan's own "wanted" and population
#  3. one real enemy turn: every AI city that raised troops lost exactly raised x 10 people; an officer-led one raised
#     round(base x score / 150), one without an officer raised the existing reinforcement
#  4. the AI's floor: at 7,999 people a city raises nothing (the existing reinforcement of the turn is taken back,
#     no officer is sent, the population stays); at 8,000 it raises troops and pays for them.
#     redirect_when_blocked (임시 1): the faction raises that turn's troops in its most populous other city instead;
#     a faction with no other city above the floor raises nothing
#  5. with too few people only as many troops as the population allows (floor lowered for the check)
#  6. the player is untouched: a 조선 city's population and troops do not change in the AI's step, and the player's
#     own 모병 has no floor
#  7. a 12-turn run of the real turn end: over all AI cities the population fell by exactly 10 x the troops the AI
#     raised, less the people who grew back at the turn ends (queue 79); no city raised troops below the floor;
#     no population is negative
# The 30-turn table of the report: tools/measure_ai_conscript_pop_76.gd (not in CI - 30 real turns are too long).

const WORLDMAP_SCENE_PATH := "res://WorldMap.tscn"
const PLAYER_CITY := "hanseong"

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
	WorldMapAiOfficerTurn.set_seed(_main, 76)
	seed(76)
	_check_numbers_and_function()
	_check_floor_and_limit()
	_check_turns(12)
	_finish()


# ---------------------------------------------------------------- 1, 2
func _check_numbers_and_function() -> void:
	_expect(WorldMapMilitaryController.get_population_per_troop() == 10 and WorldMapAiOfficerTurn.min_population() == 8000, "1. 10 people a troop, AI floor 8,000")
	var plenty := WorldMapMilitaryController.conscript_by_population(100, 30000)
	var few := WorldMapMilitaryController.conscript_by_population(100, 505)
	var none := WorldMapMilitaryController.conscript_by_population(100, 9)
	_expect(int(plenty.amount) == 100 and int(plenty.population_cost) == 1000, "2. 100 troops from 30,000 people cost 1,000 %s" % str(plenty))
	_expect(int(few.amount) == 50 and int(few.population_cost) == 500, "2. 505 people give 50 troops for 500 %s" % str(few))
	_expect(int(none.amount) == 0 and int(none.population_cost) == 0, "2. 9 people give nothing %s" % str(none))
	var military = _main.call("_ensure_military_controller")
	var plan: Dictionary = military.call("get_recruit_plan", PLAYER_CITY, 100)
	var same := WorldMapMilitaryController.conscript_by_population(int(plan.get("wanted", 0)), int(plan.get("population", 0)))
	_expect(bool(plan.get("ok", false)) and int(plan.amount) == int(same.amount) and int(plan.population_cost) == int(same.population_cost), "2. the player's 모병 plan is the same function's answer %s / %s" % [str(plan), str(same)])


# ---------------------------------------------------------------- 4, 5
func _check_floor_and_limit() -> void:
	var faction_id := ""
	var city_id := ""
	for candidate in _main.call("_get_enemy_faction_ids_for_turn_mvp"):
		for candidate_city in _main.call("_get_enemy_owned_city_ids_for_faction", candidate):
			if WorldMapAiOfficerTurn.free_officers(_main, str(candidate), str(candidate_city)).size() >= 2:
				faction_id = str(candidate)
				city_id = str(candidate_city)
				break
		if not city_id.is_empty():
			break
	_expect(not city_id.is_empty(), "4. an AI city with free officers (%s, %s)" % [faction_id, city_id])
	if city_id.is_empty():
		return
	var rows := WorldMapAiOfficerTurn.officers(_main, faction_id)
	var seat := WorldMapAiOfficerTurn.chancellor_id(_main, faction_id)
	var before := _troops(city_id)
	var leader: Dictionary = WorldMapAiOfficerTurn.best(WorldMapAiOfficerTurn.free_officers(_main, faction_id, city_id), ["leadership", "martial"])
	# below the floor (redirect switched off: the order's rule alone)
	var tuning := WorldMapOfficerDispatch.tuning()
	var block: Dictionary = tuning.get("ai_conscript", {})
	_expect(WorldMapAiOfficerTurn.redirect_when_blocked(), "4. redirect_when_blocked is 1 in the tuning file")
	block["redirect_when_blocked"] = 0
	_put(city_id, before + 60, 7999)
	var step := {"sent": {}, "cities_changed": false, "population": []}
	var row: Dictionary = WorldMapAiOfficerTurn._conscript(_main, faction_id, {"city_id": city_id, "delta": 60, "before_troops": before}, rows, seat, step, true)
	var note: Dictionary = (step.population as Array)[0] if not (step.population as Array).is_empty() else {}
	_expect(row.is_empty() and (step.sent as Dictionary).is_empty() and _troops(city_id) == before and _population(city_id) == 7999 and bool(note.get("blocked", false)) and int(note.get("amount", -1)) == 0,
		"4. 7,999 people: nothing raised, the turn's reinforcement taken back, no officer sent, population kept (troops %d, %s)" % [_troops(city_id), str(note)])
	# at the floor, led by an officer
	_put(city_id, before + 60, 8000)
	step = {"sent": {}, "cities_changed": false, "population": []}
	row = WorldMapAiOfficerTurn._conscript(_main, faction_id, {"city_id": city_id, "delta": 60, "before_troops": before}, rows, seat, step, true)
	var expected := WorldMapMilitaryController.get_recruit_amount_for_score(60, int(leader.score))
	_expect(str(row.get("officer_id", "")) == str(leader.hero_id) and int(row.get("amount", 0)) == expected and _troops(city_id) == before + expected and _population(city_id) == 8000 - expected * 10
		and int(row.get("population_before", 0)) == 8000 and int(row.get("population_after", 0)) == 8000 - expected * 10 and (step.sent as Dictionary).has(str(leader.hero_id)),
		"4. 8,000 people: %s leads, %d troops for %d people (troops %d, population %d)" % [str(leader.hero_id), expected, expected * 10, _troops(city_id), _population(city_id)])
	# no command left: nobody leads, the reinforcement stays and still pays
	_put(city_id, before + 60, 20000)
	step = {"sent": {}, "cities_changed": false, "population": []}
	row = WorldMapAiOfficerTurn._conscript(_main, faction_id, {"city_id": city_id, "delta": 60, "before_troops": before}, rows, seat, step, false)
	_expect(row.is_empty() and (step.sent as Dictionary).is_empty() and _troops(city_id) == before + 60 and _population(city_id) == 20000 - 600, "4. without an officer: the reinforcement of 60 stays and costs 600 people (troops %d, population %d)" % [_troops(city_id), _population(city_id)])
	# too few people (the floor lowered for this check only)
	block["min_population"] = 0
	_put(city_id, before + 60, 255)
	step = {"sent": {}, "cities_changed": false, "population": []}
	row = WorldMapAiOfficerTurn._conscript(_main, faction_id, {"city_id": city_id, "delta": 60, "before_troops": before}, rows, seat, step, false)
	_expect(_troops(city_id) == before + 25 and _population(city_id) == 5, "5. 255 people: only 25 troops, 5 people left (troops %d, population %d)" % [_troops(city_id), _population(city_id)])
	block["min_population"] = 8000
	block["redirect_when_blocked"] = 1
	_expect(WorldMapAiOfficerTurn.min_population() == 8000 and WorldMapAiOfficerTurn.redirect_when_blocked(), "5. the floor is 8,000 and the redirect is on again")
	_put(city_id, before, 30000)
	# redirect: a faction with two cities raises in the other one; a faction with one city raises nothing
	var two := ""
	var one := ""
	for candidate in _main.call("_get_enemy_faction_ids_for_turn_mvp"):
		var owned: Array = _main.call("_get_enemy_owned_city_ids_for_faction", candidate)
		if owned.size() >= 2 and two.is_empty():
			two = str(candidate)
		elif owned.size() == 1 and one.is_empty():
			one = str(candidate)
	_expect(not two.is_empty() and not one.is_empty(), "4. a faction with two cities (%s) and one with a single city (%s)" % [two, one])
	if two.is_empty() or one.is_empty():
		return
	var owned_two: Array = _main.call("_get_enemy_owned_city_ids_for_faction", two)
	var low := str(owned_two[0])
	var low_population := _population(low)
	var low_troops := _troops(low)
	_put(low, low_troops + 60, 7999)
	var other := WorldMapAiOfficerTurn.most_populous_city(_main, two, low)
	var other_troops := _troops(other)
	var other_population := _population(other)
	step = {"sent": {}, "cities_changed": false, "population": []}
	row = WorldMapAiOfficerTurn._conscript(_main, two, {"city_id": low, "delta": 60, "before_troops": low_troops}, WorldMapAiOfficerTurn.officers(_main, two), WorldMapAiOfficerTurn.chancellor_id(_main, two), step, true)
	var raised := _troops(other) - other_troops
	_expect(not other.is_empty() and _troops(low) == low_troops and _population(low) == 7999 and raised > 0 and _population(other) == other_population - raised * 10 and (step.population as Array).size() == 2
		and str((step.population as Array)[0].get("redirected_to", "")) == other and str(row.get("city_id", other)) == other,
		"4. redirect: %s (7,999 people) raises nothing, %s raises %d troops for %d people instead %s" % [low, other, raised, raised * 10, str(step.population)])
	_put(low, low_troops, low_population)
	var single := str((_main.call("_get_enemy_owned_city_ids_for_faction", one) as Array)[0])
	var single_population := _population(single)
	var single_troops := _troops(single)
	_put(single, single_troops + 60, 7999)
	step = {"sent": {}, "cities_changed": false, "population": []}
	row = WorldMapAiOfficerTurn._conscript(_main, one, {"city_id": single, "delta": 60, "before_troops": single_troops}, WorldMapAiOfficerTurn.officers(_main, one), WorldMapAiOfficerTurn.chancellor_id(_main, one), step, true)
	_expect(row.is_empty() and _troops(single) == single_troops and (step.population as Array).size() == 1 and str((step.population as Array)[0].get("redirected_to", "x")).is_empty(), "4. a faction with one city below the floor raises nothing (%s) %s" % [single, str(step.population)])
	_put(single, single_troops, single_population)


# ---------------------------------------------------------------- 3, 6, 7
func _check_turns(turns: int) -> void:
	var lines: Array[String] = ["[AI_CONSCRIPT_POP_76] real turn ends (seed 76): turn | AI cities that raised troops | led by an officer | troops raised | population spent | cities below the floor | AI population total"]
	var player_population := _population(PLAYER_CITY)
	var total_raised := 0
	var total_regrown := 0   # queue 79: the people the turn ends gave back to the AI's and the empty cities
	var start_total := _ai_population_total()
	var wrong: Array = []
	var below_floor_raised: Array = []
	var first_turn_rows := 0
	for i in turns:
		var before := {}
		for city_id in _main.get("CITY_HUD_DATA"):
			before[str(city_id)] = [_troops(str(city_id)), _population(str(city_id))]
		var turn := int((_main.get("_player_state") as Dictionary).get("turn_number", 1))
		var player_troops := _troops(PLAYER_CITY)
		_end_turn()
		var result := WorldMapAiOfficerTurn.last_result(_main)
		var led := {}
		for row in result.get("results", []):
			if str(row.command) == "conscript":
				led[str(row.city_id)] = row
		var raised := 0
		var spent := 0
		var blocked := 0
		var cities := 0
		for note in result.get("population", []):
			var city_id := str(note.city_id)
			if bool(note.blocked):
				blocked += 1
				if int(note.population_before) >= WorldMapAiOfficerTurn.min_population() or int(note.amount) != 0:
					wrong.append(note)
				continue
			cities += 1
			raised += int(note.amount)
			spent += int(note.population_before) - int(note.population_after)
			if int(note.population_before) < WorldMapAiOfficerTurn.min_population():
				below_floor_raised.append(note)
			if int(note.population_before) - int(note.population_after) != int(note.amount) * 10 or int(note.population_before) != int(before[city_id][1]):
				wrong.append(note)
			if led.has(city_id):
				var row: Dictionary = led[city_id]
				if int(row.amount) != mini(WorldMapMilitaryController.get_recruit_amount_for_score(int(row.base_amount), int(row.score)), int(floor(float(int(note.population_before)) / 10.0))) or int(row.amount) != int(note.amount):
					wrong.append(row)
		if i == 0:
			first_turn_rows = cities
			_expect(_troops(PLAYER_CITY) == player_troops and _population(PLAYER_CITY) == player_population, "6. 한성 is untouched by the AI's step (troops %d, population %d)" % [_troops(PLAYER_CITY), _population(PLAYER_CITY)])
		total_raised += raised
		var gains: Dictionary = WorldMapPopulationRegen.ledger(_main).get("gains", {})
		for city_id in gains:
			if not bool(_main.call("_is_city_owned_by_player_mvp", str(city_id))):
				total_regrown += int(gains[city_id])
		lines.append("  %d | %d | %d | %d | %d | %d | %d" % [turn, cities, led.size(), raised, spent, blocked, _ai_population_total()])
	print("\n".join(lines))
	_expect(first_turn_rows >= 40, "3. on the first turn %d AI cities raised troops and paid for them" % first_turn_rows)
	_expect(wrong.is_empty(), "3. every AI city that raised troops lost exactly raised x 10 people; officer-led ones follow the player's formula %s" % str(wrong.slice(0, 3)))
	_expect(below_floor_raised.is_empty(), "7. no city raised troops below the floor %s" % str(below_floor_raised.slice(0, 3)))
	_expect(start_total - _ai_population_total() == total_raised * 10 - total_regrown and total_raised > 0, "7. over %d turns the AI cities' population fell by exactly 10 x the %d troops raised, less the %d people who grew back (queue 79) (%d -> %d)" % [turns, total_raised, total_regrown, start_total, _ai_population_total()])
	var negative: Array = []
	for city_id in _main.get("CITY_HUD_DATA"):
		if _population(str(city_id)) < 0:
			negative.append(city_id)
	_expect(negative.is_empty(), "7. no population is negative %s" % str(negative))
	_expect(_population(PLAYER_CITY) == player_population, "6. 한성's population is the same after %d turns (%d)" % [turns, _population(PLAYER_CITY)])
	# the player has no floor
	var city: Dictionary = _main.call("_get_mutable_city_runtime_state", PLAYER_CITY)
	city["population"] = 5000
	var plan: Dictionary = _main.call("_ensure_military_controller").call("get_recruit_plan", PLAYER_CITY, 100)
	_expect(bool(plan.get("ok", false)) and int(plan.get("amount", 0)) > 0, "6. the player's 모병 has no floor: 5,000 people still give troops %s" % str(plan))
	city["population"] = player_population


# ---------------------------------------------------------------- helpers
## Population of every city that is not the player's (an owner change between AI factions keeps the people in the sum).
func _ai_population_total() -> int:
	var total := 0
	for city_id in _main.get("CITY_HUD_DATA"):
		if not bool(_main.call("_is_city_owned_by_player_mvp", str(city_id))):
			total += _population(str(city_id))
	return total


func _troops(city_id: String) -> int:
	return int(_main.call("_get_city_troops_for_battle_context", city_id))


func _population(city_id: String) -> int:
	return int((_main.call("_get_city_hud_entry", city_id) as Dictionary).get("population", 0))


func _put(city_id: String, troops: int, population: int) -> void:
	var city: Dictionary = _main.call("_get_mutable_city_runtime_state", city_id)
	city["troops"] = troops
	city["population"] = population


func _end_turn() -> void:
	var state: Dictionary = _main.get("_player_state")
	var turn_controller = _main.call("_ensure_turn_controller")
	state["pending_invasion_event"] = {}
	# the AI's invasions are queue 75's; here they would only move people between owners and make the test longer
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
		push_error("[AI_CONSCRIPT_POP_76] FAIL: %s" % message)


func _finish() -> void:
	print("[AI_CONSCRIPT_POP_76] checks=%d failures=%s" % [_checks, str(_failures)])
	quit(0 if _failures.is_empty() else 1)
