extends SceneTree

# Queue 76 report table: population and troops of every AI faction over TURNS real turn ends (the player does nothing).
# Real WorldMap.tscn, new game as 조선, seed 76. Measures only - nothing is asserted.
#   godot --headless --path . --script res://tools/measure_ai_conscript_pop_76.gd
#   AI_MIN_POPULATION=4000 godot ...   (tries another ai_conscript.min_population without touching the tuning file)
#   AI_REDIRECT=0 (ai_conscript.redirect_when_blocked off), AI_SIM_TURNS=30 (default)
#   POP_REGEN_RATE=0.03 (queue 79: tries another population.regen_rate; 0 = no regrowth, the queue 76 table)
# Output: "[AI_POP_76] ..." lines: one a turn, one a faction, and a summary.

const WORLDMAP_SCENE_PATH := "res://WorldMap.tscn"
const MANUAL_SAVE := "user://worldmap_manual_save.json"
const CHECKPOINT_SAVE := "user://worldmap_left_panel_state.json"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	var turns := int(OS.get_environment("AI_SIM_TURNS")) if not OS.get_environment("AI_SIM_TURNS").is_empty() else 30
	var saved := {}
	for path in [MANUAL_SAVE, CHECKPOINT_SAVE]:
		saved[path] = FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else null
	root.get_node("/root/GameSession").call("request_new_game", "player")
	change_scene_to_file(WORLDMAP_SCENE_PATH)
	for i in 20:
		await process_frame
	var main := current_scene
	if not OS.get_environment("AI_MIN_POPULATION").is_empty():
		var tuning := WorldMapOfficerDispatch.tuning()
		var block: Dictionary = tuning.get("ai_conscript", {})
		block["min_population"] = int(OS.get_environment("AI_MIN_POPULATION"))
		tuning["ai_conscript"] = block
	WorldMapAiOfficerTurn.set_seed(main, 76)
	seed(76)
	if not OS.get_environment("AI_REDIRECT").is_empty():
		var tuning2 := WorldMapOfficerDispatch.tuning()
		var block2: Dictionary = tuning2.get("ai_conscript", {})
		block2["redirect_when_blocked"] = int(OS.get_environment("AI_REDIRECT"))
		tuning2["ai_conscript"] = block2
	if not OS.get_environment("POP_REGEN_RATE").is_empty():
		var tuning3 := WorldMapOfficerDispatch.tuning()
		var block3: Dictionary = tuning3.get("population", {})
		block3["regen_rate"] = float(OS.get_environment("POP_REGEN_RATE"))
		tuning3["population"] = block3
	print("[AI_POP_76] min_population=%d redirect=%s population_per_troop=%d turns=%d regen_rate=%s" % [WorldMapAiOfficerTurn.min_population(), str(WorldMapAiOfficerTurn.redirect_when_blocked()), WorldMapMilitaryController.get_population_per_troop(), turns, str(WorldMapPopulationRegen.regen_rate())])
	var player := str(main.call("_get_current_player_faction_id"))
	var stats := {}          # faction -> {pop_min, pop_max, troops_min, troops_max, first_blocked, blocked_turns, raised}
	_sample(main, player, stats, 0)
	var blocked_by_turn: Array[int] = []
	for i in turns:
		var state: Dictionary = main.get("_player_state")
		var turn := int(state.get("turn_number", 1))
		state["pending_invasion_event"] = {}
		var started := Time.get_ticks_msec()
		var turn_controller = main.call("_ensure_turn_controller")
		turn_controller.call("request_end_turn")
		turn_controller.call("finish_enemy_turn")
		(main.get("_player_state") as Dictionary)["pending_invasion_event"] = {}
		main.call("_clear_pending_invasion_event_mvp")
		(main.get("_player_state") as Dictionary)["t03_automatic_battle_reports"] = []
		var result := WorldMapAiOfficerTurn.last_result(main)
		var blocked_factions := {}
		var stalled_factions := {}
		var raised := 0
		var spent := 0
		for row in result.get("population", []):
			var faction_id := str(row.faction_id)
			var entry: Dictionary = stats.get(faction_id, _blank())
			if bool(row.blocked):
				blocked_factions[faction_id] = true
				if str(row.get("redirected_to", "")).is_empty():   # the faction raised nothing this turn
					stalled_factions[faction_id] = true
					entry["blocked_turns"] = int(entry.blocked_turns) + 1
					if int(entry.first_blocked) == 0:
						entry["first_blocked"] = turn
			else:
				entry["raised"] = int(entry.raised) + int(row.amount)
				raised += int(row.amount)
				spent += int(row.population_before) - int(row.population_after)
			stats[faction_id] = entry
		blocked_by_turn.append(stalled_factions.size())
		_sample(main, player, stats, turn)
		var invasion := WorldMapAiInvasionPolicy.last_result(main)
		var regrown := 0   # queue 79: the people the turn end gave back, over every city
		var gains: Dictionary = WorldMapPopulationRegen.ledger(main).get("gains", {})
		for city_id in gains:
			regrown += int(gains[city_id])
		print("[AI_POP_76] turn %d: %d ms, raised %d troops, population -%d +%d (%d cities grew), factions with a city below the floor %d, factions that raised nothing %d, invasions %d" % [turn, Time.get_ticks_msec() - started, raised, spent, regrown, gains.size(), blocked_factions.size(), stalled_factions.size(), (invasion.get("automatic", []) as Array).size() if int(invasion.get("turn", 0)) == turn else 0])
	var ids: Array = stats.keys()
	ids.sort()
	var stopped_by_20 := 0
	var stopped_by_end := 0
	for faction_id in ids:
		var entry: Dictionary = stats[faction_id]
		if int(entry.first_blocked) > 0:
			stopped_by_end += 1
			if int(entry.first_blocked) <= 20:
				stopped_by_20 += 1
		print("[AI_POP_76] faction %s | population %d ~ %d | troops %d ~ %d | raised %d | first blocked turn %s | blocked turns %d" % [faction_id, int(entry.pop_min), int(entry.pop_max), int(entry.troops_min), int(entry.troops_max), int(entry.raised), str(entry.first_blocked) if int(entry.first_blocked) > 0 else "-", int(entry.blocked_turns)])
	print("[AI_POP_76] summary min_population=%d factions=%d blocked_within_20_turns=%d blocked_within_%d_turns=%d blocked_factions_by_turn=%s" % [WorldMapAiOfficerTurn.min_population(), ids.size(), stopped_by_20, turns, stopped_by_end, str(blocked_by_turn)])
	for path in saved:
		if saved[path] == null:
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		else:
			var file := FileAccess.open(path, FileAccess.WRITE)
			file.store_string(str(saved[path]))
			file.close()
	quit(0)


func _blank() -> Dictionary:
	return {"pop_min": -1, "pop_max": 0, "troops_min": -1, "troops_max": 0, "first_blocked": 0, "blocked_turns": 0, "raised": 0}


func _sample(main: Node, player: String, stats: Dictionary, _turn: int) -> void:
	var population := {}
	var troops := {}
	for city_id in main.get("CITY_HUD_DATA"):
		var city: Dictionary = main.call("_get_city_hud_entry", city_id)
		var owner_id := str(main.call("_get_city_owner_id_for_battle_context", city_id))
		if owner_id.is_empty() or owner_id == player:
			continue
		population[owner_id] = int(population.get(owner_id, 0)) + int(city.get("population", 0))
		troops[owner_id] = int(troops.get(owner_id, 0)) + int(main.call("_get_city_troops_for_battle_context", city_id))
	for faction_id in population:
		var entry: Dictionary = stats.get(faction_id, _blank())
		entry["pop_min"] = int(population[faction_id]) if int(entry.pop_min) < 0 else mini(int(entry.pop_min), int(population[faction_id]))
		entry["pop_max"] = maxi(int(entry.pop_max), int(population[faction_id]))
		entry["troops_min"] = int(troops[faction_id]) if int(entry.troops_min) < 0 else mini(int(entry.troops_min), int(troops[faction_id]))
		entry["troops_max"] = maxi(int(entry.troops_max), int(troops[faction_id]))
		stats[faction_id] = entry
