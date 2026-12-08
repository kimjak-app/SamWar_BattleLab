extends SceneTree

# Queue 65b [MAIN_PENDING_65B]: the lines that waited for worldmap_main.gd. Real WorldMap.tscn, new game, 한성.
#  1. a dispatched officer fights no battle: out of the defence / auto battle list and the sortie list, the reason
#     is "dispatched", the city's officer list carries "[파견 N턴]"; back when the turns are over
#  2. the AI's officers (queue 74) are back by the player's turn: none is kept out of a defence
#  3. the chancellor dropdown: every free officer stationed in the capital (no aptitude needed), 지력 high first,
#     each line with the score; an officer who is away is not on it
#  4. 동맹 제안: the acceptance rate moves with the envoy's 정치 (queue 71 full, commit 5b2eaee)
#  5. the debug reveal does not change main's enemy baseline (saved intel only)
#  6. the 모병 line of the city window writes the real gain
#  7. the 첩보 / 외교 cards name who goes
#  8. the running research line carries the chancellor's speed
#  9. (Kim F6 12-08 11:44) a foreign city's window reads the spy report on its right side: before 정탐 the governor,
#     the loyalty and the garrison are locked; right after a success 개성 shows 왕건, 충성도 and the 6 officers seen
#     (apart from the 재야 line); 30 turns later they are locked again as 오래된 정보; the governor dropdown and the
#     policy are hidden in a foreign city and back in an own city; the debug reveal shows the same without saving

const WORLDMAP_SCENE_PATH := "res://WorldMap.tscn"
const CITY := "hanseong"
const SCHOLAR := "jeong_do_jeon"
const ADMIRAL := "yi_sun_sin"
const TECH_ECONOMY := "nation_tax_reform"
const ENEMY_CITY := "gaeseong"
const ENEMY_GOVERNOR := "wang_geon"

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
	_state()["chancellor_id"] = ""
	WorldMapChancellor.sync_office(_main)
	_check_dispatched()
	_check_chancellor_dropdown()
	_check_alliance()
	_check_debug_reveal()
	_check_recruit_line()
	_check_cards()
	_check_research_line()
	await _check_foreign_city_window()
	_check_ai_officers_back()
	_finish()


# ---------------------------------------------------------------- 1
func _check_dispatched() -> void:
	var stationed: Array = _main.call("_get_city_stationed_hero_ids_for_battle_context", CITY)
	_expect(stationed.has(ADMIRAL), "1. 이순신 is stationed in 한성")
	_expect(not bool(_main.call("_is_hero_captured_for_battle", ADMIRAL)) and str(_main.call("_get_hero_battle_exclusion_reason", ADMIRAL)) == "" and str(_main.call("_get_hero_state_badge_text", ADMIRAL)) == "", "1. a free officer: not excluded, no reason, no badge")
	_expect((_main.call("_get_t03_eligible_city_hero_ids", CITY) as Array).has(ADMIRAL) and (_main.call("_get_available_player_attack_main_hero_ids", CITY) as Array).has(ADMIRAL), "1. a free officer is on the defence list and the sortie list")
	var sent: Dictionary = WorldMapOfficerDispatch.dispatch(_main, ADMIRAL, "conscript", 2)
	_expect(bool(sent.get("ok", false)) and bool(_main.call("_is_hero_captured_for_battle", ADMIRAL)) and str(_main.call("_get_hero_battle_exclusion_reason", ADMIRAL)) == "dispatched", "1. dispatched for 2 turns: excluded, reason dispatched (%s)" % str(_main.call("_get_hero_battle_exclusion_reason", ADMIRAL)))
	_expect(not (_main.call("_get_t03_eligible_city_hero_ids", CITY) as Array).has(ADMIRAL), "1. not on the defence / auto battle list")
	_expect(not (_main.call("_get_available_player_attack_main_hero_ids", CITY) as Array).has(ADMIRAL), "1. not on the sortie list")
	_expect(str(_main.call("_get_hero_state_badge_text", ADMIRAL)) == " [파견 2턴]" and str(_main.call("_get_hero_display_name_with_state", ADMIRAL, "이순신")) == "이순신 [파견 2턴]", "1. the officer list carries [파견 2턴] (%s)" % str(_main.call("_get_hero_state_badge_text", ADMIRAL)))
	var again: Dictionary = WorldMapOfficerDispatch.dispatch(_main, ADMIRAL, "spy")
	_expect(not bool(again.get("ok", true)) and str(again.get("reason", "")) == "dispatched", "1. cannot be sent again while away")
	_end_turn()
	_expect(bool(_main.call("_is_hero_captured_for_battle", ADMIRAL)) and str(_main.call("_get_hero_state_badge_text", ADMIRAL)) == " [파견 1턴]", "1. one turn later: still away, [파견 1턴]")
	_end_turn()
	_expect(not bool(_main.call("_is_hero_captured_for_battle", ADMIRAL)) and str(_main.call("_get_hero_battle_exclusion_reason", ADMIRAL)) == "" and str(_main.call("_get_hero_state_badge_text", ADMIRAL)) == "" and (_main.call("_get_t03_eligible_city_hero_ids", CITY) as Array).has(ADMIRAL), "1. two turns later: back, on the defence list again")
	# The wounded state of a battle still wins over a dispatch.
	WorldMapOfficerDispatch.dispatch(_main, ADMIRAL, "conscript", 1)
	var hero_states: Dictionary = _main.get("_hero_runtime_states") if _main.get("_hero_runtime_states") is Dictionary else {}
	var before: Variant = hero_states.get(ADMIRAL)
	hero_states[ADMIRAL] = {"status": "wounded", "wounded": true, "wounded_turns_remaining": 3}
	_expect(str(_main.call("_get_hero_battle_exclusion_reason", ADMIRAL)) == "wounded_recovery" and str(_main.call("_get_hero_state_badge_text", ADMIRAL)) == " [부상 3턴]", "1. a battle wound is named first (%s / %s)" % [str(_main.call("_get_hero_battle_exclusion_reason", ADMIRAL)), str(_main.call("_get_hero_state_badge_text", ADMIRAL))])
	if before == null:
		hero_states.erase(ADMIRAL)
	else:
		hero_states[ADMIRAL] = before
	WorldMapOfficerDispatch.release(_main, ADMIRAL)


# ---------------------------------------------------------------- 3
func _check_chancellor_dropdown() -> void:
	var stationed: Array = _main.call("_get_city_stationed_hero_ids_for_battle_context", CITY)
	var ids: Array = _main.call("_get_player_chancellor_candidate_hero_ids")
	var without_aptitude: Array[String] = []
	var in_order := true
	for index in ids.size():
		var hero: Dictionary = _main.call("_get_hero_entry", str(ids[index]))
		if int(hero.get("chancellor_primary_aptitude", 0)) <= 0 and int(hero.get("chancellor_secondary_aptitude", 0)) <= 0:
			without_aptitude.append(str(ids[index]))
		if index > 0 and WorldMapOfficerDispatch.stat(hero, "intelligence") > WorldMapOfficerDispatch.stat(_main.call("_get_hero_entry", str(ids[index - 1])), "intelligence"):
			in_order = false
	_expect(ids.size() == stationed.size() and ids.size() >= 4, "3. every officer stationed in the capital may sit: %d of %d" % [ids.size(), stationed.size()])
	_expect(not without_aptitude.is_empty(), "3. officers without a chancellor aptitude are on the list (%s)" % str(without_aptitude))
	_expect(in_order and str(ids[0]) == SCHOLAR, "3. 지력 high first, 정도전 on top (%s)" % str(ids))
	_main.call("_populate_chancellor_assignment_dropdown")
	var option: OptionButton = _main.get("chancellor_assignment_option")
	var lines_ok := option != null and option.item_count == ids.size() + 1 and option.get_item_text(0) == "미임명"
	if lines_ok:
		for index in ids.size():
			var hero_id := str(ids[index])
			var want := "%s · 재상 %d" % [str(_main.call("_format_hero_name_by_id", hero_id, hero_id)), WorldMapOfficerDispatch.stat(_main.call("_get_hero_entry", hero_id), "intelligence")]
			if option.get_item_text(index + 1) != want or str(option.get_item_metadata(index + 1)) != hero_id:
				lines_ok = false
	_expect(lines_ok, "3. the dropdown: 미임명 + one line per officer with the score (%s)" % (option.get_item_text(1) if option != null and option.item_count > 1 else "-"))
	WorldMapOfficerDispatch.dispatch(_main, ADMIRAL, "conscript", 1)
	var away_ids: Array = _main.call("_get_player_chancellor_candidate_hero_ids")
	_main.call("_populate_chancellor_assignment_dropdown")
	var on_dropdown := false
	for index in option.item_count:
		if str(option.get_item_metadata(index)) == ADMIRAL:
			on_dropdown = true
	_expect(not away_ids.has(ADMIRAL) and away_ids.size() == ids.size() - 1 and not on_dropdown and not WorldMapChancellor.appoint(_main, ADMIRAL), "3. an officer who is away is not a candidate and cannot be seated")
	WorldMapOfficerDispatch.release(_main, ADMIRAL)
	var plain := str(without_aptitude[0]) if not without_aptitude.is_empty() else ""
	_expect(not plain.is_empty() and WorldMapChancellor.appoint(_main, plain) and str(_state().get("chancellor_id", "")) == plain and str(_main.call("_get_hero_state_badge_text", plain)) == " [재상]", "3. an officer without an aptitude can be seated (%s), badge [재상]" % plain)
	_state()["chancellor_id"] = ""
	WorldMapChancellor.sync_office(_main)


# ---------------------------------------------------------------- 4
func _check_alliance() -> void:
	var rows: Array[Dictionary] = WorldMapEnvoyMission.candidates(_main)
	var high := ""
	var low := ""
	for row in rows:
		var hero_id := str(row.hero_id)
		if high.is_empty() or WorldMapEnvoyMission.politics_of(_main, hero_id) > WorldMapEnvoyMission.politics_of(_main, high):
			high = hero_id
		if low.is_empty() or WorldMapEnvoyMission.politics_of(_main, hero_id) < WorldMapEnvoyMission.politics_of(_main, low):
			low = hero_id
	var controller: Object = _main.call("_ensure_diplomacy_controller")
	var service: Object = controller.get("_service")
	var target := ""
	for faction_id in (_main.get("FACTION_LABELS") as Dictionary).keys() if _main.get("FACTION_LABELS") is Dictionary else []:
		if str(faction_id) != str(_main.call("_get_current_player_faction_id")) and str(faction_id) != "neutral":
			target = str(faction_id)
			break
	WorldMapEnvoyMission.requested_officer_id = high
	var with_high := int(service.call("calculate_alliance_acceptance_chance", controller, target, {}, 10))
	WorldMapEnvoyMission.requested_officer_id = low
	var with_low := int(service.call("calculate_alliance_acceptance_chance", controller, target, {}, 10))
	WorldMapEnvoyMission.requested_officer_id = ""
	var gap := WorldMapEnvoyMission.politics_of(_main, high) - WorldMapEnvoyMission.politics_of(_main, low)
	_expect(not high.is_empty() and high != low and gap >= 20, "4. two envoys with different 정치 (%s %d, %s %d)" % [high, WorldMapEnvoyMission.politics_of(_main, high), low, WorldMapEnvoyMission.politics_of(_main, low)])
	_expect(not target.is_empty() and with_high > with_low, "4. 동맹 제안 to %s: the rate follows the envoy's 정치 (%d%% with %s, %d%% with %s)" % [target, with_high, high, with_low, low])


# ---------------------------------------------------------------- 5
func _check_debug_reveal() -> void:
	var presenter: Object = _main.call("_ensure_spy_presenter")
	var enemy := ""
	for city_id in (_main.get("_city_markers_by_id") as Dictionary).keys():
		if bool(_main.call("_is_city_owned_by_enemy_mvp", str(city_id))) and (presenter.call("get_saved_city_intel_entry", str(city_id)) as Dictionary).is_empty():
			enemy = str(city_id)
			break
	_expect(not enemy.is_empty(), "5. an enemy city with no saved intel (%s)" % enemy)
	if enemy.is_empty():
		return
	var city: Dictionary = _main.call("_get_city_hud_entry", enemy)
	var before: Dictionary = _main.call("_get_enemy_spy_resistance_baseline_mvp", city)
	var provider_before: Variant = presenter.get("debug_intel_provider")
	presenter.set("debug_intel_provider", func(_city_id: String) -> Dictionary:
		return {"fields": ["troops", "loyalty", "resources", "heroes"], "payload": {"troops": 999, "loyalty": 99}, "observed_turn": 1, "level": 3})
	var shown: Dictionary = presenter.call("get_city_intel_entry", enemy)
	var with_reveal: Dictionary = _main.call("_get_enemy_spy_resistance_baseline_mvp", city)
	var saved: Dictionary = presenter.call("get_saved_city_intel_entry", enemy)
	presenter.set("debug_intel_provider", provider_before)
	_expect(not shown.is_empty() and saved.is_empty(), "5. the reveal shows an entry on the screen; nothing is saved")
	_expect(with_reveal == before and bool(with_reveal.get("masked", false)) and str(with_reveal.get("reason", "")) == "insufficient_intel", "5. main's enemy baseline is the same with the reveal on (%s)" % str(with_reveal.get("reason", "")))


# ---------------------------------------------------------------- 6
func _check_recruit_line() -> void:
	_state()[WorldMapOfficerDispatch.STATE_KEY] = {}
	var before := int(_main.call("_get_city_troops_for_battle_context", CITY))
	_main.call("_on_city_info_recruitment_requested", CITY, 100)
	var gain := int(_main.call("_get_city_troops_for_battle_context", CITY)) - before
	var line := str(_main.get("_save_management_status"))
	_expect(gain > 0 and gain != 100, "6. the officer's score makes the gain something other than the asked 100 (+%d)" % gain)
	_expect(line.contains("모병 +%d " % gain) and line.contains("병력 %d → %d" % [before, before + gain]), "6. the line writes the real gain (%s)" % line)


# ---------------------------------------------------------------- 7
func _check_cards() -> void:
	_state()[WorldMapOfficerDispatch.STATE_KEY] = {}
	WorldMapSpyMission.requested_officer_id = ""
	WorldMapEnvoyMission.requested_officer_id = ""
	var marker: Variant = null
	var markers: Dictionary = _main.get("_city_markers_by_id")
	var ids: Array = markers.keys()
	ids.sort()
	for city_id in ids:
		if bool(_main.call("_is_city_owned_by_enemy_mvp", str(city_id))):
			marker = markers[city_id]
			break
	_expect(marker != null, "7. an enemy city to look at")
	if marker == null:
		return
	var spy_id := WorldMapSpyMission.officer_id(_main)
	var envoy_id := WorldMapEnvoyMission.officer_id(_main)
	_main.call("_refresh_spy_action_card", marker)
	var spy_line := str((_main.get("_spy_action_status_label") as Label).text)
	var spy_want := "정탐 장수 %s(지력 %d)" % [str(_main.call("_format_hero_name_by_id", spy_id, spy_id)), WorldMapOfficerDispatch.stat(_main.call("_get_hero_entry", spy_id), "intelligence")]
	_expect(not spy_id.is_empty() and spy_line.ends_with(" / " + spy_want) and spy_line.begins_with("대상 "), "7. the 첩보 card names who goes (%s)" % spy_line)
	_main.call("_refresh_diplomacy_action_card", marker)
	var card: Variant = _main.get("_diplomacy_action_card")
	var diplomacy_line := str((_main.get("_diplomacy_action_status_label") as Label).text)
	var envoy_want := "사신 %s(정치 %d)" % [str(_main.call("_format_hero_name_by_id", envoy_id, envoy_id)), WorldMapEnvoyMission.politics_of(_main, envoy_id)]
	_expect(card is Control and (card as Control).visible and not envoy_id.is_empty() and diplomacy_line.ends_with(" / " + envoy_want), "7. the 외교 card names the envoy (%s)" % diplomacy_line)
	# Chosen by hand: the line follows; with everybody away it says so.
	var other := ""
	for row in WorldMapSpyMission.candidates(_main):
		if str(row.hero_id) != spy_id:
			other = str(row.hero_id)
			break
	WorldMapSpyMission.requested_officer_id = other
	_main.call("_refresh_spy_action_card", marker)
	_expect(not other.is_empty() and str((_main.get("_spy_action_status_label") as Label).text).contains("정탐 장수 %s(" % str(_main.call("_format_hero_name_by_id", other, other))), "7. the chosen officer is the one named")
	WorldMapSpyMission.requested_officer_id = ""
	var everybody := {}
	for row in WorldMapSpyMission.candidates(_main):
		everybody[str(row.hero_id)] = "conscript"
	WorldMapOfficerDispatch.mark_busy(_main, everybody)
	_main.call("_refresh_spy_action_card", marker)
	_main.call("_refresh_diplomacy_action_card", marker)
	_expect(str((_main.get("_spy_action_status_label") as Label).text).ends_with(" / 정탐 장수 없음") and str((_main.get("_diplomacy_action_status_label") as Label).text).ends_with(" / 사신 없음"), "7. with everybody away: 정탐 장수 없음 / 사신 없음")
	_state()[WorldMapOfficerDispatch.STATE_KEY] = {}


# ---------------------------------------------------------------- 8
func _check_research_line() -> void:
	var active := {"tech_id": TECH_ECONOMY, "started_turn": _turn(), "remaining_turns": 6, "duration_turns": 6}
	_state()["national_tech_research"] = {"active": active}
	_state()[WorldMapChancellor.CARRY_KEY] = {}
	_state()["chancellor_id"] = ""
	WorldMapChancellor.sync_office(_main)
	var empty_line := str(_main.call("_format_domestic_tech_active_research_summary_mvp", active))
	_expect(empty_line.ends_with("(남은 6턴)"), "8. an empty seat: the line is the old one (%s)" % empty_line)
	_state()["chancellor_id"] = SCHOLAR
	_state()[WorldMapChancellor.OFFICE_KEY] = {"hero_id": SCHOLAR, "since_turn": 0}
	var speed := WorldMapChancellor.multiplier(_main.call("_get_hero_entry", SCHOLAR), WorldMapChancellor.field_of_tech(TECH_ECONOMY))
	var estimate := WorldMapChancellor.estimated_turns(6, speed, 0.0)
	var line := str(_main.call("_format_domestic_tech_active_research_summary_mvp", active))
	_expect(estimate < 6 and line.ends_with("(남은 6턴 → 재상 속도로 %d턴)" % estimate), "8. 정도전 seated (x%.2f): %s" % [speed, line])
	var last := {"tech_id": TECH_ECONOMY, "remaining_turns": 1, "duration_turns": 6}
	_expect(str(_main.call("_format_domestic_tech_active_research_summary_mvp", last)).ends_with("(남은 1턴)"), "8. on the last turn nothing is added")
	_expect(str(_main.call("_format_domestic_tech_active_research_summary_mvp", {})) == "진행 중인 연구 없음", "8. no research: the old words")
	_state()["national_tech_research"] = {"active": {}}
	_state()["chancellor_id"] = ""
	WorldMapChancellor.sync_office(_main)


# ---------------------------------------------------------------- 9
func _check_foreign_city_window() -> void:
	_state()[WorldMapOfficerDispatch.STATE_KEY] = {}
	_state()["spy_cooldown"] = 0
	_state()["city_intel"] = {}
	WorldMapSpyMission.requested_officer_id = ""
	var panel: Node = _main.get("city_info_panel")
	var marker: Variant = (_main.get("_city_markers_by_id") as Dictionary).get(ENEMY_CITY)
	var own_marker: Variant = (_main.get("_city_markers_by_id") as Dictionary).get(CITY)
	_expect(panel != null and marker != null and own_marker != null, "9. the city window, 개성 and 한성 exist")
	if panel == null or marker == null or own_marker == null:
		return
	var spy: Object = _main.call("_ensure_spy_controller")
	var service: Object = spy.get("_service")
	var real_loyalty := int(_main.call("_get_city_loyalty_value", _main.call("_get_city_hud_entry", ENEMY_CITY)))
	var real_officers: Array = _main.call("_get_city_stationed_hero_ids_for_battle_context", ENEMY_CITY)
	var seen_count := real_officers.size()   # 6 as the game starts; 고려 may have taken a ronin on by now (queue 78)
	# before
	_main.call("_on_city_marker_selected", marker)
	await process_frame
	_expect(_label(panel, "governor_name_label") == "정탐 필요" and _label(panel, "loyalty_label") == "충성도: 정탐 필요" and _garrison(panel) == ["주둔 무장: 정탐 필요"], "9. before 정탐: governor, loyalty and garrison are locked (%s / %s / %s)" % [_label(panel, "governor_name_label"), _label(panel, "loyalty_label"), str(_garrison(panel))])
	_expect(not (panel.get("governor_assign_option") as Control).visible and not (panel.get("governor_policy_option") as Control).visible, "9. a foreign city shows no governor dropdown and no policy")
	# right after a success
	var check: Dictionary = spy.call("validate_spy_action", "gather_info", ENEMY_CITY)
	var result: Dictionary = service.call("_gather_spy_info", ENEMY_CITY, 1, 100)
	var fields: Array = check.get("fields", [])
	_expect(bool(result.get("success", false)) and fields.has("troops") and fields.has("resources") and fields.has("heroes") and fields.has("loyalty") and fields.has("governor"), "9. a successful 정탐 reports troops, stock, officers, loyalty and the governor (%s)" % str(fields))
	_main.call("_on_city_marker_selected", marker)
	await process_frame
	var rows := _garrison(panel)
	var governor_name := str(_main.call("_format_hero_name_by_id", ENEMY_GOVERNOR, ENEMY_GOVERNOR))
	_expect(_label(panel, "governor_name_label") == governor_name and _label(panel, "governor_policy_description_label") == "공개 정보: 태수 확인", "9. after: the governor slot names %s (%s)" % [governor_name, _label(panel, "governor_name_label")])
	_expect(_label(panel, "loyalty_label").begins_with("충성도 %d · " % real_loyalty) and int((panel.get("loyalty_bar") as Range).value) == real_loyalty, "9. after: 충성도 %d (%s)" % [real_loyalty, _label(panel, "loyalty_label")])
	_expect(seen_count >= 6 and rows.size() == seen_count + 1 and rows[0] == "확인된 장수 %d명" % seen_count and rows.has("GarrisonHero_%s" % ENEMY_GOVERNOR), "9. after: the garrison slot lists the %d officers seen (%s)" % [seen_count, str(rows)])
	var governor_row: Node = (panel.get("_garrison_list_container") as Node).get_node_or_null("GarrisonHero_%s" % ENEMY_GOVERNOR)
	var stats_label: Node = governor_row.find_child("StatsLabel", true, false) if governor_row != null else null
	var hero: Dictionary = _main.call("_get_hero_entry", ENEMY_GOVERNOR)
	_expect(stats_label is Label and (stats_label as Label).text == "태수 · 지휘 %d / 무력 %d / 지력 %d / 정치 %d" % [WorldMapOfficerDispatch.stat(hero, "leadership"), WorldMapOfficerDispatch.stat(hero, "martial"), WorldMapOfficerDispatch.stat(hero, "intelligence"), WorldMapOfficerDispatch.stat(hero, "politics")], "9. after: a row carries the four stats seen, the governor marked (%s)" % ((stats_label as Label).text if stats_label is Label else "-"))
	var ronin_button: Variant = panel.get("_ronin_button")
	_expect(ronin_button is Button and not rows.any(func(row: String) -> bool: return row.contains("재야")), "9. the 재야 line is its own button, not a garrison row")
	_expect(not (panel.get("governor_assign_option") as Control).visible and not (panel.get("governor_policy_option") as Control).visible, "9. after: still no dropdown and no policy")
	# an own city: the dropdown and the policy are back
	_main.call("_on_city_marker_selected", own_marker)
	await process_frame
	_expect((panel.get("governor_assign_option") as Control).visible and (panel.get("governor_policy_option") as Control).visible and not _garrison(panel).has("확인된 장수 %d명" % seen_count), "9. an own city: the governor dropdown and the policy are back")
	# 30 turns later
	var registry: Dictionary = _state().get("city_intel", {})
	var seen := int((registry.get(ENEMY_CITY, {}) as Dictionary).get("turn", 0))
	var fresh := WorldMapSpyMission.intel_fresh_turns()
	var turn_before := int(_state().get("turn_number", 1))
	_state()["turn_number"] = seen + fresh - 1
	_main.call("_on_city_marker_selected", marker)
	await process_frame
	_expect(_label(panel, "governor_name_label") == governor_name and _garrison(panel).size() == seen_count + 1, "9. %d turns old: still shown" % (fresh - 1))
	_state()["turn_number"] = seen + fresh
	_main.call("_on_city_marker_selected", marker)
	await process_frame
	_expect(_label(panel, "governor_name_label") == "오래된 정보 · 추가 정탐 필요" and _label(panel, "loyalty_label") == "충성도: 오래된 정보 · 추가 정탐 필요" and _garrison(panel) == ["주둔 무장: 오래된 정보 · 추가 정탐 필요"] and int((panel.get("loyalty_bar") as Range).value) == 0, "9. %d turns old: locked again as 오래된 정보 (%s / %s / %s)" % [fresh, _label(panel, "governor_name_label"), _label(panel, "loyalty_label"), str(_garrison(panel))])
	_state()["turn_number"] = turn_before
	# the debug reveal: the same path, nothing saved
	_state()["city_intel"] = {}
	var presenter: Object = _main.call("_ensure_spy_presenter")
	var provider_before: Variant = presenter.get("debug_intel_provider")
	var revealed: Dictionary = {"turn": _turn(), "fields": ["troops", "resources", "publicSupport", "loyalty", "governor", "tech", "heroes"], "estimated": false, "payload": service.call("_build_spy_info_payload", ENEMY_CITY, ["troops", "resources", "publicSupport", "loyalty", "governor", "tech", "heroes"], false)}
	presenter.set("debug_intel_provider", func(city_id: String) -> Dictionary: return revealed if city_id == ENEMY_CITY else {})
	_main.call("_on_city_marker_selected", marker)
	await process_frame
	var reveal_ok := _label(panel, "governor_name_label") == governor_name and _label(panel, "loyalty_label").begins_with("충성도 %d · " % real_loyalty) and _garrison(panel).size() == seen_count + 1
	presenter.set("debug_intel_provider", provider_before)
	_expect(reveal_ok and (_state().get("city_intel", {}) as Dictionary).is_empty(), "9. the debug reveal shows governor, loyalty and officers on the same path; nothing is saved")
	_main.call("_on_city_marker_selected", marker)
	await process_frame
	_expect(_label(panel, "governor_name_label") == "정탐 필요" and _garrison(panel) == ["주둔 무장: 정탐 필요"], "9. reveal off: locked again")
	_state()[WorldMapOfficerDispatch.STATE_KEY] = {}
	_state()["spy_cooldown"] = 0


func _label(panel: Node, property: String) -> String:
	var label: Variant = panel.get(property)
	return str((label as Label).text) if label is Label else ""


## The garrison slot's rows: a label's text, or the row's node name (GarrisonHero_<id>).
func _garrison(panel: Node) -> Array[String]:
	var rows: Array[String] = []
	var container: Variant = panel.get("_garrison_list_container")
	if container is Node:
		for child in (container as Node).get_children():
			if child.is_queued_for_deletion():
				continue
			rows.append(str((child as Label).text) if child is Label else str(child.name))
	return rows


# ---------------------------------------------------------------- 2
func _check_ai_officers_back() -> void:
	_state()[WorldMapOfficerDispatch.STATE_KEY] = {}
	_end_turn()
	var player := str(_main.call("_get_current_player_faction_id"))
	var recorded := 0
	var away: Array[String] = []
	for hero_id in WorldMapOfficerDispatch.busy_records(_main).keys():
		var hero: Dictionary = _main.call("_get_hero_entry", str(hero_id))
		if str(hero.get("side", "")) == player:
			continue
		recorded += 1
		if bool(_main.call("_is_hero_captured_for_battle", str(hero_id))) and str(_main.call("_get_hero_battle_exclusion_reason", str(hero_id))) == "dispatched":
			away.append(str(hero_id))
	_expect(recorded > 0, "2. the AI sent officers on the enemy turn (%d records)" % recorded)
	_expect(away.is_empty(), "2. on the player's turn no AI officer is kept out of a defence by a dispatch (%d away: %s)" % [away.size(), str(away).left(120)])


# ---------------------------------------------------------------- helpers
func _state() -> Dictionary:
	return _main.get("_player_state")


func _turn() -> int:
	return int(_main.call("_get_current_world_turn_number_mvp"))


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
		push_error("[MAIN_PENDING_65B] FAIL: %s" % message)


func _finish() -> void:
	print("[MAIN_PENDING_65B] checks=%d failures=%s" % [_checks, str(_failures)])
	quit(0 if _failures.is_empty() else 1)
