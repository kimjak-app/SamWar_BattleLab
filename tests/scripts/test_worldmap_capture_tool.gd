extends SceneTree
# Queue 52: the world map capture tool (tools/worldmap_capture.gd) and its screen description
# (tools/worldmap_capture_describe.gd). Headless: no picture is taken here; the description is read from the real
# WorldMap.tscn in a new game (placement A, the player owns 한성), and from a small tree built here.
#  1. arguments: the three resolutions and all states by default; --size / --state / --out; bad values are rejected
#  2. the 14 states (01..12b) have distinct ids and file names
#  3. a tree built here: a number shown by two labels is one duplicate; a hidden label and a one-digit number are not;
#     button roles (close / cancel / tab / main), enabled flag, toggle state
#  4. the real world map after a new game: the side panels, the turn button's rect inside the screen, buttons and
#     numbers found; every number entry names its node path and owning script; the national gold row is shown
#  5. the tool loads no game script or data file by path (it only calls into the running scene)
const Capture = preload("res://tools/worldmap_capture.gd")
const Describe = preload("res://tools/worldmap_capture_describe.gd")
const SAVES := ["user://worldmap_left_panel_state.json", "user://worldmap_manual_save.json"]
var _checks := 0
var _failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _expect(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(label)
		printerr("[WORLDMAP_CAPTURE_TOOL] FAIL: ", label)

func _run() -> void:
	# 1
	var defaults: Dictionary = Capture.parse_args(PackedStringArray())
	_expect(not defaults.has("error") and defaults.sizes == [Vector2i(1920, 1080), Vector2i(1600, 900), Vector2i(1280, 720)] and (defaults.states as Array).is_empty() and str(defaults.out).is_empty(), "1. no arguments: three resolutions, every state")
	var some: Dictionary = Capture.parse_args(PackedStringArray(["--size", "1280x720", "--state", "02", "--state", "09b", "--out", "C:/x"]))
	_expect(not some.has("error") and some.sizes == [Vector2i(1280, 720)] and some.states == ["02", "09b"] and some.out == "C:/x", "1. --size / --state / --out")
	for bad in [["--size", "wide"], ["--state", "99"], ["--zoom", "1"]]:
		_expect(Capture.parse_args(PackedStringArray(bad)).has("error"), "1. bad argument rejected: %s" % " ".join(bad))
	# 2
	var ids := {}
	var stems := {}
	for state in Capture.STATES:
		ids[state[0]] = true
		stems[Capture.file_stem(state, Vector2i(1920, 1080))] = true
	_expect(Capture.STATES.size() == 14 and ids.size() == 14 and stems.size() == 14 and Capture.file_stem(Capture.STATES[1], Vector2i(1600, 900)) == "worldmap_02_아군성선택_1600x900", "2. 14 states, distinct names (%s)" % Capture.file_stem(Capture.STATES[1], Vector2i(1600, 900)))
	# 3
	var tree_root := Control.new()
	tree_root.size = Vector2(800, 600)
	root.add_child(tree_root)
	var specs := [["A", "금전 950 / 9999", true], ["B", "보유 950", true], ["C", "병력 950", false], ["D", "별 3", true]]
	for spec in specs:
		var label := Label.new()
		label.name = spec[0]
		label.text = spec[1]
		label.visible = spec[2]
		label.position = Vector2(10, 10 + 30 * tree_root.get_child_count())
		label.size = Vector2(200, 24)
		tree_root.add_child(label)
	var texts := [["CloseButton", "닫기", false, false], ["Cancel", "취소", false, false], ["TabOne", "자원", true, false], ["Go", "명령 저장", false, true]]
	for spec in texts:
		var button := Button.new()
		button.name = spec[0]
		button.text = spec[1]
		button.toggle_mode = spec[2]
		button.button_pressed = spec[2]
		button.disabled = spec[3]
		button.position = Vector2(300, 10 + 40 * tree_root.get_child_count())
		button.size = Vector2(120, 30)
		tree_root.add_child(button)
	await process_frame
	var small: Dictionary = Describe.describe(tree_root, Vector2(800, 600))
	var dup: Array = small.duplicates
	_expect(dup.size() == 1 and str(dup[0].number) == "950" and int(dup[0].count) == 2 and (dup[0].paths as Array).has("A") and (dup[0].paths as Array).has("B"), "3. 950 on two shown labels is the one duplicate (%s)" % str(dup))
	_expect((small.numbers as Array).size() == 3 and not (small.numbers as Array).any(func(n): return n.path == "C"), "3. the hidden label is not listed (%d numbers)" % (small.numbers as Array).size())
	var roles := {}
	for button in small.buttons: roles[button.text] = button
	_expect(roles.size() == 4 and roles["닫기"].role == Describe.ROLE_CLOSE and roles["취소"].role == Describe.ROLE_CANCEL and roles["자원"].role == Describe.ROLE_TAB and roles["명령 저장"].role == Describe.ROLE_MAIN,
		"3. roles: close, cancel, tab, main (%s)" % str(roles.keys()))
	_expect(roles["자원"].keeps_selection == true and roles["자원"].selected_now == true and roles["명령 저장"].enabled == false and roles["닫기"].enabled == true, "3. toggle state and enabled flag")
	tree_root.free()
	# 4
	var saved := {}
	for path in SAVES: saved[path] = FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else null
	root.size = Vector2i(1920, 1080)
	var session := root.get_node_or_null("GameSession")
	_expect(session != null and bool(session.call("request_new_game", "player")), "4. new game requested")
	change_scene_to_file(Capture.WORLDMAP)
	for i in 12: await process_frame
	var main := current_scene
	_expect(main != null and not main.has_meta("placement_a_start_error") and str(main.get("selected_city_id")) == "hanseong", "4. the world map opened in a new game, 한성 selected")
	var record: Dictionary = Describe.describe(main, Vector2(1920, 1080))
	var names: Array = (record.windows as Array).map(func(w): return w.name)
	_expect(names.has("CityInfoPanel") and names.has("LeftWorldStatusPanel"), "4. the two side panels are listed (%s)" % str(names))
	var turn: Dictionary = record.turn_button
	_expect(turn.has("rect") and Rect2(0, 0, 1920, 1080).encloses(Rect2(turn.rect[0], turn.rect[1], turn.rect[2], turn.rect[3])) and float(turn.rect[0]) > 960.0 and float(turn.rect[1]) > 540.0,
		"4. the turn button's rect is in the lower right of the screen (%s)" % str(turn.get("rect")))
	_expect((record.buttons as Array).size() >= 8 and (record.buttons as Array).all(func(b): return b.has("role") and b.has("style") and b.has("rect") and b.has("enabled")), "4. buttons with role, style, rect (%d)" % (record.buttons as Array).size())
	_expect((record.numbers as Array).size() >= 5 and (record.numbers as Array).all(func(n): return not str(n.path).is_empty() and not str(n.source_script).is_empty()), "4. numbers with node path and owning script (%d)" % (record.numbers as Array).size())
	var gold_rows: Array = (record.numbers as Array).filter(func(n): return str(n.path).contains("LeftWorldStatusPanel") and str(n.text).ends_with("/ 9999"))
	_expect(gold_rows.size() == 1 and str(gold_rows[0].text).split(" / ")[0].is_valid_int(), "4. the national gold row (value / 9999) of the left panel is among the shown numbers (%s)" % str(gold_rows.map(func(n): return n.text)))
	for path in SAVES:
		if saved[path] == null:
			if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		else:
			var file := FileAccess.open(path, FileAccess.WRITE)
			file.store_buffer(saved[path])
			file.close()
	# 5
	for path in ["res://tools/worldmap_capture.gd", "res://tools/worldmap_capture_describe.gd"]:
		var code := FileAccess.get_file_as_string(path)
		_expect(not code.contains("res://scripts/") and not code.contains("res://data"), "5. %s loads no game script or data by path" % path.get_file())
	print("[WORLDMAP_CAPTURE_TOOL] checks=%d failures=%s" % [_checks, str(_failures)])
	quit(0 if _failures.is_empty() else 1)
