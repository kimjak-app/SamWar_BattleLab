extends SceneTree
# Queue 67 [WM3D_CREST_67]: the 3D world map's city banners show the owner's crest. Real WorldMap.tscn, new game.
#  1. every banner's crest = WorldMapCrestCatalog's crest for the city's owner, and = the 2D marker's crest
#     (2D and 3D read the same table); 조선 / 고구려 / 신라 / 백제 banners show their own picture, the others the
#     neutral one, an unclaimed city the neutral one
#  2. the emblem keeps its size on the banner whatever the picture's resolution, and is tinted with the owner's colour
#  3. a city that changes owner changes crest with its colour, and back
const WORLDMAP := "res://WorldMap.tscn"
const SAVES := ["user://worldmap_left_panel_state.json", "user://worldmap_manual_save.json"]
const SETTINGS_TEST := "user://test_worldmap_crest_67_3d.cfg"
const FOUR := {"player": "joseon_pine_moon", "goguryeo": "goguryeo_samjogo", "silla": "silla_crown", "baekje_faction": "baekje_lotus"}
const NEUTRAL := "neutral_default"

var _checks := 0
var _failures: Array[String] = []
var _saved := {}


func _initialize() -> void:
	call_deferred("_run")


func _expect(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(label)
		printerr("[WM3D_CREST_67] FAIL: ", label)


func _frames(count: int) -> void:
	for i in count: await process_frame


func _run() -> void:
	for path in SAVES: _saved[path] = FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else null
	WorldMap3DSettings.path = SETTINGS_TEST
	if FileAccess.file_exists(SETTINGS_TEST): DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_TEST))
	root.size = Vector2i(1920, 1080)
	var session := root.get_node_or_null("GameSession")
	_expect(session != null and bool(session.call("request_new_game", "player")), "new game requested")
	change_scene_to_file(WORLDMAP)
	await _frames(3)
	var main := current_scene
	var host = main.get_node_or_null("WorldMap3DHost")
	var waited := 0
	while waited < 900 and (host == null or host.adapter == null or host.adapter.root3d == null or host.adapter.root3d.cities.is_empty()):
		await process_frame
		waited += 1
	await _frames(20)
	_expect(host != null and bool(host.get("active")) and host.adapter != null and host.adapter.root3d != null, "the 3D map is active")
	if host == null or host.adapter == null or host.adapter.root3d == null:
		_finish()
		return
	var root3d: Node = host.adapter.root3d
	var banners: Dictionary = root3d.get("banners")
	var cities: Dictionary = root3d.get("cities")
	var markers: Dictionary = main.get("_city_markers_by_id")
	# 1
	var wrong := []
	var seen := {}
	for city_id in banners:
		var owner := str(cities[city_id].get("owner", ""))
		var want := WorldMapCrestCatalog.crest_id_for(owner)
		var banner: Node = banners[city_id]
		var emblem := banner.get("_emblem") as Sprite3D
		seen[want] = int(seen.get(want, 0)) + 1
		if str(banner.get("crest_id")) != want or want != str(FOUR.get(owner, NEUTRAL)) or emblem == null or emblem.texture != WorldMapCrestCatalog.texture(want):
			wrong.append("%s (%s): %s" % [str(city_id), owner, str(banner.get("crest_id"))])
		elif markers.has(city_id) and str(markers[city_id].call("get_crest_id")) != want:
			wrong.append("%s: 2D %s, 3D %s" % [str(city_id), str(markers[city_id].call("get_crest_id")), want])
	_expect(banners.size() >= 39 and wrong.is_empty(), "1. %d banners: the crest of the owner, the same as the 2D marker's %s" % [banners.size(), str(wrong.slice(0, 6))])
	_expect(FOUR.values().all(func(id): return int(seen.get(id, 0)) >= 1) and int(seen.get(NEUTRAL, 0)) >= 30, "1. the four crests and the neutral one are all on the map (%s)" % str(seen))
	var empty := ""
	for city_id in banners:
		if str(cities[city_id].get("owner", "")).is_empty():
			empty = str(city_id)
			break
	_expect(not empty.is_empty() and str(banners[empty].get("crest_id")) == NEUTRAL, "1. an unclaimed city (%s) shows the neutral crest" % empty)
	# 2
	var sizes := {}
	var tint_wrong := []
	var colours: Dictionary = root3d.get("faction_color")
	for city_id in banners:
		var emblem := banners[city_id].get("_emblem") as Sprite3D
		sizes[snappedf(emblem.pixel_size * float(emblem.texture.get_height()), 0.0001)] = true
		var owner := str(cities[city_id].get("owner", ""))
		var want: Color = (colours.get(owner, Color.GRAY) as Color).darkened(0.05)
		if not emblem.modulate.is_equal_approx(want):
			tint_wrong.append(str(city_id))
	_expect(sizes.size() == 1 and is_equal_approx(float(sizes.keys()[0]), 0.22), "2. every emblem is 0.22 high on the banner (%s)" % str(sizes.keys()))
	_expect(tint_wrong.is_empty(), "2. every emblem is tinted with its owner's colour %s" % str(tint_wrong.slice(0, 6)))
	# 3
	var city := "hanseong"
	var first := str(cities[city].owner)
	_expect(first == "player" and str(banners[city].get("crest_id")) == "joseon_pine_moon", "3. 한성 starts with 조선's crest")
	_expect(bool(root3d.call("set_city_owner", city, "goguryeo")) and str(banners[city].get("crest_id")) == "goguryeo_samjogo" and (banners[city].get("_emblem") as Sprite3D).texture == WorldMapCrestCatalog.texture("goguryeo_samjogo"), "3. taken by 고구려 -> 고구려's crest")
	_expect(bool(root3d.call("set_city_owner", city, "wei")) and str(banners[city].get("crest_id")) == NEUTRAL, "3. taken by 위 -> the neutral crest")
	_expect(bool(root3d.call("set_city_owner", city, "")) and str(banners[city].get("crest_id")) == NEUTRAL, "3. left empty -> the neutral crest")
	_expect(bool(root3d.call("set_city_owner", city, first)) and str(banners[city].get("crest_id")) == "joseon_pine_moon", "3. back to 조선 -> 조선's crest")
	_finish()


func _finish() -> void:
	for path in _saved:
		if _saved[path] == null:
			if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		else:
			var file := FileAccess.open(path, FileAccess.WRITE)
			if file != null:
				file.store_buffer(_saved[path])
				file.close()
	if FileAccess.file_exists(SETTINGS_TEST): DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_TEST))
	print("[WM3D_CREST_67] checks=%d failures=%s" % [_checks, str(_failures)])
	quit(0 if _failures.is_empty() else 1)
