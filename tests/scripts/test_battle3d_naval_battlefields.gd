extends SceneTree
# Ships on the seven sea and river battlefields (scenes/battle3d/Battle3D_NavalTrial.tscn): files, start, moving, weapons,
# and one battle on auto to its end. A land battle keeps its soldiers.
const Profile := preload("res://scripts/battle3d/battle3d_board_profile.gd")
const Shell := preload("res://scripts/battle3d/battle3d_scenario_shell.gd")
const Ships := preload("res://scripts/battle3d/naval/battle3d_ship_visuals.gd")
const Hud := preload("res://scripts/battle3d/battle3d_battlefield_hud.gd")
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("_run")

func _check(ok: bool, tag: String) -> void:
	checks += 1
	if not ok:
		failures.append(tag)
		printerr("[NAVAL7] FAIL ", tag)

func _flood(start: Vector2i, steps: int, shut: Dictionary, side: String, units: Array) -> Dictionary:
	# own count of what a ship reaches: water cells, never through an enemy, never onto a ship
	var seen := {start: 0}
	var queue: Array[Vector2i] = [start]
	var ships := {}
	for unit in units: ships[unit.grid_cell] = unit.side
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		if steps >= 0 and seen[cell] >= steps: continue
		for step in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var next: Vector2i = cell + step
			if next.x < 0 or next.y < 0 or next.x > 19 or next.y > 19 or shut.has(next) or seen.has(next): continue
			if side != "" and ships.has(next): continue
			seen[next] = seen[cell] + 1
			queue.append(next)
	return seen

func _wait_ready(shell: Node) -> void:
	for frame in 1200:
		await process_frame
		if shell.lab != null and shell.lab.ready_for_input: return

func _board(shell: Node, battle: Dictionary, fleets: Dictionary) -> void:
	var id: String = battle.board
	_check(Profile.files_present(id), id + " files")
	shell.start_scenario(id)
	await _wait_ready(shell)
	var lab: Node = shell.lab
	_check(lab.ready_for_input and Profile.is_naval() and Profile.current_id() == id, id + " is ready")
	_check(lab.unit_visuals is Ships, id + " has ships for units")
	var shut := {}
	for cell in lab.blocked_cells(): shut[cell] = true
	for y in 20:
		for x in 20:
			var water: bool = lab.board.terrain(Vector2i(x, y)) in ["sea", "river", "shallow"]
			_check(shut.has(Vector2i(x, y)) != water, "%s %d,%d: water is open, land is shut" % [id, x, y])
	var units: Array = lab.queries.alive_units
	_check(units.size() == 10 and lab.current_round == 1, "%s ten ships in round 1 (%d)" % [id, units.size()])
	var all_water := _flood(units[0].grid_cell, -1, shut, "", units)
	for side in ["ally", "enemy"]:
		var fleet: Array = fleets[battle[side]]
		var ours: Array = units.filter(func(unit): return unit.side == side)
		for ship in fleet:
			var found: Array = ours.filter(func(unit): return String(lab.engine.call("_get_hero_id_for_unit_state", unit)) == ship.hero_id)
			_check(found.size() == 1, "%s %s sails" % [id, ship.hero_id])
			if found.is_empty(): continue
			var unit = found[0]
			var rule: Dictionary = UnitTypeContract.get_rule(ship.unit_type)
			_check(unit.unit_type == ship.unit_type and unit.current_troops == int(ship.troops) and unit.move_range == int(rule.move_range) and unit.attack_range == int(rule.maximum_attack_range), "%s %s has its ship's values" % [id, ship.hero_id])
			_check(not shut.has(unit.grid_cell) and all_water.has(unit.grid_cell), "%s %s is on the water all share" % [id, ship.hero_id])
			_check(unit.facing == lab.board.terrain_data.facing[side], "%s %s faces the enemy" % [id, ship.hero_id])
			_check(lab.unit_visuals.model_sources.get(unit.unit_id) == "glb" and absf(lab.views[unit.unit_id].position.y) < 0.02, "%s %s floats" % [id, ship.hero_id])
			_check(lab.hud_unit_type_name(unit.unit_type) == rule.display_name and lab.hud_portrait(unit.unit_id) != null, "%s %s has a name and a face" % [id, ship.hero_id])
	var active = lab.engine.get("active_unit_state")
	var reach: Array = lab.queries.query(active.unit_id, active.grid_cell).get("reachable", {}).keys()
	var mine := _flood(active.grid_cell, active.move_range, shut, "ally", units)
	reach.erase(active.grid_cell)
	mine.erase(active.grid_cell)
	_check(reach.size() == mine.size() and reach.all(func(cell): return mine.has(cell)), "%s %s reaches %d cells (own count %d)" % [id, active.unit_id, reach.size(), mine.size()])

func _run() -> void:
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Shell.NAVAL_TRIAL))
	var listed: Array = table.battles.map(func(battle): return battle.board)
	listed.sort()
	_check(listed == Array(Profile.NAVAL), "the trial has every naval battlefield")
	root.size = Vector2i(1280, 720)
	var shell: Node = (load("res://scenes/battle3d/Battle3D_NavalTrial.tscn") as PackedScene).instantiate()
	root.add_child(shell)
	await process_frame
	_check(shell.start_panel.visible and shell.scenario_buttons.size() == 7, "seven buttons")
	for battle in table.battles: await _board(shell, battle, table.fleets)
	# one battle to its end, both sides on auto
	seed(7)
	shell.start_scenario("bf15_harbor")
	await _wait_ready(shell)
	var lab: Node = shell.lab
	lab.request_auto()
	var attacks := 0
	var unseen := 0
	var last := 0
	var due := -1
	var ids := []
	var toast_off := 0.0
	var words := 0
	var bad_words := 0
	for frame in 90000:
		await process_frame
		# half a second after each attack the camera has both ships in the area the HUD keeps free
		var records: Array = lab.unit_visuals.records
		if records.size() > last:
			last = records.size()
			due = frame + 30
			ids = lab.action_ids.duplicate()
		if frame == due and lab.action_ids == ids and not lab.hud_cutin_hold:
			attacks += 1
			var free: Rect2 = shell.camera_free_rect().grow(4)
			if not ids.all(func(id): return free.has_point(lab.camera.unproject_position(lab.views[id].position))): unseen += 1
		for child in lab.get_children():
			if child is Label3D and child.is_visible_in_tree():
				words += 1
				if child.render_priority < 10 or child.text.contains("front") or child.text.contains("side"): bad_words += 1
		if shell.cutin_hud.round_root.visible: toast_off = maxf(toast_off, (shell.cutin_hud.round_root.position + Vector2(960, 540)).distance_to(root.get_visible_rect().size * 0.5))
		if not lab.battle_result.is_empty(): break
	var fired := {}
	for record in lab.unit_visuals.records: fired[record.unit_type + ":" + record.weapon] = true
	print("[NAVAL7] result=", lab.battle_result, " round=", lab.current_round, " fired=", fired.keys(), " sunk=", lab.unit_visuals.sink_records)
	_check(lab.battle_result in ["victory", "defeat"], "the battle ends (%s)" % lab.battle_result)
	print("[NAVAL7] attacks=", attacks, " unseen=", unseen, " toast_off=", toast_off)
	_check(attacks >= 10 and unseen == 0, "the camera shows every attack (%d of %d missed)" % [unseen, attacks])
	_check(words > 0 and bad_words == 0, "the rising words are drawn over the water, in Korean (%d of %d)" % [bad_words, words])
	_check(toast_off < 1.0, "the round sign is in the middle of the window (%.0f px off)" % toast_off)
	_check(not lab.unit_visuals.records.is_empty() and lab.unit_visuals.records.all(func(record): return record.weapon in UnitTypeContract.get_rule(record.unit_type).weapons), "ships fire their own weapons")
	_check(not lab.unit_visuals.sink_records.is_empty(), "a beaten ship sinks")
	for frame in 300: await process_frame
	_check(lab.unit_visuals.sink_records.all(func(id): return not lab.soldiers[id][0].visible), "sunk ships are gone")
	shell.queue_free()
	await process_frame
	await process_frame
	_check(Profile.battle_board == "" and not Profile.is_naval() and Hud.unit_icon("archer") == "unit/archer" and Hud.unit_icon("panokseon") == "unit/ship", "the land battle is back")
	print("[NAVAL7] checks=", checks, " failures=", failures)
	quit(0 if failures.is_empty() else 1)
