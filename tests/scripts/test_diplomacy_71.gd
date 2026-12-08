extends SceneTree

# Queue 71 [DIPLOMACY_71]: 외교 sends an envoy (사신). Real WorldMap.tscn, new game.
#  1. numbers: officer_actions_tuning.json "diplomacy" (임시); the bounds of
#       p -> clamp(p + (정치 - 60) / 100 x 0.30, 0.05, 0.95)
#  2. who goes: every free officer of the player's cities, 정치 high first; the best goes when none is chosen
#  3. 사절 파견: the envoy leaves when the request is submitted (1 turn), the request keeps who went, the result at
#     the turn end is the same as before (relation + the definition's delta) and names the envoy
#  4. 동맹 제안: the acceptance score is the old rate moved by the envoy's 정치 - a high 정치 envoy is accepted
#     where a low 정치 envoy is refused, with the same relation and the same price
#  5. each request settles with its own envoy, even though that envoy is away at the turn end
#  6. the chosen envoy goes; a chosen officer who is away is not replaced by somebody else
#  7. nobody free: refused, told why, nothing is paid, no request is written
#  8. save: a pending request keeps its envoy through save -> load; a request written before this queue (no envoy)
#     still settles, with the old rate
#  9. the AI's requests need no envoy (queue 74)
# 10. window: the 외교 card carries the envoy picker; choosing a row chooses who goes

const WORLDMAP_SCENE_PATH := "res://WorldMap.tscn"
const TUNING := "res://data/worldmap/officer_actions_tuning.json"
const Diplomacy := preload("res://scripts/worldmap/actions/diplomacy_action_service.gd")
const Strategy := preload("res://scripts/worldmap/actions/strategy_request_service.gd")

var _checks := 0
var _failures: Array[String] = []
var _main: Node
var _ctl: Object
var _player := ""
var _targets: Array[String] = []
var _city_of := {}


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
	_ctl = _main.call("_ensure_diplomacy_controller")
	_player = str(_main.call("_get_current_player_faction_id"))
	_collect_targets()
	_expect(_targets.size() >= 4, "at least four other factions with a city (%d)" % _targets.size())
	if _targets.size() < 4:
		_finish()
		return
	_check_who_goes()
	_check_envoy_action()
	_check_alliance()
	_check_chosen()
	_check_nobody()
	_check_save()
	_check_ai()
	await _check_window()
	WorldMapEnvoyMission.requested_officer_id = ""
	_finish()


# ---------------------------------------------------------------- 1
func _check_numbers() -> void:
	var tuning: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TUNING))
	var rule: Dictionary = tuning.get("diplomacy", {})
	_expect(is_equal_approx(float(rule.get("politics_pivot", -1)), 60.0) and is_equal_approx(float(rule.get("politics_weight", -1)), 0.30) and is_equal_approx(float(rule.get("chance_min", -1)), 0.05) and is_equal_approx(float(rule.get("chance_max", -1)), 0.95) and str(rule.get("_rule", "")).contains("임시") and WorldMapOfficerDispatch.busy_turns("diplomacy") == 1, "1. the numbers are in the tuning file, marked 임시 (%s)" % str(rule))
	var f := func(p: int, politics: int) -> int: return WorldMapEnvoyMission.adjusted_percent_for(p, politics)
	_expect(f.call(50, 60) == 50 and f.call(50, 100) == 62 and f.call(50, 0) == 32 and f.call(50, 70) == 53 and f.call(50, 50) == 47, "1. 정치 60 changes nothing; 100 -> +12, 70 -> +3, 50 -> -3, 0 -> -18 (%d %d %d)" % [f.call(50, 60), f.call(50, 100), f.call(50, 0)])
	_expect(f.call(0, 0) == 5 and f.call(10, 0) == 5 and f.call(23, 0) == 5 and f.call(24, 0) == 6 and f.call(100, 100) == 95 and f.call(90, 100) == 95 and f.call(83, 100) == 95 and f.call(82, 100) == 94 and f.call(100, 60) == 95 and f.call(0, 60) == 5, "1. never under 5 or over 95 (%d %d %d %d)" % [f.call(23, 0), f.call(24, 0), f.call(83, 100), f.call(82, 100)])


# ---------------------------------------------------------------- 2
func _check_who_goes() -> void:
	_ready_again()
	var rows := WorldMapEnvoyMission.candidates(_main)
	var scores := []
	var stationed := 0
	for city_id in _main.call("_get_player_city_ids_for_national_stock_mvp"):
		stationed += (_main.call("_get_city_stationed_hero_ids_for_battle_context", str(city_id)) as Array).size()
	for row in rows:
		scores.append(int(row.score) if int(row.score) == _politics(str(row.hero_id)) else -1)
	var sorted_scores := scores.duplicate()
	sorted_scores.sort()
	sorted_scores.reverse()
	_expect(rows.size() >= 6 and rows.size() == stationed and scores == sorted_scores and not scores.has(-1) and int(scores[0]) > int(scores[scores.size() - 1]), "2. every officer of the player's cities (%d of %d), 정치 high first %s" % [rows.size(), stationed, str(scores)])
	_expect(WorldMapEnvoyMission.officer_id(_main) == str(rows[0].hero_id) and WorldMapEnvoyMission.is_required(_main), "2. the best goes when none is chosen")


# ---------------------------------------------------------------- 3
func _check_envoy_action() -> void:
	_ready_again()
	var target := _targets[0]
	_set_relation(target, 60)
	var best := WorldMapEnvoyMission.officer_id(_main)
	var check: Dictionary = _ctl.call("_validate_diplomacy_action", "envoy", _city_of[target])
	var gold_before := _national_gold()
	var submitted: Dictionary = _ctl.call("execute", "envoy", _city_of[target])
	var request := _request_for(target, "envoy")
	_expect(bool(check.get("ok", false)) and str(check.get("envoy_id", "")) == best and bool(submitted.get("submitted", false)) and str(submitted.get("envoy_id", "")) == best and str(submitted.get("message", "")).contains("사신") and str(submitted.get("message", "")).contains(str(submitted.get("envoy_name", "?"))), "3. 사절 파견 submitted, the envoy named (%s)" % str(submitted.get("message", submitted.get("reason", ""))))
	_expect(WorldMapOfficerDispatch.is_busy(_main, best) and WorldMapOfficerDispatch.busy_turns_left(_main, best) == 1 and WorldMapOfficerDispatch.busy_command(_main, best) == "diplomacy" and WorldMapOfficerDispatch.badge_text(_main, best) == " [파견 1턴]", "3. the envoy is 파견 중 1턴 from the submission (%s)" % WorldMapOfficerDispatch.badge_text(_main, best))
	_expect(str(request.get("envoy_id", "")) == best and int(request.get("fixed_context", {}).get("relation_delta", 0)) == int(check.get("relation_delta", -1)) and gold_before - _national_gold() == 30, "3. the request keeps who went; the price is the old one (30 gold)")
	_end_turn()
	var resolved := _request_for(target, "envoy")
	var result: Dictionary = resolved.get("result", {})
	_expect(str(resolved.get("status", "")) == "resolved" and bool(result.get("success", false)) and _score(target) == 60 + int(check.get("relation_delta", 0)) and int(check.get("relation_delta", 0)) >= 5 and str(result.get("envoy_id", "")) == best, "3. at the turn end: relation 60 -> %d as before, the result names the envoy (%s)" % [_score(target), str(resolved.get("status", ""))])
	_expect(not WorldMapOfficerDispatch.is_busy(_main, best) and WorldMapEnvoyMission.officer_id(_main) == best and not WorldMapEnvoyMission.resolving and WorldMapEnvoyMission.resolving_officer_id.is_empty(), "3. the envoy is back the next turn")


# ---------------------------------------------------------------- 4, 5
func _check_alliance() -> void:
	_ready_again()
	_seed({"gold": 5000, "silk": 1000, "rice": 500})
	var cost: Dictionary = Diplomacy.get_action_definition("alliance_proposal").get("cost", {})
	var rows := WorldMapEnvoyMission.candidates(_main)
	var high := str(rows[0].hero_id)
	var low := str(rows[rows.size() - 1].hero_id)
	var yes := _targets[1]
	var no := _targets[2]
	# the relation at which the old rate is exactly 68, for both factions
	WorldMapEnvoyMission.resolving = true   # nobody goes: the old rate
	var score_yes := _score_for_acceptance(yes, cost, 68)
	var score_no := _score_for_acceptance(no, cost, 68)
	var old_yes := int(_ctl.call("_calculate_alliance_acceptance_chance", yes, cost, 8))
	var old_no := int(_ctl.call("_calculate_alliance_acceptance_chance", no, cost, 8))
	WorldMapEnvoyMission.resolving = false
	_expect(score_yes >= 0 and score_no >= 0 and old_yes == 68 and old_no == 68, "4. the old rate (nobody sent) is 68 for both, under the 70 needed (%d / %d)" % [old_yes, old_no])
	var want_high := WorldMapEnvoyMission.adjusted_percent_for(68, _politics(high))
	var want_low := WorldMapEnvoyMission.adjusted_percent_for(68, _politics(low))
	WorldMapEnvoyMission.requested_officer_id = high
	var shown_high := int(_ctl.call("_validate_diplomacy_action", "alliance_proposal", _city_of[yes]).get("acceptance_score", -1))
	var first: Dictionary = _ctl.call("execute", "alliance_proposal", _city_of[yes])
	WorldMapEnvoyMission.requested_officer_id = low
	var shown_low := int(_ctl.call("_validate_diplomacy_action", "alliance_proposal", _city_of[no]).get("acceptance_score", -1))
	var second: Dictionary = _ctl.call("execute", "alliance_proposal", _city_of[no])
	WorldMapEnvoyMission.requested_officer_id = ""
	_expect(_politics(high) >= 67 and _politics(low) < 60 and shown_high == want_high and want_high >= 70 and shown_low == want_low and want_low < 68, "4. 정치 %d -> %d (accepted), 정치 %d -> %d (refused): 68 + (정치 - 60) x 0.3" % [_politics(high), shown_high, _politics(low), shown_low])
	_expect(bool(first.get("submitted", false)) and bool(second.get("submitted", false)) and str(first.get("envoy_id", "")) == high and str(second.get("envoy_id", "")) == low and WorldMapOfficerDispatch.is_busy(_main, high) and WorldMapOfficerDispatch.is_busy(_main, low), "4. both proposals submitted, each with its own envoy away")
	_end_turn()
	var accepted := _request_for(yes, "alliance_proposal")
	var refused := _request_for(no, "alliance_proposal")
	_expect(str(_relation(yes).get("status", "")) == "allied" and bool(accepted.get("result", {}).get("accepted", false)) and int(accepted.get("result", {}).get("acceptance_score", -1)) == want_high and str(accepted.get("result", {}).get("envoy_id", "")) == high, "5. the high 정치 envoy's proposal is accepted with %d (%s)" % [want_high, str(accepted.get("result", {}).get("acceptance_score"))])
	_expect(str(_relation(no).get("status", "")) != "allied" and str(refused.get("status", "")) == "resolved" and not bool(refused.get("result", {}).get("accepted", true)) and int(refused.get("result", {}).get("acceptance_score", -1)) == want_low and str(refused.get("result", {}).get("envoy_id", "")) == low, "5. the low 정치 envoy's proposal is refused with %d - same relation, same price (%s)" % [want_low, str(refused.get("result", {}).get("acceptance_score"))])


# ---------------------------------------------------------------- 6
func _check_chosen() -> void:
	_ready_again()
	var target := _targets[0]
	_set_relation(target, 60)
	var rows := WorldMapEnvoyMission.candidates(_main)
	var chosen := str(rows[2].hero_id)
	WorldMapEnvoyMission.requested_officer_id = chosen
	var submitted: Dictionary = _ctl.call("execute", "envoy", _city_of[target])
	_expect(bool(submitted.get("submitted", false)) and str(submitted.get("envoy_id", "")) == chosen and WorldMapOfficerDispatch.is_busy(_main, chosen) and not WorldMapOfficerDispatch.is_busy(_main, str(rows[0].hero_id)), "6. the chosen officer (third by 정치) went, not the best")
	var other := _targets[3]
	_set_relation(other, 60)
	var again: Dictionary = _ctl.call("_validate_diplomacy_action", "envoy", _city_of[other])
	_expect(not bool(again.get("ok", true)) and str(again.get("reason", "")) == "no_envoy", "6. the chosen officer is away: nobody goes in their place (%s)" % str(again.get("reason", "")))
	WorldMapEnvoyMission.requested_officer_id = ""
	_expect(bool(_ctl.call("_validate_diplomacy_action", "envoy", _city_of[other]).get("ok", false)), "6. with no choice the best free officer goes")


# ---------------------------------------------------------------- 7
func _check_nobody() -> void:
	_ready_again()
	var target := _targets[0]
	_set_relation(target, 60)
	for row in WorldMapEnvoyMission.candidates(_main):
		WorldMapOfficerDispatch.dispatch(_main, str(row.hero_id), "conscript", 2)
	var gold_before := _national_gold()
	var requests_before := _ledger().size()
	var check: Dictionary = _ctl.call("_validate_diplomacy_action", "envoy", _city_of[target])
	var refused: Dictionary = _ctl.call("execute", "envoy", _city_of[target])
	_expect(not bool(check.get("ok", true)) and str(check.get("reason", "")) == "no_envoy" and str(check.get("message", "")).contains("장수") and not bool(refused.get("success", true)) and str(refused.get("reason", "")) == "no_envoy", "7. nobody free: refused, told why (%s)" % str(check.get("message", "")))
	_expect(_national_gold() == gold_before and _ledger().size() == requests_before, "7. nothing is paid and no request is written")
	var all_refused := true
	for action_id in ["tribute", "trade_agreement", "alliance_proposal"]:
		if str(_ctl.call("_validate_diplomacy_action", action_id, _city_of[target]).get("reason", "")) != "no_envoy":
			all_refused = false
	_expect(all_refused, "7. the same for 조공, 교역 협정 and 동맹 제안")


# ---------------------------------------------------------------- 8
func _check_save() -> void:
	_ready_again()
	var target := _targets[0]
	_set_relation(target, 60)
	var envoy := WorldMapEnvoyMission.officer_id(_main)
	_ctl.call("execute", "envoy", _city_of[target])
	var parsed: Variant = JSON.parse_string(JSON.stringify(_main.call("_serialize_worldmap_state")))
	_expect(parsed is Dictionary and bool(_main.call("_apply_worldmap_state", parsed)), "8. save -> load with a pending request")
	_ctl = _main.call("_ensure_diplomacy_controller")
	var pending := _request_for(target, "envoy", "pending")
	_expect(str(pending.get("envoy_id", "")) == envoy and WorldMapOfficerDispatch.is_busy(_main, envoy), "8. the pending request keeps its envoy and the envoy is still away after load")
	_end_turn()
	_expect(str(_request_for(target, "envoy").get("status", "")) == "resolved" and _score(target) > 60, "8. it settles after load (%d)" % _score(target))
	# a request written before this queue: no envoy on it
	_ready_again()
	_seed({"gold": 5000, "silk": 1000, "rice": 500})
	var ally := _targets[1]
	var cost: Dictionary = Diplomacy.get_action_definition("alliance_proposal").get("cost", {})
	_set_relation(ally, 50, "neutral")
	WorldMapEnvoyMission.resolving = true
	var score := _score_for_acceptance(ally, cost, 70)
	WorldMapEnvoyMission.resolving = false
	_expect(score >= 0, "8. a relation whose old rate is exactly 70 exists")
	_ctl.call("execute", "alliance_proposal", _city_of[ally])
	var request_id := str(_request_for(ally, "alliance_proposal", "pending").get("request_id", ""))
	var stored: Dictionary = _ledger()[request_id]
	stored.erase("envoy_id")
	stored.erase("envoy_name")
	stored.erase("envoy_busy_turns")
	_state()[WorldMapOfficerDispatch.STATE_KEY] = {}
	parsed = JSON.parse_string(JSON.stringify(_main.call("_serialize_worldmap_state")))
	_expect(parsed is Dictionary and bool(_main.call("_apply_worldmap_state", parsed)), "8. save -> load with an older request")
	_ctl = _main.call("_ensure_diplomacy_controller")
	_end_turn()
	var old := _request_for(ally, "alliance_proposal")
	_expect(str(old.get("status", "")) == "resolved" and int(old.get("result", {}).get("acceptance_score", -1)) == 70 and bool(old.get("result", {}).get("accepted", false)) and str(old.get("result", {}).get("envoy_id", "")) == "", "8. an older request (no envoy) settles with the old rate 70 (%s)" % str(old.get("result", {}).get("acceptance_score")))


# ---------------------------------------------------------------- 9
func _check_ai() -> void:
	_ready_again()
	for row in WorldMapEnvoyMission.candidates(_main):
		WorldMapOfficerDispatch.dispatch(_main, str(row.hero_id), "conscript", 2)
	var source := _targets[2]
	var target := _targets[3]
	var entry: Dictionary = _ctl.call("_ensure_faction_relation_entry", source, target)
	entry["score"] = 50
	entry["status"] = "neutral"
	entry["diplomacy_action_cooldown"] = 0
	_store_relation(source, target, entry)
	for city_id in (_main.get_script().get_script_constant_map()["CITY_HUD_DATA"] as Dictionary).keys():
		if str(_main.call("_get_city_owner_faction_id_for_trade_display", str(city_id))) == source:
			_main.call("_set_city_storage", str(city_id), {"gold": 500})
	var submitted: Dictionary = _ctl.call("submit_strategy_request", source, "envoy", target, str(_city_of[target]))
	_end_turn()
	var relations: Dictionary = _state().get("faction_relations", {})
	var after := int((relations.get(str(_ctl.call("_make_faction_relation_key", source, target)), {}) as Dictionary).get("score", -1))
	_expect(bool(submitted.get("success", false)) and after > 50, "9. an AI faction's request needs no envoy and settles (%s, 50 -> %d)" % [str(submitted.get("reason", "ok")), after])


# ---------------------------------------------------------------- 10
func _check_window() -> void:
	_ready_again()
	var target := _targets[0]
	_set_relation(target, 60)
	var nav: Node = _main.get_node_or_null("TopNavCanvas/TopNav")
	var router: Node = nav.get("menu_router") if nav != null else null
	var marker: Variant = (_main.get("_city_markers_by_id") as Dictionary).get(_city_of[target])
	_expect(router != null and marker != null, "10. the menu router and the target city exist")
	if router == null or marker == null:
		return
	_main.call("_on_city_marker_selected", marker)
	router.call("route", &"diplomacy")
	for i in 4:
		await process_frame
	var card: Variant = _main.get("_diplomacy_action_card")
	var picker: Node = (card as Node).find_child("EnvoyPicker", true, false) if card is Node else null
	_expect(card is Control and (card as Control).is_visible_in_tree() and picker != null and picker.get_parent().name == "DiplomacyActionContent", "10. the 외교 card is open and carries the envoy picker")
	if picker == null:
		return
	var want: Array[String] = []
	for row in WorldMapEnvoyMission.candidates(_main):
		want.append(str(row.hero_id))
	var ids: Array[String] = picker.call("get_row_ids")
	_expect(ids == want and ids.size() >= 2 and str(picker.call("get_selected_hero_id")) == want[0] and WorldMapEnvoyMission.requested_officer_id == want[0] and str(picker.get("command_id")) == "diplomacy", "10. the picker lists the free officers, 정치 high first, the best chosen (%d rows)" % ids.size())
	_expect(bool(picker.call("select", want[1])) and WorldMapEnvoyMission.requested_officer_id == want[1], "10. choosing a row chooses who goes")
	var button: Variant = _main.get("_diplomacy_envoy_button")
	_expect(button is Button and not (button as Button).disabled, "10. the 사절 파견 button is enabled")
	if button is Button:
		(button as Button).pressed.emit()
	for i in 3:
		await process_frame
	var request := _request_for(target, "envoy", "pending")
	_expect(str(request.get("envoy_id", "")) == want[1] and WorldMapOfficerDispatch.is_busy(_main, want[1]) and not WorldMapOfficerDispatch.is_busy(_main, want[0]), "10. pressing 사절 파견 sent the chosen officer (%s)" % str(_state().get("last_diplomacy_action_result", {}).get("message", "")))
	var after: Array[String] = picker.call("get_row_ids")
	_expect(not after.has(want[1]) and after.size() == ids.size() - 1, "10. the envoy who left is no longer offered")


# ---------------------------------------------------------------- helpers
func _state() -> Dictionary:
	return _main.get("_player_state")


func _ready_again() -> void:
	_state()[WorldMapOfficerDispatch.STATE_KEY] = {}
	WorldMapEnvoyMission.requested_officer_id = ""
	WorldMapEnvoyMission.resolving = false
	WorldMapEnvoyMission.resolving_officer_id = ""
	_seed({"gold": 3000, "silk": 500, "rice": 500})
	for faction in _targets:
		var cooldowns: Variant = _state().get("diplomacy_action_cooldowns", {})
		if cooldowns is Dictionary:
			(cooldowns as Dictionary).erase(faction)
	# no request of an earlier check may be left pending for the same pair
	for request_id in _ledger().keys():
		if str((_ledger()[request_id] as Dictionary).get("status", "")) == "pending":
			_ledger().erase(request_id)


func _politics(hero_id: String) -> int:
	return WorldMapOfficerDispatch.stat(_main.call("_get_hero_entry", hero_id), "politics")


func _collect_targets() -> void:
	var ids: Array = (_main.get_script().get_script_constant_map()["CITY_HUD_DATA"] as Dictionary).keys()
	ids.sort()
	for city_id in ids:
		var owner := str(_main.call("_get_city_owner_faction_id_for_trade_display", str(city_id)))
		if owner.is_empty() or owner == _player or _city_of.has(owner):
			continue
		_city_of[owner] = str(city_id)
		_targets.append(owner)


func _set_relation(faction: String, score: int, status: String = "neutral") -> void:
	var entry: Dictionary = _ctl.call("_ensure_faction_relation_entry", _player, faction)
	entry["score"] = score
	entry["status"] = status
	entry["diplomacy_action_cooldown"] = 0
	entry["alliance_turns_remaining"] = 0
	_store_relation(_player, faction, entry)
	var cooldowns: Dictionary = _state().get("diplomacy_action_cooldowns", {}) if _state().get("diplomacy_action_cooldowns", {}) is Dictionary else {}
	cooldowns.erase(faction)
	_state()["diplomacy_action_cooldowns"] = cooldowns


func _store_relation(a: String, b: String, entry: Dictionary) -> void:
	var relations: Dictionary = _state().get("faction_relations", {}) if _state().get("faction_relations", {}) is Dictionary else {}
	relations[str(_ctl.call("_make_faction_relation_key", a, b))] = entry
	_state()["faction_relations"] = relations
	_ctl.call("_sync_diplomacy_action_mirror_state_from_relations")


func _relation(faction: String) -> Dictionary:
	var relations: Dictionary = _state().get("faction_relations", {})
	return (relations.get(str(_ctl.call("_make_faction_relation_key", _player, faction)), {}) as Dictionary).duplicate(true)


func _score(faction: String) -> int:
	return int(_relation(faction).get("score", -1))


func _score_for_acceptance(faction: String, cost: Dictionary, wanted: int) -> int:
	for score in range(0, 101):
		_set_relation(faction, score)
		if int(_ctl.call("_calculate_alliance_acceptance_chance", faction, cost, 8)) == wanted:
			return score
	return -1


func _seed(stock: Dictionary) -> void:
	var cities := Array(_main.call("_get_national_payment_city_ids_mvp"))
	for index in cities.size():
		_main.call("_set_city_storage", str(cities[index]), stock if index == 0 else {})


func _national_gold() -> int:
	return int((_main.call("_get_player_national_resource_stock_mvp") as Dictionary).get("gold", 0))


func _ledger() -> Dictionary:
	if not (_state().get(Strategy.LEDGER_KEY) is Dictionary):
		_state()[Strategy.LEDGER_KEY] = {}
	return _state()[Strategy.LEDGER_KEY]


func _request_for(faction: String, action_id: String, status: String = "") -> Dictionary:
	var ids := _ledger().keys()
	ids.sort()
	ids.reverse()
	for request_id in ids:
		var request: Dictionary = _ledger()[request_id]
		if str(request.get("target_faction_id", "")) == faction and str(request.get("action_id", "")) == action_id and (status.is_empty() or str(request.get("status", "")) == status):
			return request.duplicate(true)
	return {}


func _end_turn() -> void:
	var turn_controller = _main.call("_ensure_turn_controller")
	_state()["pending_invasion_event"] = {}
	turn_controller.call("request_end_turn")
	turn_controller.call("finish_enemy_turn")
	_state()["pending_invasion_event"] = {}
	_main.call("_clear_pending_invasion_event_mvp")


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)
		push_error("[DIPLOMACY_71] FAIL: %s" % message)


func _finish() -> void:
	print("[DIPLOMACY_71] checks=%d failures=%s" % [_checks, str(_failures)])
	quit(0 if _failures.is_empty() else 1)
