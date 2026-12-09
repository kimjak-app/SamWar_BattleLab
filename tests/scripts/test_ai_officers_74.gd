extends SceneTree

# Queue 74 [AI_OFFICERS_74]: AI factions use the officer commands (재상 / 등용 / 모병). Real WorldMap.tscn, new game as
# 조선, fixed seed 9 (74 until queue 77 moved ronin into 농서 / 복양; since queue 78 the cap is not looked at, so 21
# factions ask on turn 1 and the rolls shifted again - seed 9 keeps the story: 도요토미 joins, 모리 fails).
#  1. numbers: officer_actions_tuning.json "ai" (임시): at most 2 commands a faction and turn; 등용 needs gold >= cost x 3
#  2. choosing: the highest sum of the command's stats; a tie goes to the lower id
#  3. 재상: every AI faction already has a seat from the existing game (aptitude seeding), so nothing is added; a
#     seat this queue filled is kept only while that officer is still with the faction
#  4. 등용 conditions: the ronin is in the city, same region group, not waiting, the garrison is not full, and the
#     city's gold is at least 150 (149 no, 150 yes)
#  5. the step in the enemy turn (seed 9): 도요토미 at 오사카 sends the 지력+정치 best officer, pays 50 gold from the
#     city, the ronin joins; 모리 at 히로시마 fails and the ronin waits 3 turns; the officers are dispatched
#  6. 모병: where the existing AI reinforcement raised troops, the 지휘+무력 best free officer leads it and the troops
#     raised become round(raised x score / 150); not the chancellor, not the officer already sent to 등용
#  7. at most 2 commands a faction; with the limit at 1 a faction that could do both does only the first (등용)
#  8. the player's faction is untouched: gold, troops, officers, chancellor, ronin in the player's cities
#  9. the step runs once a turn (a second call changes nothing); the turn result carries the summary line
# 10. save: the step's note, the seats and the generator survive save -> load

const WORLDMAP_SCENE_PATH := "res://WorldMap.tscn"
const TUNING := "res://data/worldmap/officer_actions_tuning.json"
const PLAYER_CITY := "hanseong"
const SEED := 9

var _checks := 0
var _failures: Array[String] = []
var _main: Node
var _recruits := 0
var _recruits_joined := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	_check_numbers()
	_check_choice()
	_expect(bool(root.get_node("/root/GameSession").call("request_new_game", "player")), "new game requested")
	_expect(change_scene_to_file(WORLDMAP_SCENE_PATH) == OK, "WorldMap scene transition starts")
	for i in 8:
		await process_frame
	_main = current_scene
	_expect(_main != null and _main.scene_file_path == WORLDMAP_SCENE_PATH, "WorldMap scene loaded")
	if _main == null:
		_finish()
		return
	_check_seats()
	_check_recruit_conditions()
	_check_step()
	_check_limit()
	_check_save()
	_finish()


# ---------------------------------------------------------------- 1
func _check_numbers() -> void:
	var tuning: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TUNING))
	var rule: Dictionary = tuning.get("ai", {})
	_expect(int(rule.get("max_commands_per_turn", -1)) == 2 and int(rule.get("recruit_gold_factor", -1)) == 3, "1. tuning ai: 2 commands a turn, 등용 gold factor 3 %s" % str(rule))
	_expect(WorldMapAiOfficerTurn.max_commands() == 2 and WorldMapAiOfficerTurn.recruit_gold_needed() == WorldMapRecruit.gold_cost() * 3 and WorldMapAiOfficerTurn.recruit_gold_needed() == 150, "1. the rule file reads them: 2 commands, 150 gold needed (%d)" % WorldMapAiOfficerTurn.recruit_gold_needed())


# ---------------------------------------------------------------- 2
func _check_choice() -> void:
	var rows: Array[Dictionary] = [
		{"hero_id": "c", "city_id": "x", "hero": {"intelligence": 70, "politics": 90, "leadership": 50, "martial": 50}},
		{"hero_id": "b", "city_id": "x", "hero": {"intelligence": 90, "politics": 70, "leadership": 80, "martial": 30}},
		{"hero_id": "a", "city_id": "x", "hero": {"intelligence": 95, "politics": 10, "leadership": 20, "martial": 95}},
	]
	_expect(str(WorldMapAiOfficerTurn.best(rows, ["intelligence"]).hero_id) == "a" and int(WorldMapAiOfficerTurn.best(rows, ["intelligence"]).score) == 95, "2. 재상: the highest 지력")
	_expect(str(WorldMapAiOfficerTurn.best(rows, ["intelligence", "politics"]).hero_id) == "b" and int(WorldMapAiOfficerTurn.best(rows, ["intelligence", "politics"]).score) == 160, "2. 등용: 지력 + 정치, a tie (160 = 160) goes to the lower id")
	_expect(str(WorldMapAiOfficerTurn.best(rows, ["leadership", "martial"]).hero_id) == "a" and int(WorldMapAiOfficerTurn.best(rows, ["leadership", "martial"]).score) == 115, "2. 모병: 지휘 + 무력")
	var none: Array[Dictionary] = []
	_expect(WorldMapAiOfficerTurn.best(none, ["intelligence"]).is_empty(), "2. nobody to choose from -> nobody")
	_expect(WorldMapAiOfficerTurn.summary_text({"chancellor": 1, "recruit": 2, "recruit_joined": 1, "conscript": 12}) == "AI 세력 장수 명령: 재상 1 · 등용 2(성공 1) · 모병 12" and WorldMapAiOfficerTurn.summary_text({"chancellor": 0, "recruit": 0, "conscript": 0}) == "", "2. the summary line")


# ---------------------------------------------------------------- 3
func _check_seats() -> void:
	var factions: Array = _main.call("_get_enemy_faction_ids_for_turn_mvp")
	var empty: Array = []
	for faction_id in factions:
		if WorldMapAiOfficerTurn.chancellor_id(_main, str(faction_id)).is_empty() or WorldMapAiOfficerTurn.chancellor_id(_main, str(faction_id)) != str(_main.call("_get_enemy_faction_chancellor_id", faction_id)):
			empty.append(faction_id)
	_expect(factions.size() == 46 and empty.is_empty(), "3. the 46 AI factions all have a chancellor from the existing game %s" % str(empty))
	_expect(not factions.has(str(_main.call("_get_current_player_faction_id"))), "3. the player's faction is not in the AI list")
	# a seat this queue filled: kept while the officer is with the faction, empty again when not (the existing seat is
	# asked first, so this is checked on the note itself with a faction name the existing game does not know)
	_state()[WorldMapAiOfficerTurn.OFFICE_KEY] = {"no_such_faction": "yi_sun_sin"}
	_expect(WorldMapAiOfficerTurn.chancellor_id(_main, "no_such_faction").is_empty(), "3. a noted officer who is not with the faction does not hold the seat")
	_state().erase(WorldMapAiOfficerTurn.OFFICE_KEY)


# ---------------------------------------------------------------- 4
func _check_recruit_conditions() -> void:
	_expect(WorldMapAiOfficerTurn.recruit_block_reason(_main, "osaka", "wakisaka_yasuharu").is_empty() and WorldMapAiOfficerTurn.recruit_block_reason(_main, "hiroshima", "mori_motokiyo").is_empty(), "4. 오사카 (4 of 5, gold 900) and 히로시마 (3 of 5) can ask their ronin")
	# queue 80: the AI's 등용 keeps to the garrison cap (ai_respect_garrison_cap 1; the player's switch stays 0 since queue 78)
	var recruit_rule: Dictionary = WorldMapOfficerDispatch.tuning().get("recruit", {})
	_expect(int(recruit_rule.get("respect_garrison_cap", -1)) == 0 and int(recruit_rule.get("ai_respect_garrison_cap", -1)) == 1 and WorldMapAiOfficerTurn.recruit_block_reason(_main, "sabi", "do_chim") == "garrison_full", "4. 사비 is full (5 of 5) and cannot ask: '%s'" % WorldMapAiOfficerTurn.recruit_block_reason(_main, "sabi", "do_chim"))
	recruit_rule["ai_respect_garrison_cap"] = 0
	_expect(WorldMapAiOfficerTurn.recruit_block_reason(_main, "sabi", "do_chim").is_empty(), "4. with the AI's switch at 0 사비 can ask: '%s'" % WorldMapAiOfficerTurn.recruit_block_reason(_main, "sabi", "do_chim"))
	# queue 78: 발해's two (한반도 officers in a 대륙 city) are not checked for the region; the others are
	_expect(WorldMapAiOfficerTurn.recruit_block_reason(_main, "sanggyeong_yongcheonbu", "dae_gwang_hyeon").is_empty(), "4. 발해 can ask 대광현 in 상경 용천부 (the region rule; the AI's cap switch at 0): '%s'" % WorldMapAiOfficerTurn.recruit_block_reason(_main, "sanggyeong_yongcheonbu", "dae_gwang_hyeon"))
	recruit_rule["ai_respect_garrison_cap"] = 1
	_expect(WorldMapAiOfficerTurn.recruit_block_reason(_main, "sanggyeong_yongcheonbu", "dae_gwang_hyeon") == "garrison_full", "4. with the cap 상경 용천부 (full) cannot ask: '%s'" % WorldMapAiOfficerTurn.recruit_block_reason(_main, "sanggyeong_yongcheonbu", "dae_gwang_hyeon"))
	var ronin_state := WorldMapRonin.state(_main)
	var wang_home := str(ronin_state["wang_ben"])
	ronin_state["wang_ben"] = "osaka"
	_expect(WorldMapAiOfficerTurn.recruit_block_reason(_main, "osaka", "wang_ben") == "region", "4. another region group (a 대륙 ronin in 오사카): %s" % WorldMapAiOfficerTurn.recruit_block_reason(_main, "osaka", "wang_ben"))
	ronin_state["wang_ben"] = wang_home
	_expect(WorldMapAiOfficerTurn.recruit_block_reason(_main, "hiroshima", "wakisaka_yasuharu") == "not_here", "4. a ronin of another city")
	var gold := _gold("osaka")
	_set_gold("osaka", 149)
	_expect(WorldMapAiOfficerTurn.recruit_block_reason(_main, "osaka", "wakisaka_yasuharu") == "gold", "4. 149 gold is not enough (needs cost x 3 = 150)")
	_set_gold("osaka", 150)
	_expect(WorldMapAiOfficerTurn.recruit_block_reason(_main, "osaka", "wakisaka_yasuharu").is_empty(), "4. 150 gold is enough")
	_set_gold("osaka", gold)


# ---------------------------------------------------------------- 5, 6, 8, 9
func _check_step() -> void:
	var player_faction := str(_main.call("_get_current_player_faction_id"))
	var player_before := _player_snapshot()
	var recruiter := str(WorldMapAiOfficerTurn.best(WorldMapAiOfficerTurn.free_officers(_main, "toyotomi", "osaka"), ["intelligence", "politics"]).hero_id)
	var baekje_leader := str(WorldMapAiOfficerTurn.best(WorldMapAiOfficerTurn.free_officers(_main, "baekje_faction", "sabi"), ["leadership", "martial"]).hero_id)
	var osaka_gold := _gold("osaka")
	var hiroshima_gold := _gold("hiroshima")
	var osaka_heroes := (_main.call("_get_city_stationed_hero_ids_for_battle_context", "osaka") as Array).size()
	# every AI faction that can ask a ronin in one of its cities now (queue 77 / 78: many more than 도요토미 and 모리)
	var can_ask := {}
	for ronin_row in WorldMapRonin.rows():
		var ronin_city := str(ronin_row.city_id)
		var owner := str(_main.call("_get_city_owner_id_for_battle_context", ronin_city))
		if not owner.is_empty() and owner != player_faction and WorldMapAiOfficerTurn.recruit_block_reason(_main, ronin_city, str(ronin_row.hero_id)).is_empty():
			can_ask[owner] = true
	WorldMapAiOfficerTurn.set_seed(_main, SEED)
	_state()["pending_invasion_event"] = {}
	var turn := _turn()
	var turn_controller = _main.call("_ensure_turn_controller")
	turn_controller.call("request_end_turn")
	var result := WorldMapAiOfficerTurn.last_result(_main)
	var rows: Array = result.get("results", [])
	_expect(int(result.get("turn", 0)) == turn and not rows.is_empty(), "5. the step ran in the enemy turn of turn %d (%d commands)" % [turn, rows.size()])
	# 5. 등용
	var toyotomi := _rows_of(rows, "toyotomi")
	var first: Dictionary = toyotomi[0] if not toyotomi.is_empty() else {}
	_expect(str(first.get("command", "")) == "recruit" and str(first.get("officer_id", "")) == recruiter and recruiter == "toyotomi_hideyoshi" and str(first.get("city_id", "")) == "osaka" and str(first.get("ronin_id", "")) == "wakisaka_yasuharu",
		"5. 도요토미 sends its 지력+정치 best officer (%s) to ask 와키자카 at 오사카 %s" % [recruiter, str(first)])
	_expect(is_equal_approx(float(first.get("chance", 0.0)), WorldMapRecruit.chance_for(_main.call("_get_hero_entry", recruiter))) and is_equal_approx(float(first.get("chance", 0.0)), 0.673), "5. the chance is the player's 등용 chance for that officer (%.3f)" % float(first.get("chance", 0.0)))
	_expect(str(first.get("outcome", "")) == "joined" and float(first.get("roll", 1.0)) < float(first.get("chance", 0.0)), "5. seed 9: the roll %.3f is under the chance -> joined" % float(first.get("roll", 1.0)))
	_expect(osaka_gold - _gold("osaka") == WorldMapRecruit.gold_cost() and WorldMapRecruit.gold_cost() == 50, "5. 오사카 paid 50 gold (%d -> %d)" % [osaka_gold, _gold("osaka")])
	_expect(not WorldMapRonin.is_ronin(_main, "wakisaka_yasuharu") and (_main.call("_get_city_stationed_hero_ids_for_battle_context", "osaka") as Array).has("wakisaka_yasuharu") and (_main.call("_get_city_stationed_hero_ids_for_battle_context", "osaka") as Array).size() == osaka_heroes + 1,
		"5. 와키자카 is no longer a ronin and is stationed at 오사카")
	_expect(WorldMapOfficerDispatch.is_busy(_main, recruiter) and WorldMapOfficerDispatch.busy_command(_main, recruiter) == "recruit", "5. the officer who went is dispatched")
	var mori := _rows_of(rows, "mori")
	var mori_first: Dictionary = mori[0] if not mori.is_empty() else {}
	_expect(str(mori_first.get("command", "")) == "recruit" and str(mori_first.get("outcome", "")) == "failed" and float(mori_first.get("roll", 0.0)) >= float(mori_first.get("chance", 1.0)), "5. 모리 at 히로시마: the roll is over the chance -> failed %s" % str(mori_first))
	_expect(WorldMapRonin.city_of(_main, "mori_motokiyo") == "hiroshima" and WorldMapRecruit.cooldown_left(_main, "mori_motokiyo") == 1 + WorldMapRecruit.fail_cooldown_turns() and hiroshima_gold - _gold("hiroshima") == 50,
		"5. the ronin stays, waits %d turns, and the gold is spent all the same" % WorldMapRecruit.cooldown_left(_main, "mori_motokiyo"))
	var blocked: Array = []
	for row in rows:
		if str(row.command) == "recruit":
			print("[AI_OFFICERS_74] recruit %s %s -> %s chance %.3f roll %.3f %s" % [str(row.faction_id), str(row.city_id), str(row.ronin_id), float(row.chance), float(row.roll), str(row.outcome)])
		if str(row.command) == "recruit" and not ["toyotomi", "mori"].has(str(row.faction_id)):
			blocked.append(row.faction_id)
	var asked := {}
	var joined := 0
	for row in rows:
		if str(row.command) == "recruit":
			asked[str(row.faction_id)] = true
			joined += 1 if str(row.outcome) == "joined" else 0
	var expected_askers := can_ask.keys()
	var askers := asked.keys()
	expected_askers.sort()
	askers.sort()
	# queue 77 / 80: a faction asks when a ronin waits in one of its cities that is below its garrison cap
	# (사비 and 상경 용천부 are full: 백제 and 발해 do not ask)
	_expect(askers == expected_askers and asked.has("shu") and asked.has("zhang_jiao") and not asked.has("balhae") and not asked.has("baekje_faction") and blocked.size() == askers.size() - 2,
		"5. every faction with a ronin it can ask sent one officer, and no other faction did %s (expected %s)" % [str(askers), str(expected_askers)])
	_recruits = askers.size()
	_recruits_joined = joined
	# 6. 모병
	var wrong: Array = []
	var conscripts := 0
	for row in rows:
		if str(row.command) != "conscript":
			continue
		conscripts += 1
		var expected := WorldMapMilitaryController.get_recruit_amount_for_score(int(row.base_amount), int(row.score))
		var hero: Dictionary = _main.call("_get_hero_entry", str(row.officer_id))
		var score := WorldMapOfficerDispatch.stat(hero, "leadership") + WorldMapOfficerDispatch.stat(hero, "martial")
		if int(row.amount) != expected or int(row.after_troops) != int(row.before_troops) + expected or score != int(row.score) or int(_main.call("_get_city_troops_for_battle_context", str(row.city_id))) != int(row.after_troops) \
				or str(row.officer_id) == WorldMapAiOfficerTurn.chancellor_id(_main, str(row.faction_id)) or not WorldMapOfficerDispatch.is_busy(_main, str(row.officer_id)):
			wrong.append(row)
	_expect(conscripts >= 40 and wrong.is_empty(), "6. %d reinforcements were led by an officer: troops = round(raised x score / 150), officer dispatched, never the chancellor %s" % [conscripts, str(wrong)])
	var baekje := _rows_of(rows, "baekje_faction").filter(func(row): return str(row.command) == "conscript")   # queue 78: 백제 asks 도침 first
	var baekje_row: Dictionary = baekje[0] if not baekje.is_empty() else {}
	_expect(str(baekje_row.get("officer_id", "")) == baekje_leader and baekje_leader == "gyebaek" and int(baekje_row.get("base_amount", 0)) == 120 and int(baekje_row.get("score", 0)) == 182 and int(baekje_row.get("amount", 0)) == 146,
		"6. 백제 at 사비: 계백 (지휘+무력 182) leads, 120 -> 146 %s" % str(baekje_row))
	var weak := _rows_of(rows, "oda")
	var weak_row: Dictionary = weak[0] if not weak.is_empty() else {}
	_expect(int(weak_row.get("score", 999)) < 150 and int(weak_row.get("amount", 999)) < int(weak_row.get("base_amount", 0)), "6. a weak officer raises fewer than before (오다 at 나고야: %d -> %d)" % [int(weak_row.get("base_amount", 0)), int(weak_row.get("amount", 0))])
	var second: Dictionary = toyotomi[1] if toyotomi.size() > 1 else {}
	_expect(toyotomi.size() == 2 and str(second.get("command", "")) == "conscript" and str(second.get("officer_id", "")) != recruiter, "6. 도요토미's 모병 is led by another officer than the one sent to 등용 %s" % str(second))
	# 7. limit
	var over: Array = []
	var chancellor_rows := 0
	for row in rows:
		if _rows_of(rows, str(row.faction_id)).size() > 2 and not over.has(row.faction_id):
			over.append(row.faction_id)
		if str(row.command) == "chancellor":
			chancellor_rows += 1
	_expect(over.is_empty() and chancellor_rows == 0, "7. no faction used more than 2 commands; no seat was empty, so no 재상 command %s" % str(over))
	# 8. player
	var touched: Array = []
	for row in rows:
		if str(row.faction_id) == player_faction or bool(_main.call("_is_city_owned_by_player_mvp", str(row.city_id))):
			touched.append(row)
	_expect(touched.is_empty(), "8. no command belongs to the player's faction or one of its cities %s" % str(touched))
	_expect(JSON.stringify(_player_snapshot()) == JSON.stringify(player_before), "8. the player's gold, troops, officers, chancellor and ronin are as before the step\n  before %s\n  after  %s" % [str(player_before), str(_player_snapshot())])
	# 9. once a turn
	var troops := int(_main.call("_get_city_troops_for_battle_context", "sabi"))
	var again := WorldMapAiOfficerTurn.run(_main, turn, {"actions": [{"action_id": "reinforce_city", "faction_id": "baekje_faction", "city_id": "sabi", "delta": 120, "before_troops": troops}]})
	_expect((again.get("results", []) as Array).size() == rows.size() and int(_main.call("_get_city_troops_for_battle_context", "sabi")) == troops and _gold("osaka") == osaka_gold - 50, "9. a second call on the same turn changes nothing")
	turn_controller.call("finish_enemy_turn")
	_state()["pending_invasion_event"] = {}
	_main.call("_clear_pending_invasion_event_mvp")
	var turn_result: Dictionary = _state().get("last_turn_resolution_result", {})
	_expect(str(turn_result.get("ai_officer_summary", "")) == str(result.get("summary", "?")) and str(result.get("summary", "")) == "AI 세력 장수 명령: 등용 %d(성공 %d) · 모병 %d" % [_recruits, _recruits_joined, conscripts], "9. the turn result carries the summary: %s" % str(turn_result.get("ai_officer_summary", "")))


# ---------------------------------------------------------------- 7
func _check_limit() -> void:
	# 모리 again, a turn later: the ronin's waiting time is cleared so 등용 and 모병 are both possible
	var cooldown: Dictionary = (_state().get(WorldMapRecruit.COOLDOWN_KEY, {}) as Dictionary).duplicate()
	cooldown.erase("mori_motokiyo")
	_state()[WorldMapRecruit.COOLDOWN_KEY] = cooldown
	var block: Dictionary = WorldMapOfficerDispatch.tuning().get("ai", {})
	block["max_commands_per_turn"] = 1
	var troops := int(_main.call("_get_city_troops_for_battle_context", "hiroshima"))
	var people := int((_main.call("_get_city_hud_entry", "hiroshima") as Dictionary).get("population", 0))
	var result := WorldMapAiOfficerTurn.run(_main, _turn(), {"actions": [{"action_id": "reinforce_city", "faction_id": "mori", "city_id": "hiroshima", "delta": 80, "before_troops": troops}]})
	block["max_commands_per_turn"] = 2
	var mori := _rows_of(result.get("results", []), "mori")
	_expect(WorldMapAiOfficerTurn.max_commands() == 2 and mori.size() == 1 and str((mori[0] as Dictionary).get("command", "")) == "recruit" and int(_main.call("_get_city_troops_for_battle_context", "hiroshima")) == troops + 80
		and int((_main.call("_get_city_hud_entry", "hiroshima") as Dictionary).get("population", 0)) == people - 800,
		# queue 76: the reinforcement nobody led stays what the existing AI step raised (80) and costs 10 people a troop
		"7. with the limit at 1, 모리 does only the first command (등용); the reinforcement is not led (80 troops, 800 people) %s" % str(mori))
	var over: Array = []
	for row in result.get("results", []):
		if _rows_of(result.get("results", []), str(row.faction_id)).size() > 1:
			over.append(row.faction_id)
	_expect(over.is_empty(), "7. with the limit at 1 no faction used more than 1 command %s" % str(over))


# ---------------------------------------------------------------- 10
func _check_save() -> void:
	_state()[WorldMapAiOfficerTurn.OFFICE_KEY] = {"no_such_faction": "nobody"}
	var note := WorldMapAiOfficerTurn.last_result(_main).duplicate(true)
	var rng: Dictionary = (_state().get(WorldMapAiOfficerTurn.RNG_KEY, {}) as Dictionary).duplicate(true)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(_main.call("_serialize_worldmap_state")))
	_state().erase(WorldMapAiOfficerTurn.STATE_KEY)
	_state().erase(WorldMapAiOfficerTurn.OFFICE_KEY)
	_state().erase(WorldMapAiOfficerTurn.RNG_KEY)
	_main.call("_apply_worldmap_state", saved)
	var loaded := WorldMapAiOfficerTurn.last_result(_main)
	var loaded_rng: Dictionary = _state().get(WorldMapAiOfficerTurn.RNG_KEY, {})
	_expect(int(loaded.get("turn", 0)) == int(note.get("turn", -1)) and (loaded.get("results", []) as Array).size() == (note.get("results", []) as Array).size() and str(loaded.get("summary", "")) == str(note.get("summary", "?")),
		"10. the step's note survives save -> load (turn %s, %d commands)" % [str(loaded.get("turn", "")), (loaded.get("results", []) as Array).size()])
	_expect(str(loaded_rng.get("seed", "")) == str(rng.get("seed", "?")) and str(loaded_rng.get("state", "")) == str(rng.get("state", "?")) and not str(rng.get("state", "")).is_empty(), "10. the generator survives save -> load %s" % str(loaded_rng))
	_expect(str(WorldMapAiOfficerTurn.offices(_main).get("no_such_faction", "")) == "nobody", "10. the seats survive save -> load")
	_expect(WorldMapAiOfficerTurn.run(_main, int(note.get("turn", 0)), {}).get("results", []).size() == (note.get("results", []) as Array).size(), "10. after load the step of that turn is not run again")
	_expect(not WorldMapRonin.is_ronin(_main, "wakisaka_yasuharu") and (_main.call("_get_city_stationed_hero_ids_for_battle_context", "osaka") as Array).has("wakisaka_yasuharu"), "10. the officer the AI took on is still at 오사카 after load")
	_state().erase(WorldMapAiOfficerTurn.OFFICE_KEY)


func _player_snapshot() -> Dictionary:
	var stock: Dictionary = _main.call("_get_player_national_resource_stock_mvp")
	var busy := {}
	var heroes: Array = (_main.call("_get_city_stationed_hero_ids_for_battle_context", PLAYER_CITY) as Array).duplicate()
	for hero_id in heroes:
		busy[str(hero_id)] = WorldMapOfficerDispatch.is_busy(_main, str(hero_id))
	return {"gold": int(stock.get("gold", 0)), "troops": int(_main.call("_get_city_troops_for_battle_context", PLAYER_CITY)), "heroes": heroes, "busy": busy,
		"chancellor": str(_state().get("chancellor_id", "")), "ronin": WorldMapRonin.ids_in_city(_main, PLAYER_CITY)}


func _rows_of(rows: Array, faction_id: String) -> Array:
	var found: Array = []
	for row in rows:
		if row is Dictionary and str((row as Dictionary).get("faction_id", "")) == faction_id:
			found.append(row)
	return found


func _gold(city_id: String) -> int:
	return int(_main.call("_get_city_supply_resource_amount", city_id, "gold"))


func _set_gold(city_id: String, amount: int) -> void:
	_main.call("_ensure_city_supply_resource_defaults", city_id)
	var city: Dictionary = _main.call("_get_mutable_city_runtime_state", city_id)
	(city.get("resource_stock", {}) as Dictionary)["gold"] = amount
	_main.call("_refresh_city_hud_data_bindings")


func _turn() -> int:
	return int(_main.call("_get_current_world_turn_number_mvp"))


func _state() -> Dictionary:
	return _main.get("_player_state")


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)
		push_error("[AI_OFFICERS_74] FAIL: %s" % message)


func _finish() -> void:
	print("[AI_OFFICERS_74] checks=%d failures=%s" % [_checks, str(_failures)])
	quit(0 if _failures.is_empty() else 1)
