extends SceneTree

# Queue 70 [SPY_70]: 첩보(정탐) sends an officer. Real WorldMap.tscn, new game.
#  1. numbers: officer_actions_tuning.json "spy" (임시); the bounds of both formulas
#       success = clamp(0.15 + 지력/100 x 0.70, 0.15, 0.90), escape = clamp(0.20 + 무력/100 x 0.60, 0.20, 0.90)
#  2. who goes: every free officer of the player's cities, 지력 high first; no chancellor is needed for 정탐;
#     the chance on the validation is the officer's (inside 15..90)
#  3. success: troops, stock, the garrison's officers with their four stats; the officer is away 1 turn
#  4. failure, escaped: away 3 turns   5. failure, caught: '부상' 5 turns, cannot be sent, free again after 5 turns
#  6. the chosen officer goes; a chosen officer who is away is not replaced by somebody else
#  7. nobody free: 정탐 refused, told why; the other spy actions still ask for the chancellor
#  8. 30 turns: the report is '오래된 정보' from turn + 30, its values stay (panel text and the 3D HUD card)
#  9. save: the busy record (with '부상') and the report survive save -> load; a record or report written
#     before this queue (no reason, no stats) still reads
# 10. window: the 첩보 card carries the officer picker; choosing a row chooses who goes

const WORLDMAP_SCENE_PATH := "res://WorldMap.tscn"
const TUNING := "res://data/worldmap/officer_actions_tuning.json"
const PanelBase := preload("res://scripts/worldmap_city_info_panel_base.gd")
const Presenter := preload("res://scripts/worldmap/ui/worldmap_hud_connect_presenter.gd")

var _checks := 0
var _failures: Array[String] = []
var _main: Node
var _spy: Object
var _service: Object
var _target := ""


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	_check_numbers()
	_expect(bool(root.get_node("/root/GameSession").call("request_new_game", "player")), "new game requested")
	_expect(change_scene_to_file(WORLDMAP_SCENE_PATH) == OK, "WorldMap scene transition starts")
	for i in 8:
		await process_frame
	_main = current_scene
	_expect(_main != null and _main.scene_file_path == WORLDMAP_SCENE_PATH, "WorldMap scene loaded")
	if _main == null:
		_finish()
		return
	_spy = _main.call("_ensure_spy_controller")
	_service = _spy.get("_service")
	_state()["city_intel"] = {}
	_ready_again()
	_target = _find_target()
	_expect(not _target.is_empty(), "an enemy city that 정탐 accepts exists")
	if _target.is_empty():
		_finish()
		return
	_check_who_goes()
	_check_success()
	_check_escaped()
	_check_wounded()
	_check_chosen()
	_check_nobody()
	_check_old_information()
	_check_save()
	await _check_window()
	WorldMapSpyMission.requested_officer_id = ""
	_finish()


# ---------------------------------------------------------------- 1
func _check_numbers() -> void:
	var tuning: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TUNING))
	var rule: Dictionary = tuning.get("spy", {})
	var want := {"success_base": 0.15, "success_weight": 0.70, "success_min": 0.15, "success_max": 0.90, "escape_base": 0.20, "escape_weight": 0.60, "escape_min": 0.20, "escape_max": 0.90, "escape_busy_turns": 3.0, "wounded_turns": 5.0, "intel_fresh_turns": 30.0}
	var wrong := []
	for key in want:
		if not is_equal_approx(float(rule.get(key, -1.0)), float(want[key])):
			wrong.append(key)
	_expect(wrong.is_empty() and str(rule.get("_rule", "")).contains("임시") and WorldMapOfficerDispatch.busy_turns("spy") == 1, "1. the numbers are in the tuning file, marked 임시 %s" % str(wrong))
	var s := func(v: int) -> int: return WorldMapSpyMission.success_percent_for(v)
	var e := func(v: int) -> int: return WorldMapSpyMission.escape_percent_for(v)
	_expect(s.call(0) == 15 and s.call(-50) == 15 and s.call(50) == 50 and s.call(100) == 85 and s.call(107) == 90 and s.call(108) == 90 and s.call(300) == 90, "1. success: 0 -> 15, 50 -> 50, 100 -> 85, never under 15 or over 90 (%d %d %d %d)" % [s.call(0), s.call(50), s.call(100), s.call(300)])
	_expect(e.call(0) == 20 and e.call(-50) == 20 and e.call(50) == 50 and e.call(100) == 80 and e.call(117) == 90 and e.call(300) == 90, "1. escape: 0 -> 20, 50 -> 50, 100 -> 80, never under 20 or over 90 (%d %d %d %d)" % [e.call(0), e.call(50), e.call(100), e.call(300)])
	_expect(WorldMapSpyMission.escape_busy_turns() == 3 and WorldMapSpyMission.wounded_turns() == 5 and WorldMapSpyMission.intel_fresh_turns() == 30, "1. escaped 3 turns, wounded 5 turns, fresh 30 turns")


# ---------------------------------------------------------------- 2
func _check_who_goes() -> void:
	var rows := WorldMapSpyMission.candidates(_main)
	var scores := []
	var stationed := 0
	for city_id in _main.call("_get_player_city_ids_for_national_stock_mvp"):
		stationed += (_main.call("_get_city_stationed_hero_ids_for_battle_context", str(city_id)) as Array).size()
	for row in rows:
		scores.append(int(row.score))
		if int(row.score) != WorldMapOfficerDispatch.stat(_main.call("_get_hero_entry", str(row.hero_id)), "intelligence"):
			scores.append(-1)
	var sorted_scores := scores.duplicate()
	sorted_scores.sort()
	sorted_scores.reverse()
	_expect(rows.size() >= 6 and rows.size() == stationed and scores == sorted_scores and not scores.has(-1), "2. every officer of the player's cities (%d of %d), 지력 high first %s" % [rows.size(), stationed, str(scores)])
	_state()["chancellor_id"] = ""
	var check: Dictionary = _spy.call("validate_spy_action", "gather_info", _target)
	var best: Dictionary = _main.call("_get_hero_entry", str(rows[0].hero_id))
	var own := WorldMapSpyMission.success_percent(best)
	_expect(bool(check.get("ok", false)) and str(check.get("officer_id", "")) == str(rows[0].hero_id), "2. no chancellor: 정탐 is allowed and the best officer goes (%s / %s)" % [str(check.get("reason", "")), str(check.get("officer_id", ""))])
	_expect(int(check.get("officer_success_chance", -1)) == own and own == roundi(clampf(0.15 + WorldMapOfficerDispatch.stat(best, "intelligence") / 100.0 * 0.70, 0.15, 0.90) * 100.0) and int(check.get("success_chance", -1)) >= 15 and int(check.get("success_chance", -1)) <= 90, "2. the chance is the officer's: 지력 %d -> %d%%, shown %d%% (inside 15..90)" % [WorldMapOfficerDispatch.stat(best, "intelligence"), own, int(check.get("success_chance", -1))])
	_expect(int(check.get("escape_chance", -1)) == WorldMapSpyMission.escape_percent(best), "2. the validation tells the escape chance (%d%%)" % int(check.get("escape_chance", -1)))
	var fields: Array = check.get("fields", [])
	_expect(fields.has("troops") and fields.has("resources") and fields.has("heroes"), "2. the report is troops, stock and officers for every officer %s" % str(fields))


# ---------------------------------------------------------------- 3
func _check_success() -> void:
	_ready_again()
	var officer := WorldMapSpyMission.officer_id(_main)
	var result: Dictionary = _service.call("_gather_spy_info", _target, 1, 100)
	var payload: Dictionary = result.get("payload", {})
	_expect(bool(result.get("success", false)) and str(result.get("officer_id", "")) == officer and str(result.get("officer_outcome", "")) == "returned" and int(result.get("officer_busy_turns", 0)) == 1, "3. success: %s went and is away 1 turn (%s)" % [officer, str(result.get("message", ""))])
	_expect(payload.has("troops") and payload.get("resources") is Dictionary and int((payload.get("resources") as Dictionary).get("gold", -1)) >= 0 and (payload.get("resources") as Dictionary).has("rice") and payload.get("heroes") is Array, "3. the report has troops, gold, food and the officers (%s)" % str(payload.keys()))
	var bad := []
	for hero in payload.get("heroes", []):
		var stats: Variant = (hero as Dictionary).get("stats")
		var real: Dictionary = _main.call("_get_hero_entry", str(hero.hero_id))
		if not (stats is Dictionary) or int(stats.get("leadership", -1)) != WorldMapOfficerDispatch.stat(real, "leadership") or int(stats.get("martial", -1)) != WorldMapOfficerDispatch.stat(real, "martial") or int(stats.get("intelligence", -1)) != WorldMapOfficerDispatch.stat(real, "intelligence") or int(stats.get("politics", -1)) != WorldMapOfficerDispatch.stat(real, "politics"):
			bad.append(str(hero.hero_id))
	var hint := _hint(_intel(), null)
	_expect((payload.get("heroes", []) as Array).size() >= 1 and bad.is_empty() and hint.contains("지휘 ") and hint.contains("무력 ") and hint.contains("지력 ") and hint.contains("정치 "), "3. each observed officer carries the four real stats, and the panel shows them %s (%s)" % [str(bad), hint.replace("\n", " | ").left(200)])
	_expect(WorldMapOfficerDispatch.is_busy(_main, officer) and WorldMapOfficerDispatch.busy_turns_left(_main, officer) == 1 and WorldMapOfficerDispatch.badge_text(_main, officer) == " [파견 1턴]" and WorldMapOfficerDispatch.busy_command(_main, officer) == "spy", "3. the officer is 파견 중 1턴 (%s)" % WorldMapOfficerDispatch.badge_text(_main, officer))
	_expect(WorldMapSpyMission.officer_id(_main) != officer and not WorldMapSpyMission.officer_id(_main).is_empty(), "3. the next 정탐 would send somebody else")


# ---------------------------------------------------------------- 4
func _check_escaped() -> void:
	_ready_again()
	var officer := WorldMapSpyMission.officer_id(_main)
	var chance := WorldMapSpyMission.escape_percent(_main.call("_get_hero_entry", officer))
	var before := _intel()
	var result: Dictionary = _service.call("_gather_spy_info", _target, 100, 100, chance)
	_expect(not bool(result.get("success", true)) and str(result.get("officer_outcome", "")) == "escaped" and int(result.get("officer_busy_turns", 0)) == 3 and int(result.get("escape_chance", 0)) == chance and int(result.get("escape_roll", 0)) == chance, "4. failure, roll = the escape chance %d: escaped (%s)" % [chance, str(result.get("message", ""))])
	_expect(WorldMapOfficerDispatch.busy_turns_left(_main, officer) == 3 and WorldMapOfficerDispatch.badge_text(_main, officer) == " [파견 3턴]" and WorldMapOfficerDispatch.busy_reason(_main, officer) == "", "4. the officer is away 3 turns (%s)" % WorldMapOfficerDispatch.badge_text(_main, officer))
	_expect(_intel() == before and (result.get("payload", {}) as Dictionary).is_empty(), "4. a failure tells nothing: the earlier report is untouched")


# ---------------------------------------------------------------- 5
func _check_wounded() -> void:
	_ready_again()
	var officer := WorldMapSpyMission.officer_id(_main)
	var chance := WorldMapSpyMission.escape_percent(_main.call("_get_hero_entry", officer))
	var result: Dictionary = _service.call("_gather_spy_info", _target, 100, 100, chance + 1)
	_expect(not bool(result.get("success", true)) and str(result.get("officer_outcome", "")) == "wounded" and int(result.get("officer_busy_turns", 0)) == 5 and str(result.get("message", "")).contains("5턴"), "5. failure, roll = the escape chance + 1 (%d): caught and hurt (%s)" % [chance + 1, str(result.get("message", ""))])
	_expect(WorldMapOfficerDispatch.busy_turns_left(_main, officer) == 5 and WorldMapOfficerDispatch.badge_text(_main, officer) == " [부상 5턴]" and WorldMapOfficerDispatch.busy_reason(_main, officer) == "wounded", "5. the officer shows 부상 5턴 (%s)" % WorldMapOfficerDispatch.badge_text(_main, officer))
	var listed := func() -> bool: return WorldMapSpyMission.candidates(_main).any(func(row: Dictionary) -> bool: return str(row.hero_id) == officer)
	var free_elsewhere := func(command: String) -> bool:
		for city_id in _main.call("_get_player_city_ids_for_national_stock_mvp"):
			if WorldMapOfficerDispatch.candidates(_main, str(city_id), command).any(func(row: Dictionary) -> bool: return str(row.hero_id) == officer):
				return true
		return false
	_expect(not listed.call() and not free_elsewhere.call("conscript") and not free_elsewhere.call("recruit"), "5. a hurt officer cannot be sent on anything")
	_state()["turn_number"] = int(_state().get("turn_number", 1)) + 4
	var still := WorldMapOfficerDispatch.is_busy(_main, officer) and WorldMapOfficerDispatch.busy_turns_left(_main, officer) == 1
	_state()["turn_number"] = int(_state().get("turn_number", 1)) + 1
	_expect(still and not WorldMapOfficerDispatch.is_busy(_main, officer) and listed.call() and WorldMapOfficerDispatch.badge_text(_main, officer) == "", "5. hurt through turn + 4, free again at turn + 5")


# ---------------------------------------------------------------- 6
func _check_chosen() -> void:
	_ready_again()
	var rows := WorldMapSpyMission.candidates(_main)
	var chosen := str(rows[rows.size() - 1].hero_id)
	WorldMapSpyMission.requested_officer_id = chosen
	var check: Dictionary = _spy.call("validate_spy_action", "gather_info", _target)
	_expect(bool(check.get("ok", false)) and str(check.get("officer_id", "")) == chosen and int(check.get("officer_success_chance", -1)) == WorldMapSpyMission.success_percent(_main.call("_get_hero_entry", chosen)) and int(check.get("officer_success_chance", -1)) <= WorldMapSpyMission.success_percent(_main.call("_get_hero_entry", str(rows[0].hero_id))), "6. the chosen (lowest 지력) officer goes, with their own chance %d%%" % int(check.get("officer_success_chance", -1)))
	var result: Dictionary = _service.call("_gather_spy_info", _target, 1, 100)
	_expect(str(result.get("officer_id", "")) == chosen and WorldMapOfficerDispatch.is_busy(_main, chosen), "6. 정탐 sent the chosen officer")
	_state()["spy_cooldown"] = 0
	var again: Dictionary = _spy.call("validate_spy_action", "gather_info", _target)
	_expect(not bool(again.get("ok", true)) and str(again.get("reason", "")) == "no_officer", "6. the chosen officer is away: nobody goes in their place (%s)" % str(again.get("reason", "")))
	WorldMapSpyMission.requested_officer_id = ""
	_expect(bool(_spy.call("validate_spy_action", "gather_info", _target).get("ok", false)), "6. with no choice the best free officer goes again")


# ---------------------------------------------------------------- 7
func _check_nobody() -> void:
	_ready_again()
	for row in WorldMapSpyMission.candidates(_main):
		WorldMapOfficerDispatch.dispatch(_main, str(row.hero_id), "conscript", 2)
	var check: Dictionary = _spy.call("validate_spy_action", "gather_info", _target)
	var before_cooldown := int(_state().get("spy_cooldown", 0))
	var result: Dictionary = _spy.call("execute", "gather_info", _target)
	_expect(WorldMapSpyMission.candidates(_main).is_empty() and not bool(check.get("ok", true)) and str(check.get("reason", "")) == "no_officer" and str(_spy.call("format_spy_validation_message", check)).contains("장수"), "7. nobody free: 정탐 refused, told why (%s)" % str(_spy.call("format_spy_validation_message", check)))
	_expect(not bool(result.get("success", true)) and int(_state().get("spy_cooldown", 0)) == before_cooldown, "7. a refused 정탐 starts no cooldown")
	_ready_again()
	_state()["chancellor_id"] = ""
	var others := []
	for action_id in ["public_support_disrupt", "loyalty_disrupt", "revolt_instigate", "wedge"]:
		others.append(str(_spy.call("validate_spy_action", action_id, _target).get("reason", "")))
	_expect(others == ["no_chancellor", "no_chancellor", "no_chancellor", "no_chancellor"], "7. the other four spy actions are as before: they ask for the chancellor %s" % str(others))


# ---------------------------------------------------------------- 8
func _check_old_information() -> void:
	_ready_again()
	_state()["city_intel"] = {}
	var result: Dictionary = _service.call("_gather_spy_info", _target, 1, 100)
	var seen := int(_intel().get("turn", 0))
	var panel: Node = _main.get_node_or_null("WorldMapUI/CityInfoPanel")
	var fresh := _hint(_intel(), panel)
	_expect(bool(result.get("success", false)) and seen == int(_state().get("turn_number", 1)) and not fresh.contains("오래된 정보") and not Presenter.format_intel_card(_main, _target).contains("오래된 정보"), "8. a new report is not old (turn %d)" % seen)
	_expect(not WorldMapSpyMission.is_stale(seen, seen + 29) and WorldMapSpyMission.is_stale(seen, seen + 30) and WorldMapSpyMission.is_stale(seen, seen + 90) and not WorldMapSpyMission.is_stale(0, 99), "8. old from turn + 30, not at turn + 29")
	_state()["turn_number"] = seen + 29
	var almost := _hint(_intel(), panel)
	_state()["turn_number"] = seen + 30
	var old := _hint(_intel(), panel)
	var card := Presenter.format_intel_card(_main, _target)
	_expect(not almost.contains("오래된 정보") and old.contains("오래된 정보(30턴 전)") and card.contains("오래된 정보"), "8. the panel and the HUD card say 오래된 정보 at turn + 30 (%s)" % old.left(80).replace("\n", " | "))
	var cut := func(text: String) -> String: return text.substr(text.find("\n"))
	_expect(cut.call(old) == cut.call(fresh) and old.contains("지휘 ") and int((_intel().get("payload", {}) as Dictionary).get("troops", -1)) == int((result.get("payload", {}) as Dictionary).get("troops", -2)), "8. the old report keeps its values")
	_state()["turn_number"] = seen


# ---------------------------------------------------------------- 9
func _check_save() -> void:
	_ready_again()
	var officer := WorldMapSpyMission.officer_id(_main)
	_service.call("_gather_spy_info", _target, 100, 100, 100)
	var intel_before := _intel()
	var parsed: Variant = JSON.parse_string(JSON.stringify(_main.call("_serialize_worldmap_state")))
	_expect(parsed is Dictionary and bool(_main.call("_apply_worldmap_state", parsed)), "9. save -> load")
	_expect(WorldMapOfficerDispatch.busy_reason(_main, officer) == "wounded" and WorldMapOfficerDispatch.busy_turns_left(_main, officer) == 5 and WorldMapOfficerDispatch.badge_text(_main, officer) == " [부상 5턴]", "9. the hurt officer is still hurt after load (%s)" % WorldMapOfficerDispatch.badge_text(_main, officer))
	var heroes: Array = (_intel().get("payload", {}) as Dictionary).get("heroes", [])
	_expect(int(_intel().get("turn", 0)) == int(intel_before.get("turn", -1)) and not heroes.is_empty() and (heroes[0] as Dictionary).get("stats") is Dictionary and int(((heroes[0] as Dictionary).get("stats") as Dictionary).get("intelligence", -1)) == int((((intel_before.get("payload", {}) as Dictionary).get("heroes", []) as Array)[0].stats as Dictionary).get("intelligence", -2)), "9. the report keeps its turn and the officers' stats after load")
	# written before this queue: a busy record without "reason", a report whose officers have no stats
	var records: Dictionary = _state().get(WorldMapOfficerDispatch.STATE_KEY, {})
	(records[officer] as Dictionary).erase("reason")
	var old_intel: Dictionary = _intel().duplicate(true)
	for hero in (old_intel.get("payload", {}) as Dictionary).get("heroes", []):
		(hero as Dictionary).erase("stats")
	(_state().get("city_intel", {}) as Dictionary)[_target] = old_intel
	parsed = JSON.parse_string(JSON.stringify(_main.call("_serialize_worldmap_state")))
	var hint := ""
	if parsed is Dictionary and bool(_main.call("_apply_worldmap_state", parsed)):
		hint = _hint(_intel(), null)
	_expect(WorldMapOfficerDispatch.is_busy(_main, officer) and WorldMapOfficerDispatch.badge_text(_main, officer) == " [파견 5턴]" and hint.contains("소속 장수") and not hint.contains("지휘 "), "9. an older save (no reason, no stats) still loads and reads (%s)" % WorldMapOfficerDispatch.badge_text(_main, officer))
	WorldMapOfficerDispatch.release(_main, officer)


# ---------------------------------------------------------------- 10
func _check_window() -> void:
	_ready_again()
	var nav: Node = _main.get_node_or_null("TopNavCanvas/TopNav")
	var router: Node = nav.get("menu_router") if nav != null else null
	var marker: Variant = (_main.get("_city_markers_by_id") as Dictionary).get(_target)
	_expect(router != null and marker != null, "10. the menu router and the target city exist")
	if router == null or marker == null:
		return
	_main.call("_on_city_marker_selected", marker)
	router.call("route", &"intel")
	for i in 4:
		await process_frame
	var card: Variant = _main.get("_spy_action_card")
	var picker: Node = (card as Node).find_child("SpyOfficerPicker", true, false) if card is Node else null
	_expect(card is Control and (card as Control).is_visible_in_tree() and picker != null and picker.get_parent().name == "SpyActionContent", "10. the 첩보 card is open and carries the officer picker")
	if picker == null:
		return
	var want: Array[String] = []
	for row in WorldMapSpyMission.candidates(_main):
		want.append(str(row.hero_id))
	var ids: Array[String] = picker.call("get_row_ids")
	_expect(ids == want and ids.size() >= 2 and str(picker.call("get_selected_hero_id")) == want[0] and WorldMapSpyMission.requested_officer_id == want[0], "10. the picker lists the free officers, 지력 high first, the best chosen (%d rows)" % ids.size())
	_expect(bool(picker.call("select", want[1])) and WorldMapSpyMission.requested_officer_id == want[1], "10. choosing a row chooses who goes")
	var button: Variant = _main.get("_spy_gather_info_button")
	var chance := int(_spy.call("validate_spy_action", "gather_info", _target).get("success_chance", -1))
	_expect(button is Button and not (button as Button).disabled and (button as Button).tooltip_text.contains("성공 %d%%" % chance), "10. the 정탐 button tells the chosen officer's chance (%s)" % ((button as Button).tooltip_text if button is Button else ""))
	(button as Button).pressed.emit()
	for i in 3:
		await process_frame
	var last: Dictionary = _state().get("last_spy_result", {})
	_expect(str(last.get("officer_id", "")) == want[1] and WorldMapOfficerDispatch.is_busy(_main, want[1]) and not WorldMapOfficerDispatch.is_busy(_main, want[0]), "10. pressing 정탐 sent the chosen officer (%s)" % str(last.get("message", "")))
	var after: Array[String] = picker.call("get_row_ids")
	_expect(not after.has(want[1]) and after.size() == ids.size() - 1, "10. the officer who left is no longer offered")


# ---------------------------------------------------------------- helpers
func _state() -> Dictionary:
	return _main.get("_player_state")


func _ready_again() -> void:
	_state()["spy_cooldown"] = 0
	_state()[WorldMapOfficerDispatch.STATE_KEY] = {}
	WorldMapSpyMission.requested_officer_id = ""
	WorldMapSpyMission.forced_escape_roll = -1


func _intel() -> Dictionary:
	var registry: Variant = _state().get("city_intel", {})
	var entry: Variant = (registry as Dictionary).get(_target, {}) if registry is Dictionary else {}
	return (entry as Dictionary).duplicate(true) if entry is Dictionary else {}


func _hint(intel: Dictionary, panel: Node) -> String:
	var own := panel == null
	if own:
		panel = PanelBase.new()
	var fields: Array[String] = []
	for field in intel.get("fields", []):
		fields.append(str(field))
	var text := str(panel.call("_format_enemy_intel_hint", intel, fields, intel.get("payload", {})))
	if own:
		panel.free()
	return text


func _find_target() -> String:
	var ids: Array = (_main.get("_city_markers_by_id") as Dictionary).keys()
	ids.sort()
	for city_id in ids:
		if bool(_spy.call("validate_spy_action", "gather_info", str(city_id)).get("ok", false)) and not (_main.call("_get_city_stationed_hero_ids_for_battle_context", str(city_id)) as Array).is_empty():
			return str(city_id)
	return ""


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)
		push_error("[SPY_70] FAIL: %s" % message)


func _finish() -> void:
	print("[SPY_70] checks=%d failures=%s" % [_checks, str(_failures)])
	quit(0 if _failures.is_empty() else 1)
