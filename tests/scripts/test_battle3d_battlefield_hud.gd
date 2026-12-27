extends SceneTree
# The confirmed battle screen (658) on a drawn battlefield: shown there only, values equal the engine's, the press order,
# the forecast equals the damage the engine then deals, and the round menu never leaves the window or covers a unit.
const Profile := preload("res://scripts/battle3d/battle3d_board_profile.gd")
const SHELL := "res://scenes/battle3d/Battle3D_ScenarioShell.tscn"
var checks := 0
var failures: Array[String] = []
var shell: Node
var lab: Node
var hud

func _initialize() -> void: call_deferred("_run")

func _check(ok: bool, tag: String) -> void:
	checks += 1
	if not ok:
		failures.append(tag)
		printerr("[BF_HUD] FAIL ", tag)

func _open(board: String) -> void:
	Profile.override = board
	shell = load(SHELL).instantiate()
	root.add_child(shell)
	await process_frame
	shell.battle_talk.enabled = false # its own test
	shell.start_scenario("default")
	for frame in 900:
		await process_frame
		if shell.lab != null and shell.lab.ready_for_input: break
	lab = shell.lab
	hud = shell.battlefield_hud
	await _frames(40)

func _frames(count: int) -> void:
	for i in count: await process_frame

func _press(cell: Vector2i) -> void:
	lab._click_world(lab.camera.unproject_position(lab.board.world(cell)))
	await _frames(2)

func _run() -> void:
	root.size = Vector2i(1920, 1080)
	await _open(Profile.DEFAULT)
	_check(not hud.visible and shell.top_hud.visible and shell.command_panel.visible, "another board keeps the old screen")
	_check(not lab.has_method("attack_forecast"), "another board keeps the old press order")
	shell.free()
	await _open(Profile.BF05_RIVER)
	_check(hud.visible and hud.k == 1.0, "the battlefield shows the new screen")
	for old in [shell.top_hud, shell.log_hud, shell.enemy_roster, shell.ally_roster, shell.actor_hud, shell.top_commands]: _check(not old.visible, "old panel hidden: " + old.name)
	_check(not shell.command_panel.panel.visible and not lab.unit_markers.visible, "old menu and markers hidden")
	_values()
	await _order()
	await _forecast()
	await _statuses()
	for size in [Vector2i(1920, 1080), Vector2i(1280, 720)]: await _sweep(size)
	shell.free()
	Profile.override = ""
	print("BATTLEFIELD_HUD checks=%d failures=%d" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)

func _values() -> void:
	for side in ["ally", "enemy"]:
		var total := 0
		for card in hud.state[side]:
			var unit = lab.queries.find_unit(card.id)
			_check(card.troops == unit.current_troops and card.most == unit.max_troops and card.name == unit.display_name, "card equals the engine: " + card.id)
			if card.here: total += unit.current_troops
		_check(hud.state[side + "_total"] == total, side + " total")
	_check(int(hud.state.momentum.ally) == lab.engine.battle_momentum.get_value("ally") and int(hud.state.round) == lab.engine.battle_round, "momentum and turn")

func _order() -> void:
	var actor = lab.engine.active_unit_state
	_check(hud.menu_open and lab.range_cells.is_empty(), "the menu opens on the acting unit")
	await _press(actor.grid_cell)
	_check(not lab.range_cells.is_empty() and not hud.menu_open, "pressing the unit shows the move cells")
	await _press(actor.grid_cell)
	_check(lab.range_cells.is_empty() and hud.menu_open, "pressing it again opens the menu")
	var goal := Vector2i(-1, -1)
	await _press(actor.grid_cell)
	for cell in lab.range_cells:
		if cell != actor.grid_cell: goal = cell
	await _press(goal)
	for frame in 400:
		await process_frame
		if lab.engine.current_phase == "facing_select": break
	await _frames(3)
	_check(actor.grid_cell == goal and lab.facing_ui.visible and not hud.menu_open and shell.command_panel.arrows.visible, "a move asks for the facing with the old arrows")
	lab.confirm_facing("up")
	await _frames(3)
	_check(hud.menu_open, "the menu opens where the unit moved")

func _forecast() -> void:
	var actor = lab.engine.active_unit_state
	var foe = null
	for unit in lab.queries.alive_units:
		if unit.side == "enemy" and lab.views[unit.unit_id].visible:
			foe = unit
			break
	for step in [Vector2i.RIGHT, Vector2i.UP, Vector2i.LEFT, Vector2i.DOWN]:
		var cell: Vector2i = actor.grid_cell + step
		if lab.board.valid(cell) and not lab.blocked_cells().has(cell) and not lab.queries.alive_units.any(func(u): return u.grid_cell == cell):
			foe.grid_cell = cell
			break
	lab._sync_views()
	await _press(foe.grid_cell)
	_check(lab.inspected_id == foe.unit_id and hud.state.rival.id == foe.unit_id and hud.state.person.ally, "pressing an enemy shows its values on the right, ours stay on the left")
	_check(hud.state.rival.troops == foe.current_troops, "the enemy's troops there are the engine's")
	await _press(foe.grid_cell)
	_check(lab.inspected_id.is_empty(), "again closes them")
	lab.request_attack()
	await _frames(2)
	_check(not hud.menu_open and lab.engine.current_phase == "attack_select", "attack closes the menu and shows the range")
	var pointer := InputEventMouseMotion.new()
	pointer.position = lab.camera.unproject_position(lab.board.world(foe.grid_cell))
	lab._unhandled_input(pointer)
	await _frames(2)
	_check(lab.attack_forecast().is_empty() and hud.state.rival.get("id", "") == foe.unit_id, "aiming at an enemy shows its general before any press")
	var away := InputEventMouseMotion.new()
	away.position = lab.camera.unproject_position(lab.board.world(actor.grid_cell))
	lab._unhandled_input(away)
	await _frames(2)
	_check(hud.state.rival.is_empty(), "off every enemy nobody is shown")
	var before: int = foe.current_troops
	await _press(foe.grid_cell)
	var forecast: Dictionary = lab.attack_forecast()
	_check(forecast.get("target") == foe.unit_id and foe.current_troops == before and lab.engine.current_phase == "attack_select", "the first press only forecasts")
	_check(hud.forecast_rect.has_area() and Rect2(Vector2.ZERO, root.size).encloses(hud.forecast_rect), "the forecast is in the window")
	seed(4242)
	var plain := randi()
	seed(4242)
	for i in 50: lab.attack_forecast()
	_check(randi() == plain and foe.current_troops == before, "forecasting uses no random number and changes nothing")
	await _press(foe.grid_cell)
	var dealt := -1
	for frame in 600:
		await process_frame
		if foe.current_troops != before:
			dealt = before - foe.current_troops
			break
	_check(dealt == int(forecast.damage), "the engine deals the forecast damage (%d, %d)" % [dealt, forecast.damage])
	for frame in 3000:
		await process_frame
		if lab.hud_command_panel_open(): break

func _statuses() -> void:
	var unit = lab.engine.active_unit_state
	unit.apply_status_effect("defense_up", 2, 12)
	unit.apply_status_effect("burn", 1, 1)
	unit.is_defending = true
	await _frames(3)
	var rows: Array = hud.state.person.status
	var by_id := {}
	for row in rows: by_id[row.id] = row
	_check(rows.size() == lab.engine._get_unit_status_display_entries(unit).size(), "every engine status is shown")
	_check(by_id.defense_up.good and by_id.defense_up.turns == unit.get_status_turns("defense_up") and not by_id.burn.good and by_id.defend.turns == 0, "good, bad and turns")
	for row in rows: _check(ResourceLoader.exists(hud.ART + row.art + ".png") and not str(row.name).is_empty(), "icon and name: " + row.id)
	unit.is_defending = false

func _sweep(size: Vector2i) -> void:
	root.size = size
	await _frames(2)
	var unit = lab.engine.active_unit_state
	var home: Vector2i = unit.grid_cell
	var blocked: Array = lab.blocked_cells()
	var shown := 0
	var fallback := 0
	for y in range(0, 20, 2):
		for x in range(0, 20, 2):
			var cell := Vector2i(x, y)
			if blocked.has(cell) or lab.queries.alive_units.any(func(u): return u != unit and u.grid_cell == cell): continue
			unit.grid_cell = cell
			lab._sync_views()
			for zoom in [24.0, 38.0, 60.0]:
				lab.zoom = zoom
				lab.focus = lab.board.world(cell)
				await _frames(2)
				if not hud.menu_open: continue
				shown += 1
				if hud.menu_side == "panel": fallback += 1
				var view := Rect2(Vector2.ZERO, size)
				for button in hud.command_buttons: _check(view.encloses(Rect2(button.position, button.size)), "menu in the window %s zoom %s %s" % [cell, zoom, hud.menu_side])
				if hud.menu_side == "panel": continue
				for id in hud.plates:
					if id == unit.unit_id: continue
					for button in hud.command_buttons:
						var centre: Vector2 = button.position + button.size * 0.5
						var body: Rect2 = hud.plates[id].unit
						_check(centre.distance_to(centre.clamp(body.position, body.end)) >= hud.ARC_RADIUS * hud.k - 1.0, "menu clear of %s at %s" % [id, cell])
	unit.grid_cell = home
	lab._sync_views()
	_check(shown > 60, "the sweep saw the menu (%d)" % shown)
	print("[BF_HUD] sweep %s: shown %d, square fallback %d" % [size, shown, fallback])
