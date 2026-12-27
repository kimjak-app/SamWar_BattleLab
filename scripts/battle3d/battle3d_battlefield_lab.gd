extends "res://scripts/battle3d/battle3d_engine_play.gd"
## The 3D battle on a drawn battlefield (658): the engine-play lab with the confirmed press order. Commands and rules stay
## the lab's own; this only decides when a press is handed on, and reads three engine calculations for the forecast.
##   unit -> move cells; the same unit again -> its menu (the range closes); enemy in range -> forecast; again -> attack

const RANGE_ORANGE := Color("e08a55")
const START_ZOOM := 38.0 # the confirmed screen's unit size; the wheel still goes out to the whole board
const TARGET_GOLD := Color("ffe08a")
var inspected_id := "" # the unit whose values the HUD shows instead of the acting one ("" = the acting one)
var inspected_turn := ""
var forecast_id := "" # the enemy whose forecast is open: the next press on it attacks


func _init() -> void:
	zoom = START_ZOOM


## Show a unit's values (either side); the same unit again, or the next actor, goes back to the acting one. No command.
func inspect(unit_id: String) -> void:
	inspected_id = "" if unit_id == inspected_id or unit_id == hud_active_unit_id() else unit_id
	inspected_turn = "%d:%s" % [current_round, hud_active_unit_id()]


func _process(delta: float) -> void:
	super._process(delta)
	if not inspected_id.is_empty() and inspected_turn != "%d:%s" % [current_round, hud_active_unit_id()]: inspected_id = ""


## Off every enemy the pointer aims at nobody; a forecast that is open keeps its own.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and engine != null and engine.get("current_phase") == "attack_select": target_id = forecast_id
	super._unhandled_input(event)


func _click_world(pos: Vector2) -> void:
	if ready_for_input and engine.get("current_phase") == "ally_turn" and not _input_locked():
		var pressed: Vector2i = projection.world_to_grid_from_ray(camera.project_ray_origin(pos), camera.project_ray_normal(pos))
		for unit in queries.alive_units:
			if unit.side == "enemy" and unit.grid_cell == pressed and views[unit.unit_id].visible:
				inspect(unit.unit_id)
				return
		inspected_id = ""
	if ready_for_input and engine.get("current_phase") == "ally_turn" and not range_cells.is_empty() and not _input_locked():
		var active = engine.get("active_unit_state")
		if active != null and projection.world_to_grid_from_ray(camera.project_ray_origin(pos), camera.project_ray_normal(pos)) == active.grid_cell:
			_clear_range()
			_sync_views()
			return
	super._click_world(pos)


func _click_attack_cell(cell: Vector2i) -> void:
	for candidate in engine.call("_get_alive_enemy_units"):
		if candidate.grid_cell != cell or candidate.unit_id == forecast_id: continue
		if not engine.call("is_unit_in_attack_range", engine.get("active_unit_state"), candidate): continue
		forecast_id = candidate.unit_id
		target_id = forecast_id
		_mark_targets()
		_sync_views()
		return
	super._click_attack_cell(cell)


func _show_attack_range() -> void:
	super._show_attack_range()
	var active = engine.get("active_unit_state")
	if active == null: return
	for child in range_view.get_children():
		range_view.remove_child(child)
		child.queue_free()
	for cell in attack_cells:
		if cell != active.grid_cell and board.valid(cell): range_view.add_child(MoveMarks.cell_outline(board, cell, RANGE_ORANGE))
	_mark_targets()


func _mark_targets() -> void:
	for child in target_marks.get_children():
		target_marks.remove_child(child)
		child.queue_free()
	for id in valid_target_ids:
		var unit = queries.find_unit(id)
		if unit != null: target_marks.add_child(MoveMarks.cell_outline(board, unit.grid_cell, TARGET_GOLD if id == forecast_id else Color("ff5a3c")))


func _clear_attack_range() -> void:
	forecast_id = ""
	super._clear_attack_range()


## The engine's own damage calculation for the acting ally's basic attack ({} = no forecast open). Nothing is changed and
## no random number is used: the same three functions the engine's attack and AI scoring call.
func attack_forecast() -> Dictionary:
	if forecast_id.is_empty() or engine.get("current_phase") != "attack_select": return {}
	var actor = engine.get("active_unit_state")
	var target = queries.find_unit(forecast_id)
	if actor == null or target == null or not target.is_alive(): return {}
	var angle: String = engine.call("_get_attack_angle_type", actor, target)
	var hits := int(engine.call("_get_auto_damage_for_actor_against_target", actor, target))
	var out := {"actor": String(actor.unit_id), "target": forecast_id, "angle": angle, "defending": target.is_defending,
		"angle_rate": float(engine.call("_get_attack_angle_damage_multiplier", angle)),
		"damage": mini(hits, int(target.current_troops)), "troops": int(target.current_troops)}
	if target.max_hull > 0:
		var blow: Dictionary = target.split_damage(hits, actor)
		out.merge({"hull": target.current_hull, "hull_loss": blow.hull, "crew_loss": blow.crew})
	return out


## Turns until a unit that is not on the board yet arrives, by the engine's own two rules (slot 01: turn 2, slot 02: the
## arrival round of its city); -1 = it is not part of this battle.
func arrival_turns(unit_id: String) -> int:
	var unit := _hud_unit(unit_id)
	if unit == null or not unit.is_alive() or not bool(engine.call("_is_unit_state_active_by_capacity_slot", unit)): return -1
	var slot := String(engine.call("_get_capacity_slot_id_for_unit_state", unit))
	var due := 2 if slot.ends_with("reinforce_01") else int(engine.call("_get_city_reinforcement_arrival_round", slot))
	return maxi(0, due - current_round) if due > 0 else -1
