extends SceneTree
# Queue 50: the move marks of the 3D battle on the real scenario shell (default battle), on pc20 and on the default
# 18x10 board (the board profile's override), with the same checks on both.
#  1. an ally selected: the outlined cells = the engine's reachable cells (the movement service's own search), none of
#     them a cell of the board profile's blocked types; every outline stands on its cell and follows the ground (its
#     vertices are the board's heights + the lift, within 1 cm)
#  2. the mouse over a reachable cell: the route's cells = the engine's path to that cell, its line passes every cell
#     centre of the path on the ground, the destination mark stands on the hovered cell's centre; the mouse off the
#     reachable cells: no route; a cleared selection: no outline, no route
#  3. the selected unit near each of the four edges of the board: the command panel's rect overlaps none of the move
#     cells' screen rects nor the unit's own cell (the panel reports cells_avoided), and it is on screen
const Profile := preload("res://scripts/battle3d/battle3d_board_profile.gd")
const MoveMarks := preload("res://scripts/battle3d/battle3d_move_marks.gd")
const SHELL_SCENE := "res://scenes/battle3d/Battle3D_ScenarioShell.tscn"

var _checks := 0
var _failures: Array[String] = []
var _shell: Node
var _lab: Node
var _engine: Node


func _initialize() -> void:
	call_deferred("_run")


func _expect(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(label)
		push_error("[MOVE_UI] FAIL: " + label)


func _open() -> void:
	root.size = Vector2i(1920, 1080)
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


func _place(unit, cell: Vector2i) -> void:
	unit.set_grid_cell(cell)
	_engine.call("_sync_resumed_unit_markers_to_grid", unit)
	_engine.call("_sync_demo_positions")
	_lab.call("_sync_views")


func _look_at(cell: Vector2i) -> void:
	_lab.set("focus", _lab.get("board").call("world", cell) * Vector3(1, 0, 1))
	_lab.call("_update_camera")
	for i in 4:
		await process_frame


func _mouse(cell_point: Vector3, pressed_left := false) -> void:
	var camera: Camera3D = _lab.get("camera")
	var at := camera.unproject_position(cell_point)
	if pressed_left:
		_lab.call("_click_world", at)
	else:
		var event := InputEventMouseMotion.new()
		event.position = at
		event.global_position = at
		_lab.call("_unhandled_input", event)
	for i in 6:
		await process_frame


func _outlined() -> Array:
	return (_lab.get("range_view") as Node3D).get_children().map(func(n): return n.get_meta("cell", Vector2i(-99, -99)))


func _free_cell_near(want: Vector2i, taken: Array) -> Vector2i:
	var grid = _engine.get("battle_grid_controller")
	var board = _lab.get("board")
	var best := Vector2i(-1, -1)
	var best_gap := 1 << 30
	for y in board.PLAY_SIZE.y:
		for x in board.PLAY_SIZE.x:
			var cell := Vector2i(x, y)
			if grid.is_blocked(cell) or taken.has(cell): continue
			var gap := absi(x - want.x) + absi(y - want.y)
			if gap < best_gap:
				best_gap = gap
				best = cell
	return best


func _check_board(board_id: String) -> void:
	Profile.override = board_id
	await _open()
	var board = _lab.get("board")
	var grid = _engine.get("battle_grid_controller")
	var ally = _engine.get("active_unit_state")
	var queries = _lab.get("queries")
	var tag := "%s: " % board_id
	_expect(board.PLAY_SIZE == Profile.play_cells() and ally != null and ally.side == "ally", tag + "the board is the profile's, an ally is active")
	# 1
	await _look_at(ally.grid_cell)
	await _mouse(board.world(ally.grid_cell), true)
	var reachable: Array = (queries.call("query", ally.unit_id, ally.grid_cell).get("reachable", {}) as Dictionary).keys()
	var outlined := _outlined()
	var blocked_types: Array = Profile.blocked_types()
	_expect(str(_lab.get("selected")) == ally.unit_id and outlined.size() == reachable.size() and outlined.size() >= 3 and reachable.all(func(c): return outlined.has(c)),
		tag + "1. %s selected: %d outlined cells = the engine's %d reachable cells" % [ally.unit_id, outlined.size(), reachable.size()])
	_expect(outlined.all(func(c): return not grid.is_blocked(c) and not blocked_types.has(str(board.terrain(c)))) and (_lab.get("range_cells") as Array).size() == outlined.size(),
		tag + "1. no outlined cell is blocked (types %s)" % str(blocked_types))
	var off_cell := []
	var off_ground := 0.0
	var vertices := 0
	for node in (_lab.get("range_view") as Node3D).get_children():
		var outline := node as MeshInstance3D
		var cell: Vector2i = outline.get_meta("cell")
		if board.cell_at(outline.position) != cell or not outline.position.is_equal_approx(board.world(cell)): off_cell.append(cell)
		for v in (outline.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
			var world: Vector3 = outline.position + v
			vertices += 1
			if board.cell_at(world) != cell: off_cell.append([cell, world])
			var lift: float = world.y - float(board.height(world.x, world.z))
			off_ground = maxf(off_ground, minf(absf(lift - MoveMarks.LIFT), absf(lift - MoveMarks.LIFT - 0.01)))
	_expect(off_cell.is_empty() and vertices > 0 and off_ground < 0.01, tag + "1. every outline stands on its own cell and follows the ground (%d vertices, worst %.4f m off, outside %s)" % [vertices, off_ground, str(off_cell.slice(0, 3))])
	# 2
	var far: Vector2i = ally.grid_cell
	for cell in reachable:
		if absi(cell.x - ally.grid_cell.x) + absi(cell.y - ally.grid_cell.y) > absi(far.x - ally.grid_cell.x) + absi(far.y - ally.grid_cell.y): far = cell
	await _mouse(board.world(far))
	var want_path: Array = queries.call("query", ally.unit_id, far).get("path", [])
	var shown: Array = _lab.get("path_cells")
	var path_view := _lab.get("path_view") as Node3D
	_expect(far != ally.grid_cell and want_path.size() >= 2 and shown == want_path and shown[0] == ally.grid_cell and shown[-1] == far and path_view.get_child_count() == 2,
		tag + "2. the mouse on %s: the route's cells are the engine's path (%s)" % [far, str(shown)])
	if path_view.get_child_count() == 2:
		var line := path_view.get_child(0) as MeshInstance3D
		var mark := path_view.get_child(1) as MeshInstance3D
		var points := MoveMarks.path_points(board, want_path)
		var centres_on_line: bool = want_path.all(func(c): return Array(points).any(func(p): return Vector2(p.x, p.z).distance_to(Vector2(board.world(c).x, board.world(c).z)) < 0.001 and absf(p.y - board.world(c).y - MoveMarks.PATH_LIFT) < 0.001))
		var ribbon: PackedVector3Array = line.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var worst := 0.0
		for v in ribbon: worst = maxf(worst, absf(v.y - float(board.height(v.x, v.z)) - MoveMarks.PATH_LIFT))
		_expect(centres_on_line and ribbon.size() >= (want_path.size() - 1) * 6 and worst < 0.35, tag + "2. the line passes every cell centre of the path, on the ground (%d vertices, worst %.3f m from the ground's lift)" % [ribbon.size(), worst])
		_expect(mark.position.is_equal_approx(board.world(far)) and mark.get_meta("cell") == far and (mark.material_override as StandardMaterial3D).no_depth_test and (line.material_override as StandardMaterial3D).no_depth_test,
			tag + "2. the destination mark stands on %s's centre; line and mark are drawn over the scenery" % str(far))
	var outside := Vector2i(-1, -1)
	for y in board.PLAY_SIZE.y:
		for x in board.PLAY_SIZE.x:
			if outside.x < 0 and not reachable.has(Vector2i(x, y)): outside = Vector2i(x, y)
	await _mouse(board.world(outside))
	_expect((_lab.get("path_cells") as Array).is_empty() and path_view.get_child_count() == 0, tag + "2. the mouse on %s (not reachable): no route" % str(outside))
	await _mouse(board.world(far))
	_lab.call("_clear_range")
	for i in 3: await process_frame
	_expect((_lab.get("range_view") as Node3D).get_child_count() == 0 and path_view.get_child_count() == 0 and (_lab.get("path_cells") as Array).is_empty(), tag + "2. the range cleared: no outline, no route")
	# 3
	var play: Vector2i = board.PLAY_SIZE
	var others := []
	for unit in _engine.get("all_battle_unit_states"):
		if unit != ally: others.append(unit.grid_cell)
	var panel = _shell.get("command_panel")
	for edge in [["west", Vector2i(0, play.y / 2)], ["east", Vector2i(play.x - 1, play.y / 2)], ["north", Vector2i(play.x / 2, 0)], ["south", Vector2i(play.x / 2, play.y - 1)]]:
		var cell := _free_cell_near(edge[1], others)
		_place(ally, cell)
		await _look_at(cell)
		await _mouse(board.world(cell), true)
		for i in 20: await process_frame
		var rects := []
		for world in _lab.call("hud_range_cell_positions"): rects.append(_shell.call("cell_screen_rect", world))
		rects.append(_shell.call("cell_screen_rect", board.world(cell)))
		var panel_rect: Rect2 = panel.call("panel_rect")
		var hit: Array = rects.filter(func(r): return panel_rect.intersects(r))
		var open: bool = bool(_lab.call("hud_command_panel_open")) and panel_rect.has_area()
		_expect(str(_lab.get("selected")) == ally.unit_id and open and rects.size() >= 3 and hit.is_empty() and bool(panel.get("cells_avoided")) and Rect2(Vector2.ZERO, Vector2(root.size)).encloses(panel_rect),
			tag + "3. %s edge, unit on %s: the panel %s covers none of the %d move cell rects (overlapping %d, step %s, cells_avoided %s)" % [edge[0], str(cell), str(panel_rect), rects.size(), hit.size(), str(panel.get("chosen_step")), str(panel.get("cells_avoided"))])
		_lab.call("_clear_range")
	await _close()


func _run() -> void:
	var asked := Profile.override
	for board_id in [Profile.PC20, Profile.DEFAULT]:
		await _check_board(board_id)
	Profile.override = asked
	print("[MOVE_UI] checks=%d failures=%s" % [_checks, str(_failures)])
	quit(0 if _failures.is_empty() else 1)
