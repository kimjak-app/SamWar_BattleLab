extends SceneTree

# Queue 73 [EMPTY_CITY_73]: empty cities (빈 성) and their militia (의병) - the numbers and the arithmetic.
# Queue 73b opened the sortie (the battle, the capture and the regen in the real game are in test_empty_city_73b.gd).
#  1. numbers: officer_actions_tuning.json "empty_city" (임시): militia 100, regen 20 a turn, low leader stats
#  2. the militia arithmetic: only an unclaimed city has one; 100 at the start; after a lost attack it grows back by 20
#     a turn end up to 100 and never above; turns to full
#  3. the real game (WorldMap.tscn, new game): 장사 is unclaimed, holds 100 militia and is 남한's only road; the attack
#     window refuses it only because 조선 has no city next to it (no longer "적 도시만").

const WORLDMAP_SCENE_PATH := "res://WorldMap.tscn"
const TUNING := "res://data/worldmap/officer_actions_tuning.json"
const EMPTY_CITY := "changsha"       # 장사
const SOUTHERN_HAN_CITY := "lingnan"  # 영남 광주 (남한)

var _checks := 0
var _failures: Array[String] = []
var _main: Node


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	_check_numbers()
	_check_militia()
	_expect(bool(root.get_node("/root/GameSession").call("request_new_game", "player")), "new game requested")
	_expect(change_scene_to_file(WORLDMAP_SCENE_PATH) == OK, "WorldMap scene transition starts")
	for i in 8:
		await process_frame
	_main = current_scene
	_expect(_main != null and _main.scene_file_path == WORLDMAP_SCENE_PATH, "WorldMap scene loaded")
	if _main != null:
		_check_game_as_it_stands()
	_finish()


# ---------------------------------------------------------------- 1
func _check_numbers() -> void:
	var tuning: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TUNING))
	var rule: Dictionary = tuning.get("empty_city", {})
	_expect(int(rule.get("militia_troops", -1)) == 100 and int(rule.get("militia_regen", -1)) == 20, "1. tuning empty_city: militia 100, regen 20 %s" % str(rule))
	_expect(str(tuning.get("_note", "")).contains("임시"), "1. the tuning file is marked 임시")
	_expect(WorldMapEmptyCityMilitia.full_troops() == 100 and WorldMapEmptyCityMilitia.regen_per_turn() == 20, "1. the rule file reads the two numbers from the tuning file")
	var stats := WorldMapEmptyCityMilitia.leader_stats()
	_expect(int(stats.leadership) == int(rule.get("leader_leadership", -1)) and int(stats.martial) == int(rule.get("leader_martial", -1)) and int(stats.intelligence) == int(rule.get("leader_intelligence", -1)) and int(stats.politics) == int(rule.get("leader_politics", -1)), "1. the leader stats come from the tuning file %s" % str(stats))
	_expect(int(stats.leadership) <= 50 and int(stats.martial) <= 50 and int(stats.intelligence) <= 50 and int(stats.politics) <= 50, "1. the leader stats are low (each <= 50)")


# ---------------------------------------------------------------- 2
func _check_militia() -> void:
	var m := WorldMapEmptyCityMilitia
	_expect(m.has_militia("") and m.has_militia(null) and m.has_militia("  ") and not m.has_militia("goryeo_joseon") and not m.has_militia("southern_han"), "2. only a city without an owner has a militia")
	_expect(m.starting_troops("") == 100 and m.starting_troops("southern_han") == 0, "2. an unclaimed city starts with 100 militia, an owned city with none")
	_expect(m.troops_after_turn("", 0) == 20 and m.troops_after_turn("", 35) == 55 and m.troops_after_turn("", 80) == 100, "2. a beaten-down militia grows back by 20 a turn end (0 -> 20, 35 -> 55, 80 -> 100)")
	_expect(m.troops_after_turn("", 81) == 100 and m.troops_after_turn("", 99) == 100 and m.troops_after_turn("", 100) == 100, "2. regen stops at 100 (81 -> 100, 99 -> 100, 100 -> 100)")
	_expect(m.troops_after_turn("", 120) == 120 and m.troops_after_turn("", -5) == 20, "2. a value above 100 is not lowered; a negative value counts as 0")
	_expect(m.troops_after_turn("goryeo_joseon", 35) == 0 and m.troops_after_turn("southern_han", 100) == 0, "2. a captured city has no militia any more")
	var troops := 0
	var turns := 0
	while troops < 100 and turns < 20:
		troops = m.troops_after_turn("", troops)
		turns += 1
	_expect(turns == 5 and troops == 100, "2. from 0 the militia is back at 100 after 5 turn ends (%d turns, %d)" % [turns, troops])
	_expect(m.turns_to_full(0) == 5 and m.turns_to_full(1) == 5 and m.turns_to_full(20) == 4 and m.turns_to_full(99) == 1 and m.turns_to_full(100) == 0 and m.turns_to_full(200) == 0, "2. turns to full: 0 -> 5, 1 -> 5, 20 -> 4, 99 -> 1, 100 -> 0")


# ---------------------------------------------------------------- 3
func _check_game_as_it_stands() -> void:
	var owner := str(_main.call("_get_city_owner_id_for_battle_context", EMPTY_CITY))
	_expect(WorldMapUnclaimedCityRules.is_unclaimed_owner(owner), "3. 장사 is an unclaimed city (owner '%s')" % owner)
	_expect(int(_main.call("_get_city_troops_for_battle_context", EMPTY_CITY)) == 100, "3. 장사 holds 100 militia at the start")
	var neighbors: Array = _main.call("_get_city_neighbors_mvp", SOUTHERN_HAN_CITY)
	_expect(str(_main.call("_get_city_owner_id_for_battle_context", SOUTHERN_HAN_CITY)) == "southern_han" and neighbors.size() == 1 and str(neighbors[0]) == EMPTY_CITY, "3. 남한's only road is 영남 광주 - 장사 %s" % str(neighbors))
	var reason := str(_main.call("_get_player_attack_block_reason", EMPTY_CITY))
	_expect(reason == "인접한 아군 도시가 없습니다.", "3. 장사 is refused only for the missing neighbour city: '%s'" % reason)
	print("[EMPTY_CITY_73] 장사 owner='%s', attack window='%s'" % [owner, reason])



func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)
		push_error("[EMPTY_CITY_73] FAIL: %s" % message)


func _finish() -> void:
	print("[EMPTY_CITY_73] checks=%d failures=%s" % [_checks, str(_failures)])
	quit(0 if _failures.is_empty() else 1)
