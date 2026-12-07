extends SceneTree

# Queue 56 [FACTION_NAMES_56]: every faction is shown by its Korean name, from ONE table.
# Real WorldMap.tscn, new game as "player" - the F6 path. The names below are typed from the order / the placement
# source, not read back from the runtime file the game uses.
#  1. new game: the 47 factions (queue 58) that own a city all have a display name; none looks like an id (^[a-z_]+$) or is
#     plain ASCII; the table and the typed names agree
#  2. screen texts: the city panel of 개성 says 고려, 전주 후백제, 히로시마 모리; every one of the 55 owned cities shows
#     "세력: <name>" and no visible text of the world map carries the owner's id; the diplomacy / spy target lines,
#     the battle result label and the battle title use the same name
#  3. negative: with one name removed from the table the name check fails, a new game's placement is a data error,
#     and the screen text is the "missing" label - never the id
#  4. one source: no script keeps its own name table; the 13-faction table left in worldmap_main.gd only orders the
#     AI turn (legacy factions first), and that order is unchanged

const Placement := preload("res://scripts/worldmap/worldmap_placement_a.gd")
const GameSessionScript := preload("res://scripts/game_session.gd")
const WORLDMAP_SCENE_PATH := "res://WorldMap.tscn"
const MANUAL_SAVE := "user://worldmap_manual_save.json"
const CHECKPOINT_SAVE := "user://worldmap_left_panel_state.json"
const BROKEN_RUNTIME := "user://placement_a_missing_faction_name_for_test.json"
const REMOVED_FACTION := "goryeo"
const OWNED_CITIES := 56   # queue 57b: + 아이즈 (다테); queue 58: + 15

## faction id -> the name the screen must show (47: 35 + the 12 of queue 58)
const NAMES := {
	"player": "조선", "goguryeo": "고구려", "baekje_faction": "백제", "silla": "신라",
	"chu": "초", "wei": "위", "shu": "촉", "wu": "오",
	"oda": "오다", "toyotomi": "도요토미", "kyushu_faction": "큐슈", "tokugawa": "도쿠가와", "mongol_faction": "몽골",
	"goryeo": "고려", "hubaekje": "후백제", "taebong": "태봉", "balhae": "발해", "gaya": "가야",
	"date": "다테", "hojo": "호조", "mori": "모리", "takeda": "다케다", "uesugi": "우에스기",
	"dong_zhuo": "동탁", "gongsun_zan": "공손찬", "liu_biao": "유표", "sun_jian": "손견", "yuan_shao": "원소", "zhang_jiao": "장각",
	"ming": "명", "qing": "청", "song": "송", "wuyue": "오월", "gokturk": "돌궐", "tibet": "토번",
	"han": "한", "xiliang": "서량", "tamna": "탐라", "chosokabe": "조소카베", "southern_han": "남한", "jurchen_jin": "금",
	"liao": "요", "xixia": "서하", "uyghur": "위구르", "gongsun_du": "요동 공손", "nanman": "남만", "wuge": "오과국",
}
const LEGACY_13 := ["baekje_faction", "chu", "goguryeo", "kyushu_faction", "mongol_faction", "oda", "player", "shu", "silla", "tokugawa", "toyotomi", "wei", "wu"]
## Order section 2-2: city -> owner name on the screen
const NAMED_CITIES := {"gaeseong": "고려", "jeonju": "후백제", "hiroshima": "모리"}

var _checks := 0
var _failures: Array[String] = []
var _main: Node
var _session: Node
var _saved_files := {}
var _id_shape := RegEx.create_from_string("^[a-z_]+$")
var _ascii_only := RegEx.create_from_string("^[\\x00-\\x7F]*$")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	_session = root.get_node("/root/GameSession")
	_backup_saves()
	await _new_game_world()
	var owners := _owner_ids()
	_check_names(owners)
	await _check_screens()
	_check_missing_name(owners)
	_check_one_source()
	_restore_saves()
	_finish()


# ---------------------------------------------------------------- 1
## The check of section 2-1, also used by the negative test: [] when every owner has a Korean display name.
func _name_problems(owners: Array) -> Array[String]:
	var problems: Array[String] = []
	var table := WorldMapFactionNames.names()
	for faction_id in owners:
		if not table.has(faction_id):
			problems.append("%s: no name" % faction_id)
			continue
		var faction_name := str(table[faction_id])
		if faction_name.is_empty() or _id_shape.search(faction_name) != null or _ascii_only.search(faction_name) != null:
			problems.append("%s: '%s' is not a Korean name" % [faction_id, faction_name])
	return problems


func _check_names(owners: Array) -> void:
	_expect(owners.size() == 47, "1. a new game has 47 factions that own a city (%d)" % owners.size())
	var problems := _name_problems(owners)
	_expect(problems.is_empty() and WorldMapFactionNames.missing(owners).is_empty(), "1. every owner has a Korean display name %s" % str(problems))
	var typed_ids: Array = NAMES.keys()
	typed_ids.sort()
	_expect(typed_ids == owners, "1. the owners are the 47 typed factions %s" % str(owners.filter(func(f): return not NAMES.has(f))))
	var differing: Array = []
	for faction_id in NAMES:
		if str(WorldMapFactionNames.names().get(faction_id, "")) != NAMES[faction_id] or WorldMapFactionNames.label(faction_id) != NAMES[faction_id]:
			differing.append("%s=%s" % [faction_id, str(WorldMapFactionNames.names().get(faction_id, ""))])
	_expect(differing.is_empty() and WorldMapFactionNames.names().size() == NAMES.size(), "1. the table holds exactly the typed names %s" % str(differing))
	_expect(WorldMapFactionNames.label("") == WorldMapUnclaimedCityRules.OWNER_LABEL and str(_main.call("_format_faction_label", "")) == WorldMapUnclaimedCityRules.OWNER_LABEL,
		"1. an unclaimed city keeps its own label")
	var lines: Array[String] = ["[FACTION_NAMES_56] table: id | name"]
	for faction_id in owners:
		lines.append("  %s | %s" % [faction_id, WorldMapFactionNames.label(faction_id)])
	print("\n".join(lines))


# ---------------------------------------------------------------- 2
func _check_screens() -> void:
	var states: Dictionary = _main.get("_city_runtime_states")
	var description: Label = _main.get_node("WorldMapUI/CityInfoPanel/MarginContainer/Content/DescriptionLabel")
	for city_id in NAMED_CITIES:
		await _select(city_id)
		_expect(description.text == "세력: %s" % NAMED_CITIES[city_id], "2. the city panel of %s says %s (%s)" % [city_id, NAMED_CITIES[city_id], description.text])
	var owned := 0
	var wrong_panel: Array = []
	var id_on_screen: Array = []
	for city_id in states:
		var owner_id := str((states[city_id] as Dictionary).get("owner", ""))
		if owner_id.is_empty():
			continue
		owned += 1
		await _select(city_id)
		if description.text != "세력: %s" % NAMES.get(owner_id, "?"):
			wrong_panel.append("%s: %s" % [city_id, description.text])
		var id_word := RegEx.create_from_string("(?<![A-Za-z0-9_])%s(?![A-Za-z0-9_])" % owner_id)
		for text in _visible_texts(_main):
			if id_word.search(text) != null:
				id_on_screen.append("%s: %s" % [city_id, text.replace("\n", " | ").left(80)])
	_expect(owned == OWNED_CITIES and wrong_panel.is_empty(), "2. the %d owned cities show '세력: <name>' %s" % [OWNED_CITIES, str(wrong_panel)])
	_expect(id_on_screen.is_empty(), "2. no visible text carries the selected city's owner id %s" % str(id_on_screen.slice(0, 6)))
	# the other readers: diplomacy / spy target lines, the battle result service's label, the battle title
	var marker = (_main.get("_city_markers_by_id") as Dictionary).get("gaeseong")
	var owner_line := str(_main.call("_ensure_diplomacy_presenter").call("_format_diplomacy_owner_display", marker))
	var target_line := str(_main.call("_format_diplomacy_spy_target_city_display", marker))
	_expect(owner_line == "소유 세력\n고려" and target_line == "선택 도시\n개성 · 고려", "2. diplomacy / spy lines of 개성 (%s / %s)" % [owner_line.replace("\n", " | "), target_line.replace("\n", " | ")])
	var titles: Array = []
	for faction_id in NAMES:
		if GameSessionScript.get_battle_faction_display_name(faction_id) != NAMES[faction_id] or str(_main.call("_format_faction_label", faction_id)) != NAMES[faction_id]:
			titles.append(faction_id)
	_expect(titles.is_empty() and GameSessionScript.get_battle_faction_display_name("") == "", "2. the battle title and the world map label use the same 47 names %s" % str(titles))


func _visible_texts(node: Node) -> Array[String]:
	var texts: Array[String] = []
	if node is CanvasItem and not (node as CanvasItem).is_visible_in_tree():
		return texts
	if node is Label or node is Button or node is RichTextLabel:
		var text := str(node.get("text"))
		if not text.is_empty():
			texts.append(text)
	for child in node.get_children():
		texts.append_array(_visible_texts(child))
	return texts


# ---------------------------------------------------------------- 3
func _check_missing_name(owners: Array) -> void:
	var runtime: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Placement.RUNTIME_PATH))
	_expect((runtime.get("faction_names", {}) as Dictionary).has(REMOVED_FACTION), "3. the runtime file names %s before the removal" % REMOVED_FACTION)
	(runtime.faction_names as Dictionary).erase(REMOVED_FACTION)
	var file := FileAccess.open(BROKEN_RUNTIME, FileAccess.WRITE)
	file.store_string(JSON.stringify(runtime))
	file.close()
	Placement.runtime_path_override = BROKEN_RUNTIME
	var problems := _name_problems(owners)
	var missing := WorldMapFactionNames.missing(owners)
	var broken := Placement.load_placement(HeroDefinitionRegistry.HERO_DATA, _main.get("CITY_HUD_DATA"))
	print("[FACTION_NAMES_56] the next [FACTION_NAME_MISSING] error is the negative test")
	var shown := str(_main.call("_format_faction_label", REMOVED_FACTION))
	Placement.runtime_path_override = ""
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BROKEN_RUNTIME))
	_expect(problems == ["%s: no name" % REMOVED_FACTION] and missing == [REMOVED_FACTION], "3. with the name removed the name check fails for it %s" % str(problems))
	_expect(not bool(broken.ok) and (broken.errors as Array).any(func(e): return str(e).contains(REMOVED_FACTION) and str(e).contains("display name")),
		"3. a placement whose owner has no name is a data error (the new game stops) %s" % str(broken.errors))
	_expect(shown == WorldMapFactionNames.MISSING_LABEL and shown != REMOVED_FACTION, "3. the screen text of a nameless faction is the missing label, not the id (%s)" % shown)
	_expect(str(_main.call("_format_faction_label", REMOVED_FACTION)) == NAMES[REMOVED_FACTION] and _name_problems(owners).is_empty(), "3. back on the real file the name is there again")


# ---------------------------------------------------------------- 4
func _check_one_source() -> void:
	var kept_tables: Array = []
	# (diplomacy_presentation_helper.gd is a frozen file and still names FACTION_LABELS in _format_last_tribute_summary;
	# nothing writes last_tribute_result, so that line is never shown - checked below.)
	for pair in [["res://scripts/worldmap_city_info_panel_base.gd", "FACTION_LABELS"], ["res://scripts/game_session.gd", "BATTLE_FACTION_DISPLAY_NAMES"]]:
		if FileAccess.get_file_as_string(pair[0]).contains(pair[1]):
			kept_tables.append(pair[0])
	_expect(kept_tables.is_empty(), "4. no screen script keeps its own name table %s" % str(kept_tables))
	var main_source := FileAccess.get_file_as_string("res://scripts/worldmap/worldmap_main.gd")
	_expect(main_source.contains("\treturn WorldMapFactionNames.label(owner_faction_id)") and not main_source.contains("FACTION_LABELS.get("), "4. worldmap_main.gd reads names from WorldMapFactionNames only")
	_expect(main_source.count("last_tribute_result") == 3 and str(_main.call("_ensure_diplomacy_presenter").call("_format_last_tribute_summary", 1)) == "",
		"4. the frozen tribute line (the one reader of the old table) has no writer and shows nothing")
	var legacy: Array = (_main.get("FACTION_LABELS") as Dictionary).keys()
	legacy.sort()
	_expect(legacy == LEGACY_13, "4. the table left in worldmap_main.gd is the 13 legacy ids (AI turn order) %s" % str(legacy))
	var ai_ids: Array = _main.call("_get_enemy_faction_ids_for_turn_mvp")
	var expected: Array = LEGACY_13.filter(func(f): return f != "player")
	var new_ids: Array = NAMES.keys().filter(func(f): return not LEGACY_13.has(f))
	new_ids.sort()
	expected.append_array(new_ids)
	_expect(ai_ids == expected, "4. AI turn order unchanged: the 12 legacy factions, then the 22 new ones, each sorted %s" % str(ai_ids))


# ---------------------------------------------------------------- helpers
func _owner_ids() -> Array:
	var seen := {}
	var states: Dictionary = _main.get("_city_runtime_states")
	for city_id in states:
		var owner_id := str((states[city_id] as Dictionary).get("owner", ""))
		if not owner_id.is_empty():
			seen[owner_id] = true
	var ids: Array = seen.keys()
	ids.sort()
	return ids


func _select(city_id: String) -> void:
	var marker = (_main.get("_city_markers_by_id") as Dictionary).get(city_id)
	if marker != null:
		marker.city_selected.emit(marker)
	await process_frame
	await process_frame


func _new_game_world() -> void:
	_session.call("request_new_game", "player")
	change_scene_to_file(WORLDMAP_SCENE_PATH)
	for i in 20:
		await process_frame
	_main = current_scene


func _backup_saves() -> void:
	for path in [MANUAL_SAVE, CHECKPOINT_SAVE]:
		_saved_files[path] = FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else null


func _restore_saves() -> void:
	for path in _saved_files:
		if _saved_files[path] == null:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		else:
			var file := FileAccess.open(path, FileAccess.WRITE)
			file.store_string(_saved_files[path])
			file.close()


func _expect(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(label)
		push_error("[FACTION_NAMES_56] FAIL: " + label)


func _finish() -> void:
	print("[FACTION_NAMES_56] checks=%d failures=%s" % [_checks, str(_failures)])
	quit(0 if _failures.is_empty() else 1)
