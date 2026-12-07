extends SceneTree

# Queue 58 report table 4: how long one turn end takes in a new game, before and after the 12 new factions.
# Real WorldMap.tscn, new game as 조선 ("player"), TURNS turn ends in a row (the player does nothing; a pending
# invasion is dropped so the turn loop keeps going, as tests/scripts/test_worldmap_placement_a.gd does).
# Measures only - nothing is optimised and nothing is asserted about the time.
#   godot --headless --path . --script res://tools/measure_ai_turn_time.gd
# Output: one line per turn and a summary line "[AI_TURN_TIME] summary ..." (wall-clock milliseconds).

const WORLDMAP_SCENE_PATH := "res://WorldMap.tscn"
const MANUAL_SAVE := "user://worldmap_manual_save.json"
const CHECKPOINT_SAVE := "user://worldmap_left_panel_state.json"
const TURNS := 10


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	var saved := {}
	for path in [MANUAL_SAVE, CHECKPOINT_SAVE]:
		saved[path] = FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else null
	var session := root.get_node("/root/GameSession")
	session.call("request_new_game", "player")
	change_scene_to_file(WORLDMAP_SCENE_PATH)
	for i in 20:
		await process_frame
	var main := current_scene
	var owners := {}
	var owned := 0
	for city_id in main.get("CITY_HUD_DATA"):
		var owner_id := str((main.call("_get_city_hud_entry", city_id) as Dictionary).get("owner", ""))
		if not owner_id.is_empty():
			owners[owner_id] = true
			owned += 1
	var factions := owners.size()
	var ai_factions := maxi(factions - 1, 1)
	var state: Dictionary = main.get("_player_state")
	var start_turn := int(state.get("turn_number", 1))
	var times: Array[float] = []
	for i in TURNS:
		var turn_controller = main.call("_ensure_turn_controller")
		state = main.get("_player_state")
		state["pending_invasion_event"] = {}
		var started := Time.get_ticks_usec()
		turn_controller.call("request_end_turn")
		turn_controller.call("finish_enemy_turn")
		var elapsed := float(Time.get_ticks_usec() - started) / 1000.0
		(main.get("_player_state") as Dictionary)["pending_invasion_event"] = {}
		main.call("_clear_pending_invasion_event_mvp")
		times.append(elapsed)
		print("[AI_TURN_TIME] turn %d: %.1f ms (%.2f ms per AI faction)" % [i + 1, elapsed, elapsed / ai_factions])
		await process_frame
	var total := 0.0
	var longest := 0.0
	for value in times:
		total += value
		longest = maxf(longest, value)
	var turns_played := int((main.get("_player_state") as Dictionary).get("turn_number", 1)) - start_turn
	print("[AI_TURN_TIME] summary factions=%d ai_factions=%d owned_cities=%d turns_played=%d total_ms=%.1f avg_turn_ms=%.1f max_turn_ms=%.1f avg_ms_per_ai_faction=%.2f"
			% [factions, ai_factions, owned, turns_played, total, total / TURNS, longest, total / TURNS / ai_factions])
	for path in saved:
		if saved[path] == null:
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		else:
			var file := FileAccess.open(path, FileAccess.WRITE)
			file.store_string(str(saved[path]))
			file.close()
	quit(0 if turns_played == TURNS else 1)
