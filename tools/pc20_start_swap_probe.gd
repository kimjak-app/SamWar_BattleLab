extends SceneTree
## Queue 49c: pc20 default deployment, as it is (A) and with the two sides' start cells swapped slot by slot (B: ally
## slot i stands on the enemy list's cell i and the other way round - main units with main units, reinforcements with
## reinforcements). Troops, heroes, reinforcement timing, terrain, AI and speed are the same; only the cells differ.
## A_inward (order section 4): layout A with every unit's first facing turned toward the inside of the board.
## The first loss also carries the engine's own log entry for it (attacker, angle, damage).
## Each layout is played by the engine's full auto (one press) for seeds 1..3, engine alone (no 3D), on the pc20 board
## with the cells the lab hands its engine blocked (the board profile's blocked types in terrain_types_pc20.json).
## An experiment tool: not a test, not in CI, changes no game file.
##
##   godot --headless --path . --script res://tools/pc20_start_swap_probe.gd
##
## Printed per battle ([START_SWAP] lines) and written as JSON to user://pc20_start_swap_probe.json:
##   spawn cells; the first frame a unit lost troops (round, unit, cell, loss, the nearest unit of the other side and
##   its cell = "first engagement"); result; round; auto steps used; troops left.
const Profile := preload("res://scripts/battle3d/battle3d_board_profile.gd")
const Host := preload("res://scripts/battle3d/battle3d_engine_host.gd")
const Board := preload("res://scripts/battle3d/lab_heightfield.gd")
const SEEDS := [1, 2, 3]
const SPEED := 4.0


func _initialize() -> void:
	run.call_deferred()


func blocked_cells() -> Array:
	var board = Board.new()
	var types: Array = Profile.blocked_types()
	var cells := []
	for y in range(board.PLAY_SIZE.y):
		for x in range(board.PLAY_SIZE.x):
			if types.has(board.terrain(Vector2i(x, y))): cells.append(Vector2i(x, y))
	return cells


func swap_sides(battle: Node) -> void:
	var by_side := {"ally": [], "enemy": []}
	for unit in battle.call("_get_all_unit_states_in_slot_order"):
		if unit != null and by_side.has(unit.side): by_side[unit.side].append(unit)
	var ally_cells: Array = by_side.ally.map(func(u): return u.grid_cell)
	var enemy_cells: Array = by_side.enemy.map(func(u): return u.grid_cell)
	for i in range(mini(by_side.ally.size(), by_side.enemy.size())):
		by_side.ally[i].set_grid_cell(enemy_cells[i])
		by_side.enemy[i].set_grid_cell(ally_cells[i])
	for unit in by_side.ally + by_side.enemy: battle.call("_sync_resumed_unit_markers_to_grid", unit)
	battle.call("_sync_demo_positions")


## Order section 4: A' = layout A with every unit's first facing turned toward the inside of the board (allies left,
## enemies right); cells, troops and AI as in A.
func face_inward(battle: Node) -> void:
	for unit in battle.call("_get_all_unit_states_in_slot_order"):
		if unit == null: continue
		unit.set("facing", "left" if unit.side == "ally" else "right")
		battle.call("_sync_resumed_unit_markers_to_grid", unit)
	battle.call("_sync_demo_positions")


## The first damage as the engine's own logs record it: the newest attack / skill-damage entry whose target is the unit
## that just lost troops (ally attacks: battle_action_event_log attack_resolved; enemy attacks: enemy_action_event_log
## enemy_attack_resolved; skills: tactic_event_log damage effects). {} when no log entry names that unit.
func first_damage_event(battle: Node, loser_id: String) -> Dictionary:
	for log_name in ["enemy_action_event_log", "battle_action_event_log", "tactic_event_log"]:
		var entries: Array = battle.get(log_name).export()
		for i in range(entries.size() - 1, -1, -1):
			var entry: Dictionary = entries[i]
			var target := str(entry.get("target_id", entry.get("target", "")))
			var is_damage := str(entry.get("kind", "")).ends_with("attack_resolved") or str(entry.get("effect_kind", "")) == "damage"
			if is_damage and target == loser_id:
				return {"log": log_name, "event": entry}
	return {}


func snapshot(battle: Node) -> Dictionary:
	var out := {}
	for unit in battle.get("all_battle_unit_states"):
		out[unit.unit_id] = {"side": unit.side, "cell": unit.grid_cell, "facing": str(unit.facing), "troops": int(unit.current_troops), "deployed": bool(battle.call("_is_unit_state_available_for_battle_slot", unit))}
	return out


func nearest_other(state: Dictionary, unit_id: String) -> Array:
	var best := ["", Vector2i(-1, -1), 1 << 30]
	for other_id in state:
		var other: Dictionary = state[other_id]
		if other.side == state[unit_id].side or other.troops <= 0 or not other.deployed: continue
		var gap: int = absi(other.cell.x - state[unit_id].cell.x) + absi(other.cell.y - state[unit_id].cell.y)
		if gap < int(best[2]): best = [other_id, other.cell, gap]
	return best


func play(layout: String, seed_value: int) -> Dictionary:
	var host = Host.new()
	root.add_child(host)
	await host.initialized
	var battle: Node = host.battle
	battle.get("battle_grid_controller").set_blocked_cells(blocked_cells())
	if layout == "B": swap_sides(battle)
	if layout == "A_inward": face_inward(battle)
	await process_frame
	var start := snapshot(battle)
	var record := {"layout": layout, "seed": seed_value, "spawn": {}, "spawn_facing": {}, "first_loss": {}, "limit": int(battle.call("_get_auto_battle_max_steps"))}
	for unit_id in start:
		record.spawn[unit_id] = [start[unit_id].cell.x, start[unit_id].cell.y]
		record.spawn_facing[unit_id] = start[unit_id].facing
	Engine.time_scale = SPEED
	seed(seed_value)
	battle.call("_toggle_full_auto_battle")
	var before := start
	var pending_loser := ""
	var pending_before_facing := ""
	var pending_frames := 0
	var used := 0
	var stopped_early := false
	for i in range(200000):
		await process_frame
		used = maxi(used, int(battle.get("auto_battle_step_count")))
		var now := snapshot(battle)
		if (record.first_loss as Dictionary).is_empty():
			for unit_id in now:
				if now[unit_id].troops < before[unit_id].troops:
					var other := nearest_other(now, unit_id)
					record.first_loss = {"round": int(battle.get("battle_round")), "unit": unit_id, "side": now[unit_id].side, "cell": [now[unit_id].cell.x, now[unit_id].cell.y],
						"loss": before[unit_id].troops - now[unit_id].troops, "nearest_other": other[0], "nearest_other_cell": [other[1].x, other[1].y], "cells_apart": other[2]}
					pending_loser = unit_id
					pending_before_facing = before[unit_id].facing
					break
		if not pending_loser.is_empty() and not (record.first_loss as Dictionary).has("engine_event") and pending_frames < 120:
			pending_frames += 1
			for unit_id in [pending_loser]:
				if true:
					var logged := first_damage_event(battle, unit_id)
					if not logged.is_empty():
						var event: Dictionary = logged.event
						var attacker_id := str(event.get("attacker_id", event.get("caster_id", event.get("unit_id", ""))))
						var angle := str(event.get("angle_type", ""))
						record.first_loss["engine_event"] = {"log": logged.log, "kind": str(event.get("kind", "")), "attacker": attacker_id, "target": unit_id, "angle": angle,
							"angle_multiplier": {"front": 1.0, "side": 1.15, "back": 1.3}.get(angle, 0.0), "damage_applied": event.get("damage_applied", event.get("value", event.get("amount", -1))),
							"attacker_cell": [now[attacker_id].cell.x, now[attacker_id].cell.y] if now.has(attacker_id) else [], "attacker_facing_now": now[attacker_id].facing if now.has(attacker_id) else "",
							"target_facing_now": now[unit_id].facing, "target_facing_before_frame": pending_before_facing, "frames_after_loss": pending_frames - 1, "raw": event}
					break
		before = now
		if battle.call("_get_battle_result_state") != "": break
		if not battle.get("is_full_auto_battle_enabled"):
			stopped_early = true
			break
	Engine.time_scale = 1.0
	var end := snapshot(battle)
	record["result"] = str(battle.call("_get_battle_result_state"))
	record["auto_stopped_early"] = stopped_early
	record["round"] = int(battle.get("battle_round"))
	record["steps"] = used
	record["troops_left"] = {}
	var left := {"ally": 0, "enemy": 0}
	var started := {"ally": 0, "enemy": 0}
	for unit_id in end:
		record.troops_left[unit_id] = end[unit_id].troops
		left[end[unit_id].side] += end[unit_id].troops
		started[start[unit_id].side] += start[unit_id].troops
	record["troops_left_by_side"] = left
	record["troops_at_start_by_side"] = started
	var iso = battle.get("_iso_grid_controller")
	host.free()
	if is_instance_valid(iso) and iso.get_parent() == null: iso.free()
	await process_frame
	print("[START_SWAP] %s | seed %d | result %s | round %d | steps %d / %d | first loss %s | troops left ally %d / %d, enemy %d / %d" % [layout, seed_value, record.result, record.round, used, record.limit,
		JSON.stringify(record.first_loss), left.ally, started.ally, left.enemy, started.enemy])
	return record


func run() -> void:
	Profile.override = Profile.PC20
	var records := []
	for layout in ["A", "A_inward", "B"]:
		for seed_value in SEEDS:
			records.append(await play(layout, seed_value))
	for record in records:
		if int(record.seed) == SEEDS[0]: print("[START_SWAP] %s spawn %s facing %s" % [record.layout, JSON.stringify(record.spawn), JSON.stringify(record.spawn_facing)])
	var file := FileAccess.open("user://pc20_start_swap_probe.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(records, "  "))
	file.close()
	print("[START_SWAP] written ", ProjectSettings.globalize_path("user://pc20_start_swap_probe.json"))
	Profile.override = ""
	quit(0)
