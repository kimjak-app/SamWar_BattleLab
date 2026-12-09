extends SceneTree

# Queue 67 [CREST_A_67]: faction crests - the two data files and the first four pictures.
#  1. files: crest_catalog.json lists the neutral crest + 4, every picture exists at both sizes (256 / 64, the neutral
#     one 128), is the file the catalog's sha256 names, and is a white silhouette on a transparent background
#     (queue 82: the four are the redrawn single sheets - RGBA, at most 200 KB each, same paths and ids)
#  2. assignment: 조선(player) / 고구려 / 신라 / 백제 have their own crest; every other faction of the palette, an
#     unknown faction and an unclaimed city ("") get the neutral crest; a row that names a crest the catalog does not
#     list falls back to the neutral crest
#  3. the 2D map reads the same table: real WorldMap.tscn, new game, every city marker's crest = the table's crest
#     for its owner (the 3D banners are checked in test_worldmap3d_crest_67.gd, Verify WorldMap3D)
#  4. save: nothing of the crests is saved; a save loads and the crests are the same
#  5. the draft sheet itself is not in the repository

const CATALOG := "res://data/worldmap/crest_catalog.json"
const ASSIGNMENT := "res://data/worldmap/faction_crest_assignment.json"
const PALETTE := "res://worldmap3d/maps/eastasia/map_config.json"
const WORLDMAP_SCENE_PATH := "res://WorldMap.tscn"
const FOUR := {"player": "joseon_pine_moon", "goguryeo": "goguryeo_samjogo", "silla": "silla_crown", "baekje_faction": "baekje_lotus"}
const NEUTRAL := "neutral_default"

var _checks := 0
var _failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CATALOG))
	var assignment: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ASSIGNMENT))
	var crests: Dictionary = catalog.get("crests", {})
	# 1
	_expect(str(catalog.get("default", "")) == NEUTRAL and WorldMapCrestCatalog.default_id() == NEUTRAL and crests.has(NEUTRAL), "1. the catalog's default is the neutral crest")
	_expect(crests.size() == 5 and FOUR.values().all(func(id): return crests.has(id)), "1. the catalog lists the neutral crest + 4 (%s)" % str(crests.keys()))
	var bad := []
	for crest_id in crests:
		for small in [false, true]:
			var path := WorldMapCrestCatalog.image_path(str(crest_id), small)
			var want := 128 if crest_id == NEUTRAL else (64 if small else 256)
			if crest_id != NEUTRAL and path != "res://assets/worldmap/crests/crest_%s%s.png" % [crest_id, "_64" if small else ""]:
				bad.append("%s: path %s" % [crest_id, path])
			if not FileAccess.file_exists(path) or FileAccess.get_sha256(path) != str(crests[crest_id].get("sha256_small" if small and crest_id != NEUTRAL else "sha256", "")):
				bad.append("%s: file or sha256 %s" % [crest_id, path])
				continue
			var image := Image.load_from_file(ProjectSettings.globalize_path(path))
			var texture := WorldMapCrestCatalog.texture(str(crest_id), small)
			if image == null or image.get_width() != want or image.get_height() != want or texture == null or texture.get_width() != want:
				bad.append("%s: size %s" % [crest_id, path])
				continue
			# Queue 82: the four redrawn crests are RGBA files of at most 200 KB.
			if crest_id != NEUTRAL and (image.get_format() != Image.FORMAT_RGBA8 or FileAccess.get_file_as_bytes(path).size() > 200 * 1024):
				bad.append("%s: format %d or %d bytes %s" % [crest_id, image.get_format(), FileAccess.get_file_as_bytes(path).size(), path])
				continue
			var why := _silhouette(image)
			if not why.is_empty():
				bad.append("%s %s: %s" % [crest_id, "64" if small else "256", why])
	_expect(bad.is_empty(), "1. every crest picture: right path, size, sha256, white silhouette on transparent %s" % str(bad))
	# 2
	_expect(assignment.get("assignments", {}) == FOUR and WorldMapCrestCatalog.assignments() == FOUR, "2. the assignment file holds the four rows (%s)" % str(assignment.get("assignments", {})))
	_expect(FOUR.keys().all(func(f): return WorldMapCrestCatalog.crest_id_for(f) == FOUR[f]), "2. 조선 / 고구려 / 신라 / 백제 show their own crest")
	var palette: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string(PALETTE)) as Dictionary).territory.faction_palette
	var others := palette.keys().filter(func(f): return not FOUR.has(f))
	var not_neutral := others.filter(func(f): return WorldMapCrestCatalog.crest_id_for(str(f)) != NEUTRAL)
	_expect(FOUR.keys().all(func(f): return palette.has(f)) and others.size() == palette.size() - 4 and not_neutral.is_empty(), "2. the other %d factions of the palette show the neutral crest %s" % [others.size(), str(not_neutral)])
	_expect(WorldMapCrestCatalog.crest_id_for("") == NEUTRAL and WorldMapCrestCatalog.crest_id_for("no_such_faction") == NEUTRAL, "2. an unclaimed city and an unknown faction show the neutral crest")
	WorldMapCrestCatalog.assignments()["wei"] = "no_such_crest"
	_expect(WorldMapCrestCatalog.crest_id_for("wei") == NEUTRAL and WorldMapCrestCatalog.texture_for_faction("wei") == WorldMapCrestCatalog.texture(NEUTRAL), "2. a row naming a crest that is not in the catalog -> the neutral crest")
	WorldMapCrestCatalog.assignments()["wei"] = "silla_crown"
	_expect(WorldMapCrestCatalog.crest_id_for("wei") == "silla_crown", "2. one line of the table changes a faction's crest")
	WorldMapCrestCatalog.reload()
	_expect(WorldMapCrestCatalog.crest_id_for("wei") == NEUTRAL and WorldMapCrestCatalog.assignments() == FOUR, "2. read again from the file: the four rows")
	_expect(WorldMapCrestCatalog.texture_for_faction("player") != WorldMapCrestCatalog.texture_for_faction("goguryeo") and WorldMapCrestCatalog.texture_for_faction("player") == WorldMapCrestCatalog.texture("joseon_pine_moon"), "2. a faction's texture is its crest's picture")
	# 3
	_expect(bool(root.get_node("/root/GameSession").call("request_new_game", "player")), "new game requested")
	_expect(change_scene_to_file(WORLDMAP_SCENE_PATH) == OK, "WorldMap scene transition starts")
	for i in 8:
		await process_frame
	var main := current_scene
	_expect(main != null and main.scene_file_path == WORLDMAP_SCENE_PATH, "WorldMap scene loaded")
	if main == null:
		_finish()
		return
	var before := _marker_crests(main)
	var wrong := []
	var seen := {}
	var markers: Dictionary = main.get("_city_markers_by_id")
	for city_id in markers:
		var owner := str(markers[city_id].owner_faction_id)
		var want := str(FOUR.get(owner, NEUTRAL))
		seen[want] = int(seen.get(want, 0)) + 1
		if str(before[city_id]) != want:
			wrong.append("%s (%s): %s" % [str(city_id), owner, str(before[city_id])])
	_expect(wrong.is_empty() and FOUR.values().all(func(id): return int(seen.get(id, 0)) >= 1) and int(seen.get(NEUTRAL, 0)) >= 30, "3. every city marker's crest = the table's crest for its owner (%s) %s" % [str(seen), str(wrong.slice(0, 6))])
	# 4
	var saved_text := JSON.stringify(main.call("_serialize_worldmap_state"))
	_expect(not saved_text.contains("crest") and not saved_text.contains("joseon_pine_moon"), "4. the save holds nothing of the crests")
	_expect(bool(main.call("_apply_worldmap_state", JSON.parse_string(saved_text))), "4. the save loads")
	_expect(_marker_crests(main) == before, "4. after the load every city shows the same crest")
	# 5
	var drafts := []
	for folder in ["res://assets/worldmap/crests", "res://data/worldmap", "res://worldmap3d/textures/ui"]:
		for file in DirAccess.get_files_at(folder):
			if file.begins_with("160_") or file.begins_with("161_") or file.contains("채비서"):
				drafts.append(folder.path_join(file))
	var pictures := Array(DirAccess.get_files_at("res://assets/worldmap/crests")).filter(func(f): return str(f).ends_with(".png"))
	_expect(drafts.is_empty() and pictures.size() == 9, "5. the draft sheet is not in the repository; 9 crest pictures (%d) %s" % [pictures.size(), str(drafts)])
	_finish()


func _marker_crests(main: Node) -> Dictionary:
	var result := {}
	var markers: Dictionary = main.get("_city_markers_by_id")
	for city_id in markers:
		result[str(city_id)] = str(markers[city_id].call("get_crest_id"))
	return result


## "" when the picture is one light colour on a transparent background with clear edges, else what is wrong.
func _silhouette(image: Image) -> String:
	image.convert(Image.FORMAT_RGBA8)
	var size := image.get_width()
	var opaque := 0
	var coloured := 0
	var edge := 0
	for y in size:
		for x in size:
			var pixel := image.get_pixel(x, y)
			if pixel.a > 0.02 and (pixel.r < 0.98 or pixel.g < 0.98 or pixel.b < 0.98):
				coloured += 1
			if pixel.a > 0.5:
				opaque += 1
			if pixel.a > 0.02 and (x < 2 or y < 2 or x >= size - 2 or y >= size - 2):
				edge += 1
	var share := float(opaque) / float(size * size)
	if coloured > 0:
		return "%d pixels are not white" % coloured
	if edge > 0:
		return "%d pixels touch the border" % edge
	if share < 0.05 or share > 0.45:
		return "the silhouette covers %.0f%% of the picture" % (share * 100.0)
	return ""


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)
		push_error("[CREST_A_67] FAIL: %s" % message)


func _finish() -> void:
	print("[CREST_A_67] checks=%d failures=%s" % [_checks, str(_failures)])
	quit(0 if _failures.is_empty() else 1)
