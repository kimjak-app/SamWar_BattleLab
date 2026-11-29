extends SceneTree
# Queue 53 (A): a click on a city banner of the 3D world map selects that banner's city. Real WorldMap.tscn, new game
# (placement A); the clicks go through the map camera's own left-button path (press + release -> select_requested ->
# worldmap3d_root._on_select -> the adapter -> the 2D marker's city_selected -> worldmap_main.selected_city_id).
#  1. the middle of 한성's and of 사비's banner body, at three zooms: the selected city is that city (before: 철원 / 한성)
#  2. every banner on screen at the middle zoom: its body, name and troop plate rects are found; a click on the middle
#     of its body selects its city unless a nearer banner covers that point (then the nearer one)
#  3. a point on the ground that no banner covers: the selected city is the territory region's city (as before)
#  4. the far zoom, two banners overlapping: a click in the overlap selects the banner nearer to the camera
const WORLDMAP := "res://WorldMap.tscn"
const SAVES := ["user://worldmap_left_panel_state.json", "user://worldmap_manual_save.json"]
const SETTINGS_TEST := "user://test_worldmap_banner_click_3d.cfg"
const CITIES := ["hanseong", "sabi"]

var _checks := 0
var _failures: Array[String] = []
var _main: Node
var _root3d: Node
var _camera: Camera3D
var _saved := {}


func _initialize() -> void:
	call_deferred("_run")


func _expect(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(label)
		printerr("[BANNER_CLICK] FAIL: ", label)


func _frames(count: int) -> void:
	for i in count: await process_frame


func _click(point: Vector2) -> String:
	_camera.call("apply_left_button", point, true)
	_camera.call("apply_left_button", point, false)
	await _frames(3)
	return str(_main.get("selected_city_id"))


func _view(centre: Vector2, zoom: float) -> void:
	_camera.call("set_view", centre, zoom, 0.0, true)
	await _frames(6)


func _body(city_id: String) -> Rect2:
	return ((_root3d.get("banners") as Dictionary)[city_id].call("screen_rects", _camera) as Array)[0]


## The city the click rule gives for a point, worked out here: the nearest banner whose rects hold the point, else "".
func _front_banner(point: Vector2) -> String:
	var best := ""
	var best_distance := INF
	var banners: Dictionary = _root3d.get("banners")
	for city_id in banners:
		var banner := banners[city_id] as Node3D
		if _camera.is_position_behind(banner.global_position): continue
		if not (banner.call("screen_rects", _camera) as Array).any(func(r): return (r as Rect2).has_point(point)): continue
		var distance := _camera.global_position.distance_to(banner.global_position)
		if distance < best_distance:
			best_distance = distance
			best = str(city_id)
	return best


func _run() -> void:
	for path in SAVES: _saved[path] = FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else null
	WorldMap3DSettings.path = SETTINGS_TEST
	if FileAccess.file_exists(SETTINGS_TEST): DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_TEST))
	root.size = Vector2i(1920, 1080)
	var session := root.get_node_or_null("GameSession")
	_expect(session != null and bool(session.call("request_new_game", "player")), "new game requested")
	change_scene_to_file(WORLDMAP)
	await _frames(3)
	_main = current_scene
	var host = _main.get_node_or_null("WorldMap3DHost")
	var waited := 0
	while waited < 900 and (host == null or host.adapter == null or host.adapter.root3d == null or host.adapter.root3d.cities.is_empty()):
		await process_frame
		waited += 1
	await _frames(20)
	_expect(host != null and bool(host.get("active")) and host.adapter != null and host.adapter.root3d != null, "the 3D map is active")
	if host == null or host.adapter == null or host.adapter.root3d == null:
		_finish()
		return
	_root3d = host.adapter.root3d
	_camera = host.adapter.get_camera()
	var xz: Dictionary = _root3d.get("marker_xz")
	var screen := Rect2(Vector2.ZERO, Vector2(root.size))
	var centre: Vector2 = (xz.hanseong + xz.sabi) * 0.5
	# 1
	for zoom in [float(_camera.get("zoom_min")), 0.5, 0.85]:
		for city_id in CITIES:
			await _view(centre if zoom < 0.8 else xz[city_id], zoom)
			var point := _body(city_id).get_center()
			var front := _front_banner(point)
			var selected := await _click(point)
			_expect(screen.has_point(point) and selected == front and (front == city_id or zoom < 0.2), "1. zoom %.2f: a click on the middle of %s's banner body selects %s (front banner there: %s)" % [zoom, city_id, selected, front])
			if zoom >= 0.2: _expect(selected == city_id, "1. zoom %.2f: %s's banner selects %s itself" % [zoom, city_id, city_id])
	# 2
	await _view(centre, 0.5)
	var banners: Dictionary = _root3d.get("banners")
	var seen := 0
	var own := 0
	var wrong := []
	for city_id in banners:
		var banner := banners[city_id] as Node3D
		if _camera.is_position_behind(banner.global_position): continue
		var rects: Array = banner.call("screen_rects", _camera)
		if rects.size() != 3 or not rects.all(func(r): return (r as Rect2).has_area()):
			wrong.append([city_id, "rects", rects.size()])
			continue
		var point: Vector2 = (rects[0] as Rect2).get_center()
		if not screen.grow(-4.0).has_point(point): continue
		seen += 1
		var front := _front_banner(point)
		var selected := await _click(point)
		if selected == city_id: own += 1
		if selected != front: wrong.append([city_id, selected, front])
	_expect(seen >= 8 and wrong.is_empty() and own >= seen - 3, "2. %d banners on screen: a click on a body's middle selects the front banner there (its own city for %d of them; wrong %s)" % [seen, own, str(wrong)])
	# 3
	var ground := Vector2(-1, -1)
	for y in range(200, 900, 37):
		for x in range(500, 1400, 41):
			var candidate := Vector2(x, y)
			if ground.x < 0 and _front_banner(candidate).is_empty():
				var region: int = _root3d.call("region_at", _root3d.call("screen_to_ground", candidate))
				if not str((_root3d.get("regions").city_by_index as Dictionary).get(region, "")).is_empty(): ground = candidate
	var region_city := str((_root3d.get("regions").city_by_index as Dictionary).get(int(_root3d.call("region_at", _root3d.call("screen_to_ground", ground))), ""))
	var by_ground := await _click(ground)
	_expect(ground.x >= 0 and str(_root3d.call("banner_at", ground)).is_empty() and by_ground == region_city and not region_city.is_empty(), "3. a ground point %s under no banner selects the territory's city %s (selected %s)" % [str(ground), region_city, by_ground])
	# 4
	await _view(centre, float(_camera.get("zoom_min")))
	var pair := []
	var ids: Array = banners.keys()
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			if pair.is_empty() and not _camera.is_position_behind(banners[ids[i]].global_position) and not _camera.is_position_behind(banners[ids[j]].global_position):
				var cut := _body(ids[i]).intersection(_body(ids[j]))
				if cut.has_area() and cut.get_area() > 60.0 and screen.encloses(cut): pair = [ids[i], ids[j], cut.get_center()]
	_expect(not pair.is_empty(), "4. two banners overlap at the far zoom (%s)" % str(pair))
	if not pair.is_empty():
		var nearer: String = pair[0] if _camera.global_position.distance_to(banners[pair[0]].global_position) <= _camera.global_position.distance_to(banners[pair[1]].global_position) else pair[1]
		var front := _front_banner(pair[2])
		var selected := await _click(pair[2])
		_expect(selected == front and (front == nearer or not [pair[0], pair[1]].has(front)), "4. the overlap of %s and %s: the click selects the banner nearest to the camera there (%s; of the two the nearer is %s; selected %s)" % [pair[0], pair[1], front, nearer, selected])
	_finish()


func _finish() -> void:
	for path in SAVES:
		if _saved.get(path) == null:
			if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		else:
			var file := FileAccess.open(path, FileAccess.WRITE)
			file.store_buffer(_saved[path])
			file.close()
	print("[BANNER_CLICK] checks=%d failures=%s" % [_checks, str(_failures)])
	quit(0 if _failures.is_empty() else 1)
