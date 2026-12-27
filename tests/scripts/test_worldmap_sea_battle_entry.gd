extends SceneTree
# The worldmap's own attack Sabi -> Gaeseong opens as a battle at sea: the defending commander decides how many sail, the
# worldmap's commanders fight on ships; won, the soldiers left come home, Gaeseong keeps its owner and the garrison that stayed,
# the sea is ours for good, and the attack of a later turn lands. Then the commanders' choices one by one.
const WORLDMAP := "res://WorldMap.tscn"
const Profile := preload("res://scripts/battle3d/battle3d_board_profile.gd")
const Router := preload("res://scripts/battle3d/battle3d_battlefield_router.gd")
const Sea := preload("res://scripts/worldmap/naval_siege/sea_battle_service.gd")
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
	var garrison := int(map.call("_get_city_troops_for_battle_context", "gaeseong"))
	map.call("_confirm_player_attack_deployment", order)
	await _frames(1)
	var skip := InputEventKey.new()
	skip.pressed = true
	skip.keycode = KEY_ENTER
	map.call("_input", skip)
	await _frames(4)
	var shell := current_scene
	for i in 900:
		await process_frame
		if shell.lab != null and shell.lab.ready_for_input: break
	var lab: Node = shell.lab
	var sent: Dictionary = lab.engine.worldmap_battle_context.duplicate(true)
	var crews: Dictionary = sent.get("defender_troop_allocation", {})
	var sailed := 0
	for id in crews: sailed += int(crews[id])
	print("[SEA_BATTLE] note=", sent.get("sea_note", ""), " garrison=", garrison, " crews=", crews)
	_expect(bool(sent.get("sea_battle", false)) and sailed > 0 and sailed < garrison and sailed + int(sent.sea_ashore) == garrison, "part of the garrison sails (%d of %d)" % [sailed, garrison])
	_expect(lab.queries.alive_units.filter(func(u): return u.side == "enemy" and lab.views[u.unit_id].visible).size() == crews.size(), "one ship for each commander who sails")
	_expect(lab.ready_for_input and shell.worldmap_context_mode and Profile.current_id() == "bf14_estuary" and Profile.is_naval(), "ready on the sea between them")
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
	var after := int(map.call("_get_city_troops_for_battle_context", "gaeseong"))
	_expect(after >= int(sent.sea_ashore) and after <= garrison, "the garrison that stayed is still there (%d of %d)" % [after, int(sent.sea_ashore)])
	var now_state: Dictionary = map.get("_player_state")
	_expect(Sea.holder(now_state, "sabi", "gaeseong") == "baekje_faction", "the sea is ours")
	_expect(not Sea.block_reason(now_state, "sabi", "gaeseong").is_empty(), "the landing is not for the same turn")
	var again: Dictionary = sent.duplicate(true)
	for key in ["sea_battle", "sea_note"]: again.erase(key)
	for later in [1, 40]:
		now_state["turn_number"] = int(now_state.get("turn_number", 1)) + later
		_expect(Sea.block_reason(now_state, "sabi", "gaeseong").is_empty() and Sea.prepare(again, now_state, false).get("sea_port", false), "%d turns on, the sea is still ours; Wang Geon, a general of the sea, bars his harbour" % later)
	var kept: Dictionary = map.call("_serialize_worldmap_state")
	map.call("_apply_worldmap_state", kept)
	_expect(Sea.holder(map.get("_player_state"), "gaeseong", "sabi") == "baekje_faction", "a save keeps it")
	Sea.settle({"sea_battle": true, "winner": "defender", "attacker_city_id": "sabi", "defender_city_id": "gaeseong", "attacker_owner": "baekje_faction", "defender_owner": "x"}, now_state)
	_expect(Sea.holder(now_state, "sabi", "gaeseong") == "x" and Sea.prepare(again, now_state, false).has("sea_battle"), "beaten there, it is theirs and we fight for it again")
	_expect(not Sea.prepare(again, now_state, true).has("sea_battle"), "nobody's city has no ships")
	for id in allocation: _expect((map.call("_get_city_stationed_hero_ids_for_battle_context", "sabi") as Array).has(id), "%s is home" % id)
	print("[SEA_BATTLE] sent=", total, " home=", home, " gaeseong before=", sent.defender_troops, " after=", map.call("_get_city_troops_for_battle_context", "gaeseong"))
	_choices()
	_routes()
	_port()
	_finish()

func _port() -> void:
	var many := Sea.fleet_plan({"defender_main_hero_ids": ["jang_bo_go", "lu_bu"], "defender_governor_id": "jang_bo_go", "defender_troops": 10000, "attacker_troops": 300, "defender_heroes": [{"hero_id": "jang_bo_go", "display_name": "장보고", "command_limit": 1000}, {"hero_id": "lu_bu", "display_name": "여포", "command_limit": 500}]})
	_expect(many.crews == {"jang_bo_go": 1000, "lu_bu": 500}, "nobody leads more than his rank allows %s" % many.crews)
	# our own sea: a general of the sea or a hot one stops the landing off the harbour once, the others wait in the castle
	var state := {"turn_number": 5, "player_faction_id": "me", "held_seas": {"jeju|naju": {"owner": "me", "from": 1}}}
	for row in [["jang_bo_go", true], ["lu_bu", true], ["gang_gam_chan", false], ["cao_cao", false]]:
		var context := {"type": "attack", "source": "player_attack", "mode": "manual", "source_city_id": "naju", "target_city_id": "jeju", "attacker_city_id": "naju", "defender_city_id": "jeju", "attacker_faction_id": "me", "attacker_owner": "me", "defender_owner": "foe",
			"attacker_troops": 500, "defender_troops": 600, "defender_governor_id": row[0], "defender_main_hero_ids": [row[0]], "defender_heroes": [{"hero_id": row[0], "display_name": row[0]}]}
		var next: Dictionary = Sea.prepare(context, state, false)
		_expect(bool(next.get("sea_port", false)) == row[1] and Router.profile_for(next) == ("bf15_harbor" if row[1] else "bf16_beach"), "%s at his harbour (%s)" % [row[0], Router.profile_for(next)])
		if not row[1]: continue
		var after: Dictionary = state.duplicate(true)
		var result := {"sea_battle": true, "sea_port": true, "sea_won": true, "winner": "", "attacker_city_id": "naju", "defender_city_id": "jeju", "attacker_owner": "me", "defender_owner": "foe"}
		Sea.settle(result, after)
		_expect(not Sea.block_reason(after, "naju", "jeju").is_empty(), "beaten there, the landing is for the next turn")
		after.turn_number = 6
		_expect(Router.profile_for(Sea.prepare(context, after, false)) == "bf16_beach", "then it lands")
		Sea.settle({"winner": "defender", "attacker_city_id": "naju", "defender_city_id": "jeju"}, after)
		_expect(Router.profile_for(Sea.prepare(context, after, false)) == "bf15_harbor", "the landing thrown back, he comes out again")
		var lost: Dictionary = state.duplicate(true)
		result.merge({"sea_won": false, "winner": "defender"}, true)
		Sea.settle(result, lost)
		_expect(Sea.holder(lost, "naju", "jeju") == "me", "lost off the harbour, the sea stays ours")

func _routes() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Router.CITIES))
	var heroes := [{"hero_id": "yi_sun_sin", "display_name": "이순신"}, {"hero_id": "lu_bu", "display_name": "여포"}, {"hero_id": "gang_gam_chan", "display_name": "강감찬"}]
	var changed := []
	for pair in data.roads:
		for way in [[pair[0], pair[1]], [pair[1], pair[0]]]:
			var march := {"type": "attack", "source": "player_attack", "mode": "manual", "source_city_id": way[0], "target_city_id": way[1], "attacker_troops": 500, "defender_troops": 600, "defender_governor_id": "yi_sun_sin",
				"defender_main_hero_ids": ["yi_sun_sin", "lu_bu", "gang_gam_chan"], "defender_hero_ids": ["yi_sun_sin", "lu_bu", "gang_gam_chan"], "defender_heroes": heroes}
			if Sea.prepare(march, {"turn_number": 5}, false) != march: changed.append(way)
	_expect(data.roads.size() >= 100 and changed.is_empty(), "an attack by road is left exactly as it was (%d of %d changed)" % [changed.size(), data.roads.size() * 2])
	for pair in data.sea_routes:
		for way in [[pair[0], pair[1]], [pair[1], pair[0]]]:
			var context := {"type": "attack", "source": "player_attack", "mode": "manual", "source_city_id": way[0], "target_city_id": way[1]}
			_expect(Router.profile_for(context) == "bf16_beach", "%s -> %s lands on the beach" % way)
			context["sea_battle"] = true
			_expect(Profile.NAVAL.has(Router.profile_for(context)), "%s -> %s has its sea" % way)

func _choices() -> void:
	# [commander, his soldiers, ours, least share, most share]
	for row in [["jang_bo_go", 1000, 800, 0.7, 0.9], ["zhou_yu", 1000, 300, 0.6, 0.9], ["gang_gam_chan", 1000, 3000, 0.0, 0.0], ["gang_gam_chan", 1000, 100, 0.25, 0.45], ["lu_bu", 1000, 5000, 0.4, 0.5], ["zhang_fei", 1000, 5000, 0.4, 0.5]]:
		var plan: Dictionary = Sea.fleet_plan({"defender_main_hero_ids": [row[0]], "defender_governor_id": row[0], "defender_troops": row[1], "attacker_troops": row[2], "defender_heroes": [{"hero_id": row[0], "display_name": row[0]}]})
		var share: float = float(plan.crews.get(row[0], 0)) / float(row[1])
		print("[SEA_BATTLE] ", row, " -> ", share, " ", plan.note)
		_expect(share >= row[3] and share <= row[4] and not str(plan.note).is_empty(), "%s sends %.2f" % [row[0], share])

func _finish() -> void:
	Router.allow_headless = false
	print("[SEA_BATTLE] checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)
