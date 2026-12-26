extends SceneTree
# From the worldmap over the sea: Baekje sails from Sabi to Gaeseong (a sea route) and fights on the landing beach, with its own ships drawn up.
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
		push_error("[SEA_LANDING] FAIL " + tag)

func _frames(count: int) -> void:
	for i in count: await process_frame

func _run() -> void:
	Router.allow_headless = true
	root.get_node("GameSession").request_new_game("baekje_faction")
	change_scene_to_file(WORLDMAP)
	await _frames(4)
	var map := current_scene
	_expect(str(map.call("_get_current_player_faction_id")) == "baekje_faction", "a Baekje game")
	_expect(str(map.call("_get_city_owner_id_for_battle_context", "gaeseong")) != "baekje_faction", "Gaeseong is another nation's")
	# what a fleet needs is researched in the city it sails from
	var state: Dictionary = map.get("_player_state")
	var known: Dictionary = state.get("city_domestic_tech_completed", {})
	var city: Dictionary = known.get("sabi", {})
	for tech in ["naval_warship_building", "mil_siege_unit"]: city[tech] = true
	known["sabi"] = city
	state["city_domestic_tech_completed"] = known
	var heroes: Array = map.call("_get_available_player_attack_main_hero_ids", "sabi")
	_expect(not heroes.is_empty(), "heroes to send")
	heroes = heroes.slice(0, 3)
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
	var order := {"deployment_type": "attack", "mode": "manual", "source_city_id": "sabi", "target_city_id": "gaeseong", "selected_hero_ids": heroes,
		"attacker_troop_allocation": allocation, "attacker_food_type": kind, "attacker_food_amount": food, "attacker_carried_gold": int(cost.get("gold", 0)), "attacker_salt_amount": int(cost.get("salt", 0)),
		"supply_cost": {"food_type": kind, "food": food, "gold": int(cost.get("gold", 0)), "salt": int(cost.get("salt", 0)), kind: food}}
	var verdict: Dictionary = map.call("_validate_player_attack_deployment", order)
	_expect(bool(verdict.get("ok", false)), "the worldmap accepts the attack: %s" % verdict.get("message", ""))
	map.get("_player_state")["held_seas"] = {"gaeseong|sabi": {"owner": "baekje_faction", "from": 1, "port_beaten": true}} # won before, at sea and off the harbour: straight to the beach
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
	_expect(lab.ready_for_input and shell.worldmap_context_mode and Profile.current_id() == "bf16_beach", "the battle is ready on the beach")
	await _frames(4)
	var landed: Array = lab.find_children("LandingShip_*", "Node3D", true, false)
	_expect(landed.size() == 4 and Profile.battle_ships == "kr", "Korean ships lie on the beach (%d, %s)" % [landed.size(), Profile.battle_ships])
	for unit in lab.queries.alive_units:
		if lab.views[unit.unit_id].visible: _expect(not lab.blocked_cells().has(unit.grid_cell), "%s stands on open ground %s" % [unit.unit_id, unit.grid_cell])
	_finish()

func _finish() -> void:
	Router.allow_headless = false
	print("[SEA_LANDING] checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)
