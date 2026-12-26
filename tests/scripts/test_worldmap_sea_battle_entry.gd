extends SceneTree
# A battle at sea before the landing: the worldmap context of Sabi -> Gaeseong with "sea_battle", fought off the harbour with
# the worldmap's commanders on ships, then settled: the soldiers left come home and Gaeseong keeps its owner.
const WORLDMAP := "res://WorldMap.tscn"
const Profile := preload("res://scripts/battle3d/battle3d_board_profile.gd")
const Router := preload("res://scripts/battle3d/battle3d_battlefield_router.gd")
const CONTEXT := "samwar_worldmap_battle_context"
const RESULT := "samwar_worldmap_battle_result"
var checks := 0
var failures := 0

func _initialize() -> void: call_deferred("_run")

func _expect(ok: bool, tag: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("[SEA_BATTLE] FAIL " + tag)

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
	Router.allow_headless = false # keep the map from opening the landing: only its context is wanted
	map.call("_confirm_player_attack_deployment", order)
	await _frames(1)
	var skip := InputEventKey.new()
	skip.pressed = true
	skip.keycode = KEY_ENTER
	map.call("_input", skip)
	for i in 5:
		if Engine.has_meta(CONTEXT): break
		await process_frame
	_expect(Engine.has_meta(CONTEXT), "the worldmap hands a context over")
	if not Engine.has_meta(CONTEXT):
		_finish()
		return
	var context: Dictionary = Engine.get_meta(CONTEXT)
	context["sea_battle"] = true
	Router.allow_headless = true
	_expect(Router.profile_for(context) == "bf15_harbor" and Router.scene_for(context, "x") == Router.SHELL_SCENE, "a battle at sea opens the harbour")
	Engine.set_meta(CONTEXT, context)
	var sent: Dictionary = context.duplicate(true)
	change_scene_to_file(Router.SHELL_SCENE)
	await _frames(4)
	var shell := current_scene
	for i in 900:
		await process_frame
		if shell.lab != null and shell.lab.ready_for_input: break
	var lab: Node = shell.lab
	_expect(lab.ready_for_input and shell.worldmap_context_mode and Profile.current_id() == "bf15_harbor" and Profile.is_naval(), "ready off the harbour")
	var blocked := {}
	for cell in lab.blocked_cells(): blocked[cell] = true
	for unit in lab.queries.alive_units:
		_expect(unit.unit_type in ["panokseon", "turtle_ship"] and unit.domain == "naval", "%s sails on a Korean ship (%s)" % [unit.unit_id, unit.unit_type])
		_expect(not blocked.has(unit.grid_cell), "%s is on the water" % unit.unit_id)
		var hero := String(lab.engine.call("_get_hero_id_for_unit_state", unit))
		if allocation.has(hero): _expect(unit.side == "ally" and unit.current_troops == int(allocation[hero]), "%s has his %d soldiers aboard" % [hero, unit.current_troops])
	seed(3)
	for unit in lab.queries.alive_units:
		if unit.side == "enemy": unit.current_troops = 1 # a sure victory: the settlement is under test
	lab.request_auto()
	for i in 90000:
		await process_frame
		if not lab.battle_result.is_empty(): break
	_expect(lab.battle_result == "victory", "won at sea (%s)" % lab.battle_result)
	await _frames(400)
	shell.return_to_worldmap()
	_expect(Engine.has_meta(RESULT) and bool(Engine.get_meta(RESULT).get("sea_won", false)), "the result says it was at sea")
	var home := int((Engine.get_meta(RESULT) as Dictionary).get("attacker_healthy_survivors", 0)) if Engine.has_meta(RESULT) else 0
	await _frames(20)
	map = current_scene
	_expect(map.scene_file_path == WORLDMAP, "back on the worldmap")
	_expect(str(map.call("_get_city_owner_id_for_battle_context", "gaeseong")) == str(sent.defender_owner), "Gaeseong keeps its owner")
	_expect(home > 0 and int(map.call("_get_city_troops_for_battle_context", "sabi")) == before - total + home, "the soldiers are home: %d = %d - %d + %d" % [int(map.call("_get_city_troops_for_battle_context", "sabi")), before, total, home])
	for id in allocation: _expect((map.call("_get_city_stationed_hero_ids_for_battle_context", "sabi") as Array).has(id), "%s is home" % id)
	print("[SEA_BATTLE] sent=", total, " home=", home, " gaeseong before=", sent.defender_troops, " after=", map.call("_get_city_troops_for_battle_context", "gaeseong"))
	_finish()

func _finish() -> void:
	Router.allow_headless = false
	print("[SEA_BATTLE] checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)
