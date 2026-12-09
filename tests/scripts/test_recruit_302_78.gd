extends SceneTree

# Queue 78 [RECRUIT_302_78]: two changes to 등용 (Drive 302, 김작 12-08 11:52). Real WorldMap.tscn, new game as 조선.
#  1. numbers: recruit.respect_garrison_cap is 0, region_exempt_factions is ["발해"], require_same_region_group stays 1
#  2. the cap: 한성 is full (6 of 6) and every one of its 5 ronin can be asked; all 5 are sent on one turn, join, and
#     한성 then holds 11 officers with its cap still 6; they are in the city's officer lists and survive save -> load
#  3. 발해: 대광현 / 정효공주 (한반도 officers waiting in 상경 용천부, a 대륙 city) pass the region check there, for the
#     player's rule and for the AI's; one of them, waiting in 한성, is taken on by 조선
#  4. the other ronin: a 대륙 or 일본 ronin in 한성 is still refused for the region, a 한반도 ronin in a 대륙 city too;
#     without the list the two of 발해 are refused again (so it is the list that lets them through)
#  5. AI: a full AI city can ask (사비 5 of 5), 발해 asks its own ronin, and after the enemy turn the AI cities that
#     took one on hold more officers than their cap
#     Queue 80 gave the AI its own switch (recruit.ai_respect_garrison_cap, shipped 1: the AI keeps to the cap).
#     This test sets it to 0 after reading the numbers: it shows queue 78's rule; test_ai_recruit_cap_80 shows the shipped one.

const WORLDMAP_SCENE_PATH := "res://WorldMap.tscn"
const CITY := "hanseong"
const CAP := 6
const BALHAE_CITY := "sanggyeong_yongcheonbu"
const BALHAE := ["dae_gwang_hyeon", "jeong_hyo_gongju"]
const SEED := 9

var _checks := 0
var _failures: Array[String] = []
var _main: Node
var _ronin: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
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
	_check_numbers()
	_check_region()
	_check_ai_conditions()
	_check_over_cap()
	_finish()


func _rule() -> Dictionary:
	return WorldMapOfficerDispatch.tuning().get("recruit", {})


# ---------------------------------------------------------------- 1
func _check_numbers() -> void:
	_expect(WorldMapRecruit.rule("respect_garrison_cap", 1.0) == 0.0 and WorldMapRecruit.rule("require_same_region_group", 0.0) == 1.0, "1. respect_garrison_cap 0, require_same_region_group 1")
	_expect(WorldMapRecruit.rule("ai_respect_garrison_cap", 0.0) == 1.0, "1. ai_respect_garrison_cap ships 1 (queue 80)")
	_rule()["ai_respect_garrison_cap"] = 0   # from here on queue 78's rule for the AI: the cap is not looked at
	_expect(_rule().get("region_exempt_factions", []) == ["발해"], "1. region_exempt_factions is [발해] %s" % str(_rule().get("region_exempt_factions", [])))
	_expect(BALHAE.all(func(h): return str(WorldMapRonin.row(h).get("roster_faction", "")) == "발해") and WorldMapRonin.rows().filter(func(row): return str(row.roster_faction) == "발해").size() == 2, "1. the list covers exactly 대광현 and 정효공주")


# ---------------------------------------------------------------- 3, 4
func _check_region() -> void:
	_expect(BALHAE.all(func(h): return WorldMapRonin.city_of(_main, h) == BALHAE_CITY) and WorldMapRecruit.city_group(BALHAE_CITY) == "대륙" and BALHAE.all(func(h): return WorldMapRecruit.ronin_group(h) == "한반도"), "3. the two of 발해 are 한반도 officers waiting in 상경 용천부 (대륙)")
	_expect(BALHAE.all(func(h): return WorldMapRecruit.region_ok(BALHAE_CITY, h)), "3. they pass the region check in 상경 용천부")
	_expect(BALHAE.all(func(h): return WorldMapAiOfficerTurn.recruit_block_reason(_main, BALHAE_CITY, h).is_empty()), "3. 발해 (AI) can ask both: %s" % str(BALHAE.map(func(h): return WorldMapAiOfficerTurn.recruit_block_reason(_main, BALHAE_CITY, h))))
	_expect(str(WorldMapRecruit.check(_main, BALHAE_CITY, BALHAE[0]).reason) == "not_own_city", "3. 조선 cannot ask them there: the city is 발해's (%s)" % str(WorldMapRecruit.check(_main, BALHAE_CITY, BALHAE[0]).reason))
	var state := WorldMapRonin.state(_main)
	state[BALHAE[1]] = CITY            # 정효공주 comes to 한성 (a 한반도 city of the player)
	_expect(bool(WorldMapRecruit.check(_main, CITY, BALHAE[1]).ok), "3. 정효공주 in 한성 can be asked by 조선 (%s)" % str(WorldMapRecruit.check(_main, CITY, BALHAE[1]).reason))
	# 4. everyone else is checked as before
	var moved := {"wang_ben": "대륙", "wakisaka_yasuharu": "일본 열도"}
	for hero_id in moved:
		var home := str(state[hero_id])
		state[hero_id] = CITY
		var away := WorldMapRecruit.check(_main, CITY, hero_id)
		_expect(WorldMapRecruit.ronin_group(hero_id) == str(moved[hero_id]) and str(away.reason) == "region" and not str(away.text).is_empty(), "4. a %s ronin (%s) in 한성 is refused for the region (%s)" % [str(moved[hero_id]), hero_id, str(away.reason)])
		state[hero_id] = home
	_expect(not WorldMapRecruit.region_ok(BALHAE_CITY, _ronin[0]) and not WorldMapRecruit.region_ok("changsha", _ronin[0]) and WorldMapRecruit.region_ok(CITY, _ronin[0]), "4. a 한반도 ronin of another roster faction: 한반도 cities only")
	state[_ronin[0]] = BALHAE_CITY
	_expect(WorldMapAiOfficerTurn.recruit_block_reason(_main, BALHAE_CITY, _ronin[0]) == "region", "4. the AI's rule refuses that ronin in 상경 용천부 too")
	state[_ronin[0]] = CITY
	var wrong := []
	for row in WorldMapRonin.rows():
		var hero_id := str(row.hero_id)
		var same := WorldMapRecruit.city_group(str(row.city_id)) == str(row.group)
		if WorldMapRecruit.region_ok(str(row.city_id), hero_id) != (same or BALHAE.has(hero_id)):
			wrong.append(hero_id)
	_expect(wrong.is_empty(), "4. all 51 at their starting city: the region check passes exactly when the groups match, plus the two of 발해 %s" % str(wrong))
	var list: Array = _rule().get("region_exempt_factions", [])
	_rule()["region_exempt_factions"] = []
	_expect(BALHAE.all(func(h): return not WorldMapRecruit.region_ok(BALHAE_CITY, h)) and WorldMapAiOfficerTurn.recruit_block_reason(_main, BALHAE_CITY, BALHAE[0]) == "region", "4. without the list the two of 발해 are refused again")
	_rule()["region_exempt_factions"] = list
	_rule()["require_same_region_group"] = 0
	state["wang_ben"] = CITY
	_expect(bool(WorldMapRecruit.check(_main, CITY, "wang_ben").ok), "4. the region switch at 0 still lets everyone through")
	state["wang_ben"] = "changsha"
	_rule()["require_same_region_group"] = 1


# ---------------------------------------------------------------- 5 (before the turn)
func _check_ai_conditions() -> void:
	var sabi := (_main.call("_get_city_stationed_hero_ids_for_battle_context", "sabi") as Array).size()
	_expect(sabi == WorldMapRecruit.garrison_cap("sabi") and WorldMapAiOfficerTurn.recruit_block_reason(_main, "sabi", "do_chim").is_empty(), "5. 사비 is full (%d of %d) and 백제 can ask 도침" % [sabi, WorldMapRecruit.garrison_cap("sabi")])
	_rule()["respect_garrison_cap"] = 1
	_rule()["ai_respect_garrison_cap"] = 1
	_expect(WorldMapAiOfficerTurn.recruit_block_reason(_main, "sabi", "do_chim") == "garrison_full" and str(WorldMapRecruit.check(_main, CITY, _ronin[0]).reason) == "garrison_full", "5. with the switches at 1 both rules block a full garrison again")
	_rule()["respect_garrison_cap"] = 0
	_rule()["ai_respect_garrison_cap"] = 0


# ---------------------------------------------------------------- 2, 3, 5
func _check_over_cap() -> void:
	var before := _stationed(CITY)
	_expect(before.size() == CAP and WorldMapRecruit.garrison_cap(CITY) == CAP and _ronin.size() == 5, "2. 한성: %d officers of %d, 5 ronin" % [before.size(), CAP])
	_expect(_ronin.all(func(h): return bool(WorldMapRecruit.check(_main, CITY, h).ok)), "2. all 5 can be asked although the garrison is full %s" % str(_ronin.map(func(h): return str(WorldMapRecruit.check(_main, CITY, h).reason))))
	_give_gold(1000)
	var gold := WorldMapRecruit.player_gold(_main)
	var asked: Array[String] = []
	for hero_id in _ronin + [BALHAE[1]]:
		var officers := WorldMapOfficerDispatch.candidates(_main, CITY, "recruit")
		if officers.is_empty():
			break
		if bool(WorldMapRecruit.start(_main, CITY, hero_id, str(officers[0].hero_id)).ok):
			asked.append(hero_id)
	_expect(asked.size() == 6 and WorldMapRecruit.pending(_main).size() == 6 and WorldMapRecruit.player_gold(_main) == gold - 6 * WorldMapRecruit.gold_cost(), "2. six requests on one turn (the 5 of 한성 and 정효공주), %d gold each: %d sent" % [WorldMapRecruit.gold_cost(), asked.size()])
	_expect(WorldMapOfficerDispatch.candidates(_main, CITY, "recruit").is_empty() and str(WorldMapRecruit.check(_main, CITY, _ronin[0]).reason) == "pending", "2. all six officers of 한성 are out; nothing else stops the requests")
	for row in WorldMapRecruit.pending(_main):
		(row as Dictionary)["roll"] = 0.0     # below any chance: joins
	WorldMapAiOfficerTurn.set_seed(_main, SEED)
	var ai_before := {}
	for city_id in (_main.get("_city_markers_by_id") as Dictionary):
		ai_before[str(city_id)] = _stationed(str(city_id)).size()
	_end_turn()
	var after := _stationed(CITY)
	_expect(after.size() == CAP + 6 and asked.all(func(h): return after.has(h) and not WorldMapRonin.is_ronin(_main, h)), "2. all six joined: 한성 holds %d officers" % after.size())
	_expect(WorldMapRecruit.garrison_cap(CITY) == CAP and before.all(func(h): return after.has(h)), "2. the cap is still %d and the 6 who were there stay" % CAP)
	_expect(after.has(BALHAE[1]) and WorldMapRonin.ids_in_city(_main, CITY).is_empty(), "3. 정효공주 is an officer of 조선 in 한성; no ronin is left there")
	for i in 2:      # the officers come back from the errand
		_end_turn()
	var free := WorldMapOfficerDispatch.candidates(_main, CITY, "recruit").map(func(row): return str(row.hero_id))
	var service = _main.call("_ensure_player_attack_deployment_service")
	var marching := (service.call("get_deployable_heroes", CITY) as Array).map(func(row): return str(row.hero_id))
	_expect(asked.all(func(h): return free.has(h)) and asked.all(func(h): return marching.has(h)), "2. the new officers are in 한성's officer list (%d) and can march (%d listed)" % [free.size(), marching.size()])
	var saved: Dictionary = JSON.parse_string(JSON.stringify(_main.call("_serialize_worldmap_state")))
	_expect(bool(_main.call("_apply_worldmap_state", saved.duplicate(true))), "2. the save loads")
	var loaded := _stationed(CITY)
	_expect(loaded.size() == after.size() and asked.all(func(h): return loaded.has(h) and not WorldMapRonin.is_ronin(_main, h)), "2. after save -> load 한성 still holds %d officers" % loaded.size())
	# 5. the AI
	var result := WorldMapAiOfficerTurn.last_result(_main)
	var over := []
	var player_faction := str(_main.call("_get_current_player_faction_id"))
	for city_id in ai_before:
		var owner := str(_main.call("_get_city_owner_id_for_battle_context", city_id))
		if owner.is_empty() or owner == player_faction:
			continue
		var count := _stationed(city_id).size()
		if count > WorldMapRecruit.garrison_cap(city_id) and count > int(ai_before[city_id]):
			over.append("%s %d/%d" % [city_id, count, WorldMapRecruit.garrison_cap(city_id)])
	_expect(not over.is_empty(), "5. AI cities that took a ronin on hold more officers than their cap %s" % str(over))
	_expect(not WorldMapRonin.is_ronin(_main, BALHAE[0]) and _stationed(BALHAE_CITY).has(BALHAE[0]), "5. 발해 took 대광현 on in 상경 용천부 (seed %d, three turns)" % SEED)
	print("[RECRUIT_302_78] 한성 %d officers; AI over the cap: %s; last AI step: %s" % [after.size(), str(over), str(result.get("summary", ""))])


# ---------------------------------------------------------------- helpers
func _stationed(city_id: String) -> Array:
	return (_main.call("_get_city_stationed_hero_ids_for_battle_context", city_id) as Array).map(func(h): return str(h))


func _give_gold(amount: int) -> void:
	var missing := amount - WorldMapRecruit.player_gold(_main)
	if missing > 0:
		var city: Dictionary = _main.call("_get_mutable_city_runtime_state", CITY)
		var stock: Dictionary = (city.get("resource_stock", {}) as Dictionary).duplicate(true)
		stock["gold"] = int(stock.get("gold", 0)) + missing
		city["resource_stock"] = stock
		(_main.get("_city_runtime_states") as Dictionary)[CITY] = city


func _end_turn() -> void:
	var state: Dictionary = _main.get("_player_state")
	state["pending_invasion_event"] = {}
	state["enemy_invasion_roll_turn"] = int(_main.call("_get_current_world_turn_number_mvp"))   # no AI invasion in this test
	var turn_controller = _main.call("_ensure_turn_controller")
	turn_controller.call("request_end_turn")
	turn_controller.call("finish_enemy_turn")
	state["pending_invasion_event"] = {}
	_main.call("_clear_pending_invasion_event_mvp")


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)
		push_error("[RECRUIT_302_78] FAIL: %s" % message)


func _finish() -> void:
	print("[RECRUIT_302_78] checks=%d failures=%s" % [_checks, str(_failures)])
	quit(0 if _failures.is_empty() else 1)
