extends SceneTree

# Queue 61b [PORTRAIT_FIELDS_61B] (Drive 289 ㉮): what the world map's hero windows really show. Real WorldMap.tscn,
# new game, every registered hero read the way the windows read it (_get_hero_entry = definition + runtime state,
# then WorldMapHeroPortraitHelper).
#  1. no registered hero keeps a portrait_image value, and every one names its official file in portrait_path
#     (assets/heroes/portraits/<folder>/<folder>_<hero_id>.png). Until this queue 8 heroes read an older picture
#     through portrait_image, 권율 through portrait_path (korea_gwon_yul.png), and 34 heroes had no portrait_path
#     at all - their picture was found through the faction name, which fails as soon as the runtime faction is not in
#     the helper's table (the player's 이순신 / 정도전, 다케다 신겐 under "takeda", 겐신 under "uesugi").
#  2. in the running game the helper resolves that same file for all of them, it loads, and it is the official
#     picture (sha256 of data/heroes/source/portrait_official_512_61_20261208.csv)
#  3. a hero taken over by another faction still shows the same file
#  4. the older files are still there (nothing deleted)

const TABLE := "res://data/heroes/source/portrait_official_512_61_20261208.csv"
const ROOT := "res://assets/heroes/portraits"
const FIXED_9 := ["dorim", "guan_yu", "gwanggaeto", "jeong_do_jeon", "kenshin", "kwon_yul", "nobunaga", "yi_sun_sin", "zhang_fei"]
const OLD_FILES := [
	"res://assets/web_battle/portraits/yi_sunsin_portrait.png", "res://assets/web_battle/portraits/jeong_dojeon_portrait.png",
	"res://assets/web_battle/portraits/gwanggaeto_portrait.png", "res://assets/web_battle/portraits/dorim_portrait.png",
	"res://assets/web_battle/portraits/guan_yu_portrait.png", "res://assets/web_battle/portraits/zhang_fei_portrait.png",
	"res://assets/web_battle/portraits/nobunaga_portrait.png", "res://assets/web_battle/portraits/kenshin_portrait.png",
	"res://assets/heroes/portraits/korea/korea_gwon_yul.png",
]

var _checks := 0
var _failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var rows := _rows()
	var with_image := []
	var wrong_path := []
	for hero_id in HeroDefinitionRegistry.HERO_DATA.keys():
		var hero := HeroDefinitionRegistry.get_hero(str(hero_id))
		if not str(hero.get("portrait_image", "")).is_empty():
			with_image.append(hero_id)
		if str(hero.get("portrait_path", "")) != _canonical(rows, str(hero_id)):
			wrong_path.append(hero_id)
	_expect(rows.size() == HeroDefinitionRegistry.HERO_DATA.size() and with_image.is_empty(), "1. no registered hero keeps a portrait_image value (%d heroes) %s" % [rows.size(), str(with_image)])
	_expect(wrong_path.is_empty(), "1. every registered hero's portrait_path is its official file %s" % str(wrong_path.slice(0, 8)))

	_expect(bool(root.get_node("/root/GameSession").call("request_new_game", "player")), "new game requested")
	_expect(change_scene_to_file("res://WorldMap.tscn") == OK, "WorldMap scene transition starts")
	for i in 8:
		await process_frame
	var main := current_scene
	_expect(main != null and main.scene_file_path == "res://WorldMap.tscn", "WorldMap scene loaded")
	if main == null:
		_finish()
		return
	var not_canonical := []
	var not_loading := []
	var not_official := []
	for hero_id in rows:
		var entry: Dictionary = main.call("_get_hero_entry", hero_id)
		var path := WorldMapHeroPortraitHelper.get_hero_portrait_path(entry)
		if path != _canonical(rows, hero_id):
			not_canonical.append("%s (%s) -> %s" % [hero_id, str(entry.get("faction_id", "")), path])
			continue
		if WorldMapHeroPortraitHelper.load_hero_portrait_texture(entry) == null:
			not_loading.append(hero_id)
		if FileAccess.get_sha256(path) != str(rows[hero_id].sha256):
			not_official.append(hero_id)
	_expect(not_canonical.is_empty(), "2. in the running game every registered hero resolves its official file %s" % str(not_canonical.slice(0, 8)))
	_expect(not_loading.is_empty() and not_official.is_empty(), "2. that file loads and is the official picture (not loading %s, not official %s)" % [str(not_loading.slice(0, 8)), str(not_official.slice(0, 8))])
	var fixed := FIXED_9.map(func(h): return WorldMapHeroPortraitHelper.get_hero_portrait_path(main.call("_get_hero_entry", h)))
	_expect(range(FIXED_9.size()).all(func(i): return str(fixed[i]) == _canonical(rows, FIXED_9[i])), "2. the 9 heroes of Drive 289 show the official file (%s)" % str(fixed))

	var moved := []
	for hero_id in ["yi_sun_sin", "cao_cao", "nobunaga", "genghis_khan", "takeda_shingen"]:
		var entry: Dictionary = (main.call("_get_hero_entry", hero_id) as Dictionary).duplicate(true)
		for key in ["faction_id", "force_id", "nation", "side"]:
			entry[key] = "some_other_faction"
		if WorldMapHeroPortraitHelper.get_hero_portrait_path(entry) != _canonical(rows, hero_id):
			moved.append(hero_id)
	_expect(moved.is_empty(), "3. a hero under another faction still shows the same file %s" % str(moved))
	var gone := OLD_FILES.filter(func(p): return not FileAccess.file_exists(p))
	_expect(gone.is_empty(), "4. the older files are not deleted %s" % str(gone))
	_finish()


func _canonical(rows: Dictionary, hero_id: String) -> String:
	return "%s/%s/%s_%s.png" % [ROOT, rows[hero_id].folder, rows[hero_id].folder, hero_id]


func _rows() -> Dictionary:
	var rows := {}
	var lines := FileAccess.get_file_as_string(TABLE).strip_edges().split("\n")
	var header := lines[0].strip_edges().split(",")
	for i in range(1, lines.size()):
		var cells := lines[i].strip_edges().split(",")
		var row := {}
		for c in header.size():
			row[header[c]] = cells[c]
		rows[str(row.hero_id)] = row
	return rows


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)
		push_error("[PORTRAIT_FIELDS_61B] FAIL: %s" % message)


func _finish() -> void:
	print("[PORTRAIT_FIELDS_61B] checks=%d failures=%s" % [_checks, str(_failures)])
	quit(0 if _failures.is_empty() else 1)
