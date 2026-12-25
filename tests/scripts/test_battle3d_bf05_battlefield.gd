extends SceneTree
# The Hanseong trial battlefield (bf05_river): who is routed to it, its data, and that units, clicks and the bridge
# share one surface. Other battles and boards keep what they had.
const Profile := preload("res://scripts/battle3d/battle3d_board_profile.gd")
const Router := preload("res://scripts/battle3d/battle3d_battlefield_router.gd")
const MAIN := "res://the_scene_it_was_given.tscn" # the router hands back whatever path it got
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("_run")

func _check(ok: bool, tag: String) -> void:
	checks += 1
	if not ok:
		failures.append(tag)
		printerr("[BF05] FAIL ", tag)

func _context(changes: Dictionary = {}) -> Dictionary:
	var context := {"type": "attack", "source": "player_attack", "mode": "manual", "source_city_id": "gyeongju", "target_city_id": "hanseong", "attacker_city_id": "gyeongju", "defender_city_id": "hanseong"}
	context.merge(changes, true)
	return context

func _routes() -> void:
	_check(Router.profile_for(_context()) == "", "a headless run is not routed unless a test asks")
	Router.allow_headless = true
	_check(Router.profile_for(_context()) == Profile.BF05_RIVER, "manual attack on Hanseong opens bf05")
	_check(Router.scene_for(_context(), MAIN) == Router.SHELL_SCENE, "routed battle uses the 3D shell")
	for change in [{"mode": "auto"}, {"type": "defense", "source": "enemy_invasion"}, {"target_city_id": "sabi", "defender_city_id": "sabi"}, {"source_city_id": "hanseong", "attacker_city_id": "hanseong", "target_city_id": "gyeongju", "defender_city_id": "gyeongju"}, {"target_city_id": "", "defender_city_id": ""}]:
		_check(Router.scene_for(_context(change), MAIN) == MAIN, "not routed: %s" % [change])
	_check(Router.scene_for({}, MAIN) == MAIN, "an empty context is not routed")

func _run() -> void:
	_routes()
	var before := Profile.current_id()
	Profile.battle_board = Profile.BF05_RIVER
	_check(Profile.current_id() == Profile.BF05_RIVER or OS.get_environment(Profile.ENV_KEY) != "", "the opened battle's board is used")
	Profile.battle_board = ""
	_check(Profile.current_id() == before, "clearing it restores the board")
	Profile.override = Profile.BF05_RIVER
	var shell: Node = load(Router.SHELL_SCENE).instantiate()
	root.add_child(shell)
	await process_frame
	shell.start_scenario("default")
	for frame in 900:
		await process_frame
		if shell.lab != null and shell.lab.ready_for_input: break
	var lab: Node = shell.lab
	_check(lab.ready_for_input, "the battle is ready")
	var board = lab.board
	var castle := 0
	var types := {}
	for y in 20:
		for x in 20:
			var type: String = board.terrain(Vector2i(x, y))
			types[type] = int(types.get(type, 0)) + 1
			if type.begins_with("castle"):
				castle += 1
				_check(x >= 12 and x <= 15 and y >= 1 and y <= 4, "castle cell inside the 4x4 (%d,%d)" % [x, y])
	_check(castle == 16 and types.get("castle_gate") == 1 and types.get("castle_keep") == 1, "a 4x4 castle with one gate and one keep")
	var blocked: Array = lab.blocked_cells()
	_check(blocked.size() == 16 + int(types.forest) + int(types.river), "castle, forest and river are blocked, nothing else")
	var starts: Dictionary = board.terrain_data.start_cells
	var used := {}
	for side in ["ally", "enemy"]:
		_check(starts[side].size() == 10, side + " has 8 + 2 start cells")
		for value in starts[side]:
			var cell := Vector2i(int(value[0]), int(value[1]))
			_check(not used.has(cell) and not blocked.has(cell), "start cell free %s" % [cell])
			used[cell] = true
	var open := {}
	var queue: Array[Vector2i] = [Vector2i(int(starts.ally[0][0]), int(starts.ally[0][1]))]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		if open.has(cell) or not board.valid(cell) or blocked.has(cell): continue
		open[cell] = true
		for step in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]: queue.append(cell + step)
	for cell in used: _check(open.has(cell), "start cell reachable %s" % [cell])
	for unit in lab.queries.alive_units:
		_check(not blocked.has(unit.grid_cell), "%s stands on an open cell" % unit.unit_id)
		var at: Vector3 = lab.views[unit.unit_id].position
		_check(absf(at.y - board.height(at.x, at.z)) < 0.01, "%s stands on the surface" % unit.unit_id)
	for cell in [Vector2i(10, 10), Vector2i(10, 11)]: _check(board.world(cell).y > 0.1, "bridge cell is on the deck %s" % [cell])
	for cell in [Vector2i(3, 9), Vector2i(15, 11)]: _check(board.world(cell).y < Profile.water_level_y(), "ford cell is under water %s" % [cell])
	await physics_frame
	await physics_frame
	var wrong := 0
	var direction: Vector3 = -lab.camera.global_transform.basis.z
	for y in 20:
		for x in 20:
			var cell := Vector2i(x, y)
			if lab.projection.world_to_grid_from_ray(board.world(cell) - direction * 60.0, direction) != cell: wrong += 1
	print("[BF05] clicks landing on another cell=", wrong)
	_check(wrong <= 6, "a click on a cell's middle picks that cell (up to 6 behind a bank)")
	var field: Node = lab.terrain_field
	var hidden: PackedInt32Array = field.trees_hiding([Vector3(12.0, 0.5, 43.0)], lab.camera.global_transform.basis.z)
	field.set_occluding_trees(hidden)
	_check(field.occluding_trees().size() == hidden.size(), "hiding trees are faded")
	field.set_occluding_trees(PackedInt32Array())
	_check(field.occluding_trees().is_empty(), "and come back")
	_check(lab.castle_marker.hides(Vector2i(13, 0)) and not lab.castle_marker.hides(Vector2i(13, 6)), "the castle hides what is behind it only")
	lab.castle_marker.update_for([Vector2i(13, 0)])
	_check(is_equal_approx(lab.castle_marker.alpha(), 0.35), "it fades for a hidden cell")
	lab.castle_marker.update_for([])
	_check(lab.castle_marker.alpha() == 1.0, "and is solid again")
	Profile.override = ""
	Profile.battle_board = Profile.BF05_RIVER
	shell.queue_free()
	await process_frame
	await process_frame
	_check(Profile.battle_board == "", "closing the battle clears its board")
	Router.allow_headless = false
	print("[BF05] checks=", checks, " failures=", failures)
	quit(0 if failures.is_empty() else 1)
