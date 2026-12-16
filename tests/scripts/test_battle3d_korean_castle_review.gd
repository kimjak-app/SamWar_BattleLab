extends SceneTree

const Review = preload("res://scenes/battle3d/Battle3D_KoreanCastle_Review.tscn")
const Profile = preload("res://scripts/battle3d/battle3d_board_profile.gd")
const Movement = preload("res://scripts/battle/services/battle_movement_query_service.gd")
const GATE := Vector2i(4,14)
const INSIDE := Vector2i(4,13)
var fails: Array[String] = []
var checks := 0

func _initialize() -> void:
	_run.call_deferred()

func expect(ok: bool, label: String) -> void:
	checks += 1
	print(("[PASS] " if ok else "[FAIL] ") + label)
	if not ok:
		fails.append(label)

func _run() -> void:
	var original_id := Profile.current_id()
	var shell = Review.instantiate()
	root.add_child(shell)
	for i in range(120):
		if shell.lab != null and shell.lab.ready_for_input and shell.lab.get("_left") != null:
			break
		await process_frame
	var lab = shell.lab
	expect(lab != null and lab.ready_for_input and lab.get("_left") != null,"F6 scene starts the actual PC20 engine and builds doors without a setup menu")
	if not fails.is_empty():
		quit(1)
		return
	var eng = lab.engine
	var grid: BattleGridController = lab.queries.grid
	var move := Movement.new()
	var units: Array[BattleUnitState] = []
	for u in eng.get("all_battle_unit_states"):
		units.append(u)
	var first = eng.get("active_unit_state")
	var first_start: Vector2i = first.grid_cell
	var enemy = eng.call("_get_alive_enemy_units")[0]
	expect(grid.grid_width == 20 and grid.grid_height == 20,"20×20 real grid")
	expect(grid.is_blocked(Vector2i(3,14)) and not grid.is_blocked_for_side(GATE,"ally") and grid.is_blocked_for_side(GATE,"enemy"),"walls blocked, southern gate passable for allies only")
	expect(lab.door_progress == 0.0,"gate starts physically closed")
	var start := Vector2i(4,15)
	expect(move.find_move_path(start,INSIDE,first,3,grid,units,true).has(GATE),"ally route through the gate into the courtyard")
	expect(move.find_move_path(start,INSIDE,enemy,3,grid,units,true).is_empty(),"enemy route cannot cross closed gate")
	expect(first_start == start,"initial allied unit starts immediately in front of gate")
	expect(lab.board.height(3,24) == lab.board.height(24,45),"castle pad is flat")
	var model: Node3D = lab.get("_castle_visual")
	var gate_node := model.get_node("Gate_Hongyemun_3m") as MeshInstance3D
	expect(gate_node != null and is_equal_approx(gate_node.global_position.z,43.5),"south-facing 3D opening sits on gate's logical cell")
	lab.call("_click_world",lab.camera.unproject_position(lab.board.world(start)))
	expect(lab.range_cells.has(INSIDE),"real move highlights show the inner courtyard")
	lab.call("_click_world",lab.camera.unproject_position(lab.board.world(INSIDE)))
	var opened := false
	var finished := false
	for i in range(300):
		await process_frame
		opened = opened or lab.door_progress >= .75
		if opened and lab.playback.is_empty() and lab.door_progress <= .01:
			finished = true
			break
	expect(first.grid_cell == INSIDE and not lab.played_paths.is_empty(),"real engine accepts point-and-click courtyard move")
	expect(opened and finished,"gate opens during allied passage and closes after movement")
	# Use a fresh battle for the attack, so a prior move/facing chain cannot trigger the
	# existing engine's per-turn restrictions and mask this test's attack signal.
	shell.restart()
	for i in range(180):
		if shell.lab != null and shell.lab.ready_for_input and shell.lab.get("_left") != null:
			break
		await process_frame
	lab = shell.lab
	eng = lab.engine
	var attacker = eng.get("active_unit_state")
	var target = eng.call("_get_alive_enemy_units")[0]
	lab.call("_click_world",lab.camera.unproject_position(lab.board.world(attacker.grid_cell)))
	var troops: int = target.current_troops
	var hp: int = target.current_hp
	shell.command_panel.on_attack.call()
	expect(eng.get("current_phase") == "attack_select" and lab.valid_target_ids.has(target.unit_id),"attack button enters real targeting; enemy in range is valid")
	lab.call("_click_world",lab.camera.unproject_position(lab.board.world(target.grid_cell)))
	var damage := false
	for i in range(300):
		if target.current_troops < troops or target.current_hp < hp:
			damage = true
			break
		await process_frame
	expect(damage,"3D HUD targeting produces damage on the real engine")
	# Check the other direction in a fresh battle, setting only the test actor's initial cell.
	shell.restart()
	for i in range(180):
		if shell.lab != null and shell.lab.ready_for_input and shell.lab.get("_left") != null:
			break
		await process_frame
	lab = shell.lab
	eng = lab.engine
	attacker = eng.get("active_unit_state")
	attacker.set_grid_cell(INSIDE)
	eng.call("_sync_resumed_unit_markers_to_grid",attacker)
	lab.call("_sync_views")
	lab.call("_click_world",lab.camera.unproject_position(lab.board.world(INSIDE)))
	lab.call("_click_world",lab.camera.unproject_position(lab.board.world(start)))
	var outward_open := false
	for i in range(300):
		await process_frame
		outward_open = outward_open or lab.door_progress >= .75
		if outward_open and lab.playback.is_empty() and lab.door_progress <= .01:
			break
	expect(attacker.grid_cell == start and outward_open and lab.door_progress <= .01,"real ally exits through the gate, doors open and close")
	shell.queue_free()
	for i in range(3):
		await process_frame
	expect(Profile.current_id() == original_id,"closing review restores the shipped board profile")
	print("[KOREAN_CASTLE_REVIEW] checks=%d failed=%d" % [checks,fails.size()])
	quit(0 if fails.is_empty() else 1)
