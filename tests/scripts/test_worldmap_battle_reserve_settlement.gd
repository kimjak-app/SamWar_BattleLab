extends SceneTree
# Soldiers whose commander has not arrived yet are not casualties (769): a real worldmap attack Sabi -> Gaeseong (five defenders,
# two of them reinforcements) left at once costs nobody anything; with one deployed defender beaten only his soldiers are lost.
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
		push_error("[RESERVE] FAIL " + tag)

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
	var before := int(map.call("_get_city_troops_for_battle_context", "sabi"))
	var garrison := int(map.call("_get_city_troops_for_battle_context", "gaeseong"))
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
	var engine: Node = lab.engine
	var crews: Dictionary = engine.worldmap_battle_context.defender_troop_allocation
	var all := 0
	for id in crews: all += int(crews[id])
	var deployed: Array = engine.call("_get_deployed_unit_states_for_side", "enemy")
	_expect(crews.size() == 5 and deployed.size() == 3, "five defenders, three on the field (%d, %d)" % [crews.size(), deployed.size()])
	var beaten = deployed[2]
	var hero := String(engine.call("_get_hero_id_for_unit_state", beaten))
	var hp: int = beaten.current_hp
	beaten.current_hp = 0
	var outcome: Dictionary = engine.call("_calculate_player_attack_troop_outcome_from_units", "enemy", crews, false, "gaeseong")
	_expect(outcome.survivors == all - int(crews[hero]) and outcome.wounded + outcome.dead == int(crews[hero]), "only the beaten commander's %d are lost (%s)" % [int(crews[hero]), outcome])
	var alive: Array = engine.call("_get_surviving_general_ids_for_side", "enemy")
	_expect(alive.size() == 4 and not alive.has(hero), "the two who have not arrived are among the survivors")
	beaten.current_hp = hp
	await _frames(4)
	shell.retreat()
	await _frames(20)
	map = current_scene
	_expect(map.scene_file_path == WORLDMAP, "back on the worldmap")
	_expect(int(map.call("_get_city_troops_for_battle_context", "gaeseong")) == garrison, "Gaeseong still has %d (%d)" % [garrison, int(map.call("_get_city_troops_for_battle_context", "gaeseong"))])
	_expect(int(map.call("_get_city_troops_for_battle_context", "sabi")) == before, "Sabi still has %d (%d)" % [before, int(map.call("_get_city_troops_for_battle_context", "sabi"))])
	_finish()

func _finish() -> void:
	Router.allow_headless = false
	print("[RESERVE] checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)
