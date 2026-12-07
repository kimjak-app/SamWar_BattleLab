extends SceneTree

# Queue 65: the officer list every "send an officer" command shares, and the dispatched (파견 중) state.
#  1. tuning file: one file, the 임시값 note, a busy length per command
#  2. the five commands sort by Kim's keys (등용 지력+정치, 모병 지휘+무력, 첩보 지력 then 무력, 외교 정치, 재상 지력),
#     ties by name; the score text is "등용 199"
#  3. real WorldMap.tscn (player / hanseong): every command lists exactly the city's free officers, best first
#  4. a generic officer (일반무장, no role) is listed like anyone else
#  5. dispatched: out of every command's list, out of the march list, cannot be sent twice; back by itself once the
#     turns passed (also across a real turn end)
#  6. save: the dispatch survives save -> load (through JSON text); a save without the records loads as nobody
#     dispatched
#  7. the military window (모병): the list is shown best first with portraits and scores, the chosen officer is the
#     one dispatched, no free officer -> the button is off and the reason is shown

const WORLDMAP_SCENE_PATH := "res://WorldMap.tscn"
const OWN_CITY := "hanseong"
const COMMANDS := ["recruit", "conscript", "spy", "diplomacy", "chancellor"]
const LABELS := {"recruit": "등용", "conscript": "모병", "spy": "첩보", "diplomacy": "외교", "chancellor": "재상"}
# name: [지휘, 무력, 지력, 정치]. 271's two examples plus officers built to tie.
const SAMPLE := {
	"제갈량": [99, 40, 100, 99],
	"장비": [85, 98, 50, 45],
	"가": [60, 70, 80, 70],   # 등용 150, 첩보 80 / 무력 70
	"나": [70, 60, 80, 70],   # 등용 150 (ties 가 -> name), 모병 130 (ties 가 -> name), 첩보 80 / 무력 60 (after 가)
	"다": [50, 70, 80, 60],   # 첩보 80 / 무력 70 (ties 가 on both -> name)
}
const EXPECTED_ORDER := {
	"recruit": ["제갈량", "가", "나", "다", "장비"],        # 199, 150, 150, 140, 95
	"conscript": ["장비", "제갈량", "가", "나", "다"],      # 183, 139, 130, 130, 120
	"spy": ["제갈량", "가", "다", "나", "장비"],            # 100, 80/70, 80/70, 80/60, 50
	"diplomacy": ["제갈량", "가", "나", "다", "장비"],      # 99, 70, 70, 60, 45
	"chancellor": ["제갈량", "가", "나", "다", "장비"],     # 100, 80, 80, 80, 50
}

var _checks := 0
var _failures: Array[String] = []
var _main: Node
var _nav: Node
var _router: Node


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_check_tuning()
	_check_sort()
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
	_nav = _main.get_node_or_null("TopNavCanvas/TopNav")
	_router = _nav.get("menu_router") if _nav != null else null
	_check_city_lists()
	_check_generic_officer()
	_check_dispatch()
	_check_save()
	await _check_military_window()
	_finish()


# ---------------------------------------------------------------- 1
func _check_tuning() -> void:
	var tuning := WorldMapOfficerDispatch.tuning()
	_expect(str(tuning.get("_note", "")) == "임시값 — 아크니멀스 뒤 김작 점검", "1. the tuning file carries the 임시값 note (%s)" % str(tuning.get("_note", "")))
	var busy: Dictionary = tuning.get("busy_turns", {})
	var missing := COMMANDS.filter(func(c): return not busy.has(c))
	_expect(missing.is_empty(), "1. a busy length for every command (missing %s)" % str(missing))
	_expect(WorldMapOfficerDispatch.busy_turns("conscript") >= 1 and WorldMapOfficerDispatch.busy_turns("chancellor") == 0, "1. 모병 sends the officer away for at least a turn, 재상 is a seat (0)")
	var labels := {}
	for command_id in COMMANDS:
		labels[command_id] = WorldMapOfficerDispatch.command_label(command_id)
	_expect(labels == LABELS and WorldMapOfficerDispatch.COMMAND_IDS == COMMANDS, "1. the five commands and their labels (%s)" % str(labels))


# ---------------------------------------------------------------- 2
func _check_sort() -> void:
	for command_id in COMMANDS:
		var rows: Array[Dictionary] = []
		var names := SAMPLE.keys()
		names.reverse()   # the input order must not matter
		for hero_name in names:
			var s: Array = SAMPLE[hero_name]
			rows.append(WorldMapOfficerDispatch.build_row("id_%s" % hero_name, {"name": hero_name, "leadership": s[0], "martial": s[1], "intelligence": s[2], "politics": s[3]}, command_id))
		var order := WorldMapOfficerDispatch.sort_rows(rows).map(func(row): return row.name)
		_expect(order == EXPECTED_ORDER[command_id], "2. %s order %s (expected %s)" % [command_id, str(order), str(EXPECTED_ORDER[command_id])])
	var zhuge := {"name": "제갈량", "leadership": 99, "martial": 40, "intelligence": 100, "politics": 99}
	var zhang := {"name": "장비", "command": 85, "war": 98, "intelligence": 50, "politics": 45}   # the older stat names read the same
	var texts := [WorldMapOfficerDispatch.score_text(zhuge, "recruit"), WorldMapOfficerDispatch.score_text(zhuge, "conscript"), WorldMapOfficerDispatch.score_text(zhang, "recruit"), WorldMapOfficerDispatch.score_text(zhang, "conscript"), WorldMapOfficerDispatch.score_text(zhuge, "spy"), WorldMapOfficerDispatch.score_text(zhuge, "diplomacy"), WorldMapOfficerDispatch.score_text(zhuge, "chancellor")]
	_expect(texts == ["등용 199", "모병 139", "등용 95", "모병 183", "첩보 100", "외교 99", "재상 100"], "2. score texts of Drive 271's examples (%s)" % str(texts))


# ---------------------------------------------------------------- 3
func _check_city_lists() -> void:
	var free := _free_stationed(OWN_CITY)
	_expect(free.size() >= 3, "3. %s has at least three free officers (%d)" % [OWN_CITY, free.size()])
	for command_id in COMMANDS:
		var rows := WorldMapOfficerDispatch.candidates(_main, OWN_CITY, command_id)
		var ids := rows.map(func(row): return str(row.hero_id))
		var sorted_free := free.duplicate()
		sorted_free.sort()
		var sorted_ids := ids.duplicate()
		sorted_ids.sort()
		_expect(sorted_ids == sorted_free, "3. %s lists exactly the city's free officers (%s)" % [command_id, str(ids)])
		var ordered := true
		var texts_ok := true
		for index in rows.size():
			var hero: Dictionary = _main.call("_get_hero_entry", str(rows[index].hero_id))
			var expected_score := _score(hero, command_id)
			texts_ok = texts_ok and int(rows[index].score) == expected_score and str(rows[index].score_text) == "%s %d" % [LABELS[command_id], expected_score]
			if index > 0:
				ordered = ordered and int(rows[index - 1].score) >= int(rows[index].score)
		_expect(ordered and texts_ok, "3. %s best first, score text = label + sum of the real stats (%s)" % [command_id, str(rows.map(func(row): return row.score_text))])
	_expect(WorldMapOfficerDispatch.candidates(_main, "pyeongyang", "spy").is_empty(), "3. a city that is not mine lists nobody")
	_expect(WorldMapOfficerDispatch.candidates(_main, OWN_CITY, "trade").is_empty(), "3. an unknown command lists nobody")


# ---------------------------------------------------------------- 4
func _check_generic_officer() -> void:
	var generic_id := ""
	for hero_id in (HeroDefinitionRegistry.HERO_DATA as Dictionary).keys():
		if str(hero_id).begins_with("g255_") and not str(HeroDefinitionRegistry.get_hero(str(hero_id)).get("assigned_city_id", "")).is_empty():
			generic_id = str(hero_id)
			break
	_expect(not generic_id.is_empty(), "4. a stationed generic officer exists")
	if generic_id.is_empty():
		return
	var hero: Dictionary = _main.call("_get_hero_entry", generic_id)
	_expect(str(hero.get("chancellor_primary_type", "")).is_empty(), "4. %s has no role (%s)" % [generic_id, str(hero.get("chancellor_primary_type", ""))])
	var home := str(hero.get("current_city_id", hero.get("assigned_city_id", "")))
	_main.call("_remove_hero_from_other_city_runtime_rosters", generic_id, OWN_CITY)
	_main.call("_ensure_hero_in_city_runtime_roster", generic_id, OWN_CITY)
	var missing := []
	for command_id in COMMANDS:
		var rows := WorldMapOfficerDispatch.candidates(_main, OWN_CITY, command_id)
		var found := rows.filter(func(row): return str(row.hero_id) == generic_id)
		if found.size() != 1 or int(found[0].score) <= 0:
			missing.append(command_id)
	_expect(missing.is_empty(), "4. the generic officer is listed with a score for every command (missing %s)" % str(missing))
	_main.call("_remove_hero_from_other_city_runtime_rosters", generic_id, home)
	_main.call("_ensure_hero_in_city_runtime_roster", generic_id, home)
	_expect(not _free_stationed(OWN_CITY).has(generic_id), "4. the generic officer is back home")


# ---------------------------------------------------------------- 5
func _check_dispatch() -> void:
	var turn := _turn()
	var officer := str(WorldMapOfficerDispatch.candidates(_main, OWN_CITY, "conscript")[0].hero_id)
	var service = _main.call("_ensure_player_attack_deployment_service")
	_expect(_march_ids(service).has(officer) and not WorldMapOfficerDispatch.is_busy(_main, officer), "5. %s is free and can march before the dispatch" % officer)
	var result := WorldMapOfficerDispatch.dispatch(_main, officer, "spy", 2)
	_expect(bool(result.get("ok", false)) and int(result.get("busy_until_turn", 0)) == turn + 2, "5. dispatched for 2 turns -> busy until turn %d (%s)" % [turn + 2, str(result)])
	_expect(WorldMapOfficerDispatch.is_busy(_main, officer) and WorldMapOfficerDispatch.busy_turns_left(_main, officer) == 2 and WorldMapOfficerDispatch.busy_command(_main, officer) == "spy", "5. busy, 2 turns left, on the spy command")
	_expect(WorldMapOfficerDispatch.badge_text(_main, officer) == " [파견 2턴]", "5. badge text (%s)" % WorldMapOfficerDispatch.badge_text(_main, officer))
	var listed := COMMANDS.filter(func(c): return WorldMapOfficerDispatch.candidates(_main, OWN_CITY, c).any(func(row): return str(row.hero_id) == officer))
	_expect(listed.is_empty(), "5. the dispatched officer is in no command's list (still in %s)" % str(listed))
	_expect(not _march_ids(service).has(officer), "5. the dispatched officer cannot march")
	var again := WorldMapOfficerDispatch.dispatch(_main, officer, "recruit")
	_expect(not bool(again.get("ok", true)) and str(again.get("reason", "")) == "dispatched", "5. cannot be sent twice (%s)" % str(again))
	_set_turn(turn + 1)
	_expect(WorldMapOfficerDispatch.is_busy(_main, officer) and WorldMapOfficerDispatch.busy_turns_left(_main, officer) == 1 and not _march_ids(service).has(officer), "5. one turn later: still away, 1 turn left")
	_set_turn(turn + 2)
	_expect(not WorldMapOfficerDispatch.is_busy(_main, officer) and WorldMapOfficerDispatch.badge_text(_main, officer) == "" and _march_ids(service).has(officer), "5. two turns later: back by itself, can march")
	_expect(WorldMapOfficerDispatch.candidates(_main, OWN_CITY, "conscript").any(func(row): return str(row.hero_id) == officer), "5. back in the lists")
	_set_turn(turn)
	# the default length of the command, across a real turn end
	WorldMapOfficerDispatch.release(_main, officer)
	var length := WorldMapOfficerDispatch.busy_turns("conscript")
	_expect(bool(WorldMapOfficerDispatch.dispatch(_main, officer, "conscript").get("ok", false)) and WorldMapOfficerDispatch.busy_turns_left(_main, officer) == length, "5. 모병 uses the tuning file's length (%d)" % length)
	for i in length:
		_end_turn()
	_expect(_turn() == turn + length and not WorldMapOfficerDispatch.is_busy(_main, officer), "5. after %d real turn end(s) (turn %d -> %d) the officer is back" % [length, turn, _turn()])
	var chancellor := WorldMapOfficerDispatch.dispatch(_main, officer, "chancellor")
	_expect(bool(chancellor.get("ok", false)) and not WorldMapOfficerDispatch.is_busy(_main, officer), "5. a 0-turn command (재상) does not send the officer away")
	_expect(not bool(WorldMapOfficerDispatch.dispatch(_main, "no_such_hero", "spy").get("ok", true)) and not bool(WorldMapOfficerDispatch.dispatch(_main, officer, "trade").get("ok", true)), "5. an unknown hero or command is refused")


# ---------------------------------------------------------------- 6
func _check_save() -> void:
	var officer := str(WorldMapOfficerDispatch.candidates(_main, OWN_CITY, "diplomacy")[0].hero_id)
	var turn := _turn()
	WorldMapOfficerDispatch.dispatch(_main, officer, "diplomacy", 3)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(_main.call("_serialize_worldmap_state")))
	WorldMapOfficerDispatch.release(_main, officer)
	_expect(not WorldMapOfficerDispatch.is_busy(_main, officer), "6. released before the load")
	_expect(bool(_main.call("_apply_worldmap_state", saved.duplicate(true))), "6. the save loads")
	_expect(_turn() == turn and WorldMapOfficerDispatch.is_busy(_main, officer) and WorldMapOfficerDispatch.busy_turns_left(_main, officer) == 3 and WorldMapOfficerDispatch.busy_command(_main, officer) == "diplomacy", "6. after save -> load the officer is still away (3 turns, 외교)")
	var old_save := saved.duplicate(true)
	(old_save["player_state"] as Dictionary).erase(WorldMapOfficerDispatch.STATE_KEY)
	_expect(bool(_main.call("_apply_worldmap_state", old_save)), "6. a save without the records loads")
	var busy := _free_and_busy(OWN_CITY).filter(func(h): return WorldMapOfficerDispatch.is_busy(_main, h))
	_expect(busy.is_empty() and WorldMapOfficerDispatch.candidates(_main, OWN_CITY, "diplomacy").any(func(row): return str(row.hero_id) == officer), "6. an old save: nobody is dispatched (%s)" % str(busy))


# ---------------------------------------------------------------- 7
func _check_military_window() -> void:
	_expect(_router != null, "7. the top menu router exists")
	if _router == null:
		return
	var marker = (_main.get("_city_markers_by_id") as Dictionary).get(OWN_CITY)
	marker.city_selected.emit(marker)
	await process_frame
	await process_frame
	_nav.call("_on_menu_pressed", &"military")
	await process_frame
	var popup: Control = _router.call("get_popup")
	var picker := popup.find_child("OfficerPicker", true, false) as WorldMapOfficerPicker
	var recruit := popup.find_child("RecruitButton", true, false) as Button
	_expect(picker != null and picker.is_visible_in_tree() and recruit != null and not recruit.disabled, "7. the officer list is shown in the 모병 window and the button is on")
	if picker == null or recruit == null:
		return
	var expected := WorldMapOfficerDispatch.candidates(_main, OWN_CITY, "conscript")
	var expected_ids := expected.map(func(row): return str(row.hero_id))
	_expect(Array(picker.get_row_ids()) == expected_ids and picker.get_selected_hero_id() == str(expected_ids[0]), "7. rows = 지휘+무력 best first, the best is selected (%s)" % str(picker.get_row_texts()))
	var texts := picker.get_row_texts()
	_expect(texts.size() == expected.size() and range(texts.size()).all(func(i): return str(texts[i]) == "%s %s" % [str(expected[i].name), str(expected[i].score_text)] and str(texts[i]).contains("모병 ")), "7. each row shows the name and \"모병 N\"")
	var first_row := popup.find_child("Row_%s" % str(expected_ids[0]), true, false) as Button
	var portrait := first_row.get_node_or_null("Line/Portrait") as TextureRect if first_row != null else null
	_expect(portrait != null and portrait.texture != null and portrait.custom_minimum_size.x <= 40.0, "7. a small portrait on the row")
	_expect((popup.find_child("PickerTitle", true, false) as Label).text.contains("지휘+무력"), "7. the list names its sort key with 지휘 (not 통솔)")
	# choose the second officer and recruit: that officer goes, the first stays
	var second := str(expected_ids[1])
	_expect(picker.select(second) and picker.get_selected_hero_id() == second, "7. the second officer can be chosen")
	(_main.get("_player_state") as Dictionary)["turn_number"] = _turn()
	var troops_before := int(_main.call("_get_city_troops_for_battle_context", OWN_CITY))
	recruit.emit_signal("pressed")
	await process_frame
	var troops_after := int(_main.call("_get_city_troops_for_battle_context", OWN_CITY))
	_expect(troops_after > troops_before, "7. recruit: troops %d -> %d" % [troops_before, troops_after])
	_expect(WorldMapOfficerDispatch.is_busy(_main, second) and WorldMapOfficerDispatch.busy_command(_main, second) == "conscript" and not WorldMapOfficerDispatch.is_busy(_main, str(expected_ids[0])), "7. the chosen officer is dispatched, the best one is not")
	_expect(not picker.get_row_ids().has(second) and picker.get_row_ids().size() == expected_ids.size() - 1 and picker.get_selected_hero_id() == str(expected_ids[0]), "7. the list no longer shows the dispatched officer (%s)" % str(picker.get_row_ids()))
	# nobody free -> the button is off and the reason is shown; no troops are raised
	for hero_id in picker.get_row_ids():
		WorldMapOfficerDispatch.dispatch(_main, hero_id, "spy", 5)
	_router.call("_refresh_popup")
	await process_frame
	var empty := popup.find_child("PickerEmpty", true, false) as Label
	_expect(recruit.disabled and picker.get_row_ids().is_empty() and empty != null and empty.is_visible_in_tree() and empty.text.contains("파견 중"), "7. nobody free: the button is off and the reason is shown")
	var troops_idle := int(_main.call("_get_city_troops_for_battle_context", OWN_CITY))
	_router.call("_on_recruit_pressed")
	_expect(int(_main.call("_get_city_troops_for_battle_context", OWN_CITY)) == troops_idle, "7. without an officer no troops are raised")
	_set_turn(_turn() + 5)
	_router.call("_refresh_popup")
	await process_frame
	_expect(not recruit.disabled and Array(picker.get_row_ids()) == expected_ids, "7. 5 turns later everyone is back in the list, in the same order")
	_nav.call("_on_menu_pressed", &"system")
	await process_frame
	_expect(not picker.is_visible_in_tree(), "7. the list is not shown in the system window")


# ---------------------------------------------------------------- helpers
func _score(hero: Dictionary, command_id: String) -> int:
	match command_id:
		"recruit":
			return int(hero.intelligence) + int(hero.politics)
		"conscript":
			return int(hero.leadership) + int(hero.martial)
		"diplomacy":
			return int(hero.politics)
	return int(hero.intelligence)


func _free_and_busy(city_id: String) -> Array:
	var ids := []
	for hero_id in _main.call("_get_city_stationed_hero_ids_for_battle_context", city_id):
		if not bool(_main.call("_is_hero_captured_for_battle", str(hero_id))):
			ids.append(str(hero_id))
	return ids


func _free_stationed(city_id: String) -> Array:
	return _free_and_busy(city_id).filter(func(h): return not WorldMapOfficerDispatch.is_busy(_main, h))


func _march_ids(service) -> Array:
	return (service.call("get_deployable_heroes", OWN_CITY) as Array).map(func(row): return str(row.hero_id))


func _turn() -> int:
	return int(_main.call("_get_current_world_turn_number_mvp"))


func _set_turn(turn: int) -> void:
	(_main.get("_player_state") as Dictionary)["turn_number"] = turn


func _end_turn() -> void:
	var turn_controller = _main.call("_ensure_turn_controller")
	(_main.get("_player_state") as Dictionary)["pending_invasion_event"] = {}
	turn_controller.call("request_end_turn")
	turn_controller.call("finish_enemy_turn")
	(_main.get("_player_state") as Dictionary)["pending_invasion_event"] = {}
	_main.call("_clear_pending_invasion_event_mvp")


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)
		push_error("[OFFICER_PICKER_65] FAIL: %s" % message)


func _finish() -> void:
	print("[OFFICER_PICKER_65] checks=%d failures=%s" % [_checks, str(_failures)])
	quit(0 if _failures.is_empty() else 1)
