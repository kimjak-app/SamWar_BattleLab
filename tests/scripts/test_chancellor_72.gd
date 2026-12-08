extends SceneTree

# Queue 72 [CHANCELLOR_72]: the chancellor (재상) speeds research up. Real WorldMap.tscn, new game, 한성.
#  1. numbers: officer_actions_tuning.json "chancellor" (임시); the bounds of
#       multiplier = min(1 + 지력 / 100 x 0.30 (+ 0.10 when the field matches), 1.50)
#  2. fields: the existing tech categories -> military (지휘 >= 80) / domestic-economy (정치 >= 80) / none; 79 and 80
#  3. the turns a research needs at a speed: 6 turns -> 6 (x1.0), 5 (x1.3), 4 (x1.5); 10 -> 8 (x1.4)
#  4. an empty seat: a 6 turn national research completes after 6 turn ends, as before
#  5. a chancellor whose field matches (정도전, 정치 99, an economy tech): the research completes sooner, after
#     exactly the estimated turn ends; one whose field does not match (정도전, a military tech) gets only the 지력 part
#  6. a new chancellor counts from the next turn; the turn's step is applied once (a second call adds nothing)
#  7. a city's research is sped up the same way
#  8. the chancellor cannot march and cannot be sent: out of every command's list, the sortie list, dispatch refused
#  9. save: the seat's note and the carry survive save -> load; a save from before this queue (no note) reads the
#     chancellor as having sat all along
# 10. window: the tech window carries the 재상 seat; the list is 지력 high first; choosing seats, 비우기 empties

const WORLDMAP_SCENE_PATH := "res://WorldMap.tscn"
const TUNING := "res://data/worldmap/officer_actions_tuning.json"
const CITY := "hanseong"
const SCHOLAR := "jeong_do_jeon"   # 지력 97, 정치 99, 지휘 65
const ADMIRAL := "yi_sun_sin"      # 지력 96, 지휘 99, 정치 78
const TECH_ECONOMY := "nation_tax_reform"
const TECH_MILITARY := "nation_conscription"
const TECH_DIPLOMACY := "nation_envoy"
const TECH_CITY := "agri_tool_upgrade"

var _checks := 0
var _failures: Array[String] = []
var _main: Node


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	_check_numbers()
	_check_fields()
	_check_estimates()
	_expect(bool(root.get_node("/root/GameSession").call("request_new_game", "player")), "new game requested")
	_expect(change_scene_to_file(WORLDMAP_SCENE_PATH) == OK, "WorldMap scene transition starts")
	for i in 8:
		await process_frame
	_main = current_scene
	_expect(_main != null and _main.scene_file_path == WORLDMAP_SCENE_PATH, "WorldMap scene loaded")
	if _main == null:
		_finish()
		return
	_check_real_officers()
	_check_empty_seat()
	_check_matching_field()
	_check_other_field()
	_check_next_turn()
	_check_city_research()
	_check_excluded()
	_check_save()
	await _check_window()
	_finish()


# ---------------------------------------------------------------- 1
func _check_numbers() -> void:
	var tuning: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TUNING))
	var rule: Dictionary = tuning.get("chancellor", {})
	_expect(is_equal_approx(float(rule.get("intelligence_weight", -1)), 0.30) and is_equal_approx(float(rule.get("field_bonus", -1)), 0.10) and int(rule.get("field_stat_min", -1)) == 80 and is_equal_approx(float(rule.get("max_multiplier", -1)), 1.50) and str(rule.get("_rule", "")).contains("임시"), "1. the numbers are in the tuning file, marked 임시 (%s)" % str(rule).left(80))
	var f := func(intelligence: int, field: bool) -> float: return WorldMapChancellor.multiplier_for(intelligence, field)
	_expect(is_equal_approx(f.call(0, false), 1.0) and is_equal_approx(f.call(50, false), 1.15) and is_equal_approx(f.call(100, false), 1.30) and is_equal_approx(f.call(-20, false), 1.0), "1. 지력 0 -> x1.00, 50 -> x1.15, 100 -> x1.30")
	_expect(is_equal_approx(f.call(0, true), 1.10) and is_equal_approx(f.call(100, true), 1.40) and is_equal_approx(f.call(97, true), 1.391), "1. field bonus +0.10: 지력 0 -> x1.10, 97 -> x1.391, 100 -> x1.40")
	_expect(is_equal_approx(f.call(133, true), 1.499) and is_equal_approx(f.call(134, true), 1.50) and is_equal_approx(f.call(200, true), 1.50) and is_equal_approx(f.call(166, false), 1.498) and is_equal_approx(f.call(167, false), 1.50) and is_equal_approx(f.call(999, false), 1.50), "1. never over x1.50")
	_expect(is_equal_approx(WorldMapChancellor.multiplier({}, WorldMapChancellor.FIELD_MILITARY), 1.0), "1. an empty seat is x1.00")


# ---------------------------------------------------------------- 2
func _check_fields() -> void:
	var catalog := WorldMapDomesticTechCatalog.new()
	var fields := {}
	for category in catalog.get_categories().keys():
		fields[category] = WorldMapChancellor.field_of_category(str(category))
	_expect(fields == {"agri": "domestic", "fish": "domestic", "commerce": "domestic", "military": "military", "nation_admin": "domestic", "nation_economy": "domestic", "nation_military": "military", "nation_diplomacy": "domestic"}, "2. every existing tech category has its field; diplomacy counts with 정치 (APPROVALS 12-08 07:50) (%s)" % str(fields))
	_expect(WorldMapChancellor.field_of_tech(TECH_ECONOMY) == "domestic" and WorldMapChancellor.field_of_tech(TECH_MILITARY) == "military" and WorldMapChancellor.field_of_tech(TECH_DIPLOMACY) == "domestic" and WorldMapChancellor.field_of_tech(TECH_CITY) == "domestic" and WorldMapChancellor.field_of_tech("no_such_tech") == "", "2. techs read their field from their category")
	var at := func(leadership: int, politics: int) -> Dictionary: return {"leadership": leadership, "politics": politics, "intelligence": 50}
	_expect(not WorldMapChancellor.field_matches(at.call(79, 79), "military") and WorldMapChancellor.field_matches(at.call(80, 0), "military") and not WorldMapChancellor.field_matches(at.call(100, 79), "domestic") and WorldMapChancellor.field_matches(at.call(0, 80), "domestic") and not WorldMapChancellor.field_matches(at.call(100, 100), ""), "2. the field needs 지휘 / 정치 80: 79 no, 80 yes; no field, no bonus")
	_expect(is_equal_approx(WorldMapChancellor.multiplier(at.call(80, 79), "military"), 1.25) and is_equal_approx(WorldMapChancellor.multiplier(at.call(80, 79), "domestic"), 1.15) and is_equal_approx(WorldMapChancellor.multiplier(at.call(80, 80), ""), 1.15), "2. 지력 50: x1.25 in the matching field, x1.15 elsewhere")


# ---------------------------------------------------------------- 3
func _check_estimates() -> void:
	var e := func(turns: int, speed: float) -> int: return WorldMapChancellor.estimated_turns(turns, speed)
	_expect(e.call(6, 1.0) == 6 and e.call(6, 1.3) == 5 and e.call(6, 1.5) == 4 and e.call(10, 1.4) == 8 and e.call(1, 1.5) == 1 and e.call(2, 1.5) == 2 and e.call(3, 1.5) == 2 and e.call(0, 1.5) == 0, "3. 6 turns -> 6 / 5 / 4 at x1.0 / x1.3 / x1.5, 10 -> 8 at x1.4 (%d %d %d %d)" % [e.call(6, 1.0), e.call(6, 1.3), e.call(6, 1.5), e.call(10, 1.4)])
	var never_slower := true
	for turns in range(1, 13):
		for speed in [1.0, 1.1, 1.25, 1.3, 1.391, 1.5]:
			var needed: int = e.call(turns, speed)
			if needed > turns or needed < ceili(turns / 1.5) or (is_equal_approx(speed, 1.0) and needed != turns):
				never_slower = false
	_expect(never_slower, "3. never slower than base, never faster than x1.5")


func _check_real_officers() -> void:
	var scholar: Dictionary = _main.call("_get_hero_entry", SCHOLAR)
	var admiral: Dictionary = _main.call("_get_hero_entry", ADMIRAL)
	_expect(WorldMapOfficerDispatch.stat(scholar, "intelligence") == 97 and WorldMapOfficerDispatch.stat(scholar, "politics") == 99 and WorldMapOfficerDispatch.stat(scholar, "leadership") == 65 and WorldMapOfficerDispatch.stat(admiral, "intelligence") == 96 and WorldMapOfficerDispatch.stat(admiral, "leadership") == 99 and WorldMapOfficerDispatch.stat(admiral, "politics") == 78, "the two officers this test leans on have the stats it assumes")
	_expect(is_equal_approx(WorldMapChancellor.multiplier(scholar, "domestic"), 1.391) and is_equal_approx(WorldMapChancellor.multiplier(scholar, "military"), 1.291) and is_equal_approx(WorldMapChancellor.multiplier(admiral, "military"), 1.388) and is_equal_approx(WorldMapChancellor.multiplier(admiral, "domestic"), 1.288), "2. 정도전: 내정 x1.391, 군사 x1.291; 이순신: 군사 x1.388, 내정 x1.288")


# ---------------------------------------------------------------- 4
func _check_empty_seat() -> void:
	_seat("")
	_start_national(TECH_ECONOMY, 6)
	_end_turn()
	_expect(_national_remaining() == 5 and _carry("national:%s" % TECH_ECONOMY) == 0.0, "4. an empty seat: 6 -> 5 after one turn end (%d)" % _national_remaining())
	var turns := 1 + _turns_until_national_done(TECH_ECONOMY, 12)
	_expect(turns == 6 and _completed(TECH_ECONOMY), "4. an empty seat: a 6 turn research completes after 6 turn ends (%d)" % turns)


# ---------------------------------------------------------------- 5
func _check_matching_field() -> void:
	_seat(SCHOLAR)
	_forget(TECH_MILITARY)
	_forget(TECH_ECONOMY)
	_start_national(TECH_ECONOMY, 6)
	var want := WorldMapChancellor.estimated_turns(6, 1.391)
	var text := WorldMapChancellor.national_research_text(_main)
	_end_turn()
	_expect(_national_remaining() == 5 and is_equal_approx(_carry("national:%s" % TECH_ECONOMY), 0.391), "5. 정도전 on an economy tech: the first turn end leaves 5 and a carry of 0.391 (%d / %.3f)" % [_national_remaining(), _carry("national:%s" % TECH_ECONOMY)])
	var turns := 1 + _turns_until_national_done(TECH_ECONOMY, 12)
	_expect(want == 5 and turns == want and _completed(TECH_ECONOMY) and text.contains("남은 6턴") and text.contains("%d턴" % want), "5. it completes after %d turn ends instead of 6, as the window said (%s)" % [turns, text])
	_expect(not (_state().get(WorldMapChancellor.CARRY_KEY, {}) as Dictionary).has("national:%s" % TECH_ECONOMY), "5. a finished research keeps no carry")


func _check_other_field() -> void:
	_seat(SCHOLAR)
	_forget(TECH_MILITARY)
	_start_national(TECH_MILITARY, 10)
	_end_turn()
	_expect(is_equal_approx(_carry("national:%s" % TECH_MILITARY), 0.291) and _national_remaining() == 9, "5. 정도전 on a military tech: only the 지력 part, carry 0.291 (%.3f)" % _carry("national:%s" % TECH_MILITARY))
	var turns := 1 + _turns_until_national_done(TECH_MILITARY, 20)
	_expect(turns == WorldMapChancellor.estimated_turns(10, 1.291) and turns == 8, "5. 10 turns at x1.291 -> 8 turn ends (%d)" % turns)
	_seat(ADMIRAL)
	_forget(TECH_MILITARY)
	_start_national(TECH_MILITARY, 10)
	_end_turn()
	_expect(is_equal_approx(_carry("national:%s" % TECH_MILITARY), 0.388), "5. 이순신 on the same military tech gets the field: carry 0.388 (%.3f)" % _carry("national:%s" % TECH_MILITARY))
	_forget(TECH_DIPLOMACY)
	_start_national(TECH_DIPLOMACY, 10)
	_end_turn()
	_expect(is_equal_approx(_carry("national:%s" % TECH_DIPLOMACY), 0.288) and not (_state().get(WorldMapChancellor.CARRY_KEY, {}) as Dictionary).has("national:%s" % TECH_MILITARY), "5. a diplomacy tech counts with 정치, and 이순신 (정치 78) is under 80: carry 0.288; the replaced research's carry is gone")


# ---------------------------------------------------------------- 6
func _check_next_turn() -> void:
	_seat("")
	_forget(TECH_ECONOMY)
	_start_national(TECH_ECONOMY, 6)
	var turn := _turn()
	_expect(WorldMapChancellor.appoint(_main, SCHOLAR) and WorldMapChancellor.chancellor_id(_main) == SCHOLAR and WorldMapChancellor.effective_id(_main, turn) == "" and WorldMapChancellor.effective_id(_main, turn + 1) == SCHOLAR and is_equal_approx(WorldMapChancellor.research_multiplier(_main, TECH_ECONOMY, turn), 1.0) and WorldMapChancellor.summary_text(_main).contains("다음 턴부터 적용"), "6. appointed on turn %d: counts from turn %d (%s)" % [turn, turn + 1, WorldMapChancellor.summary_text(_main)])
	_end_turn()
	_expect(_national_remaining() == 5 and _carry("national:%s" % TECH_ECONOMY) == 0.0, "6. the turn of the change runs at base speed (carry %.3f)" % _carry("national:%s" % TECH_ECONOMY))
	_end_turn()
	_expect(_national_remaining() == 4 and is_equal_approx(_carry("national:%s" % TECH_ECONOMY), 0.391) and not WorldMapChancellor.summary_text(_main).contains("다음 턴부터"), "6. the next turn end has the chancellor's speed (carry %.3f)" % _carry("national:%s" % TECH_ECONOMY))
	var before := _national_remaining()
	var carry_before := _carry("national:%s" % TECH_ECONOMY)
	var again: Array = WorldMapChancellor.apply_research_turn(_main, int(_state().get(WorldMapChancellor.APPLIED_KEY, 0)))
	_expect(again.is_empty() and _national_remaining() == before and _carry("national:%s" % TECH_ECONOMY) == carry_before, "6. the same turn's step a second time adds nothing")
	var events: Array = WorldMapChancellor.apply_research_turn(_main, _turn())
	_expect(events.size() == 1 and str(events[0].tech_id) == TECH_ECONOMY and is_equal_approx(float(events[0].multiplier), 1.391) and is_equal_approx(_carry("national:%s" % TECH_ECONOMY), 0.782) and _national_remaining() == before, "6. the step tells what it did (%s)" % str(events))
	_state()[WorldMapChancellor.CARRY_KEY] = {"national:%s" % TECH_ECONOMY: 0.9}
	_state()[WorldMapChancellor.APPLIED_KEY] = 0
	WorldMapChancellor.apply_research_turn(_main, _turn())
	_expect(_national_remaining() == before - 1 and is_equal_approx(_carry("national:%s" % TECH_ECONOMY), 0.291), "6. a whole point of carry takes one more turn off (%d -> %d)" % [before, _national_remaining()])
	_set_national_remaining(1)
	_state()[WorldMapChancellor.CARRY_KEY] = {"national:%s" % TECH_ECONOMY: 0.9}
	_state()[WorldMapChancellor.APPLIED_KEY] = 0
	WorldMapChancellor.apply_research_turn(_main, _turn())
	_expect(_national_remaining() == 1, "6. the last turn is never taken by the carry: the research completes through the usual step")


# ---------------------------------------------------------------- 7
func _check_city_research() -> void:
	_seat(SCHOLAR)
	_state()[WorldMapChancellor.APPLIED_KEY] = 0   # check 6 ran this turn's step by hand
	_start_city(TECH_CITY, 6)
	_end_turn()
	var key := "city:%s:%s" % [CITY, TECH_CITY]
	_expect(_city_remaining() == 5 and is_equal_approx(_carry(key), 0.391), "7. 한성's city research: 6 -> 5, carry 0.391 (%d / %.3f)" % [_city_remaining(), _carry(key)])
	var turns := 1
	while turns < 12 and _city_remaining() > 0:
		_end_turn()
		turns += 1
	var completed: Variant = (_state().get("city_domestic_tech_completed", {}) as Dictionary).get(CITY, {})
	_expect(turns == 5 and completed is Dictionary and bool((completed as Dictionary).get(TECH_CITY, false)), "7. it completes after 5 turn ends instead of 6 (%d)" % turns)


# ---------------------------------------------------------------- 8
func _check_excluded() -> void:
	_seat(SCHOLAR)
	_state()[WorldMapOfficerDispatch.STATE_KEY] = {}
	var listed := []
	for command in WorldMapOfficerDispatch.COMMAND_IDS:
		if WorldMapOfficerDispatch.candidates(_main, CITY, command).any(func(row: Dictionary) -> bool: return str(row.hero_id) == SCHOLAR):
			listed.append(command)
	var in_missions := WorldMapSpyMission.candidates(_main).any(func(row: Dictionary) -> bool: return str(row.hero_id) == SCHOLAR) or WorldMapEnvoyMission.candidates(_main).any(func(row: Dictionary) -> bool: return str(row.hero_id) == SCHOLAR)
	_expect(listed.is_empty() and not in_missions and WorldMapOfficerDispatch.candidates(_main, CITY, "conscript").size() == 5, "8. the chancellor is in no command's list %s" % str(listed))
	var refused: Dictionary = WorldMapOfficerDispatch.dispatch(_main, SCHOLAR, "conscript")
	_expect(not bool(refused.get("ok", true)) and str(refused.get("reason", "")) == "chancellor" and not WorldMapOfficerDispatch.is_busy(_main, SCHOLAR) and WorldMapOfficerDispatch.badge_text(_main, SCHOLAR) == " [재상]", "8. sending the chancellor is refused; the badge says 재상 (%s)" % str(refused.get("reason", "")))
	var service: Object = _main.call("_ensure_player_attack_deployment_service")
	var marching := (service.call("get_deployable_heroes", CITY) as Array).map(func(row): return str(row.hero_id))
	_expect(not marching.has(SCHOLAR) and marching.has(ADMIRAL) and marching.size() == 5, "8. the chancellor is not in the sortie list (%s)" % str(marching))
	# APPROVALS 12-08 07:50: an officer who is away cannot be seated
	_expect(WorldMapOfficerDispatch.dispatch(_main, "kwon_yul", "conscript").get("ok", false) and not WorldMapChancellor.candidates(_main).any(func(row: Dictionary) -> bool: return str(row.hero_id) == "kwon_yul")
		and not WorldMapChancellor.appoint(_main, "kwon_yul") and WorldMapChancellor.chancellor_id(_main) == SCHOLAR, "8. a dispatched officer is not in the 재상 list and cannot be seated")
	WorldMapOfficerDispatch.release(_main, "kwon_yul")
	_expect(WorldMapChancellor.candidates(_main).any(func(row: Dictionary) -> bool: return str(row.hero_id) == "kwon_yul"), "8. back from the dispatch the officer is in the 재상 list again")
	_seat("")
	var back := (service.call("get_deployable_heroes", CITY) as Array).map(func(row): return str(row.hero_id))
	_expect(back.has(SCHOLAR) and back.size() == 6 and WorldMapOfficerDispatch.candidates(_main, CITY, "conscript").size() == 6 and WorldMapOfficerDispatch.badge_text(_main, SCHOLAR) == "", "8. with the seat emptied the officer is back in both lists")


# ---------------------------------------------------------------- 9
func _check_save() -> void:
	_seat(SCHOLAR)
	_forget(TECH_ECONOMY)
	_start_national(TECH_ECONOMY, 6)
	_end_turn()
	var carry := _carry("national:%s" % TECH_ECONOMY)
	var office: Dictionary = (_state().get(WorldMapChancellor.OFFICE_KEY, {}) as Dictionary).duplicate(true)
	_expect(_round_trip(), "9. save -> load")
	_expect(is_equal_approx(_carry("national:%s" % TECH_ECONOMY), carry) and carry > 0.0 and str((_state().get(WorldMapChancellor.OFFICE_KEY, {}) as Dictionary).get("hero_id", "")) == str(office.get("hero_id", "?")) and int((_state().get(WorldMapChancellor.OFFICE_KEY, {}) as Dictionary).get("since_turn", -1)) == int(office.get("since_turn", -2)) and WorldMapChancellor.chancellor_id(_main) == SCHOLAR and _national_remaining() == 5, "9. the seat, its note and the carry survive (%.3f)" % _carry("national:%s" % TECH_ECONOMY))
	_end_turn()
	_expect(_national_remaining() == 4 and is_equal_approx(_carry("national:%s" % TECH_ECONOMY), carry + 0.391), "9. research goes on after load (%.3f)" % _carry("national:%s" % TECH_ECONOMY))
	# a save from before this queue: a chancellor, but none of the three notes
	for key in [WorldMapChancellor.OFFICE_KEY, WorldMapChancellor.CARRY_KEY, WorldMapChancellor.APPLIED_KEY]:
		_state().erase(key)
	_expect(_round_trip() and not _state().has(WorldMapChancellor.CARRY_KEY), "9. save -> load without the notes")
	_expect(WorldMapChancellor.effective_id(_main, _turn()) == SCHOLAR, "9. an older save: the chancellor is taken to have sat all along")
	var before := _national_remaining()
	_end_turn()
	_expect(_national_remaining() == before - 1 and is_equal_approx(_carry("national:%s" % TECH_ECONOMY), 0.391), "9. and the speed counts at once (%.3f)" % _carry("national:%s" % TECH_ECONOMY))


# ---------------------------------------------------------------- 10
func _check_window() -> void:
	_seat("")
	_forget(TECH_MILITARY)
	_start_national(TECH_MILITARY, 6)
	_main.call("_open_domestic_tech_tree_overlay_mvp")
	for i in 4:
		await process_frame
	var slot: Node = _main.find_child("ChancellorSlot", true, false)
	var label: Label = slot.find_child("ChancellorSlotLabel", true, false) if slot != null else null
	var picker: Node = slot.find_child("ChancellorPicker", true, false) if slot != null else null
	_expect(slot != null and slot.get_parent().name == "DomesticTechTreeOverlayContent" and slot.get_index() == 1 and label != null and picker != null, "10. the tech window carries the 재상 seat under its header")
	if slot == null or label == null or picker == null:
		return
	_expect(label.text.contains("재상: 없음") and label.text.contains("남은 6턴") and label.text.contains("6턴") and not (picker as Control).visible and WorldMapChancellor.chancellor_id(_main) == "", "10. an empty seat is shown as empty and seats nobody (%s)" % label.text.replace("\n", " | "))
	(slot.find_child("ChancellorChangeButton", true, false) as Button).pressed.emit()
	var ids: Array[String] = picker.call("get_row_ids")
	var texts: Array[String] = picker.call("get_row_texts")
	_expect((picker as Control).visible and ids == [SCHOLAR, ADMIRAL, "gwak_jae_u", "kwon_yul", "go_gyeong_myeong", "kim_deok_ryeong"] and str(picker.get("command_id")) == "chancellor" and texts[0].contains("97") and WorldMapChancellor.chancellor_id(_main) == "", "10. the list: every officer of the capital (queue 65b: no aptitude needed), 지력 high first %s" % str(texts))
	_expect(bool(picker.call("select", ADMIRAL)) and WorldMapChancellor.chancellor_id(_main) == ADMIRAL, "10. choosing a row seats that officer")
	for i in 3:
		await process_frame
	slot = _main.find_child("ChancellorSlot", true, false)
	label = slot.find_child("ChancellorSlotLabel", true, false) if slot != null else null
	_expect(label != null and label.text.contains("이순신") and label.text.contains("×1.29") and label.text.contains("군사 ×1.39") and not label.text.contains("내정") and label.text.contains("다음 턴부터 적용") and label.text.contains("남은 6턴 → 재상 속도로 5턴"), "10. the seat tells who, the speed, the field and the turns left (%s)" % (label.text.replace("\n", " | ") if label != null else ""))
	var chancellor_option: OptionButton = _main.get("chancellor_assignment_option")
	_expect(chancellor_option != null and str(chancellor_option.get_item_metadata(chancellor_option.selected)) == ADMIRAL, "10. the left panel's dropdown follows")
	(slot.find_child("ChancellorClearButton", true, false) as Button).pressed.emit()
	for i in 2:
		await process_frame
	slot = _main.find_child("ChancellorSlot", true, false)
	label = slot.find_child("ChancellorSlotLabel", true, false) if slot != null else null
	_expect(WorldMapChancellor.chancellor_id(_main) == "" and label != null and label.text.contains("재상: 없음"), "10. 비우기 empties the seat")
	_main.call("_close_domestic_tech_tree_overlay_mvp")


# ---------------------------------------------------------------- helpers
func _state() -> Dictionary:
	return _main.get("_player_state")


func _turn() -> int:
	return int(_main.call("_get_current_world_turn_number_mvp"))


## Seats an officer as if they had sat all along (the speed counts on this turn).
func _seat(hero_id: String) -> void:
	_state()["chancellor_id"] = hero_id
	_state()[WorldMapChancellor.OFFICE_KEY] = {"hero_id": hero_id, "since_turn": 0}


func _start_national(tech_id: String, turns: int) -> void:
	_state()["national_tech_research"] = {"active": {"tech_id": tech_id, "started_turn": _turn(), "remaining_turns": turns, "duration_turns": turns}}
	_state()[WorldMapChancellor.CARRY_KEY] = {}


func _start_city(tech_id: String, turns: int) -> void:
	var cities: Dictionary = _main.get("_city_runtime_states")
	var city: Dictionary = cities.get(CITY, {})
	var city_tech: Dictionary = city.get("city_tech", {}) if city.get("city_tech", {}) is Dictionary else {}
	if not (city_tech.get("completed") is Dictionary):
		city_tech["completed"] = {}
	(city_tech["completed"] as Dictionary).erase(tech_id)
	city_tech["research"] = {"active": {"tech_id": tech_id, "started_turn": _turn(), "remaining_turns": turns, "duration_turns": turns}}
	city["city_tech"] = city_tech
	cities[CITY] = city
	var done: Variant = _state().get("city_domestic_tech_completed")
	if done is Dictionary and (done as Dictionary).get(CITY) is Dictionary:
		((done as Dictionary)[CITY] as Dictionary).erase(tech_id)
	_state()["national_tech_research"] = {"active": {}}
	_state()[WorldMapChancellor.CARRY_KEY] = {}


func _national_active() -> Dictionary:
	var national: Variant = _state().get("national_tech_research", {})
	var active: Variant = (national as Dictionary).get("active", {}) if national is Dictionary else {}
	return active if active is Dictionary else {}


func _national_remaining() -> int:
	return int(_national_active().get("remaining_turns", 0)) if not _national_active().is_empty() else 0


func _set_national_remaining(turns: int) -> void:
	_national_active()["remaining_turns"] = turns


func _city_remaining() -> int:
	var city: Dictionary = (_main.get("_city_runtime_states") as Dictionary).get(CITY, {})
	var active: Variant = ((city.get("city_tech", {}) as Dictionary).get("research", {}) as Dictionary).get("active", {})
	return int((active as Dictionary).get("remaining_turns", 0)) if active is Dictionary and not (active as Dictionary).is_empty() else 0


func _carry(key: String) -> float:
	return WorldMapChancellor.carry_of(_main, key)


func _completed(tech_id: String) -> bool:
	return bool(_main.call("_has_completed_national_domestic_tech_mvp", tech_id))


## Lets a national tech be researched again in this test.
func _forget(tech_id: String) -> void:
	for key in ["national_domestic_tech_completed", "national_domestic_tech_unlocked"]:
		var value: Variant = _state().get(key)
		if value is Dictionary:
			(value as Dictionary).erase(tech_id)


func _turns_until_national_done(tech_id: String, limit: int) -> int:
	var turns := 0
	while turns < limit and str(_national_active().get("tech_id", "")) == tech_id:
		_end_turn()
		turns += 1
	return turns


func _round_trip() -> bool:
	var parsed: Variant = JSON.parse_string(JSON.stringify(_main.call("_serialize_worldmap_state")))
	return parsed is Dictionary and bool(_main.call("_apply_worldmap_state", parsed))


func _end_turn() -> void:
	var turn_controller = _main.call("_ensure_turn_controller")
	_state()["pending_invasion_event"] = {}
	# Queue 75: the AI invades from turn 6 (battles, a lost city). This test is about the chancellor alone, so the turn's
	# invasion step is marked as already done (the game's own "one roll a turn" gate); it also keeps the 31 turn ends
	# of this test inside the CI time limit.
	_state()["enemy_invasion_roll_turn"] = maxi(1, int(_state().get("turn_number", 1)))
	turn_controller.call("request_end_turn")
	turn_controller.call("finish_enemy_turn")
	_state()["pending_invasion_event"] = {}
	_main.call("_clear_pending_invasion_event_mvp")


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)
		push_error("[CHANCELLOR_72] FAIL: %s" % message)


func _finish() -> void:
	print("[CHANCELLOR_72] checks=%d failures=%s" % [_checks, str(_failures)])
	quit(0 if _failures.is_empty() else 1)
