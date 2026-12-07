extends SceneTree

# Queue 69 [CONSCRIPT_69]: 모병 sends an officer. Real WorldMap.tscn, new game, 한성.
#  1. numbers: officer_actions_tuning.json "conscript" (임시): raised = round(base x (지휘+무력) / 150), the
#     population falls by raised x 10; the officer is away busy_turns.conscript (1) turn
#  2. by score: the troops raised for each officer of the city = round(100 x score / 150); a higher score raises more
#  3. one 모병 through the existing request (main's handler -> the military controller): troops + raised, population
#     - raised x 10, gold - 100 and food - 50 as before, the officer dispatched, the result recorded
#  4. the city panel's own 모병 button (no officer chosen) sends the best free officer
#  5. population: with too few people only as many as the population allows; with none, no 모병 and nothing is paid
#  6. nobody free: no 모병, nothing is paid; the reason is told
#  7. window: the military popup shows what the chosen officer would raise and the result line tells the real numbers
#  8. the turn-end conscription (automatic) is unchanged: it neither needs an officer nor lowers the population

const WORLDMAP_SCENE_PATH := "res://WorldMap.tscn"
const TUNING := "res://data/worldmap/officer_actions_tuning.json"
const CITY := "hanseong"
const BASE := 100

var _checks := 0
var _failures: Array[String] = []
var _main: Node
var _military: Object


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var tuning: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TUNING))
	var rule: Dictionary = tuning.get("conscript", {})
	_expect(float(rule.get("score_divisor", 0)) == 150.0 and float(rule.get("population_per_troop", 0)) == 10.0 and WorldMapOfficerDispatch.busy_turns("conscript") == 1 and str(tuning.get("_note", "")).contains("임시"), "1. the numbers are in the tuning file (%s)" % str(rule))
	_expect(bool(root.get_node("/root/GameSession").call("request_new_game", "player")), "new game requested")
	_expect(change_scene_to_file(WORLDMAP_SCENE_PATH) == OK, "WorldMap scene transition starts")
	for i in 8:
		await process_frame
	_main = current_scene
	_expect(_main != null and _main.scene_file_path == WORLDMAP_SCENE_PATH, "WorldMap scene loaded")
	if _main == null:
		_finish()
		return
	_military = _main.call("_ensure_military_controller")
	_main.call("_set_city_loyalty_value", CITY, 90)
	_stock(5000, 5000)
	_check_scores()
	_check_one()
	_check_panel_button()
	_check_population()
	_check_nobody()
	await _check_window()
	_check_turn_conscription()
	_finish()


# ---------------------------------------------------------------- 2
func _check_scores() -> void:
	_expect(_military.get_recruit_amount_for_score(BASE, 150) == 100 and _military.get_recruit_amount_for_score(BASE, 0) == 0 and _military.get_recruit_amount_for_score(BASE, 200) == 133 and _military.get_recruit_amount_for_score(BASE, 100) == 67 and _military.get_recruit_amount_for_score(BASE, 75) == 50, "2. 0 -> 0, 75 -> 50, 100 -> 67, 150 -> 100, 200 -> 133")
	var officers := WorldMapOfficerDispatch.candidates(_main, CITY, "conscript")
	var wrong := []
	var amounts := []
	for row in officers:
		_military.set("requested_officer_id", str(row.hero_id))
		var plan: Dictionary = _military.call("get_recruit_plan", CITY, BASE)
		var hero: Dictionary = _main.call("_get_hero_entry", str(row.hero_id))
		var score := WorldMapOfficerDispatch.stat(hero, "leadership") + WorldMapOfficerDispatch.stat(hero, "martial")
		amounts.append(int(plan.get("amount", -1)))
		if not bool(plan.ok) or str(plan.officer_id) != str(row.hero_id) or int(plan.score) != score or int(plan.score) != int(row.score) or int(plan.amount) != roundi(BASE * score / 150.0) or int(plan.population_cost) != int(plan.amount) * 10:
			wrong.append("%s %s" % [str(row.name), str(plan)])
	_military.set("requested_officer_id", "")
	var sorted_amounts := amounts.duplicate()
	sorted_amounts.sort()
	sorted_amounts.reverse()
	_expect(officers.size() >= 3 and wrong.is_empty() and amounts == sorted_amounts and int(amounts[0]) > int(amounts[amounts.size() - 1]), "2. every officer of 한성: raised = round(100 x (지휘+무력) / 150), the list's order = most first (%s) %s" % [str(amounts), str(wrong)])


# ---------------------------------------------------------------- 3
func _check_one() -> void:
	var officers := WorldMapOfficerDispatch.candidates(_main, CITY, "conscript")
	var chosen := str(officers[1].hero_id)   # not the best one
	var troops := _troops()
	var population := _population()
	var gold := _gold()
	var food := _food()
	_military.set("requested_officer_id", chosen)
	var plan: Dictionary = _military.call("get_recruit_plan", CITY, BASE)
	_main.call("_on_city_info_recruitment_requested", CITY, BASE)
	_military.set("requested_officer_id", "")
	var raised := int(plan.amount)
	_expect(raised == roundi(BASE * int(officers[1].score) / 150.0) and _troops() == troops + raised, "3. troops %d -> %d (+%d for %s, 지휘+무력 %d)" % [troops, _troops(), raised, str(officers[1].name), int(officers[1].score)])
	_expect(_population() == population - raised * 10, "3. population %d -> %d (- %d)" % [population, _population(), raised * 10])
	_expect(_gold() == gold - 100 and _food() == food - 50, "3. the cost is the base amount's as before: gold %d -> %d, food %d -> %d" % [gold, _gold(), food, _food()])
	_expect(WorldMapOfficerDispatch.is_busy(_main, chosen) and WorldMapOfficerDispatch.busy_command(_main, chosen) == "conscript" and WorldMapOfficerDispatch.busy_turns_left(_main, chosen) == 1 and not WorldMapOfficerDispatch.is_busy(_main, str(officers[0].hero_id)), "3. the chosen officer is dispatched for 1 turn, the best one is not")
	var last: Dictionary = (_main.get("_player_state") as Dictionary).get("last_recruitment_result", {})
	_expect(bool(last.get("ok", false)) and int(last.get("amount", 0)) == raised and int(last.get("base_amount", 0)) == BASE and str(last.get("officer_id", "")) == chosen and int(last.get("population_before", 0)) == population and int(last.get("population_after", 0)) == population - raised * 10 and int(last.get("after_troops", 0)) == troops + raised, "3. the result records the officer, the raised troops and the population (%s)" % str(last))


# ---------------------------------------------------------------- 4
func _check_panel_button() -> void:
	var best := WorldMapOfficerDispatch.candidates(_main, CITY, "conscript")[0]
	var troops := _troops()
	var population := _population()
	var panel := _main.get_node_or_null("WorldMapUI/CityInfoPanel")
	_expect(panel != null and panel.has_signal("recruitment_requested") and str(_military.get("requested_officer_id")).is_empty(), "4. the city panel has its 모병 request")
	panel.emit_signal("recruitment_requested", CITY, BASE)
	var raised := roundi(BASE * int(best.score) / 150.0)
	_expect(_troops() == troops + raised and _population() == population - raised * 10 and WorldMapOfficerDispatch.is_busy(_main, str(best.hero_id)), "4. the panel's 모병 sends the best free officer (%s): troops +%d, population -%d" % [str(best.name), raised, raised * 10])


# ---------------------------------------------------------------- 5
func _check_population() -> void:
	var officer := WorldMapOfficerDispatch.candidates(_main, CITY, "conscript")[0]
	var wanted := roundi(BASE * int(officer.score) / 150.0)
	var saved_population := _population()
	_set_population(wanted * 10 - 55)   # room for wanted - 6 soldiers (55 people short -> 5.5 soldiers)
	var plan: Dictionary = _military.call("get_recruit_plan", CITY, BASE)
	var troops := _troops()
	var gold := _gold()
	_main.call("_on_city_info_recruitment_requested", CITY, BASE)
	var possible := int(floor((wanted * 10 - 55) / 10.0))
	_expect(int(plan.wanted) == wanted and int(plan.amount) == possible and possible < wanted and _troops() == troops + possible and _population() == wanted * 10 - 55 - possible * 10 and _population() < 10 and _gold() == gold - 100, "5. too few people: only %d of %d are raised, population -> %d" % [possible, wanted, _population()])
	var next := WorldMapOfficerDispatch.candidates(_main, CITY, "conscript")
	_expect(not next.is_empty(), "5. another officer is free")
	troops = _troops()
	gold = _gold()
	var blocked: Dictionary = _main.call("_can_recruit_troops", CITY, BASE)
	_main.call("_on_city_info_recruitment_requested", CITY, BASE)
	_expect(str(blocked.get("reason", "")) == "population" and _troops() == troops and _gold() == gold and not WorldMapOfficerDispatch.is_busy(_main, str(next[0].hero_id)), "5. no people left: no 모병, nothing paid, nobody sent")
	_expect(str(_main.call("_format_recruitment_failure_hint", "population")).contains("인구"), "5. the reason is told (%s)" % str(_main.call("_format_recruitment_failure_hint", "population")))
	_set_population(saved_population)


# ---------------------------------------------------------------- 6
func _check_nobody() -> void:
	for row in WorldMapOfficerDispatch.candidates(_main, CITY, "conscript"):
		WorldMapOfficerDispatch.dispatch(_main, str(row.hero_id), "spy", 2)
	var troops := _troops()
	var gold := _gold()
	var population := _population()
	var blocked: Dictionary = _main.call("_can_recruit_troops", CITY, BASE)
	_main.call("_on_city_info_recruitment_requested", CITY, BASE)
	_expect(str(blocked.get("reason", "")) == "officer" and _troops() == troops and _gold() == gold and _population() == population, "6. nobody free: no 모병, nothing paid (%s)" % str(blocked.get("reason", "")))
	_expect(not bool(_main.call("_recruit_troops", CITY, BASE)) and _troops() == troops and str(((_main.get("_player_state") as Dictionary).get("last_recruitment_result", {}) as Dictionary).get("reason", "")) == "officer", "6. the direct call is refused too, with the reason recorded")
	_expect(str(_main.call("_format_recruitment_failure_hint", "officer")).contains("장수"), "6. the reason is told (%s)" % str(_main.call("_format_recruitment_failure_hint", "officer")))
	# a requested officer who is not free is not replaced by someone else
	for hero_id in _main.call("_get_city_stationed_hero_ids_for_battle_context", CITY):
		WorldMapOfficerDispatch.release(_main, str(hero_id))
	var officers := WorldMapOfficerDispatch.candidates(_main, CITY, "conscript")
	WorldMapOfficerDispatch.dispatch(_main, str(officers[0].hero_id), "spy", 2)
	_military.set("requested_officer_id", str(officers[0].hero_id))
	_expect(str((_military.call("get_recruit_plan", CITY, BASE) as Dictionary).reason) == "officer", "6. a chosen officer who is away is not replaced by another one")
	_military.set("requested_officer_id", "")
	WorldMapOfficerDispatch.release(_main, str(officers[0].hero_id))


# ---------------------------------------------------------------- 7
func _check_window() -> void:
	var nav := _main.get_node_or_null("TopNavCanvas/TopNav")
	var router: Node = nav.get("menu_router") if nav != null else null
	_expect(router != null, "7. the menu router exists")
	if router == null:
		return
	var marker = (_main.get("_city_markers_by_id") as Dictionary).get(CITY)
	marker.city_selected.emit(marker)
	await process_frame
	await process_frame
	nav.call("_on_menu_pressed", &"military")
	await process_frame
	var popup: Control = router.call("get_popup")
	var picker := popup.find_child("OfficerPicker", true, false) as WorldMapOfficerPicker
	var recruit := popup.find_child("RecruitButton", true, false) as Button
	var body := popup.find_child("Body", true, false) as Label
	var officers := WorldMapOfficerDispatch.candidates(_main, CITY, "conscript")
	var first := roundi(BASE * int(officers[0].score) / 150.0)
	_expect(picker != null and picker.is_visible_in_tree() and recruit != null and not recruit.disabled and body.text.contains("예상: 병력 +%d · 인구 -%d" % [first, first * 10]) and body.text.contains("금 100, 식량 50"), "7. the window tells what the best officer would raise (%s)" % body.text.replace("\n", " / "))
	picker.select(str(officers[1].hero_id))
	await process_frame
	var second := roundi(BASE * int(officers[1].score) / 150.0)
	_expect(body.text.contains("예상: 병력 +%d · 인구 -%d" % [second, second * 10]), "7. another officer -> that officer's numbers (%s)" % body.text.replace("\n", " / "))
	var troops := _troops()
	var population := _population()
	recruit.pressed.emit()
	await process_frame
	var status := str(_main.get("_save_management_status"))
	_expect(_troops() == troops + second and _population() == population - second * 10 and WorldMapOfficerDispatch.is_busy(_main, str(officers[1].hero_id)), "7. 모병 raises the chosen officer's amount")
	_expect(status.contains("모병 +%d" % second) and status.contains("병력 %d → %d" % [troops, troops + second]) and status.contains("인구 %d → %d" % [population, population - second * 10]) and body.text.contains("모병 +%d" % second), "7. the result line tells the real numbers (%s)" % status)
	_expect(not picker.get_row_ids().has(str(officers[1].hero_id)) and str(_military.get("requested_officer_id")).is_empty(), "7. the sent officer left the list")
	nav.call("_on_menu_pressed", &"military")
	await process_frame


# ---------------------------------------------------------------- 8
func _check_turn_conscription() -> void:
	for hero_id in _main.call("_get_city_stationed_hero_ids_for_battle_context", CITY):
		WorldMapOfficerDispatch.dispatch(_main, str(hero_id), "spy", 3)
	var population := _population()
	var result: Dictionary = _military.call("apply_city_conscription_for_world_turn")
	_expect(_population() == population and result.has("city_results"), "8. the turn-end conscription runs without an officer and leaves the population alone")


# ---------------------------------------------------------------- helpers
func _troops() -> int:
	return int(_main.call("_get_city_troops_for_battle_context", CITY))


func _population() -> int:
	return int((_main.call("_get_city_hud_entry", CITY) as Dictionary).get("population", 0))


func _set_population(value: int) -> void:
	var city: Dictionary = _main.call("_get_mutable_city_runtime_state", CITY)
	city["population"] = value
	(_main.get("_city_runtime_states") as Dictionary)[CITY] = city


func _gold() -> int:
	return int((_main.call("_get_player_national_resource_stock_mvp") as Dictionary).get("gold", 0))


func _food() -> int:
	var stock: Dictionary = _main.call("_get_player_national_resource_stock_mvp")
	return int(stock.get("rice", 0)) + int(stock.get("barley", 0)) + int(stock.get("seafood", 0))


func _stock(gold: int, rice: int) -> void:
	var city: Dictionary = _main.call("_get_mutable_city_runtime_state", CITY)
	var stock: Dictionary = (city.get("resource_stock", {}) as Dictionary).duplicate(true)
	stock["gold"] = gold
	stock["rice"] = rice
	city["resource_stock"] = stock
	(_main.get("_city_runtime_states") as Dictionary)[CITY] = city


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)
		push_error("[CONSCRIPT_69] FAIL: %s" % message)


func _finish() -> void:
	print("[CONSCRIPT_69] checks=%d failures=%s" % [_checks, str(_failures)])
	quit(0 if _failures.is_empty() else 1)
