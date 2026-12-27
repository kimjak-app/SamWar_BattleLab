extends SceneTree
# The whole road of the Hanseong trial: a new game as Baekje, a manual attack from Sabi (the one start city next to Hanseong) on Hanseong through the
# worldmap's own confirm step, the battle on bf05_river with the new screen, and the engine's retreat home.
const WORLDMAP := "res://WorldMap.tscn"
const Profile := preload("res://scripts/battle3d/battle3d_board_profile.gd")
const Router := preload("res://scripts/battle3d/battle3d_battlefield_router.gd")
var checks := 0
var failures := 0

func _initialize() -> void: call_deferred("_run")

func _expect(ok: bool, tag: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("[HANSEONG_ENTRY] FAIL " + tag)

func _frames(count: int) -> void:
	for i in count: await process_frame

func _shot(name: String) -> void:
	var folder := OS.get_environment("HANSEONG_SHOTS") # a windowed run may keep pictures
	if folder.is_empty() or DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(folder.path_join(name + ".jpg"), 0.92)

func _run() -> void:
	Router.allow_headless = true
	root.get_node("GameSession").request_new_game("baekje_faction")
	change_scene_to_file(WORLDMAP)
	await _frames(4)
	var map := current_scene
	_expect(str(map.call("_get_current_player_faction_id")) == "baekje_faction", "a Baekje game")
	_expect(str(map.call("_get_city_owner_id_for_battle_context", "hanseong")) != "baekje_faction", "Hanseong is another nation's")
	var heroes: Array = map.call("_get_available_player_attack_main_hero_ids", "sabi")
	_expect(not heroes.is_empty(), "heroes to send")
	var garrison := int(map.call("_get_city_troops_for_battle_context", "hanseong"))
	var garrison_heroes: int = map.call("_get_city_stationed_hero_ids_for_battle_context", "hanseong").size()
	heroes = heroes.slice(0, int(OS.get_environment("HANSEONG_HEROES")) if OS.has_environment("HANSEONG_HEROES") else 3)
	var each := mini(1200, int(int(map.call("_get_city_troops_for_battle_context", "sabi")) * 0.8 / maxi(1, heroes.size())))
	var allocation := {}
	var total := 0
	for id in heroes:
		allocation[id] = mini(each, int(map.call("_get_hero_command_limit_for_city_mvp", map.call("_get_hero_entry", id), "sabi")))
		total += allocation[id]
	var cost: Dictionary = map.call("_calculate_player_attack_supply_cost", total)
	var food := int(cost.get("food", 0))
	var kind := ""
	for type in ["rice", "barley", "seafood"]:
		if kind.is_empty() and int(map.call("_get_city_supply_resource_amount", "sabi", type)) >= food: kind = type
	_expect(not kind.is_empty(), "food for %d troops" % total)
	var order := {"deployment_type": "attack", "mode": "manual", "source_city_id": "sabi", "target_city_id": "hanseong", "selected_hero_ids": heroes,
		"attacker_troop_allocation": allocation, "attacker_food_type": kind, "attacker_food_amount": food, "attacker_carried_gold": int(cost.get("gold", 0)), "attacker_salt_amount": int(cost.get("salt", 0)),
		"supply_cost": {"food_type": kind, "food": food, "gold": int(cost.get("gold", 0)), "salt": int(cost.get("salt", 0)), kind: food}}
	var verdict: Dictionary = map.call("_validate_player_attack_deployment", order)
	_expect(bool(verdict.get("ok", false)), "the worldmap accepts the attack: %s" % verdict.get("message", ""))
	map.call("_confirm_player_attack_deployment", order)
	await _frames(1)
	var skip := InputEventKey.new()
	skip.pressed = true
	skip.keycode = KEY_ENTER
	map.call("_input", skip)
	await _frames(3)
	var shell := current_scene
	_expect(shell != null and shell.scene_file_path == Router.SHELL_SCENE, "the attack opens the 3D battlefield")
	if shell == null or shell.scene_file_path != Router.SHELL_SCENE:
		_finish()
		return
	for i in 900:
		await process_frame
		if shell.lab != null and shell.lab.ready_for_input: break
	var lab: Node = shell.lab
	_expect(lab.ready_for_input and shell.worldmap_context_mode and Profile.current_id() == Profile.BF05_RIVER, "the battle is ready on bf05")
	var context: Dictionary = lab.engine.worldmap_battle_context
	_expect(not context.has("sea_battle") and not context.has("sea_ashore") and int(context.defender_troops) == garrison and context.defender_hero_ids.size() == mini(5, garrison_heroes), "by road the whole garrison fights: %d of %d, %d commanders" % [int(context.defender_troops), garrison, context.defender_hero_ids.size()])
	await _frames(4)
	var hud = shell.battlefield_hud
	var talk = shell.battle_talk
	_expect(talk.spoken.size() == 2 and talk.spoken[0].kind == "start", "both sides speak first")
	if not OS.get_environment("HANSEONG_SHOTS").is_empty() and DisplayServer.get_name() != "headless":
		# A slow software renderer may be past the scene already: show the same people again, standing.
		talk._show({"kind": "start", "moment": "", "people": talk.spoken.map(func(row): return talk._person(row.id, row.text))})
		talk.scene.stage = "hold"
		for step in 2:
			talk.scene.step = step
			talk.scene.at = Time.get_ticks_msec() + 60000
			await _frames(2)
			await _shot("hanseong_start_lines_%d" % (step + 1))
	talk.skip()
	talk.skip()
	while not talk.scene.is_empty(): await process_frame
	await _frames(20)
	_expect(hud.visible and hud.state.names.ally == "백제" and hud.state.names.enemy == "조선", "both nations are named (%s, %s)" % [hud.state.names.ally, hud.state.names.enemy])
	var ours: Array = hud.state.ally
	_expect(ours.size() >= 1 and ours.all(func(card): return lab.queries.find_unit(card.id) != null), "our units are listed")
	var troops := 0
	for card in ours: troops += int(card.troops)
	print("[HANSEONG_ENTRY] sent %d heroes %d troops; screen %d units %d troops; enemy %d units %d" % [heroes.size(), total, ours.size(), troops, hud.state.enemy.size(), hud.state.enemy_total])
	var used := {}
	for unit in lab.queries.alive_units:
		if not lab.views[unit.unit_id].visible: continue
		_expect(not lab.blocked_cells().has(unit.grid_cell), "%s stands on open ground %s" % [unit.unit_id, unit.grid_cell])
		_expect(not used.has(unit.grid_cell), "one unit per cell %s" % [unit.grid_cell])
		used[unit.grid_cell] = true
		print("[HANSEONG_ENTRY] ", unit.side, " ", unit.unit_id, " ", unit.grid_cell)
	await _shot("hanseong_entry")
	_expect(hud.menu_open, "the command menu is open")
	_expect(not hud.top_buttons.retreat.disabled, "retreat is on")
	hud.top_buttons.retreat.pressed.emit()
	_expect(current_scene == shell and talk.scene.get("kind", "") == "retreat", "the general speaks before leaving")
	if not OS.get_environment("HANSEONG_SHOTS").is_empty() and DisplayServer.get_name() != "headless":
		talk.scene.stage = "hold"
		talk.scene.at = Time.get_ticks_msec() + 60000
		await _frames(2)
		await _shot("hanseong_retreat_line")
		talk.skip()
	for i in 3000:
		await process_frame
		if current_scene != null and current_scene.scene_file_path == WORLDMAP: break
	await _frames(3)
	_expect(current_scene != null and current_scene.scene_file_path == WORLDMAP, "retreat returns to the worldmap")
	_expect(Profile.battle_board == "", "the board is let go")
	_expect(int(current_scene.call("_get_city_troops_for_battle_context", "hanseong")) == garrison, "nobody fell at Hanseong (%d of %d)" % [int(current_scene.call("_get_city_troops_for_battle_context", "hanseong")), garrison])
	_expect((current_scene.call("_get_pending_battle_context_mvp") as Dictionary).is_empty(), "the battle is settled")
	_finish()

func _finish() -> void:
	Router.allow_headless = false
	print("[HANSEONG_ENTRY] checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)
