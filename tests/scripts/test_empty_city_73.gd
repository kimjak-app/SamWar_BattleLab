extends SceneTree

# Queue 73 [EMPTY_CITY_73]: empty cities (빈 성) and their militia (의병). This queue is waiting for approval: the sortie
# gate is in worldmap_main.gd and the capture path runs through byte-frozen battle services (report, section 2).
# What is fixed here, and what this test pins:
#  1. numbers: officer_actions_tuning.json "empty_city" (임시): militia 80, regen 20 a turn
#  2. the militia arithmetic: only an unclaimed city has one; 80 at the start; after a lost attack it grows back by 20
#     a turn end up to 80 and never above; turns to full
#  3. the game as it stands (real WorldMap.tscn, new game): 장사 is unclaimed and is 남한's only road; the attack
#     window still refuses an unclaimed city. When the approval lands these three checks turn into the order's
#     "빈 성 출전 대상 / 남한 출전 방향 >= 1" checks.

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
	_expect(int(rule.get("militia_troops", -1)) == 80 and int(rule.get("militia_regen", -1)) == 20, "1. tuning empty_city: militia 80, regen 20 %s" % str(rule))
	_expect(str(tuning.get("_note", "")).contains("임시"), "1. the tuning file is marked 임시")
	_expect(WorldMapEmptyCityMilitia.full_troops() == 80 and WorldMapEmptyCityMilitia.regen_per_turn() == 20, "1. the rule file reads the two numbers from the tuning file")


# ---------------------------------------------------------------- 2
func _check_militia() -> void:
	var m := WorldMapEmptyCityMilitia
	_expect(m.has_militia("") and m.has_militia(null) and m.has_militia("  ") and not m.has_militia("goryeo_joseon") and not m.has_militia("southern_han"), "2. only a city without an owner has a militia")
	_expect(m.starting_troops("") == 80 and m.starting_troops("southern_han") == 0, "2. an unclaimed city starts with 80 militia, an owned city with none")
	_expect(m.troops_after_turn("", 0) == 20 and m.troops_after_turn("", 35) == 55 and m.troops_after_turn("", 60) == 80, "2. a beaten-down militia grows back by 20 a turn end (0 -> 20, 35 -> 55, 60 -> 80)")
	_expect(m.troops_after_turn("", 61) == 80 and m.troops_after_turn("", 79) == 80 and m.troops_after_turn("", 80) == 80, "2. regen stops at 80 (61 -> 80, 79 -> 80, 80 -> 80)")
	_expect(m.troops_after_turn("", 120) == 120 and m.troops_after_turn("", -5) == 20, "2. a value above 80 is not lowered; a negative value counts as 0")
	_expect(m.troops_after_turn("goryeo_joseon", 35) == 0 and m.troops_after_turn("southern_han", 80) == 0, "2. a captured city has no militia any more")
	var troops := 0
	var turns := 0
	while troops < 80 and turns < 20:
		troops = m.troops_after_turn("", troops)
		turns += 1
	_expect(turns == 4 and troops == 80, "2. from 0 the militia is back at 80 after 4 turn ends (%d turns, %d)" % [turns, troops])
	_expect(m.turns_to_full(0) == 4 and m.turns_to_full(1) == 4 and m.turns_to_full(20) == 3 and m.turns_to_full(79) == 1 and m.turns_to_full(80) == 0 and m.turns_to_full(200) == 0, "2. turns to full: 0 -> 4, 1 -> 4, 20 -> 3, 79 -> 1, 80 -> 0")


# ---------------------------------------------------------------- 3
func _check_game_as_it_stands() -> void:
	var owner := str(_main.call("_get_city_owner_id_for_battle_context", EMPTY_CITY))
	_expect(WorldMapUnclaimedCityRules.is_unclaimed_owner(owner), "3. 장사 is an unclaimed city (owner '%s')" % owner)
	var neighbors: Array = _main.call("_get_city_neighbors_mvp", SOUTHERN_HAN_CITY)
	_expect(str(_main.call("_get_city_owner_id_for_battle_context", SOUTHERN_HAN_CITY)) == "southern_han" and neighbors.size() == 1 and str(neighbors[0]) == EMPTY_CITY, "3. 남한's only road is 영남 광주 - 장사 %s" % str(neighbors))
	# waiting for approval (report section 2): the sortie gate is worldmap_main.gd; today it still refuses an unclaimed city
	var reason := str(_main.call("_get_player_attack_block_reason", EMPTY_CITY))
	_expect(not reason.is_empty(), "3. (as it stands, approval pending) the attack window refuses the unclaimed 장사: '%s'" % reason)
	print("[EMPTY_CITY_73] as it stands: 장사 owner='%s', attack window='%s'" % [owner, reason])


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)
		push_error("[EMPTY_CITY_73] FAIL: %s" % message)


func _finish() -> void:
	print("[EMPTY_CITY_73] checks=%d failures=%s" % [_checks, str(_failures)])
	quit(0 if _failures.is_empty() else 1)
