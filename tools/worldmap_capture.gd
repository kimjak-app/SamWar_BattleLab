extends SceneTree
## Queue 52: world map state captures. Opens the real WorldMap.tscn in a new game (placement A, the player owns 한성),
## puts it into each representative state from outside (the same calls the HUD's own buttons and markers make), and
## saves a picture and a .json (tools/worldmap_capture_describe.gd) for each, at 1920x1080, 1600x900 and 1280x720.
## No game file is changed. The user's two save slots are copied before the run and put back after it.
##
##   godot --path . --script res://tools/worldmap_capture.gd -- [--out <folder>] [--size 1920x1080] [--state 02]
##
## Needs a window (a headless run has no renderer): exit code 2 without one.
const Describe := preload("res://tools/worldmap_capture_describe.gd")
const Flags := preload("res://tools/worldmap_capture_flags.gd")
const WORLDMAP := "res://WorldMap.tscn"
const SAVES := ["user://worldmap_left_panel_state.json", "user://worldmap_manual_save.json"]
const SETTINGS_3D := "user://worldmap_capture_3d.cfg"
const RESOLUTIONS := [Vector2i(1920, 1080), Vector2i(1600, 900), Vector2i(1280, 720)]
const OWN_CITY := "hanseong"
const OWN_CITY_WITH_GOVERNOR := "gaeseong"
const ENEMY_CITY := "pyeongyang"
const EMPTY_CITY := "sangju"
## id, file label, what the state is
const STATES := [
	["01", "성미선택", "no centre window, the map's start view (the game selects 한성 at start and has no deselect; the right panel keeps it)"],
	["02", "아군성선택", "own city 한성 selected"],
	["03", "적성선택", "enemy city 평양 selected (the city action menu shows)"],
	["04", "미점령성선택", "unclaimed city 상주 selected"],
	["05", "성내부보기", "한성: the city interior window"],
	["06", "모병창", "top menu 군사: the recruit popup (한성)"],
	["07", "외교창", "top menu 외교 with 평양 selected"],
	["08", "첩보창", "top menu 첩보 with 평양 selected"],
	["09a", "교역주문", "top menu 무역 with 한성 selected: the manual trade order window"],
	["09b", "자국이송", "한성: the own-faction transfer window"],
	["10", "테크트리", "top menu 테크트리"],
	["11", "시스템", "top menu 시스템"],
	["12a", "태수미임명성", "한성 (no governor): the governor option opened"],
	["12b", "태수임명성", "개성 (governor 척준경): the governor option opened"],
]

## Order section 4 / 7: the densest flag areas (a seed city and the cities nearest to it) and the two areas whose flags
## markers.json moves sideways, each at three zooms (the camera's own far limit, the middle, near).
## label, cities (the listed ones that exist; "+N" = the seed's N nearest cities)
const FLAG_AREAS := [
	["한반도남부", ["hanseong", "sabi", "gyeongju", "goryeong", "jeonju"], 0],
	["기나이", ["kyoto"], 5],
	["중원북부", ["luoyang"], 5],
	["옆이동_평양한성사비", ["pyeongyang", "hanseong", "sabi"], 0],
	["옆이동_교토오사카", ["kyoto", "osaka"], 0],
]
const FLAG_ZOOMS := [["far", -1.0], ["middle", 0.5], ["near", 0.85]]

var _main: Node
var _host: Node
var _nav: Node
var _router
var _saved := {}
var _out := "user://worldmap_capture"
var _notes: Array = []


func _initialize() -> void:
	run.call_deferred()


static func parse_args(args: PackedStringArray) -> Dictionary:
	var options := {"out": "", "sizes": RESOLUTIONS.duplicate(), "states": [], "flags": false, "transitions": false}
	var i := 0
	while i < args.size():
		var key := args[i]
		var value := args[i + 1] if i + 1 < args.size() else ""
		if key == "--flags" or key == "--transitions":
			options[key.trim_prefix("--")] = true
			i += 1
			continue
		match key:
			"--out": options.out = value
			"--size":
				var parts := value.split("x")
				if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
					options["error"] = "--size must be WxH (%s)" % value
				else:
					options.sizes = [Vector2i(int(parts[0]), int(parts[1]))]
			"--state":
				if not STATES.any(func(s): return s[0] == value):
					options["error"] = "--state must be one of %s (%s)" % [str(STATES.map(func(s): return s[0])), value]
				options.states.append(value)
			_:
				options["error"] = "unknown argument %s" % key
		i += 2
	return options


static func file_stem(state: Array, size: Vector2i) -> String:
	return "worldmap_%s_%s_%dx%d" % [state[0], state[1], size.x, size.y]


func frames(count: int) -> void:
	for i in count: await process_frame


func backup_saves() -> void:
	for path in SAVES:
		_saved[path] = FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else null


func restore_saves() -> void:
	for path in SAVES:
		if _saved.get(path) == null:
			if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		else:
			var file := FileAccess.open(path, FileAccess.WRITE)
			file.store_buffer(_saved[path])
			file.close()


func open_new_game() -> bool:
	for key in ["samwar_worldmap_battle_result", "samwar_worldmap_battle_context"]:
		if Engine.has_meta(key): Engine.remove_meta(key)
	var session := root.get_node_or_null("GameSession")
	if session == null or not bool(session.call("request_new_game", "player")): return false
	change_scene_to_file(WORLDMAP)
	await frames(3)
	_main = current_scene
	_host = _main.get_node_or_null("WorldMap3DHost") if _main != null else null
	var waited := 0
	while waited < 900 and _host != null and WorldMap3DSettings.use_3d() and (_host.adapter == null or _host.adapter.root3d == null or _host.adapter.root3d.cities.is_empty()):
		await process_frame
		waited += 1
	await frames(20)
	_nav = _main.get_node_or_null("TopNavCanvas/TopNav")
	_router = _nav.get("menu_router") if _nav != null else null
	return _main != null and _nav != null and _router != null and not _main.has_meta("placement_a_start_error")


func is_3d() -> bool:
	return _host != null and bool(_host.get("active")) and _host.adapter != null and _host.adapter.root3d != null


func marker(city_id: String) -> Node:
	return (_main.get("_city_markers_by_id") as Dictionary).get(city_id)


func select(city_id: String, focus := true) -> void:
	var node := marker(city_id)
	if node == null:
		_notes.append("no marker for %s" % city_id)
		return
	if focus and is_3d():
		var camera = _host.adapter.get_camera()
		var at: Vector2 = _host.adapter.root3d.marker_xz.get(city_id, Vector2.ZERO)
		camera.call("set_view", at, 0.55, 0.0, true)
		await frames(4)
	node.emit_signal("city_selected", node)
	await frames(4)


## Back to a known state: every window this tool opens is closed through the game's own close calls.
func reset() -> void:
	if bool(_main.call("_is_domestic_tech_tree_overlay_open_mvp")): _main.call("_close_domestic_tech_tree_overlay_mvp")
	_main.call("_close_manual_trade_order_panel")
	_main.call("_close_internal_trade_transfer_panel")
	var interior := _main.get_node_or_null("WorldMapCityInteriorController")
	if interior != null and bool(interior.call("is_open")): interior.call("close")
	_router.call("close_all")
	for option in _main.find_children("GovernorAssignOption", "OptionButton", true, false):
		(option as OptionButton).get_popup().hide()
	await frames(3)


func press_menu(menu_id: String) -> void:
	_nav.call("_on_menu_pressed", menu_id)
	await frames(6)


func make_state(state_id: String) -> void:
	await reset()
	match state_id:
		"01":
			if is_3d():
				var camera = _host.adapter.get_camera()
				var config: Dictionary = _host.adapter.root3d.get("config") if _host.adapter.root3d.get("config") is Dictionary else {}
				var start: Array = (config.get("camera", {}) as Dictionary).get("start_km", [-115.7, 15.3])
				camera.call("set_view", Vector2(float(start[0]), float(start[1])), 0.0, 0.0, true)
			await frames(6)
		"02": await select(OWN_CITY)
		"03": await select(ENEMY_CITY)
		"04": await select(EMPTY_CITY)
		"05":
			await select(OWN_CITY)
			var interior := _main.get_node_or_null("WorldMapCityInteriorController")
			var opened := interior != null and bool(interior.call("try_open", OWN_CITY))
			if not opened: _notes.append("city interior did not open: %s" % (str(interior.call("get_reject_reason")) if interior != null else "no controller"))
			await frames(30)
		"06":
			await select(OWN_CITY)
			await press_menu("military")
		"07":
			await select(ENEMY_CITY)
			await press_menu("diplomacy")
		"08":
			await select(ENEMY_CITY)
			await press_menu("intel")
		"09a":
			await select(OWN_CITY)
			await press_menu("trade")
			if _main.get("_manual_trade_order_panel") == null or not (_main.get("_manual_trade_order_panel") as Control).is_visible_in_tree(): _notes.append("the manual trade order window is not shown after 무역")
		"09b":
			await select(OWN_CITY)
			await press_menu("trade")
			_main.call("_close_manual_trade_order_panel")
			_main.call("_open_internal_trade_transfer_panel", OWN_CITY)
			await frames(6)
			if _main.get("_internal_trade_transfer_panel") == null or not (_main.get("_internal_trade_transfer_panel") as Control).is_visible_in_tree(): _notes.append("the transfer window is not shown")
		"10": await press_menu("techtree")
		"11": await press_menu("system")
		"12a", "12b":
			await select(OWN_CITY if state_id == "12a" else OWN_CITY_WITH_GOVERNOR)
			var option := _main.get_node_or_null("WorldMapUI/CityInfoPanel/MarginContainer/Content/GovernorCard/MarginContainer/Content/GovernorAssignOption") as OptionButton
			if option == null or not option.is_visible_in_tree():
				_notes.append("GovernorAssignOption is not shown")
			else:
				option.show_popup()
				await frames(6)
	await frames(6)


func state_record(state: Array, size: Vector2i) -> Dictionary:
	var record: Dictionary = Describe.describe(_main, Vector2(root.size))
	record["state"] = {"id": state[0], "label": state[1], "what": state[2]}
	record["resolution"] = [size.x, size.y]
	record["map_view"] = "3d" if is_3d() else "2d"
	record["selected_city"] = str(_main.get("selected_city_id"))
	record["open_menu"] = str(_router.get("open_menu"))
	record["primary_tab"] = str(_main.get("_unified_primary_tab"))
	record["secondary_tab"] = str(_main.get("_selected_diplomacy_spy_tab")) if str(_main.get("_unified_primary_tab")) == "diplomacy-spy" else str(_main.get("_selected_city_detail_tab"))
	var governor := _main.get_node_or_null("WorldMapUI/CityInfoPanel/MarginContainer/Content/GovernorCard/MarginContainer/Content/GovernorAssignOption") as OptionButton
	if governor != null and governor.is_visible_in_tree():
		var items := []
		for i in governor.item_count: items.append(governor.get_item_text(i))
		record["governor_option"] = {"selected": governor.get_item_text(governor.selected) if governor.selected >= 0 else "", "items": items, "popup_open": governor.get_popup().visible}
	record["notes"] = _notes.duplicate()
	return record


func shoot(stem: String, record: Dictionary) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(_out.path_join(stem + ".png"))
	var file := FileAccess.open(_out.path_join(stem + ".json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(record, "  "))
	file.close()


## Order sections 4 and 7: flag pictures and their .json (flag rects, overlapping pairs, name cover, what a click selects).
func capture_flags(size: Vector2i, summary: Array) -> void:
	if not is_3d():
		printerr("[WORLDMAP_CAPTURE] --flags needs the 3D map")
		return
	await reset()
	var root3d: Node = _host.adapter.root3d
	var camera = _host.adapter.get_camera()
	var known: Dictionary = root3d.get("marker_xz")
	for area in FLAG_AREAS:
		var cities: Array = (area[1] as Array).filter(func(c): return known.has(c))
		if int(area[2]) > 0 and not cities.is_empty(): cities = Flags.nearest(root3d, cities[0], int(area[2]))
		if cities.is_empty(): continue
		var centre := Flags.centre_of(root3d, cities)
		for zoom in FLAG_ZOOMS:
			var value: float = float(camera.get("zoom_min")) if float(zoom[1]) < 0.0 else float(zoom[1])
			camera.call("set_view", centre, value, 0.0, true)
			await frames(8)
			var record: Dictionary = Flags.describe(root3d, camera, Vector2(root.size))
			record["area"] = area[0]
			record["area_cities"] = cities
			record["zoom"] = {"label": zoom[0], "value": snappedf(float(camera.get("zoom")), 0.001), "zoom_min": snappedf(float(camera.get("zoom_min")), 0.001)}
			record["resolution"] = [size.x, size.y]
			var stem := "worldmap_flags_%s_%s_%dx%d" % [area[0], zoom[0], size.x, size.y]
			await shoot(stem, record)
			var in_area: Array = (record.overlapping_pairs as Array).filter(func(p): return cities.has(p.a) and cities.has(p.b))
			var wrong: Array = cities.filter(func(c): return (record.flags as Dictionary).has(c) and not bool(record.flags[c].clicks_own_city))
			summary.append({"file": stem, "flags_on_screen": record.flags_on_screen, "overlapping_pairs": (record.overlapping_pairs as Array).size(), "pairs_in_area": in_area.size(), "flags_not_selecting_own_city": wrong})
			print("[WORLDMAP_CAPTURE] %s | zoom %.3f | flags %d | overlapping pairs %d (in area %d) | area flags whose body centre selects another city %s" % [stem, float(camera.get("zoom")), record.flags_on_screen,
				(record.overlapping_pairs as Array).size(), in_area.size(), str(wrong)])


func now_open() -> Dictionary:
	var record: Dictionary = Describe.describe(_main, Vector2(root.size))
	return {"windows": (record.windows as Array).filter(func(w): return not w.side_panel).map(func(w): return w.name), "selected_city": str(_main.get("selected_city_id")), "open_menu": str(_router.get("open_menu")),
		"primary_tab": str(_main.get("_unified_primary_tab")), "detail_tab": str(_main.get("_selected_city_detail_tab")), "diplomacy_spy_tab": str(_main.get("_selected_diplomacy_spy_tab")),
		"window_rects": (record.windows as Array).map(func(w): return w.rect)}


func press_key(keycode: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.pressed = pressed
		Input.parse_input_event(event)
		await frames(2)
	await frames(6)


## A left click on a point of the map no HUD rect covers (searched on a coarse grid, from the lower left).
func click_empty_map() -> Array:
	var record: Dictionary = Describe.describe(_main, Vector2(root.size))
	var rects: Array = (record.windows as Array).map(func(w): return Rect2(w.rect[0], w.rect[1], w.rect[2], w.rect[3]).grow(12.0))
	for button in record.buttons: rects.append(Rect2(button.rect[0], button.rect[1], button.rect[2], button.rect[3]).grow(12.0))
	if (record.turn_button as Dictionary).has("rect"): rects.append(Rect2(record.turn_button.rect[0], record.turn_button.rect[1], record.turn_button.rect[2], record.turn_button.rect[3]).grow(40.0))
	var point := Vector2(-1, -1)
	for y in range(int(root.size.y) - 60, 100, -40):
		for x in range(420, int(root.size.x) - 100, 40):
			var candidate := Vector2(x, y)
			if not rects.any(func(r): return (r as Rect2).has_point(candidate)):
				point = candidate
				break
		if point.x >= 0.0: break
	if point.x < 0.0: return []
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = point
		event.global_position = point
		Input.parse_input_event(event)
		await frames(2)
	await frames(10)
	return [point.x, point.y]


## Order section 5: for each centre window - open it, press Esc, open it again, click an empty point of the map. What is
## open, the selected city and the tabs are written after every step. Recorded as the game behaves now.
func capture_transitions(size: Vector2i, summary: Array) -> void:
	var rows := []
	for state in STATES:
		if state[0] in ["01", "12a", "12b"]: continue
		var row := {"state": state[0], "label": state[1], "steps": []}
		await make_state(state[0])
		row.steps.append({"step": "open", "now": now_open()})
		if state[0] in ["02", "03", "04", "07", "08"]:
			_main.call("_on_unified_primary_tab_pressed", "trade")
			await frames(6)
			row.steps.append({"step": "primary tab 무역", "now": now_open()})
			_main.call("_on_unified_primary_tab_pressed", "city-detail")
			await frames(6)
			row.steps.append({"step": "primary tab 도시 상세 (back)", "now": now_open()})
		await press_key(KEY_ESCAPE)
		row.steps.append({"step": "Esc", "now": now_open()})
		await make_state(state[0])
		var point := await click_empty_map()
		row.steps.append({"step": "left click on empty map", "point": point, "now": now_open()})
		rows.append(row)
		print("[WORLDMAP_CAPTURE] transitions %s %s | %s" % [state[0], state[1], " -> ".join((row.steps as Array).map(func(s): return "%s: %s" % [s.step, str(s.now.windows)]))])
	var stem := "worldmap_transitions_%dx%d" % [size.x, size.y]
	var file := FileAccess.open(_out.path_join(stem + ".json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(rows, "  "))
	file.close()
	summary.append({"file": stem, "rows": rows.size()})
	await reset()


func run() -> void:
	var options := parse_args(OS.get_cmdline_user_args())
	if options.has("error"):
		printerr("[WORLDMAP_CAPTURE] ", options.error)
		quit(1)
		return
	if DisplayServer.get_name() == "headless":
		printerr("[WORLDMAP_CAPTURE] needs a window (no renderer in a headless run)")
		quit(2)
		return
	if not str(options.out).is_empty(): _out = str(options.out)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out) if _out.begins_with("user://") else _out)
	backup_saves()
	WorldMap3DSettings.path = SETTINGS_3D
	if FileAccess.file_exists(SETTINGS_3D): DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_3D))
	var summary := []
	for size in options.sizes:
		DisplayServer.window_set_size(size)
		root.size = size
		await frames(3)
		if not await open_new_game():
			printerr("[WORLDMAP_CAPTURE] the new game did not start at %s" % str(size))
			restore_saves()
			quit(1)
			return
		if bool(options.flags):
			await capture_flags(size, summary)
			continue
		if bool(options.transitions):
			await capture_transitions(size, summary)
			continue
		for state in STATES:
			if not (options.states as Array).is_empty() and not (options.states as Array).has(state[0]): continue
			_notes.clear()
			await make_state(state[0])
			var record := state_record(state, size)
			var stem := file_stem(state, size)
			await shoot(stem, record)
			summary.append({"file": stem, "windows": (record.windows as Array).filter(func(w): return not w.side_panel).map(func(w): return w.name), "buttons": (record.buttons as Array).size(),
				"numbers": (record.numbers as Array).size(), "duplicates": (record.duplicates as Array).size(), "turn_overlaps": (record.turn_button as Dictionary).get("overlaps", []), "notes": record.notes})
			print("[WORLDMAP_CAPTURE] %s | windows %s | buttons %d | numbers %d | duplicates %d | turn overlaps %s | notes %s" % [stem, str(summary[-1].windows), summary[-1].buttons, summary[-1].numbers,
				summary[-1].duplicates, str(summary[-1].turn_overlaps), str(record.notes)])
		await reset()
	var file := FileAccess.open(_out.path_join("worldmap_capture_summary.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(summary, "  "))
	file.close()
	restore_saves()
	print("[WORLDMAP_CAPTURE] done: %d captures in %s" % [summary.size(), _out])
	quit(0)
