extends SceneTree

# Queue 49 [PC20_BOARD]: the PC 20x20 board (stage 1 - board, cells, castle place; no siege rule).
# The real scenario shell's default battle, first on the default board, then on pc20 (the board profile's override).
#  6. default18x10 (the profile's choice on a headless run): play area, builder play cells, engine grid, projection
#     grid, blocked cells, unit start cells, terrain node count, the lab's child count, every plain shader value of the
#     ground and the water material and 81 projected screen points equal main 6206562 (fixture written by
#     tools/make_battle3d_default_board_baseline.gd); river cells can still be entered there (queue 44c's finding)
#  1. pc20: play area, builder play cells, engine grid and projection grid are all (20, 20), read from the one profile;
#     the play centre is (30, 30) and the outer painting's origin (-60, -60), computed (default: (27, 15), (-63, -75))
#  2. the four corner cells and a middle cell: the screen point projects to the cell, the engine holds it in bounds,
#     the lab accepts it; a free corner shows as a reachable mark and a click moves the unit onto it
#  3. terrain data: castle columns 3-5 rows 3-5 = 7 walls, gate (5,4), keep (4,4); fords (9,0) (8,16) (9,16); the ring
#     around the castle is open except the forest the order keeps north of it ((4,2) (5,2)); wall / gate / keep blocked
#  4. shortest paths from the ally start (16,19) to the east gate front (6,4), the south ring (4,6) and the north ring
#     (2,3): printed next to the 시안's 25 / 25 / 34 (information, not a pass condition)
#  5. the enemy starts north-west behind the castle and moves when its turn comes (no "no path" wait)
#  8. occlusion: a unit on (3,2), selected -> the castle marker's alpha is 0.35; another unit selected -> 1.0
# 10. pc20 blocks river and mountain: a unit beside the river has no river cell in its range, the bridge cells (8,5)
#     (9,5) and the three fords are open, a mountain cell is blocked

const Profile := preload("res://scripts/battle3d/battle3d_board_profile.gd")
const Capture := preload("res://tests/scripts/support/battle3d_default_board_capture.gd")
const SHELL_SCENE := "res://scenes/battle3d/Battle3D_ScenarioShell.tscn"
const BASELINE := "res://tests/fixtures/battle3d_pc20/default_board_baseline.json"
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const CASTLE_WALLS := [Vector2i(3, 3), Vector2i(4, 3), Vector2i(5, 3), Vector2i(3, 4), Vector2i(3, 5), Vector2i(4, 5), Vector2i(5, 5)]
const GATE := Vector2i(5, 4)
const KEEP := Vector2i(4, 4)
const FORDS := [Vector2i(9, 0), Vector2i(8, 16), Vector2i(9, 16)]
const BRIDGE := [Vector2i(8, 5), Vector2i(9, 5)]
const KEPT_FOREST := [Vector2i(4, 2), Vector2i(5, 2)]
const ALLY_START := Vector2i(16, 19)
const PATH_GOALS := {"east gate front (6,4)": [Vector2i(6, 4), 25], "south ring (4,6)": [Vector2i(4, 6), 25], "north ring (2,3)": [Vector2i(2, 3), 34]}

# Queue 49b: where the engine's route crosses the river (measured; the east gate front is a 25-cell tie between the
# row 5 bridge and the row 16 ford - the engine's search picks one, always the same).
const SOUTH_FORD := [Vector2i(9, 16), Vector2i(8, 16)]
const PATH_CROSSINGS := {"east gate front (6,4)": SOUTH_FORD, "south ring (4,6)": SOUTH_FORD, "north ring (2,3)": SOUTH_FORD}

var _checks := 0
var _failures: Array[String] = []
var _shell: Node
var _lab: Node
var _engine: Node


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	# Queue 49b: CI runs this test twice, the second time with EASTWAR_BATTLE_BOARD=pc20. A headless run with no request
	# is on the default board; with the variable set it is on that board. The default-board part asks for its board.
	var asked := OS.get_environment(Profile.ENV_KEY)
	_expect(Profile.current_id() == (asked if Profile.PROFILES.has(asked) else Profile.DEFAULT), "a headless run is on the board the environment asks for, the default board with no request (%s, asked '%s')" % [Profile.current_id(), asked])
	Profile.override = Profile.DEFAULT
	await _open()
	_check_default_board()
	await _close()
	Profile.override = Profile.PC20
	await _open()
	_check_one_source()
	await _check_corners()
	_check_terrain()
	_check_paths()
	await _check_river_and_mountain()
	await _check_occlusion()
	await _check_enemy_moves()
	await _close()
	Profile.override = ""
	print("[PC20_BOARD] checks=%d failures=%s" % [_checks, str(_failures)])
	quit(0 if _failures.is_empty() else 1)


# ---------------------------------------------------------------- 6
func _check_default_board() -> void:
	var want: Variant = JSON.parse_string(FileAccess.get_file_as_string(BASELINE))
	_expect(want is Dictionary and str((want as Dictionary).get("base_commit", "")).begins_with("6206562"), "6. the default-board baseline is main 6206562's")
	if not want is Dictionary:
		return
	var now: Dictionary = JSON.parse_string(JSON.stringify(Capture.capture(_lab)))
	# Queue 50: the lab has one more child than on 6206562 on every board - path_view, the hovered route's holder.
	_expect(_lab.get("path_view") is Node3D and (_lab.get("path_view") as Node3D).get_parent() == _lab and (_lab.get("path_view") as Node3D).get_child_count() == 0, "6. the one new lab child since 6206562 is the empty path_view (queue 50)")
	now["lab_children"] = int(now.get("lab_children", 0)) - 1
	(want as Dictionary)["lab_children"] = int((want as Dictionary).get("lab_children", 0))
	for key in ["play_size", "builder_play_cells", "engine_grid", "projection_grid", "blocked_cells", "unit_cells", "terrain_nodes", "lab_children", "viewport", "projected_cells"]:
		_expect(JSON.stringify(now.get(key), "", true) == JSON.stringify(want.get(key), "", true), "6. default board: %s as on 6206562 (%s)" % [key, JSON.stringify(now.get(key)).left(120)])
	var differ: Array = []
	for key in (want.shader_values as Dictionary):
		if str(now.shader_values.get(key, "")) != str(want.shader_values[key]):
			differ.append("%s %s -> %s" % [key, want.shader_values[key], now.shader_values.get(key)])
	_expect(differ.is_empty() and (now.shader_values as Dictionary).size() == (want.shader_values as Dictionary).size(), "6. default board: the %d shader values of ground + water as on 6206562 %s" % [(want.shader_values as Dictionary).size(), str(differ.slice(0, 3))])
	var grid = _engine.get("battle_grid_controller")
	var river: Array = _cells_of(["river"])
	_expect(_lab.get("castle_marker") == null and not river.is_empty() and river.all(func(c): return not grid.is_blocked(c)) and is_equal_approx(float(_lab.get("zoom_max")), 42.0),
		"6. default board: no castle marker, zoom-out limit 42, the %d river cells are not blocked (as in queue 44c)" % river.size())


# ---------------------------------------------------------------- 1
func _check_one_source() -> void:
	var grid = _engine.get("battle_grid_controller")
	var projection = _lab.get("projection")
	var field: Node = Capture._find_field(_lab)
	var board = _lab.get("board")
	var all20: bool = Profile.play_cells() == Vector2i(20, 20) and board.PLAY_SIZE == Vector2i(20, 20) and field.play_cells == Vector2i(20, 20) \
		and Vector2i(grid.grid_width, grid.grid_height) == Vector2i(20, 20) and Vector2i(projection.grid_width, projection.grid_height) == Vector2i(20, 20)
	_expect(all20, "1. pc20: profile, heightfield, builder play cells, engine grid and projection grid are all (20, 20) - %s %s %s %s" % [str(board.PLAY_SIZE), str(field.play_cells), str(Vector2i(grid.grid_width, grid.grid_height)), str(Vector2i(projection.grid_width, projection.grid_height))])
	var rect: Vector4 = field.call("_get_play_rect_world")
	_expect(rect == Vector4(0, 0, 60, 60) and field.shader_material.get_shader_parameter("play_rect") == rect, "1. the border line's play rect is the whole 60 m x 60 m board")
	var centre := 0.5 * (Vector2(rect.x, rect.y) + Vector2(rect.z, rect.w))
	_expect(centre == Vector2(30, 30) and Profile.play_center() == Vector2(30, 30) and Profile.outer_origin(180.0) == Vector2(-60, -60), "1. pc20: play centre (30, 30), outer origin (-60, -60) at 180 m - computed %s %s" % [str(Profile.play_center()), str(Profile.outer_origin(180.0))])
	Profile.override = Profile.DEFAULT
	_expect(Profile.play_center() == Vector2(27, 15) and Profile.outer_origin(180.0) == Vector2(-63, -75), "1. default18x10 by the same formula: (27, 15) and (-63, -75)")
	Profile.override = Profile.PC20
	_expect(is_equal_approx(float(_lab.get("zoom_max")), 60.0) and (_lab.get("focus") as Vector3).x <= 60.0, "1. pc20: the zoom-out limit shows the whole board (60)")
	var blocked: Array = grid.blocked_cells.keys()
	_expect(blocked.size() == _cells_of(Profile.blocked_types()).size() and blocked.size() == (_lab.call("blocked_cells") as Array).size(), "1. the engine holds the %d blocked cells the terrain data gives" % blocked.size())


# ---------------------------------------------------------------- 2
func _check_corners() -> void:
	var board = _lab.get("board")
	var grid = _engine.get("battle_grid_controller")
	var projection = _lab.get("projection")
	var camera: Camera3D = _lab.get("camera")
	_lab.set("focus", Vector3(30, 0, 30))
	_lab.set("zoom", 60.0)
	_lab.call("_update_camera")
	for i in 5:
		await process_frame
	_lab.set("focus", Vector3(30, 0, 30))
	_lab.call("_update_camera")
	for cell in [Vector2i(0, 0), Vector2i(19, 0), Vector2i(0, 19), Vector2i(19, 19), Vector2i(10, 10)]:
		var point: Vector2 = camera.unproject_position(board.world(cell))
		var hit: Vector2i = projection.world_to_grid_from_ray(camera.project_ray_origin(point), camera.project_ray_normal(point))
		_expect(hit == cell and grid.is_in_bounds(cell) and bool(board.valid(cell)), "2. cell %s: the screen point projects to it (%s), in the engine grid and in the lab's play area" % [str(cell), str(hit)])
	_expect(not grid.is_in_bounds(Vector2i(20, 0)) and not grid.is_in_bounds(Vector2i(0, 20)) and not bool(board.valid(Vector2i(20, 19))), "2. column 20 / row 20 are outside")
	# a free corner: reachable mark on it, then the click moves the unit there
	var ally = _engine.get("active_unit_state")
	_place(ally, Vector2i(18, 18))
	await _click(Vector2i(18, 18))
	var marks: Array = (_lab.get("range_cells") as Array)
	_expect(marks.has(Vector2i(19, 19)) and marks.has(Vector2i(19, 18)) and not marks.has(Vector2i(20, 18)), "2. %s on (18,18): the reachable marks include the corner (19,19) and the last column, nothing outside (%d marks)" % [ally.unit_id, marks.size()])
	await _click(Vector2i(19, 19))
	for i in 240:
		if ally.grid_cell == Vector2i(19, 19) and str(_engine.get("current_phase")) == "facing_select":
			break
		await process_frame
	var view: Node3D = (_lab.get("views") as Dictionary)[ally.unit_id]
	for i in 2400:   # the 3D unit walks its path
		await process_frame
		if (_lab.get("playback") as Dictionary).is_empty() and not bool(_engine.get("is_demo_animating")):
			break
	_expect(ally.grid_cell == Vector2i(19, 19) and Vector2(view.position.x, view.position.z).distance_to(Vector2(58.5, 58.5)) < 0.2, "2. the click on (19,19) moves the unit there: engine cell %s, 3D unit at %s" % [str(ally.grid_cell), str(view.position)])
	_lab.call("confirm_facing", "left")
	for i in 30:
		await process_frame
	_lab.call("request_wait")   # end this unit's action: the next checks use the next active ally
	await _settle()


# ---------------------------------------------------------------- 3
func _check_terrain() -> void:
	var board = _lab.get("board")
	var grid = _engine.get("battle_grid_controller")
	var walls: Array = _cells_of(["castle_wall"])
	_expect(walls.size() == 7 and CASTLE_WALLS.all(func(c): return walls.has(c)) and _cells_of(["castle_gate"]) == [GATE] and _cells_of(["castle_keep"]) == [KEEP],
		"3. castle: 7 walls on columns 3-5 rows 3-5, gate (5,4) on the east side, keep (4,4) - walls %s" % str(walls))
	var fords: Array = _cells_of(["ford"])
	_expect(FORDS.all(func(c): return fords.has(c)) and BRIDGE.all(func(c): return fords.has(c)) and fords.size() == 5, "3. fords: (9,0), (8,16), (9,16) and the row 5 bridge cells (8,5) (9,5) - %s" % str(fords))
	var ring: Array = []
	for i in range(3, 6):
		ring.append_array([Vector2i(i, 2), Vector2i(i, 6), Vector2i(2, i), Vector2i(6, i)])
	var closed: Array = ring.filter(func(c): return grid.is_blocked(c))
	closed.sort()
	_expect(ring.size() == 12 and closed == KEPT_FOREST and KEPT_FOREST.all(func(c): return str(board.terrain(c)) == "forest"),
		"3. the 12-cell ring around the castle is open except the kept forest (4,2) (5,2) north of it (order section 8) - blocked %s" % str(closed))
	_expect((CASTLE_WALLS + [GATE, KEEP]).all(func(c): return grid.is_blocked(c)), "3. castle_wall, castle_gate and castle_keep cannot be entered")
	var marker: Node3D = _lab.get("castle_marker")
	_expect(marker != null and marker.get_meta("gate_cell") == GATE and marker.get_meta("anchor_m") == [13.5, 18.0] and is_equal_approx(float(marker.get_meta("size_m")), 9.0)
		and absf(marker.box.position.x - 13.5) < 0.01 and absf(marker.box.position.z - 13.5) < 0.01 and marker.gate_plate.position.x > 18.0 and absf(marker.gate_plate.position.z - 13.5) < 0.01,
		"3. castle marker: a box over the 3x3 (centre 13.5, 13.5), the gate plate on the east face, anchor (13.5, 18.0) and size 9 m kept for the picture")


# ---------------------------------------------------------------- 4
func _check_paths() -> void:
	var lines: Array[String] = ["[PC20_BOARD] shortest paths from the ally start %s, 4 directions, blocked cells = the engine's (units ignored): goal | cells | 시안 128" % str(ALLY_START)]
	for label in PATH_GOALS:
		var steps := _distance(ALLY_START, PATH_GOALS[label][0])
		lines.append("  %s | %d | %d" % [label, steps, PATH_GOALS[label][1]])
		_expect(steps > 0, "4. a path to the %s exists (%d cells)" % [label, steps])
	print("\n".join(lines))
	# Queue 49b (order section 5): the engine's own route (BattleMovementQueryService.find_move_path on the engine's
	# grid, the mover alone): where it crosses the river, and how near it comes to the enemy start cells. Asked three
	# times, it must give the same route; its length is the search's step count.
	var mover = _engine.get("active_unit_state")
	var alone: Array[BattleUnitState] = [mover]
	var enemy_starts: Array = []
	for unit in _engine.get("all_battle_unit_states"):
		if unit.side == "enemy": enemy_starts.append(unit.grid_cell)
	var service := BattleMovementQueryService.new()
	var grid = _engine.get("battle_grid_controller")
	var route_lines: Array[String] = ["[PC20_BOARD] engine routes from %s: goal | cells | river crossing | first cell within attack range %d of an enemy start cell | closest cell to an enemy start (cells away)" % [str(ALLY_START), int(mover.attack_range)]]
	for label in PATH_GOALS:
		var goal: Vector2i = PATH_GOALS[label][0]
		var routes := []
		for i in 3: routes.append(service.find_move_path(ALLY_START, goal, mover, 999, grid, alone, false))
		var route: Array = routes[0]
		var crossing: Array = route.filter(func(c): return (FORDS + BRIDGE).has(c))
		var first_contact := "none"
		var closest := [Vector2i(-1, -1), 1 << 30]
		for cell in route:
			var gap: int = enemy_starts.map(func(e): return absi(e.x - cell.x) + absi(e.y - cell.y)).min()
			if gap < int(closest[1]): closest = [cell, gap]
			if first_contact == "none" and gap <= int(mover.attack_range): first_contact = str(cell)
		route_lines.append("  %s | %d | %s | %s | %s (%d)" % [label, route.size() - 1, str(crossing), first_contact, str(closest[0]), int(closest[1])])
		_expect(routes[1] == route and routes[2] == route and route.size() - 1 == _distance(ALLY_START, goal) and not crossing.is_empty() and route.all(func(c): return c == ALLY_START or not grid.is_blocked(c)),
			"4. the engine's route to the %s: the same three times, %d cells = the search's count, over a ford or the bridge %s, on no blocked cell" % [label, route.size() - 1, str(crossing)])
		if PATH_CROSSINGS.has(label):
			_expect(crossing == PATH_CROSSINGS[label], "4. the engine's route to the %s crosses at %s (recorded: %s)" % [label, str(crossing), str(PATH_CROSSINGS[label])])
	print("\n".join(route_lines))


# ---------------------------------------------------------------- 10
func _check_river_and_mountain() -> void:
	var grid = _engine.get("battle_grid_controller")
	var river: Array = _cells_of(["river"])
	var mountain: Array = _cells_of(["mountain"])
	_expect(not river.is_empty() and river.all(func(c): return grid.is_blocked(c)) and not mountain.is_empty() and mountain.all(func(c): return grid.is_blocked(c)),
		"10. pc20: the %d river cells and the %d mountain cells are blocked" % [river.size(), mountain.size()])
	_expect((FORDS + BRIDGE).all(func(c): return not grid.is_blocked(c)), "10. the row 5 bridge cells and the three fords are open")
	_expect(_distance(Vector2i(7, 0), Vector2i(10, 0)) == 3 and _distance(Vector2i(7, 5), Vector2i(10, 5)) == 3 and _distance(Vector2i(7, 16), Vector2i(10, 16)) == 3,
		"10. the river is crossed straight over the row 0 ford, the row 5 bridge and the row 16 ford")
	_expect(_distance(Vector2i(7, 9), Vector2i(11, 9)) > 4, "10. no crossing where there is no ford or bridge (row 9: %d cells around)" % _distance(Vector2i(7, 9), Vector2i(11, 9)))
	# a unit beside the river: its reachable marks hold no river cell
	var ally = _engine.get("active_unit_state")
	_place(ally, Vector2i(7, 8))
	await _click(Vector2i(7, 8))
	var marks: Array = (_lab.get("range_cells") as Array).duplicate()
	_expect(str(_lab.get("selected")) == ally.unit_id and marks.size() > 3 and marks.all(func(c): return not river.has(c) and not mountain.has(c)),
		"10. %s on (7,8) beside the river: %d reachable marks, none on a river or mountain cell" % [ally.unit_id, marks.size()])


# ---------------------------------------------------------------- 8
func _check_occlusion() -> void:
	var marker: Node3D = _lab.get("castle_marker")
	var ally = _engine.get("active_unit_state")
	_expect(is_equal_approx(float(marker.alpha()), 1.0) and is_equal_approx(marker.box.material_override.albedo_color.a, 1.0), "8. with nothing behind the castle the marker is opaque")
	_place(ally, Vector2i(3, 2))
	await _click(Vector2i(3, 2))
	_expect(str(_lab.get("selected")) == ally.unit_id and is_equal_approx(float(marker.alpha()), 0.35) and is_equal_approx(marker.box.material_override.albedo_color.a, 0.35),
		"8. %s on (3,2), selected: the castle marker fades to 0.35 (%.2f)" % [ally.unit_id, marker.alpha()])
	_place(ally, Vector2i(10, 12))
	await _click(Vector2i(10, 12))
	_expect(is_equal_approx(float(marker.alpha()), 1.0) and is_equal_approx(marker.box.material_override.albedo_color.a, 1.0), "8. the selected unit away from the hidden cells: opaque again (%.2f)" % marker.alpha())


# ---------------------------------------------------------------- 5
func _check_enemy_moves() -> void:
	var before := {}
	for unit in _engine.get("all_battle_unit_states"):
		if unit.side == "enemy":
			before[unit.unit_id] = unit.grid_cell
	var grid = _engine.get("battle_grid_controller")
	for turn in 3:   # each ally wait is followed by an enemy slot
		if str(_engine.get("current_phase")) == "facing_select":
			_lab.call("confirm_facing", "left")
		_lab.call("request_wait")
		await _settle()
	var moved: Array = []
	var bad: Array = []
	for unit in _engine.get("all_battle_unit_states"):
		if unit.side != "enemy" or not before.has(unit.unit_id):
			continue
		if unit.grid_cell != before[unit.unit_id]:
			moved.append("%s %s -> %s" % [unit.unit_id, str(before[unit.unit_id]), str(unit.grid_cell)])
		if grid.is_blocked(unit.grid_cell) or not grid.is_in_bounds(unit.grid_cell):
			bad.append(unit.unit_id)
	var texts: Array = _lab.get("enemy_texts")
	var stuck: Array = texts.filter(func(t): return str(t).contains("경로 없음") or str(t).contains("경로 막힘"))
	print("[PC20_BOARD] enemy moves in 3 slots: %s" % "; ".join(moved))
	_expect(moved.size() >= 2 and bad.is_empty() and stuck.is_empty(), "5. the enemy behind the castle moves on its turns, never onto a blocked cell, no 'no path' wait (moved %d, stuck %s)" % [moved.size(), str(stuck)])


# ---------------------------------------------------------------- helpers
func _open() -> void:
	root.size = Vector2i(1280, 800)
	_shell = (load(SHELL_SCENE) as PackedScene).instantiate()
	root.add_child(_shell)
	await process_frame
	_shell.call("start_scenario", "default")
	_lab = _shell.get("lab")
	while not bool(_lab.get("ready_for_input")):
		await process_frame
	for i in 60:
		await process_frame
	_engine = _lab.get("engine")
	_lab.set("edge_scroll_enabled", false)


func _close() -> void:
	_shell.call("_close_lab")
	_shell.queue_free()
	for i in 5:
		await process_frame


func _cells_of(types: Array) -> Array:
	var board = _lab.get("board")
	var cells: Array = []
	for y in board.PLAY_SIZE.y:
		for x in board.PLAY_SIZE.x:
			if types.has(str(board.terrain(Vector2i(x, y)))):
				cells.append(Vector2i(x, y))
	return cells


## Steps of the shortest 4-direction path between two cells over the engine's blocked cells (-1 = none).
func _distance(from: Vector2i, to: Vector2i) -> int:
	var grid = _engine.get("battle_grid_controller")
	var depth := {from: 0}
	var frontier: Array[Vector2i] = [from]
	while not frontier.is_empty():
		var current: Vector2i = frontier.pop_front()
		if current == to:
			return depth[current]
		for direction in DIRS:
			var next: Vector2i = current + direction
			if depth.has(next) or not grid.is_in_bounds(next) or grid.is_blocked(next):
				continue
			depth[next] = depth[current] + 1
			frontier.append(next)
	return -1


## A fixture write, as the scenario tests do: the unit's cell, then the engine's own marker sync.
func _place(unit, cell: Vector2i) -> void:
	unit.set_grid_cell(cell)
	_engine.call("_sync_resumed_unit_markers_to_grid", unit)
	_engine.call("_sync_demo_positions")
	_lab.call("_sync_views")


## Until the engine and the lab are quiet again (an enemy slot replays after an ally's wait).
func _settle() -> void:
	var quiet := 0
	for i in 3600:
		await process_frame
		var busy: bool = str(_engine.get("current_phase")) == "enemy_turn" or bool(_engine.get("is_demo_animating")) or bool(_lab.call("_enemy_presentation_busy")) or not (_lab.get("playback") as Dictionary).is_empty()
		quiet = 0 if busy else quiet + 1
		if quiet >= 20:
			break


func _click(cell: Vector2i) -> void:
	var camera: Camera3D = _lab.get("camera")
	_lab.set("focus", Vector3(30, 0, 30))
	_lab.set("zoom", 60.0)
	_lab.call("_update_camera")
	_lab.call("_click_world", camera.unproject_position(_lab.get("board").call("world", cell)))
	for i in 30:
		await process_frame


func _expect(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(label)
		push_error("[PC20_BOARD] FAIL: " + label)
