extends SceneTree

# Queue 68 [RECRUIT_68]: 등용 - an officer of an own city asks a ronin of that city to join. Real WorldMap.tscn.
#  1. numbers: all from officer_actions_tuning.json "recruit" (임시); chance = clamp(0.10 + (지력+정치)/200 x 0.60,
#     0.10, 0.85): the lowest 0.10, the highest 0.85, never 0
#  2. who can be asked: a ronin in an own city whose region group is the city's; not in another faction's city, not
#     a ronin of another city, not one from another region group
#  3. sending: gold -50, the officer is dispatched for 1 turn (out of every officer list and the march list), the
#     request waits; the same ronin cannot be asked twice, no gold / no free officer / a full garrison block it
#  4. the answer comes when the turn ends (through the real turn controller): success -> the ronin is a stationed
#     officer of that city under the player and no longer a ronin; failure -> stays a ronin and cannot be asked for
#     3 turns, then can again
#  5. the roll: a fixed seed gives the same rolls, the roll decides against the chance (roll < chance joins)
#  6. save: pending requests, waiting times and the generator survive save -> load (JSON text); a save without them
#     loads as nothing pending
#  7. window: the ronin list of an own city has a 등용 button per ronin, the officer list is 지력+정치 high first,
#     "등용 보내기" sends the chosen officer; another faction's city has no buttons

const WORLDMAP_SCENE_PATH := "res://WorldMap.tscn"
const TUNING := "res://data/worldmap/officer_actions_tuning.json"
const CITY := "hanseong"
const CAP := 6

var _checks := 0
var _failures: Array[String] = []
var _main: Node
var _ronin: Array[String] = []   # the ronin of 한성, in the list's order


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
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
	_ronin = WorldMapRonin.ids_in_city(_main, CITY)
	# as the game starts 한성 is full (6 of 6). Queue 78 (김작 12-08 11:52): 등용 does not look at the cap any more
	# (respect_garrison_cap 0); the switch itself still blocks at 1, which the checks below use where they say so
	_expect(_stationed().size() == CAP and WorldMapRecruit.rule("respect_garrison_cap", 1.0) == 0.0 and bool(WorldMapRecruit.check(_main, CITY, _ronin[0]).ok), "0. a new game: 한성's garrison is full and 등용 is open all the same (stationed %d / cap %d, %s)" % [_stationed().size(), CAP, str(WorldMapRecruit.check(_main, CITY, _ronin[0]).reason)])
	_cap_switch(1)
	_expect(str(WorldMapRecruit.check(_main, CITY, _ronin[0]).reason) == "garrison_full", "0. with the switch at 1 a full garrison blocks 등용 (stationed %d / cap %d)" % [_stationed().size(), CAP])
	_cap_switch(0)
	print("[RECRUIT_68] 한성: stationed %s, ronin %s, gold %d" % [str(_stationed()), str(_ronin), WorldMapRecruit.player_gold(_main)])
	_check_who()
	_check_send()
	_check_result()
	_check_roll()
	_check_save()
	await _check_window()
	_finish()


# ---------------------------------------------------------------- 1
func _check_numbers() -> void:
	var tuning: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TUNING))
	var rule: Dictionary = tuning.get("recruit", {})
	_expect(str(tuning.get("_note", "")).contains("임시") and float(rule.get("base", 0)) == 0.10 and float(rule.get("stat_divisor", 0)) == 200.0 and float(rule.get("stat_weight", 0)) == 0.60 and float(rule.get("min", 0)) == 0.10 and float(rule.get("max", 0)) == 0.85, "1. the chance numbers are in the tuning file (%s)" % str(rule))
	_expect(WorldMapRecruit.gold_cost() == 50 and int(rule.get("gold_cost", 0)) == 50 and WorldMapRecruit.fail_cooldown_turns() == 3 and WorldMapOfficerDispatch.busy_turns("recruit") == 1, "1. gold 50, 3 turns after a refusal, the officer away 1 turn")
	_expect(is_equal_approx(WorldMapRecruit.chance_for_score(0), 0.10) and is_equal_approx(WorldMapRecruit.chance_for_score(100), 0.40) and is_equal_approx(WorldMapRecruit.chance_for_score(200), 0.70), "1. 0 -> 0.10, 100 -> 0.40, 200 -> 0.70 (%.2f %.2f %.2f)" % [WorldMapRecruit.chance_for_score(0), WorldMapRecruit.chance_for_score(100), WorldMapRecruit.chance_for_score(200)])
	_expect(is_equal_approx(WorldMapRecruit.chance_for_score(250), 0.85) and is_equal_approx(WorldMapRecruit.chance_for_score(400), 0.85) and is_equal_approx(WorldMapRecruit.chance_for_score(249), 0.847), "1. the highest is 0.85 (250 and above)")
	var lowest := 1.0
	var highest := 0.0
	for hero_id in HeroDefinitionRegistry.HERO_DATA.keys():
		var chance := WorldMapRecruit.chance_for(HeroDefinitionRegistry.get_hero(str(hero_id)))
		lowest = minf(lowest, chance)
		highest = maxf(highest, chance)
	_expect(lowest >= 0.10 and highest <= 0.85 and lowest > 0.0, "1. every registered hero's chance is within 0.10 .. 0.85 (%.3f .. %.3f)" % [lowest, highest])
	var zhuge := HeroDefinitionRegistry.get_hero("zhuge_liang")
	var score := WorldMapOfficerDispatch.stat(zhuge, "intelligence") + WorldMapOfficerDispatch.stat(zhuge, "politics")
	_expect(is_equal_approx(WorldMapRecruit.chance_for(zhuge), clampf(0.10 + float(score) / 200.0 * 0.60, 0.10, 0.85)), "1. 제갈량 (지력+정치 %d) -> %.3f" % [score, WorldMapRecruit.chance_for(zhuge)])


# ---------------------------------------------------------------- 2
func _check_who() -> void:
	_expect(bool(_main.call("_is_city_owned_by_player_mvp", CITY)) and _ronin.size() == 5 and WorldMapRecruit.garrison_cap(CITY) == CAP and WorldMapRecruit.garrison_cap("pyeongyang") == 5, "2. 한성 is the player's, 5 ronin wait there, its garrison cap is %d (others 5)" % CAP)
	_expect(WorldMapRecruit.city_group(CITY) == "한반도" and WorldMapRecruit.city_group("osaka") == "일본 열도" and WorldMapRecruit.city_group("changsha") == "대륙" and WorldMapRecruit.ronin_group(_ronin[0]) == "한반도", "2. region groups of cities and ronin")
	_make_room(1)
	var ok := WorldMapRecruit.check(_main, CITY, _ronin[0])
	_expect(bool(ok.ok) and str(ok.reason).is_empty(), "2. a ronin of the same region group in an own city can be asked (%s)" % str(ok))
	_expect(str(WorldMapRecruit.check(_main, "gyeongju", "gwan_chang").reason) == "not_own_city", "2. a ronin in another faction's city cannot be asked")
	_expect(str(WorldMapRecruit.check(_main, CITY, "gwan_chang").reason) == "not_here" and str(WorldMapRecruit.check(_main, CITY, "yi_sun_sin").reason) == "not_here", "2. a ronin of another city / a stationed officer cannot be asked from here")
	var state := WorldMapRonin.state(_main)
	var home := str(state["wang_ben"])
	state["wang_ben"] = CITY   # a ronin from 대륙 who came to 한성
	var away := WorldMapRecruit.check(_main, CITY, "wang_ben")
	_expect(str(away.reason) == "region" and not str(away.text).is_empty(), "2. a ronin from another region group cannot be asked (%s)" % str(away))
	state["wang_ben"] = home
	var balhae := WorldMapRonin.ids_in_city(_main, "sanggyeong_yongcheonbu")
	_expect(balhae.size() == 2 and WorldMapRecruit.city_group("sanggyeong_yongcheonbu") == "대륙" and WorldMapRecruit.ronin_group(balhae[0]) == "한반도", "2. 발해's 2 ronin are 한반도 officers waiting in a 대륙 city")
	_expect(balhae.all(func(h): return WorldMapRecruit.region_ok("sanggyeong_yongcheonbu", h)) and not WorldMapRecruit.region_ok("sanggyeong_yongcheonbu", _ronin[0]), "2. queue 78: those two are not checked for the region; another 한반도 ronin still is")


# ---------------------------------------------------------------- 3
func _check_send() -> void:
	var turn := _turn()
	var officers := WorldMapOfficerDispatch.candidates(_main, CITY, "recruit")
	var officer := str(officers[0].hero_id)
	var scores := officers.map(func(row): return int(row.score))
	var sorted_scores := scores.duplicate()
	sorted_scores.sort()
	sorted_scores.reverse()
	_expect(officers.size() >= 2 and scores == sorted_scores and str(officers[0].score_text).contains("등용"), "3. the officer list is 지력+정치 high first (%s)" % str(officers.map(func(row): return "%s %s" % [str(row.name), str(row.score_text)])))
	var gold := WorldMapRecruit.player_gold(_main)
	var result := WorldMapRecruit.start(_main, CITY, _ronin[0], officer)
	_expect(bool(result.ok) and WorldMapRecruit.player_gold(_main) == gold - 50, "3. sent: gold %d -> %d" % [gold, WorldMapRecruit.player_gold(_main)])
	_expect(WorldMapOfficerDispatch.is_busy(_main, officer) and WorldMapOfficerDispatch.busy_turns_left(_main, officer) == 1 and WorldMapOfficerDispatch.busy_command(_main, officer) == "recruit", "3. the officer is dispatched for 1 turn")
	var service = _main.call("_ensure_player_attack_deployment_service")
	var marching := (service.call("get_deployable_heroes", CITY) as Array).map(func(row): return str(row.hero_id))
	_expect(not WorldMapOfficerDispatch.candidates(_main, CITY, "recruit").any(func(row): return str(row.hero_id) == officer) and not marching.has(officer), "3. the sent officer is in no officer list and cannot march")
	var request := WorldMapRecruit.pending_for(_main, _ronin[0])
	_expect(WorldMapRecruit.pending(_main).size() == 1 and str(request.get("officer_id", "")) == officer and int(request.get("start_turn", 0)) == turn and is_equal_approx(float(request.get("chance", 0)), WorldMapRecruit.chance_for(_main.call("_get_hero_entry", officer))) and float(request.get("roll", -1)) >= 0.0 and float(request.get("roll", 2)) < 1.0, "3. the request waits with the officer's chance and its roll (%s)" % str(request))
	_expect(WorldMapRonin.is_ronin(_main, _ronin[0]) and not _stationed().has(_ronin[0]), "3. until the turn ends the ronin is still a ronin")
	_expect(str(WorldMapRecruit.check(_main, CITY, _ronin[0]).reason) == "pending" and not bool(WorldMapRecruit.start(_main, CITY, _ronin[0], str(officers[1].hero_id)).ok) and WorldMapRecruit.player_gold(_main) == gold - 50, "3. the same ronin cannot be asked twice (no gold taken)")
	# the garrison cap counts the waiting request too: stationed + pending = the cap -> blocked
	_expect(_stationed().size() + 1 == CAP and bool(WorldMapRecruit.check(_main, CITY, _ronin[1]).ok), "3. stationed %d + 1 waiting = the cap %d: the next one can be asked all the same" % [_stationed().size(), CAP])
	_cap_switch(1)
	var blocked_start := WorldMapRecruit.start(_main, CITY, _ronin[1], str(officers[1].hero_id))
	_cap_switch(0)
	_expect(_stationed().size() + 1 == CAP and str(blocked_start.reason) == "garrison_full" and not bool(blocked_start.ok), "3. with the switch at 1 a full garrison (stationed %d + 1 waiting = %d) blocks the next one" % [_stationed().size(), CAP])
	_make_room(2)
	_expect(bool(WorldMapRecruit.check(_main, CITY, _ronin[1]).ok), "3. with room again the next ronin can be asked")
	# no gold
	var paid: Dictionary = _main.call("_apply_generic_resource_cost", {"gold": WorldMapRecruit.player_gold(_main) - 49})
	_expect(WorldMapRecruit.player_gold(_main) == 49 and str(WorldMapRecruit.check(_main, CITY, _ronin[1]).reason) == "gold" and not bool(WorldMapRecruit.start(_main, CITY, _ronin[1], str(officers[1].hero_id)).ok) and WorldMapRecruit.player_gold(_main) == 49, "3. 49 gold is not enough (%s)" % str(paid.get("paid", {})))
	_give_gold(500)
	# an officer who is not a candidate (dispatched, or of another city)
	_expect(str(WorldMapRecruit.start(_main, CITY, _ronin[1], officer).reason) == "officer" and str(WorldMapRecruit.start(_main, CITY, _ronin[1], "zhuge_liang").reason) == "officer" and WorldMapRecruit.pending(_main).size() == 1, "3. a dispatched officer or another city's officer cannot be sent")
	for row in WorldMapOfficerDispatch.candidates(_main, CITY, "recruit"):
		WorldMapOfficerDispatch.dispatch(_main, str(row.hero_id), "spy", 1)
	_expect(str(WorldMapRecruit.check(_main, CITY, _ronin[1]).reason) == "officer", "3. with every officer away nobody can be sent")
	for hero_id in _stationed():
		if hero_id != officer:
			WorldMapOfficerDispatch.release(_main, hero_id)


# ---------------------------------------------------------------- 4
func _check_result() -> void:
	var turn := _turn()
	var first := _ronin[0]
	var second := _ronin[1]
	var second_officer := str(WorldMapOfficerDispatch.candidates(_main, CITY, "recruit")[0].hero_id)
	_expect(bool(WorldMapRecruit.start(_main, CITY, second, second_officer).ok) and WorldMapRecruit.pending(_main).size() == 2, "4. a second request on the same turn")
	_set_roll(first, 0.0)    # below any chance (the lowest is 0.10): joins
	_set_roll(second, 0.99)  # above any chance (the highest is 0.85): refused
	var before := _stationed()
	_end_turn()
	_expect(_turn() == turn + 1, "4. the turn ended (%d -> %d)" % [turn, _turn()])
	var results := WorldMapRecruit.last_results(_main)
	_expect(WorldMapRecruit.pending(_main).is_empty() and results.size() == 2 and str(results[0].outcome) == "joined" and str(results[1].outcome) == "failed", "4. both requests got their answer at turn end (%s)" % str(results.map(func(r): return "%s %s" % [str(r.name), str(r.outcome)])))
	var entry: Dictionary = _main.call("_get_hero_entry", first)
	_expect(_stationed().size() == before.size() + 1 and _stationed().has(first) and not WorldMapRonin.is_ronin(_main, first) and not WorldMapRonin.ids_in_city(_main, CITY).has(first), "4. success: %s is stationed in 한성 and no longer a ronin" % first)
	_expect(str(entry.get("faction_id", "")) == "player" and str(entry.get("current_city_id", entry.get("city_id", ""))) == CITY, "4. success: the new officer belongs to the player, in 한성 (%s / %s)" % [str(entry.get("faction_id", "")), str(entry.get("current_city_id", ""))])
	_expect(WorldMapOfficerDispatch.candidates(_main, CITY, "conscript").any(func(row): return str(row.hero_id) == first), "4. success: the new officer is in the officer lists")
	var service = _main.call("_ensure_player_attack_deployment_service")
	_expect((service.call("get_deployable_heroes", CITY) as Array).any(func(row): return str(row.hero_id) == first), "4. success: the new officer can march")
	_expect(WorldMapRonin.is_ronin(_main, second) and not _stationed().has(second) and WorldMapRecruit.cooldown_left(_main, second) == 3 and str(WorldMapRecruit.check(_main, CITY, second).reason) == "cooldown", "4. failure: %s stays a ronin and cannot be asked for 3 turns (%d)" % [second, WorldMapRecruit.cooldown_left(_main, second)])
	_expect(not WorldMapOfficerDispatch.is_busy(_main, second_officer), "4. the sent officers are back on the next turn")
	var last: Dictionary = (_main.get("_player_state") as Dictionary).get("last_turn_resolution_result", {})
	_expect((last.get("officer_action_results", []) as Array).size() == 2 and str(_main.get("_save_management_status")).contains("등용 성공") and str(_main.get("_save_management_status")).contains("등용 실패"), "4. the turn result and the status line tell both answers (%s)" % str(_main.get("_save_management_status")))
	_expect(WorldMapRecruit.resolve_turn(_main, turn).is_empty() and WorldMapRecruit.last_results(_main).size() == 2 and _stationed().size() == before.size() + 1, "4. resolving the same turn again changes nothing")
	_make_room(1)
	_set_turn(turn + 3)
	_expect(WorldMapRecruit.cooldown_left(_main, second) == 1 and not bool(WorldMapRecruit.check(_main, CITY, second).ok), "4. 2 turns later: still 1 turn to wait")
	_set_turn(turn + 4)
	_expect(WorldMapRecruit.cooldown_left(_main, second) == 0 and bool(WorldMapRecruit.check(_main, CITY, second).ok), "4. 3 turns after the refusal the ronin can be asked again")
	# a city lost before the answer: no answer, no waiting time
	var officer := str(WorldMapOfficerDispatch.candidates(_main, CITY, "recruit")[0].hero_id)
	_expect(bool(WorldMapRecruit.start(_main, CITY, second, officer).ok), "4. asked again")
	_set_roll(second, 0.0)
	WorldMapRonin.state(_main)[second] = "gyeongju"   # the ronin is no longer in this city when the answer comes
	var cancelled := WorldMapRecruit.resolve_turn(_main, _turn())
	_expect(cancelled.size() == 1 and str(cancelled[0].outcome) == "cancelled" and WorldMapRonin.is_ronin(_main, second) and WorldMapRecruit.cooldown_left(_main, second) == 0, "4. a request whose ronin left the city is cancelled (%s)" % str(cancelled))
	WorldMapRonin.state(_main)[second] = CITY
	WorldMapOfficerDispatch.release(_main, officer)


# ---------------------------------------------------------------- 5
func _check_roll() -> void:
	_make_room(3)
	_give_gold(500)
	var rolls := []
	for attempt in 2:
		WorldMapRecruit.set_seed(_main, 6868)
		var run := []
		for index in 3:
			var ronin_id := _ronin[2 + index]
			var officer := str(WorldMapOfficerDispatch.candidates(_main, CITY, "recruit")[0].hero_id)
			var sent := WorldMapRecruit.start(_main, CITY, ronin_id, officer)
			run.append(float((sent.get("request", {}) as Dictionary).get("roll", -1.0)))
			WorldMapOfficerDispatch.release(_main, officer)
		rolls.append(run)
		(_main.get("_player_state") as Dictionary)[WorldMapRecruit.PENDING_KEY] = []
	var expected := RandomNumberGenerator.new()
	expected.seed = 6868
	var want := [expected.randf(), expected.randf(), expected.randf()]
	_expect(rolls[0] == rolls[1] and rolls[0] == want and rolls[0][0] != rolls[0][1], "5. the same seed gives the same rolls, one after another (%s)" % str(rolls[0]))
	WorldMapRecruit.set_seed(_main, 6869)
	var officer := str(WorldMapOfficerDispatch.candidates(_main, CITY, "recruit")[0].hero_id)
	var other := WorldMapRecruit.start(_main, CITY, _ronin[2], officer)
	_expect(float(other.request.roll) != float(rolls[0][0]), "5. another seed gives another roll")
	# the roll decides against the chance, at the edge
	var chance := float(other.request.chance)
	_set_roll(_ronin[2], chance)          # roll == chance: refused (roll < chance joins)
	var edge := WorldMapRecruit.resolve_turn(_main, _turn())
	_expect(str(edge[0].outcome) == "failed", "5. roll = chance (%.3f) is a refusal" % chance)
	(_main.get("_player_state") as Dictionary)[WorldMapRecruit.COOLDOWN_KEY] = {}
	WorldMapOfficerDispatch.release(_main, officer)
	_expect(bool(WorldMapRecruit.start(_main, CITY, _ronin[2], officer).ok), "5. asked again")
	_set_roll(_ronin[2], chance - 0.0001)
	var under := WorldMapRecruit.resolve_turn(_main, _turn())
	_expect(str(under[0].outcome) == "joined" and _stationed().has(_ronin[2]), "5. a roll just under the chance joins")
	WorldMapOfficerDispatch.release(_main, officer)


# ---------------------------------------------------------------- 6
func _check_save() -> void:
	_make_room(1)
	_give_gold(500)
	WorldMapRecruit.set_seed(_main, 77)
	var officer := str(WorldMapOfficerDispatch.candidates(_main, CITY, "recruit")[0].hero_id)
	var sent := WorldMapRecruit.start(_main, CITY, _ronin[3], officer)
	var state: Dictionary = _main.get("_player_state")
	state[WorldMapRecruit.COOLDOWN_KEY] = {_ronin[4]: _turn() + 2}
	var saved: Dictionary = JSON.parse_string(JSON.stringify(_main.call("_serialize_worldmap_state")))
	var rng_saved: Dictionary = (saved["player_state"] as Dictionary).get(WorldMapRecruit.RNG_KEY, {})
	state[WorldMapRecruit.PENDING_KEY] = []
	state[WorldMapRecruit.COOLDOWN_KEY] = {}
	WorldMapRecruit.set_seed(_main, 1)
	_expect(bool(_main.call("_apply_worldmap_state", saved.duplicate(true))), "6. the save loads")
	var request := WorldMapRecruit.pending_for(_main, _ronin[3])
	_expect(bool(sent.ok) and str(request.get("officer_id", "")) == officer and is_equal_approx(float(request.get("roll", -1)), float(sent.request.roll)) and is_equal_approx(float(request.get("chance", -1)), float(sent.request.chance)), "6. after the load the request waits with the same roll and chance")
	_expect(WorldMapRecruit.cooldown_left(_main, _ronin[4]) == 2 and WorldMapOfficerDispatch.is_busy(_main, officer), "6. after the load the waiting time and the dispatch are the same")
	var rng_loaded: Dictionary = (_main.get("_player_state") as Dictionary).get(WorldMapRecruit.RNG_KEY, {})
	_expect(str(rng_loaded.get("seed", "")) == "77" and str(rng_loaded.get("state", "x")) == str(rng_saved.get("state", "y")) and rng_saved.get("state") is String, "6. the generator's seed and state are saved as text (%s)" % str(rng_loaded))
	var old_save := saved.duplicate(true)
	for key in [WorldMapRecruit.PENDING_KEY, WorldMapRecruit.COOLDOWN_KEY, WorldMapRecruit.RESULTS_KEY, WorldMapRecruit.RNG_KEY]:
		(old_save["player_state"] as Dictionary).erase(key)
	_expect(bool(_main.call("_apply_worldmap_state", old_save)), "6. a save without the recruit records loads")
	_expect(WorldMapRecruit.pending(_main).is_empty() and WorldMapRecruit.cooldown_left(_main, _ronin[4]) == 0 and WorldMapRecruit.last_results(_main).is_empty() and WorldMapRecruit.resolve_turn(_main, _turn()).is_empty(), "6. an old save: nothing pending, nobody waiting")
	WorldMapOfficerDispatch.release(_main, officer)


# ---------------------------------------------------------------- 7
func _check_window() -> void:
	_make_room(1)
	_give_gold(500)
	var panel := _main.get_node_or_null("WorldMapUI/CityInfoPanel")
	var nav := _main.get_node_or_null("TopNavCanvas/TopNav")
	var router: Node = nav.get("menu_router") if nav != null else null
	_expect(panel != null and router != null, "7. the city panel and the menu router exist")
	if panel == null or router == null:
		return
	var markers: Dictionary = _main.get("_city_markers_by_id")
	markers[CITY].city_selected.emit(markers[CITY])
	await process_frame
	await process_frame
	(panel.find_child("RoninButton", true, false) as Button).pressed.emit()
	await process_frame
	var popup: Control = router.call("get_popup")
	var list := popup.find_child("RoninList", true, false) as VBoxContainer
	var send := popup.find_child("RecruitRoninButton", true, false) as Button
	var picker := popup.find_child("OfficerPicker", true, false) as WorldMapOfficerPicker
	var here := WorldMapRonin.ids_in_city(_main, CITY)
	var buttons := here.map(func(h): return list.get_node_or_null("Ronin_%s/Recruit" % h))
	_expect(here.size() >= 2 and buttons.all(func(b): return b is Button) and send != null and send.visible and send.disabled and picker != null and not picker.visible, "7. an own city: a 등용 button on each of the %d ronin rows; nothing to send yet" % here.size())
	var target := str(here[0])
	(list.get_node("Ronin_%s/Recruit" % target) as Button).pressed.emit()
	await process_frame
	list = popup.find_child("RoninList", true, false) as VBoxContainer
	var expected := WorldMapOfficerDispatch.candidates(_main, CITY, "recruit")
	_expect(picker.is_visible_in_tree() and Array(picker.get_row_ids()) == expected.map(func(row): return str(row.hero_id)) and (popup.find_child("PickerTitle", true, false) as Label).text.contains("지력+정치"), "7. choosing a ronin shows the officer list, 지력+정치 high first (%s)" % str(picker.get_row_texts()))
	var body := (popup.find_child("Body", true, false) as Label).text
	var best: Dictionary = _main.call("_get_hero_entry", str(expected[0].hero_id))
	_expect(not send.disabled and body.contains("성공 확률 %d%%" % roundi(WorldMapRecruit.chance_for(best) * 100.0)) and body.contains("금 50"), "7. the window tells the cost and the chance of the chosen officer (%s)" % body.replace("\n", " / "))
	if expected.size() >= 2:
		picker.select(str(expected[1].hero_id))
		await process_frame
		var second: Dictionary = _main.call("_get_hero_entry", str(expected[1].hero_id))
		_expect((popup.find_child("Body", true, false) as Label).text.contains("성공 확률 %d%%" % roundi(WorldMapRecruit.chance_for(second) * 100.0)), "7. another officer -> that officer's chance")
	var chosen := picker.get_selected_hero_id()
	var gold := WorldMapRecruit.player_gold(_main)
	send.pressed.emit()
	await process_frame
	list = popup.find_child("RoninList", true, false) as VBoxContainer
	var row_button := list.get_node_or_null("Ronin_%s/Recruit" % target) as Button
	_expect(WorldMapRecruit.player_gold(_main) == gold - 50 and str(WorldMapRecruit.pending_for(_main, target).get("officer_id", "")) == chosen and WorldMapOfficerDispatch.is_busy(_main, chosen), "7. 등용 보내기 sends the chosen officer (%s)" % chosen)
	_expect(row_button != null and row_button.disabled and row_button.text == "등용 중" and send.disabled and not picker.visible, "7. the row now reads 등용 중 and nothing more can be sent for it")
	_set_roll(target, 0.0)
	_end_turn()
	router.call("_refresh_popup")
	await process_frame
	list = popup.find_child("RoninList", true, false) as VBoxContainer
	_expect(list.get_node_or_null("Ronin_%s" % target) == null and _stationed().has(target) and (popup.find_child("Body", true, false) as Label).text.contains("등용 성공"), "7. next turn: the ronin left the list, joined the garrison, the window tells it")
	# another faction's city: the list has no buttons
	markers["gyeongju"].city_selected.emit(markers["gyeongju"])
	await process_frame
	await process_frame
	(panel.find_child("RoninButton", true, false) as Button).pressed.emit()
	await process_frame
	list = popup.find_child("RoninList", true, false) as VBoxContainer
	send = popup.find_child("RecruitRoninButton", true, false) as Button   # the popup's buttons are made again when it opens
	var foreign := list.get_children().filter(func(line): return line.get_node_or_null("Recruit") != null)
	# (the AI of 신라 may have taken one of the 4 on by now: queue 78 lets a full garrison ask)
	_expect(list.get_child_count() == WorldMapRonin.ids_in_city(_main, "gyeongju").size() and list.get_child_count() >= 1 and foreign.is_empty() and not send.visible and (popup.find_child("Body", true, false) as Label).text.contains("내 성의 재야만"), "7. another faction's city: the ronin are listed without 등용 buttons")


# ---------------------------------------------------------------- helpers
## respect_garrison_cap for the checks that still show what the switch does (the game ships 0 since queue 78).
func _cap_switch(value: int) -> void:
	(WorldMapOfficerDispatch.tuning().get("recruit", {}) as Dictionary)["respect_garrison_cap"] = value


func _stationed() -> Array:
	return (_main.call("_get_city_stationed_hero_ids_for_battle_context", CITY) as Array).map(func(h): return str(h))


## Leaves `free` free places under the garrison cap in 한성 by sending the last stationed officers to 경주's roster
## (test set-up only; the first officers, who are sent in these checks, stay).
func _make_room(free: int) -> void:
	var waiting := WorldMapRecruit.pending_count_in_city(_main, CITY)
	while _stationed().size() + waiting > CAP - free and _stationed().size() > 2:
		var hero_id := str(_stationed()[_stationed().size() - 1])
		_main.call("_remove_hero_from_other_city_runtime_rosters", hero_id, "")
	_expect(_stationed().size() + waiting <= CAP - free, "set-up: %d free place(s) in 한성 (stationed %d, waiting %d)" % [free, _stationed().size(), waiting])


func _give_gold(amount: int) -> void:
	var missing := amount - WorldMapRecruit.player_gold(_main)
	if missing > 0:
		var city: Dictionary = _main.call("_get_mutable_city_runtime_state", CITY)
		var stock: Dictionary = (city.get("resource_stock", {}) as Dictionary).duplicate(true)
		stock["gold"] = int(stock.get("gold", 0)) + missing
		city["resource_stock"] = stock
		(_main.get("_city_runtime_states") as Dictionary)[CITY] = city


func _set_roll(ronin_id: String, roll: float) -> void:
	for row in WorldMapRecruit.pending(_main):
		if str((row as Dictionary).get("ronin_id", "")) == ronin_id:
			(row as Dictionary)["roll"] = roll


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
		push_error("[RECRUIT_68] FAIL: %s" % message)


func _finish() -> void:
	print("[RECRUIT_68] checks=%d failures=%s" % [_checks, str(_failures)])
	quit(0 if _failures.is_empty() else 1)
