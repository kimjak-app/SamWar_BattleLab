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
	var options := {"out": "", "sizes": RESOLUTIONS.duplicate(), "states": []}
	var i := 0
	while i < args.size():
		var key := args[i]
		var value := args[i + 1] if i + 1 < args.size() else ""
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
