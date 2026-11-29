extends SceneTree
# Queue 53 (B): one colour table for the world map, with a colour for every faction of placement A.
#  1. every faction_id of data/worldmap/placement_a_runtime.json (34) has a colour in map_config.json
#     territory.faction_palette - a missing one fails here (no quiet grey)
#  2. no faction colour is grey or near grey (grey is the unclaimed cities' colour): saturation >= 0.35
#  3. the 2D map's table (worldmap_city_marker.gd OWNER_COLORS) is the palette: same keys, same colours
#  4. faction_palette_temporary lists exactly the factions that are not among the first 13, and all of them are in the
#     palette (the temporary colours are marked as such in the data)
#  5. the real 3D map in a new game: no owner was rejected (adapter.unmapped_owners is empty), and every owned city's
#     banner body carries its owner's palette colour; an unclaimed city's banner is grey
const WORLDMAP := "res://WorldMap.tscn"
const MAP_CONFIG := "res://worldmap3d/maps/eastasia/map_config.json"
const PLACEMENT := "res://data/worldmap/placement_a_runtime.json"
const MARKER_SCRIPT := "res://scripts/worldmap_city_marker.gd"
const SAVES := ["user://worldmap_left_panel_state.json", "user://worldmap_manual_save.json"]
const SETTINGS_TEST := "user://test_worldmap_faction_palette_3d.cfg"
const FIRST_13 := ["goguryeo", "player", "baekje_faction", "silla", "tokugawa", "oda", "toyotomi", "kyushu_faction", "wei", "chu", "wu", "shu", "mongol_faction"]

var _checks := 0
var _failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _expect(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(label)
		printerr("[FACTION_PALETTE] FAIL: ", label)


func _same(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.004 and absf(a.g - b.g) < 0.004 and absf(a.b - b.b) < 0.004


func _run() -> void:
	var territory: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MAP_CONFIG)).territory
	var palette: Dictionary = territory.faction_palette
	var owner_of := {}
	var factions := {}
	for city in JSON.parse_string(FileAccess.get_file_as_string(PLACEMENT)).cities:
		owner_of[str(city.city_id)] = str(city.faction_id)
		factions[str(city.faction_id)] = true
	# 1
	var missing: Array = factions.keys().filter(func(f): return not palette.has(f))
	_expect(factions.size() == 34 and missing.is_empty(), "1. the %d factions of placement A all have a palette colour (missing %s)" % [factions.size(), str(missing)])
	# 2
	var grey: Array = palette.keys().filter(func(f): return Color(str(palette[f])).s < 0.35)
	_expect(grey.is_empty(), "2. no faction colour is grey or near grey (saturation < 0.35: %s)" % str(grey))
	# 3
	var owner_colors: Dictionary = load(MARKER_SCRIPT).OWNER_COLORS
	var differ: Array = palette.keys().filter(func(f): return not owner_colors.has(f) or not _same(owner_colors[f], Color(str(palette[f]))))
	_expect(owner_colors.size() == palette.size() and differ.is_empty(), "3. the 2D OWNER_COLORS is the palette (%d / %d, different %s)" % [owner_colors.size(), palette.size(), str(differ)])
	# 4
	var temporary: Array = territory.get("faction_palette_temporary", [])
	var want_temporary: Array = palette.keys().filter(func(f): return not FIRST_13.has(f))
	want_temporary.sort()
	var listed := temporary.duplicate()
	listed.sort()
	_expect(listed == want_temporary and FIRST_13.all(func(f): return palette.has(f)), "4. faction_palette_temporary = the %d factions after the first 13 (%d listed)" % [want_temporary.size(), listed.size()])
	# 5
	var saved := {}
	for path in SAVES: saved[path] = FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else null
	WorldMap3DSettings.path = SETTINGS_TEST
	if FileAccess.file_exists(SETTINGS_TEST): DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_TEST))
	root.size = Vector2i(1920, 1080)
	var session := root.get_node_or_null("GameSession")
	_expect(session != null and bool(session.call("request_new_game", "player")), "5. new game requested")
	change_scene_to_file(WORLDMAP)
	for i in 3: await process_frame
	var main := current_scene
	var host = main.get_node_or_null("WorldMap3DHost")
	var waited := 0
	while waited < 900 and (host == null or host.adapter == null or host.adapter.root3d == null or host.adapter.root3d.cities.is_empty()):
		await process_frame
		waited += 1
	for i in 20: await process_frame
	var ready: bool = host != null and host.adapter != null and host.adapter.root3d != null
	_expect(ready, "5. the 3D map is active")
	if ready:
		var unmapped: Array = host.adapter.get("unmapped_owners")
		_expect(unmapped.is_empty(), "5. the 3D map rejected no owner (unmapped %s)" % str(unmapped))
		var banners: Dictionary = host.adapter.root3d.get("banners")
		var wrong := []
		var grey_claimed := []
		var unclaimed_grey := 0
		for city_id in banners:
			var body: Color = (banners[city_id].get("_body") as Sprite3D).modulate
			var owner := str(owner_of.get(city_id, ""))
			if owner.is_empty():
				if _same(body, Color.GRAY): unclaimed_grey += 1
				else: wrong.append([city_id, "unclaimed", body.to_html(false)])
			elif not _same(body, Color(str(palette[owner]))):
				wrong.append([city_id, owner, body.to_html(false), palette[owner]])
			elif body.s < 0.35:
				grey_claimed.append(city_id)
		_expect(banners.size() == 65 and wrong.is_empty() and grey_claimed.is_empty() and unclaimed_grey == 65 - owner_of.size(),
			"5. %d banners: the %d owned cities carry their owner's colour, the %d unclaimed ones are grey (wrong %s)" % [banners.size(), owner_of.size(), unclaimed_grey, str(wrong.slice(0, 6))])
	for path in SAVES:
		if saved[path] == null:
			if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		else:
			var file := FileAccess.open(path, FileAccess.WRITE)
			file.store_buffer(saved[path])
			file.close()
	print("[FACTION_PALETTE] checks=%d failures=%s" % [_checks, str(_failures)])
	quit(0 if _failures.is_empty() else 1)
