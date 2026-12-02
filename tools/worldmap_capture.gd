extends SceneTree
## Queue 52: world map state captures. Opens the real WorldMap.tscn in a new game (placement A, the player owns 한성),
## puts it into each representative state from outside (the same calls the HUD's own buttons and markers make), and
## saves a picture and a .json (tools/worldmap_capture_describe.gd) for each, at 1920x1080, 1600x900 and 1280x720.
## No game file is changed. The user's two save slots are copied before the run and put back after it.
##
##   godot --path . --script res://tools/worldmap_capture.gd -- [--out <folder>] [--size 1920x1080] [--state 02]
##         [--flags | --transitions | --cases | --tabs | --interior]   (one extra mode instead of the states: order sections 4-7)
##
## Needs a window (a headless run has no renderer): exit code 2 without one.
const Describe := preload("res://tools/worldmap_capture_describe.gd")
const Flags := preload("res://tools/worldmap_capture_flags.gd")
const WORLDMAP := "res://WorldMap.tscn"
const SAVES := ["user://worldmap_left_panel_state.json", "user://worldmap_manual_save.json"]
const SETTINGS_3D := "user://worldmap_capture_3d.cfg"
const RESOLUTIONS := [Vector2i(1920, 1080), Vector2i(1600, 900), Vector2i(1280, 720)]
const OWN_CITY := "hanseong"
const OWN_CITY_WITH_GOVERNOR := "hanseong"   # queue 55: 개성 is 고려's; 한성 (이순신) is the player city with a governor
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
	var options := {"out": "", "sizes": RESOLUTIONS.duplicate(), "states": [], "flags": false, "transitions": false, "cases": false, "tabs": false, "interior": false, "stretch": false}
	var i := 0
	while i < args.size():
		var key := args[i]
		var value := args[i + 1] if i + 1 < args.size() else ""
		if key in ["--flags", "--transitions", "--cases", "--tabs", "--interior", "--stretch"]:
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


static func file_stem(state: Array, size: Vector2i, stretch := false) -> String:
	return "worldmap_%s_%s_%dx%d%s" % [state[0], state[1], size.x, size.y, "_stretch" if stretch else ""]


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
	var record: Dictionary = Describe.describe(_main, root.get_visible_rect().size)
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


func storage_of(city_id: String) -> Dictionary:
	var storage: Dictionary = _main.call("_get_city_storage", city_id, _main.call("_get_city_hud_entry", city_id))
	var out := {}
	for resource_id in ["gold", "rice", "barley", "seafood", "wood", "iron", "horses", "silk", "salt"]:
		out[resource_id] = int(_main.call("_get_city_storage_amount", storage, resource_id))
	return out


func label_text(variable: String) -> String:
	var label = _main.get(variable)
	return (label as Label).text if label is Label and is_instance_valid(label) else ""


func set_trade_row(resource_id: String, action_index: int, amount: float) -> Dictionary:
	var option := (_main.get("_manual_trade_action_options") as Dictionary).get(resource_id) as OptionButton
	var spin := (_main.get("_manual_trade_amount_spinboxes") as Dictionary).get(resource_id) as SpinBox
	if option == null or spin == null: return {"error": "no row for %s" % resource_id}
	option.select(action_index)
	option.item_selected.emit(action_index)
	spin.value = amount
	await frames(3)
	return {"resource": resource_id, "action": option.get_item_text(option.selected), "asked": amount, "value_now": spin.value, "max": spin.max_value}


## Order section 7 (채비서 168) and the end of section 5: what the trade order window and the transfer window do now in
## the cases asked. Run in a new game that is thrown away; the user's save slots are put back by run(). Every step is
## made through the windows' own widgets and buttons; what happened is read back from the game (stored order, city
## storage, the windows' own status texts).
func capture_cases(size: Vector2i, summary: Array) -> void:
	var cases := []
	var controller = _main.call("_ensure_trade_controller")
	# T1: two import rows, each within the city's gold, their sum above it
	await make_state("09a")
	var gold: int = storage_of(OWN_CITY).gold
	var efficiency: float = float(_main.call("_get_trade_efficiency_for_cities", OWN_CITY, str(_main.call("_get_selected_manual_trade_target_city_id"))))
	var picked := {}
	for resource_id in ["silk", "salt"]:
		var best := 0
		for amount in range(1, 1000):
			if int(_main.call("_calculate_trade_import_cost", resource_id, amount, efficiency)) <= gold: best = amount
			else: break
		picked[resource_id] = best
	var t1 := {"case": "T1 타국무역: 두 줄이 각각은 금전 안, 합계는 금전 초과", "city_gold": gold, "efficiency": efficiency, "steps": []}
	var rows := []
	for resource_id in picked: rows.append(await set_trade_row(resource_id, 1, float(picked[resource_id])))
	var costs := {}
	for resource_id in picked: costs[resource_id] = int(_main.call("_calculate_trade_import_cost", resource_id, int(picked[resource_id]), efficiency))
	t1.steps.append({"step": "편집", "rows": rows, "cost_each": costs, "cost_sum": costs.values().reduce(func(a, b): return a + b, 0), "preview_text": label_text("_manual_trade_preview_label"), "status_text": label_text("_manual_trade_status_label"),
		"confirm_enabled": not (_main.find_child("ManualTradeConfirmButton", true, false) as Button).disabled})
	await shoot("worldmap_case_T1_편집_%dx%d" % [size.x, size.y], Describe.describe(_main, Vector2(root.size)))
	var before := storage_of(OWN_CITY)
	(_main.find_child("ManualTradeConfirmButton", true, false) as Button).pressed.emit()
	await frames(6)
	var order: Dictionary = controller.call("get_manual_trade_order", OWN_CITY)
	t1.steps.append({"step": "명령 저장", "window_open_after": (_main.get("_manual_trade_order_panel") as Control).is_visible_in_tree(), "order_stored": not order.is_empty(), "stored_orders": order.get("orders", []), "stored_preview": order.get("preview", {}),
		"status_text": label_text("_manual_trade_status_label"), "storage_changed": storage_of(OWN_CITY) != before})
	var validation: Dictionary = controller.call("validate_external_manual_trade_execution", order) if not order.is_empty() else {}
	var execute := _main.get("_manual_trade_execution_button") as Button
	t1.steps.append({"step": "실행 전 검증(게임의 validate_external_manual_trade_execution)", "result": validation, "execute_button_shown": execute != null and execute.is_visible_in_tree(), "execute_button_enabled": execute != null and not execute.disabled})
	await shoot("worldmap_case_T1_저장뒤_%dx%d" % [size.x, size.y], Describe.describe(_main, Vector2(root.size)))
	if execute != null: execute.pressed.emit()
	await frames(8)
	var after := storage_of(OWN_CITY)
	var changed := {}
	for key in before:
		if before[key] != after[key]: changed[key] = [before[key], after[key]]
	t1.steps.append({"step": "수동 무역 실행", "storage_change": changed, "order_left": controller.call("get_manual_trade_order", OWN_CITY)})
	cases.append(t1)
	# T2: edit, then cancel
	await make_state("09a")
	var order_before: Dictionary = controller.call("get_manual_trade_order", OWN_CITY)
	var storage_before := storage_of(OWN_CITY)
	var edited: Dictionary = await set_trade_row("rice", 2, 50.0)
	(_main.find_child("ManualTradeCancelButton", true, false) as Button).pressed.emit()
	await frames(6)
	cases.append({"case": "T2 타국무역: 값을 바꾼 뒤 취소", "edited": edited, "window_open_after": (_main.get("_manual_trade_order_panel") as Control).is_visible_in_tree(),
		"order_same": controller.call("get_manual_trade_order", OWN_CITY) == order_before, "storage_same": storage_of(OWN_CITY) == storage_before})
	# T3: the amount field asked above its limit, and what a target change does to typed amounts
	await make_state("09a")
	var over: Dictionary = await set_trade_row("rice", 1, 5000.0)
	var target := _main.find_child("ManualTradeTargetOption", true, false) as OptionButton
	var target_change := {}
	if target != null and target.item_count > 1:
		var other := (target.selected + 1) % target.item_count
		target.select(other)
		target.item_selected.emit(other)
		await frames(4)
		target_change = {"target_now": target.get_item_text(other), "rice_amount_after": ((_main.get("_manual_trade_amount_spinboxes") as Dictionary).rice as SpinBox).value,
			"rice_action_after": ((_main.get("_manual_trade_action_options") as Dictionary).rice as OptionButton).get_item_text(((_main.get("_manual_trade_action_options") as Dictionary).rice as OptionButton).selected), "preview_text": label_text("_manual_trade_preview_label")}
	cases.append({"case": "T3 타국무역: 상한보다 큰 수 입력, 교역 상대를 바꿨을 때", "asked_5000": over, "after_target_change": target_change})
	# I1: transfer window - a resource with no stock, the limit, and a confirm with nothing entered
	await make_state("09b")
	var spins: Dictionary = _main.get("_internal_trade_amount_spinboxes")
	var stock := storage_of(OWN_CITY)
	var zero_rows := []
	for resource_id in spins:
		if int(stock.get(resource_id, 0)) == 0:
			var spin := spins[resource_id] as SpinBox
			spin.value = 5.0
			zero_rows.append({"resource": resource_id, "max": spin.max_value, "value_after_asking_5": spin.value, "editable": spin.editable})
	var confirm := _main.find_child("InternalTradeConfirmButton", true, false) as Button
	var i1 := {"case": "I1 자국 이송: 재고 0인 품목, 아무것도 넣지 않고 확인", "stock": stock, "zero_stock_rows": zero_rows, "confirm_enabled_with_nothing": not confirm.disabled}
	confirm.pressed.emit()
	await frames(6)
	i1["after_confirm_with_nothing"] = {"window_open": (_main.get("_internal_trade_transfer_panel") as Control).is_visible_in_tree(), "status_text": label_text("_internal_trade_status_label"), "storage_same": storage_of(OWN_CITY) == stock}
	cases.append(i1)
	# I2: the limit of a field, a cancel, then a confirm - is the transfer applied at once?
	await make_state("09b")
	spins = _main.get("_internal_trade_amount_spinboxes")
	var gold_spin := spins.gold as SpinBox
	gold_spin.value = 99999.0
	await frames(3)
	var limit := {"asked": 99999, "value_now": gold_spin.value, "max": gold_spin.max_value, "city_gold": stock.gold, "limit_is_stock": int(gold_spin.max_value) == int(stock.gold)}
	(_main.find_child("InternalTradeCancelButton", true, false) as Button).pressed.emit()
	await frames(6)
	var after_cancel := {"window_open": (_main.get("_internal_trade_transfer_panel") as Control).is_visible_in_tree(), "storage_same": storage_of(OWN_CITY) == stock}
	await make_state("09b")
	spins = _main.get("_internal_trade_amount_spinboxes")
	(spins.gold as SpinBox).value = 100.0
	await frames(3)
	var target_city := str(_main.call("_get_selected_internal_trade_target_city_id"))
	var target_before := storage_of(target_city)
	await shoot("worldmap_case_I2_이송입력_%dx%d" % [size.x, size.y], Describe.describe(_main, Vector2(root.size)))
	(_main.find_child("InternalTradeConfirmButton", true, false) as Button).pressed.emit()
	await frames(8)
	cases.append({"case": "I2 자국 이송: 상한, 취소, 확인하면 바로 이송되는지", "limit": limit, "after_cancel": after_cancel, "sent_gold": 100, "target_city": target_city,
		"after_confirm": {"window_open": (_main.get("_internal_trade_transfer_panel") as Control).is_visible_in_tree(), "source_gold": [stock.gold, storage_of(OWN_CITY).gold], "target_gold": [target_before.gold, storage_of(target_city).gold],
			"status_text": label_text("_internal_trade_status_label")}})
	var stem := "worldmap_cases_%dx%d" % [size.x, size.y]
	var file := FileAccess.open(_out.path_join(stem + ".json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(cases, "  "))
	file.close()
	summary.append({"file": stem, "cases": cases.size()})
	for entry in cases: print("[WORLDMAP_CAPTURE] case %s" % JSON.stringify(entry).left(1500))
	await reset()


## Order section 6: every tab-like button shown with an own city selected is pressed once (its own pressed signal), and
## the screen is captured again: does the pressed tab look selected afterwards (toggle state, modulate, style)?
func capture_tabs(size: Vector2i, summary: Array) -> void:
	await make_state("02")
	var first: Dictionary = Describe.describe(_main, Vector2(root.size))
	var tabs: Array = (first.buttons as Array).filter(func(b): return b.role == Describe.ROLE_TAB and not b.has("option_selected"))
	var rows := []
	var index := 0
	for tab in tabs:
		await make_state("02")
		var node := _main.get_node_or_null(str(tab.path)) as BaseButton
		if node == null or not node.is_visible_in_tree(): continue
		var before: Dictionary = Describe.describe(_main, Vector2(root.size))
		if node.toggle_mode: node.button_pressed = true
		node.pressed.emit()
		await frames(8)
		var after: Dictionary = Describe.describe(_main, Vector2(root.size))
		index += 1
		var look := func(record: Dictionary) -> Dictionary:
			for button in record.buttons:
				if button.path == tab.path: return {"shown": true, "style": button.style, "modulate": button.modulate, "selected_now": button.selected_now, "enabled": button.enabled}
			return {"shown": false}
		var siblings := []
		for button in after.buttons:
			if str(button.path).get_base_dir() == str(tab.path).get_base_dir() and button.path != tab.path: siblings.append({"text": button.text, "style": button.style, "modulate": button.modulate, "selected_now": button.selected_now})
		var was: Dictionary = look.call(before)
		var now: Dictionary = look.call(after)
		var stem := "worldmap_tab_%02d_%s_%dx%d" % [index, str(tab.text).replace("·", "").replace(" ", "").replace("/", "").left(12), size.x, size.y]
		after["pressed_tab"] = {"text": tab.text, "path": tab.path, "before": was, "after": now, "siblings_after": siblings, "keeps_selection_toggle": tab.keeps_selection,
			"looks_different_after": was != now, "differs_from_siblings": siblings.any(func(s): return s.style != now.get("style") or s.modulate != now.get("modulate"))}
		await shoot(stem, after)
		rows.append({"file": stem, "text": tab.text, "toggle": tab.keeps_selection, "before": was, "after": now, "differs_from_siblings": after.pressed_tab.differs_from_siblings})
		print("[WORLDMAP_CAPTURE] tab %s | toggle %s | before %s | after %s | differs from siblings %s" % [tab.text, str(tab.keeps_selection), JSON.stringify(was), JSON.stringify(now), str(after.pressed_tab.differs_from_siblings)])
	summary.append({"file": "worldmap_tabs_%dx%d" % [size.x, size.y], "tabs": rows})
	var file := FileAccess.open(_out.path_join("worldmap_tabs_%dx%d.json" % [size.x, size.y]), FileAccess.WRITE)
	file.store_string(JSON.stringify(rows, "  "))
	file.close()
	await reset()


## Queue 53 (C, order section 5): the city interior window at this resolution - the open city, is_folded(), the dock
## rule's rect, the window's real rect and the centre windows' rects (one coordinate frame: viewport pixels), first
## with the city detail window shown, then with only that window closed (the city stays selected).
func capture_interior(size: Vector2i, summary: Array) -> void:
	await make_state("05")
	var interior := _main.get_node_or_null("WorldMapCityInteriorController")
	var rows := []
	for step in ["성 내부 열림 + 도시 상세 창", "도시 상세 창만 닫음"]:
		if step != "성 내부 열림 + 도시 상세 창":
			_router.call("close_all")
			await frames(8)
		var window := interior.call("get_window_panel") as Control
		var dock: Dictionary = interior.call("compute_dock")
		var centre := []
		for other in interior.call("get_menu_windows"):
			centre.append({"name": str((other as Control).name), "rect": Describe.rect_list((other as Control).get_global_rect())})
		var window_rect := window.get_global_rect() if window != null else Rect2()
		var left := _main.get_node_or_null("WorldMapUI/LeftWorldStatusPanel") as Control
		var right := _main.get_node_or_null("WorldMapUI/CityInfoPanel") as Control
		var row := {"step": step, "open_city": str(interior.call("get_open_city_id")), "is_open": bool(interior.call("is_open")), "is_folded": bool(interior.call("is_folded")),
			"dock_position": [dock.position.x, dock.position.y], "dock_width": dock.width, "window_rect": Describe.rect_list(window_rect),
			"window_shown_on_screen": window != null and window.is_visible_in_tree() and not bool(interior.call("is_folded")),
			"centre_windows": centre, "overlaps_centre_window": centre.any(func(c): return window_rect.intersects(Rect2(c.rect[0], c.rect[1], c.rect[2], c.rect[3]))),
			"left_panel_rect": Describe.rect_list(left.get_global_rect()) if left != null else [], "right_panel_rect": Describe.rect_list(right.get_global_rect()) if right != null else [],
			"view_button_text": str((interior.call("get_view_button") as Button).text) if interior.call("get_view_button") != null else "", "selected_city": str(_main.get("selected_city_id"))}
		rows.append(row)
		await shoot("worldmap_interior_%s_%dx%d" % ["1_상세창있음" if rows.size() == 1 else "2_상세창닫음", size.x, size.y], row)
		print("[WORLDMAP_CAPTURE] interior %dx%d | %s | open %s | folded %s | window %s | dock width %.0f | centre %s | overlaps %s" % [size.x, size.y, step, row.open_city, str(row.is_folded), str(row.window_rect), float(row.dock_width),
			str(centre.map(func(c): return [c.name, c.rect])), str(row.overlaps_centre_window)])
	summary.append({"file": "worldmap_interior_%dx%d" % [size.x, size.y], "rows": rows})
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
		if bool(options.stretch):
			# Queue 53 (D): an EXPERIMENT in this tool run only - what the screen would look like with the project's
			# stretch setting (canvas_items, base 1920x1080, keep aspect). The project file is not changed.
			root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
			root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
			root.content_scale_size = Vector2i(1920, 1080)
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
		if bool(options.cases):
			await capture_cases(size, summary)
			continue
		if bool(options.tabs):
			await capture_tabs(size, summary)
			continue
		if bool(options.interior):
			await capture_interior(size, summary)
			continue
		for state in STATES:
			if not (options.states as Array).is_empty() and not (options.states as Array).has(state[0]): continue
			_notes.clear()
			await make_state(state[0])
			var record := state_record(state, size)
			var stem := file_stem(state, size, bool(options.stretch))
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
