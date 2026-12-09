extends SceneTree

# Queue 80 [AI_RECRUIT_CAP_80] (김작 12-08 19:01 "324·325 네 가지 모두 추천대로", Drive 327): only the AI's 등용 keeps to
# the garrison cap. Real WorldMap.tscn, new game as 조선.
#  1. numbers: recruit.ai_respect_garrison_cap is 1, recruit.respect_garrison_cap stays 0
#  2. the AI's rule: a full AI city (사비 5 of 5) cannot ask ("garrison_full"); with the AI's switch at 0 it can;
#     the player's switch does not move the AI's rule
#  3. the player: 한성 is full (6 of 6) and still asks its ronin; one asked on turn 1 joins -> 7 officers
#  4. 발해: the two of 발해 still pass the region check in 상경 용천부 (the list is unchanged); what stops 발해's AI there
#     is the full garrison, not the region
#  5. three real turns: every AI city that took a ronin on is at or below its cap afterwards; after the three turns
#     no AI city holds more officers than its cap (and than it held at the start). The table of AI factions that asked
#     on each turn is printed.

const WORLDMAP_SCENE_PATH := "res://WorldMap.tscn"
const CITY := "hanseong"
const AI_FULL_CITY := "sabi"
const AI_FULL_RONIN := "do_chim"
const BALHAE_CITY := "sanggyeong_yongcheonbu"
const BALHAE := ["dae_gwang_hyeon", "jeong_hyo_gongju"]
const SEED := 9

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
	_check_rules()
	_check_turns(3)
	_finish()


func _rule() -> Dictionary:
	return WorldMapOfficerDispatch.tuning().get("recruit", {})


# ---------------------------------------------------------------- 1, 2, 4
func _check_rules() -> void:
	_expect(WorldMapRecruit.rule("ai_respect_garrison_cap", 0.0) == 1.0 and WorldMapRecruit.rule("respect_garrison_cap", 1.0) == 0.0 and WorldMapAiOfficerTurn.ai_respects_garrison_cap(), "1. ai_respect_garrison_cap 1, respect_garrison_cap 0")
	var sabi := _stationed(AI_FULL_CITY).size()
	_expect(sabi == WorldMapRecruit.garrison_cap(AI_FULL_CITY) and WorldMapRonin.city_of(_main, AI_FULL_RONIN) == AI_FULL_CITY, "2. 사비 is full (%d of %d) and 도침 waits there" % [sabi, WorldMapRecruit.garrison_cap(AI_FULL_CITY)])
	_expect(WorldMapAiOfficerTurn.recruit_block_reason(_main, AI_FULL_CITY, AI_FULL_RONIN) == "garrison_full", "2. 백제 cannot ask 도침: '%s'" % WorldMapAiOfficerTurn.recruit_block_reason(_main, AI_FULL_CITY, AI_FULL_RONIN))
	_rule()["respect_garrison_cap"] = 1
	_rule()["ai_respect_garrison_cap"] = 0
	_expect(WorldMapAiOfficerTurn.recruit_block_reason(_main, AI_FULL_CITY, AI_FULL_RONIN).is_empty(), "2. with the AI's switch at 0 백제 can ask, whatever the player's switch says: '%s'" % WorldMapAiOfficerTurn.recruit_block_reason(_main, AI_FULL_CITY, AI_FULL_RONIN))
	_expect(BALHAE.all(func(h): return WorldMapAiOfficerTurn.recruit_block_reason(_main, BALHAE_CITY, h).is_empty()), "4. with the AI's switch at 0 발해 can ask both of its ronin (the region list still lets them through)")
	_rule()["respect_garrison_cap"] = 0
	_rule()["ai_respect_garrison_cap"] = 1
	var list: Array = _rule().get("region_exempt_factions", [])
	var balhae_garrison := _stationed(BALHAE_CITY).size()
	_expect(list == ["발해"] and BALHAE.all(func(h): return WorldMapRecruit.region_ok(BALHAE_CITY, h)), "4. region_exempt_factions is still [발해]: both pass the region check in 상경 용천부 %s" % str(list))
	_expect(balhae_garrison >= WorldMapRecruit.garrison_cap(BALHAE_CITY) and BALHAE.all(func(h): return WorldMapAiOfficerTurn.recruit_block_reason(_main, BALHAE_CITY, h) == "garrison_full"),
		"4. 상경 용천부 is full (%d of %d): the garrison, not the region, stops 발해's AI %s" % [balhae_garrison, WorldMapRecruit.garrison_cap(BALHAE_CITY), str(BALHAE.map(func(h): return WorldMapAiOfficerTurn.recruit_block_reason(_main, BALHAE_CITY, h)))])
	# 3. the player's rule is the one of queue 78
	var ronin := WorldMapRonin.ids_in_city(_main, CITY)
	_expect(_stationed(CITY).size() == WorldMapRecruit.garrison_cap(CITY) and not ronin.is_empty() and ronin.all(func(h): return bool(WorldMapRecruit.check(_main, CITY, h).ok)),
		"3. 한성 is full (%d of %d) and every one of its %d ronin can be asked" % [_stationed(CITY).size(), WorldMapRecruit.garrison_cap(CITY), ronin.size()])


# ---------------------------------------------------------------- 3, 5
func _check_turns(turns: int) -> void:
	var player_faction := str(_main.call("_get_current_player_faction_id"))
	var start := {}
	for city_id in (_main.get("_city_markers_by_id") as Dictionary):
		start[str(city_id)] = _stationed(str(city_id)).size()
	# the player asks one ronin of 한성 on turn 1
	var ronin := WorldMapRonin.ids_in_city(_main, CITY)
	var officers := WorldMapOfficerDispatch.candidates(_main, CITY, "recruit")
	var cap := WorldMapRecruit.garrison_cap(CITY)
	var sent := not ronin.is_empty() and not officers.is_empty() and bool(WorldMapRecruit.start(_main, CITY, str(ronin[0]), str(officers[0].hero_id)).ok)
	_expect(sent, "3. 조선 sends an officer to ask %s in full 한성" % (str(ronin[0]) if not ronin.is_empty() else "-"))
	for row in WorldMapRecruit.pending(_main):
		(row as Dictionary)["roll"] = 0.0     # below any chance: joins
	WorldMapAiOfficerTurn.set_seed(_main, SEED)
	seed(SEED)
	var over_when_joined: Array = []
	var lines: Array[String] = ["[AI_RECRUIT_CAP_80] turn | AI factions that asked | joined | blocked by the cap (AI cities with a ronin and a full garrison)"]
	for i in turns:
		var turn := int(_main.call("_get_current_world_turn_number_mvp"))
		var full_cities := 0
		for city_id in start:
			var owner := str(_main.call("_get_city_owner_id_for_battle_context", city_id))
			if not owner.is_empty() and owner != player_faction and not WorldMapRonin.ids_in_city(_main, city_id).is_empty() and _stationed(city_id).size() >= WorldMapRecruit.garrison_cap(city_id):
				full_cities += 1
		_end_turn()
		var asked := {}
		var joined := 0
		for row in WorldMapAiOfficerTurn.last_result(_main).get("results", []):
			if str(row.command) != "recruit":
				continue
			asked[str(row.faction_id)] = true
			if str(row.outcome) == "joined":
				joined += 1
				if _stationed(str(row.city_id)).size() > WorldMapRecruit.garrison_cap(str(row.city_id)):
					over_when_joined.append("%s turn %d" % [str(row.city_id), turn])
		lines.append("  %d | %d | %d | %d" % [turn, asked.size(), joined, full_cities])
		if i == 0:
			_expect(asked.size() > 0 and not asked.has("baekje_faction") and not asked.has("balhae"), "5. turn 1: %d AI factions asked a ronin; 백제 (사비 full) and 발해 (상경 용천부 full) did not %s" % [asked.size(), str(asked.keys())])
			var after := _stationed(CITY)
			_expect(after.size() == cap + 1 and after.has(str(ronin[0])) and not WorldMapRonin.is_ronin(_main, str(ronin[0])), "3. the ronin joined: 한성 holds %d officers, over its cap of %d" % [after.size(), cap])
	print("\n".join(lines))
	var over: Array = []
	for city_id in start:
		var owner := str(_main.call("_get_city_owner_id_for_battle_context", city_id))
		if owner.is_empty() or owner == player_faction:
			continue
		var count := _stationed(city_id).size()
		if count > WorldMapRecruit.garrison_cap(city_id) and count > int(start[city_id]):
			over.append("%s %d/%d" % [city_id, count, WorldMapRecruit.garrison_cap(city_id)])
	_expect(over_when_joined.is_empty(), "5. every AI city that took a ronin on is at or below its cap %s" % str(over_when_joined))
	_expect(over.is_empty(), "5. after %d turns no AI city holds more officers than its cap (and than at the start) %s" % [turns, str(over)])
	_expect(BALHAE.all(func(h): return WorldMapRonin.is_ronin(_main, h) and WorldMapRonin.city_of(_main, h) == BALHAE_CITY), "4. the two of 발해 still wait in 상경 용천부 after %d turns" % turns)


# ---------------------------------------------------------------- helpers
func _stationed(city_id: String) -> Array:
	return _main.call("_get_city_stationed_hero_ids_for_battle_context", city_id)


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
		push_error("[AI_RECRUIT_CAP_80] FAIL: %s" % message)


func _finish() -> void:
	print("[AI_RECRUIT_CAP_80] checks=%d failures=%s" % [_checks, str(_failures)])
	quit(0 if _failures.is_empty() else 1)
