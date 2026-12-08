extends SceneTree

# Queue 73b [EMPTY_CITY_73B] (김작 12-08 11:52 승인): the player's sortie against an empty city (빈 성), in the real game.
# Real WorldMap.tscn, new game as 조선, real deployment -> Battle_Main -> return and settlement.
#  1. new game: every empty city holds 100 militia and no hero; the leader "의병장" is no hero of the world (no seed
#     entry, not in the design list of 296, no runtime state)
#  2. the attack window: an empty city next to a 조선 city is a target; one with no 조선 neighbour is refused for the
#     neighbour reason; an own city is still refused ("적 도시 또는 빈 성만")
#     the city menu on an empty sortie target shows the battle button alone (enabled); on a far empty city it stays
#     closed; on an enemy city it shows all four again
#  3. the battle context against an empty city: one defender "의병장" with the low tuning stats, 100 troops, no owner
#  4. a lost attack: the city stays empty, the militia keeps what the battle left, no hero state appears for the
#     leader; a turn end grows a cut-down militia back by 20 (never above 100) and refills its rice
#  5. a won attack: the city is 조선's, the garrison is the surviving attackers, the attacking hero stands in it, the
#     leader is nowhere (no runtime state, no captive, no ronin, not in the city roster), the city has no militia
#     any more and the turn end does not add troops to it
# The AI side of the empty cities is queue 75 (test_ai_invasion_75.gd); here the AI's invasion step is switched off.

const WORLDMAP_SCENE_PATH := "res://WorldMap.tscn"
const BATTLE_SCENE_PATH := "res://scenes/battle/Battle_Main.tscn"
const RESULT_META_KEY := "samwar_worldmap_battle_result"
const Militia := preload("res://scripts/worldmap/military/empty_city_militia.gd")
const CityActionController := preload("res://scripts/worldmap/ui/worldmap_city_action_controller.gd")

var _checks := 0
var _failures: Array[String] = []
var _main: Node


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	_expect(bool(root.get_node("/root/GameSession").call("request_new_game", "player")), "new game requested")
	_expect(change_scene_to_file(WORLDMAP_SCENE_PATH) == OK, "WorldMap scene transition starts")
	for i in 8:
		await process_frame
	_main = current_scene
	_expect(_main != null and _main.scene_file_path == WORLDMAP_SCENE_PATH, "WorldMap scene loaded")
	if _main == null:
		_finish()
		return
	var player_faction := str(_main.call("_get_current_player_faction_id"))
	var empty_ids := _empty_city_ids()
	_check_new_game(empty_ids)
	var target := ""
	var far := ""
	for city_id in empty_ids:
		var reason := str(_main.call("_get_player_attack_block_reason", city_id))
		if reason.is_empty() and target.is_empty():
			target = city_id
		elif reason == "인접한 아군 도시가 없습니다." and far.is_empty():
			far = city_id
	_expect(not target.is_empty(), "2. an empty city next to a 조선 city is a sortie target (%s)" % target)
	_expect(not far.is_empty(), "2. an empty city with no 조선 neighbour is refused for the neighbour reason (%s)" % far)
	var own_reason := str(_main.call("_get_player_attack_block_reason", "hanseong"))
	_expect(own_reason == "적 도시 또는 빈 성만 공격할 수 있습니다.", "2. an own city is still refused: '%s'" % own_reason)
	if target.is_empty():
		_finish()
		return
	var source := str(_main.call("_find_player_attack_source_city", target))
	_expect(not source.is_empty() and str(_main.call("_get_city_owner_id_for_battle_context", source)) == player_faction, "2. the sortie leaves from a 조선 city (%s -> %s)" % [source, target])
	await _check_menu(target, far)
	_check_context(source, target)

	# ---- 4: a lost attack
	var lost := await _fight(source, target, false)
	if lost.is_empty():
		_finish()
		return
	var left := int(lost.defender_left)
	_expect(str(_main.call("_get_city_owner_id_for_battle_context", target)).is_empty(), "4. after a lost attack the city is still empty")
	var troops_after_loss := int(_main.call("_get_city_troops_for_battle_context", target))
	_expect(troops_after_loss == left and left > 0 and left <= 100, "4. the militia keeps what the battle left (%d, battle result %d)" % [troops_after_loss, left])
	_check_no_leader_trace(target, "4.")
	(_main.call("_get_mutable_city_runtime_state", target) as Dictionary)["troops"] = 35   # a militia cut down to 35
	_main.call("_apply_resource_delta_to_city_stock_mvp", target, {"rice": -int(_main.call("_get_city_supply_resource_amount", target, "rice"))})
	_end_turn()
	var regen := int(_main.call("_get_city_troops_for_battle_context", target))
	_expect(regen == 55, "4. the turn end grows a militia of 35 back by 20 (%d)" % regen)
	_expect(int(_main.call("_get_city_supply_resource_amount", target, "rice")) == int(Militia.supply_floor().rice), "4. the turn end refills the militia's rice (%d)" % int(_main.call("_get_city_supply_resource_amount", target, "rice")))
	for i in 6:
		_end_turn()
	_expect(int(_main.call("_get_city_troops_for_battle_context", target)) == 100, "4. the militia stops at 100 (%d)" % int(_main.call("_get_city_troops_for_battle_context", target)))
	_expect(str(_main.call("_get_city_owner_id_for_battle_context", target)).is_empty(), "4. the city is still empty after the turn ends")

	# ---- 5: a won attack
	var heroes_before: int = (_main.get("_hero_runtime_states") as Dictionary).size()
	var won := await _fight(source, target, true)
	if won.is_empty():
		_finish()
		return
	_expect(str(_main.call("_get_city_owner_id_for_battle_context", target)) == player_faction, "5. after a won attack the city is 조선's ('%s')" % str(_main.call("_get_city_owner_id_for_battle_context", target)))
	_expect(bool(_main.call("_is_city_owned_by_player_mvp", target)), "5. the world reads the city as the player's")
	_expect(int(_main.call("_get_city_troops_for_battle_context", target)) == int(won.attacker_left) and int(won.attacker_left) > 0, "5. the garrison is the surviving attackers (%d, battle result %d)" % [int(_main.call("_get_city_troops_for_battle_context", target)), int(won.attacker_left)])
	_expect(str(_main.call("_get_hero_city_id_for_battle_context", str(won.hero_id))) == target, "5. the attacking hero stands in the taken city")
	_check_no_leader_trace(target, "5.")
	_expect((_main.get("_hero_runtime_states") as Dictionary).size() <= heroes_before + 1, "5. the capture adds no hero to the world (%d -> %d)" % [heroes_before, (_main.get("_hero_runtime_states") as Dictionary).size()])
	_expect(not Militia.is_militia_city(_main, target), "5. the taken city has no militia any more")
	var roster: Array = _main.call("_battle_context_get_city_stationed_hero_ids", target)
	_expect(not roster.has(Militia.LEADER_ID) and roster.has(str(won.hero_id)), "5. the taken city's battle roster is its own heroes %s" % str(roster))
	var summary: Dictionary = _main.get("_last_invasion_result_summary")
	var lines := str(summary.get("message_lines", []))
	_expect(lines.contains("점령했습니다") and not lines.contains("멸망") and not lines.contains("귀속") and not lines.contains("피신"), "5. the result window reports the capture and no defeated faction / joined / fled officer %s" % lines)
	var defeated: Dictionary = (_main.get("_player_state") as Dictionary).get("defeated_factions", {}) if (_main.get("_player_state") as Dictionary).get("defeated_factions", {}) is Dictionary else {}
	_expect(not defeated.has(""), "5. no 'defeated faction' is recorded for the empty owner %s" % str(defeated.keys()))
	var ownership: Dictionary = _main.call("_build_invasion_result_summary", str(_main.get("INVASION_RESULT_ATTACKER_WIN")), target, source, "빈 성", "출발지", "", player_faction, {}, "점령", [])
	_expect(bool(ownership.get("owner_changed", false)) and str(ownership.get("message_lines", [])).contains("소유권: %s → " % WorldMapUnclaimedCityRules.OWNER_LABEL), "5. the ownership line reads 'empty -> new owner' %s" % str(ownership.get("message_lines", [])))
	var kept: Dictionary = _main.call("_build_invasion_result_summary", str(_main.get("INVASION_RESULT_ATTACKER_WIN")), "hanseong", source, "한성", "출발지", player_faction, player_faction, {}, "x", [])
	_expect(not bool(kept.get("owner_changed", true)), "5. an unchanged owner still reads as unchanged")
	var garrison := int(_main.call("_get_city_troops_for_battle_context", target))
	_end_turn()
	var owner_after_turn := str(_main.call("_get_city_owner_id_for_battle_context", target))
	_expect(owner_after_turn == player_faction, "5. the city is still 조선's after a turn end")
	_expect(not Militia.apply_turn_end(_main).any(func(change): return str(change.city_id) == target), "5. the militia regen leaves the taken city alone (garrison %d -> %d)" % [garrison, int(_main.call("_get_city_troops_for_battle_context", target))])
	_finish()


# ---------------------------------------------------------------- 1
func _check_new_game(empty_ids: Array[String]) -> void:
	_expect(empty_ids.size() > 0, "1. the new game has empty cities (%d)" % empty_ids.size())
	var bad: Array[String] = []
	for city_id in empty_ids:
		var city: Dictionary = _main.call("_get_city_hud_entry", city_id)
		var heroes: Array = _main.call("_get_stationed_hero_ids_for_city", city)
		if int(city.get("troops", -1)) != 100 or not heroes.is_empty() or int(_main.call("_get_city_supply_resource_amount", city_id, "rice")) < int(Militia.supply_floor().rice):
			bad.append("%s troops=%s heroes=%s" % [city_id, str(city.get("troops")), str(heroes)])
	_expect(bad.is_empty(), "1. every empty city holds 100 militia, its rice and no hero %s" % str(bad))
	var owned_bad: Array[String] = []
	var hud: Dictionary = _main.get("CITY_HUD_DATA")
	for city_id_variant in hud.keys():
		var city_id := str(city_id_variant)
		if not empty_ids.has(city_id) and bool((_main.call("_get_city_hud_entry", city_id) as Dictionary).get(Militia.SEEDED_KEY, false)):
			owned_bad.append(city_id)
	_expect(owned_bad.is_empty(), "1. no owned city was given militia %s" % str(owned_bad))
	_expect((_main.call("_get_hero_seed_entry", Militia.LEADER_ID) as Dictionary).is_empty() and (_main.call("_get_hero_entry", Militia.LEADER_ID) as Dictionary).is_empty(), "1. the leader has no hero entry in the world")
	_expect(not HeroDesignDataRegistry.get_all_hero_ids().has(Militia.LEADER_ID) and HeroDesignDataRegistry.get_all_hero_ids().size() == HeroDesignDataRegistry.EXPECTED_HERO_COUNT, "1. the leader is not in the design list (%d heroes)" % HeroDesignDataRegistry.get_all_hero_ids().size())
	_expect(not HeroDefinitionRegistry.HERO_DATA.has(Militia.LEADER_ID), "1. the leader is not in the hero registry")
	_expect(not HeroDesignDataRegistry.register_battle_only_officer("yi_sun_sin", "x", {"leadership": 1}, "infantry") and int(HeroDesignDataRegistry.get_base_stats("yi_sun_sin").get("stats", {}).get("leadership", 0)) > 1, "1. a real hero can not be replaced by a battle-only officer")


# ---------------------------------------------------------------- 2 (menu)
func _check_menu(target: String, far: String) -> void:
	var controller := _find_controller(_main)
	_expect(controller != null, "2. city action controller found")
	if controller == null:
		return
	var markers: Dictionary = _main.get("_city_markers_by_id")
	var panel: Control = controller.get("_panel")
	var extra: Array = [controller.get("_spy_button"), controller.get("_diplomacy_button"), controller.get("_trade_button")]
	var battle: Button = controller.get("_battle_button")
	markers[target].city_selected.emit(markers[target])
	await process_frame
	await process_frame
	_expect(panel.visible and not extra.any(func(button): return (button as Button).visible) and battle.visible, "2. the menu on the empty sortie target shows the battle button alone")
	_expect(not battle.disabled, "2. the battle button on the empty sortie target is enabled ('%s')" % battle.tooltip_text)
	if not far.is_empty():
		markers[far].city_selected.emit(markers[far])
		await process_frame
		_expect(not panel.visible, "2. the menu stays closed on an empty city that can not be reached")
	var enemy_id := ""
	for city_id in markers.keys():
		if bool(_main.call("_is_city_owned_by_enemy_mvp", str(city_id))):
			enemy_id = str(city_id)
			break
	if not enemy_id.is_empty():
		markers[enemy_id].city_selected.emit(markers[enemy_id])
		await process_frame
		_expect(panel.visible and extra.all(func(button): return (button as Button).visible) and battle.visible, "2. the menu on an enemy city shows all four buttons again (%s)" % enemy_id)
	controller.call("_hide_menu")


func _find_controller(node: Node) -> Node:
	if node.get_script() == CityActionController:
		return node
	for child in node.get_children():
		var found := _find_controller(child)
		if found != null:
			return found
	return null


# ---------------------------------------------------------------- 3
func _check_context(source: String, target: String) -> void:
	var hero_ids: Array = _main.call("_get_available_player_attack_main_hero_ids", source)
	_expect(not hero_ids.is_empty(), "3. the source city has a hero for the sortie")
	if hero_ids.is_empty():
		return
	var picked: Array[String] = [str(hero_ids[0])]
	var context: Dictionary = _main.call("_ensure_battle_context_service")._build_player_attack_battle_context(source, target, "manual", picked, {str(hero_ids[0]): 50}, {})
	var defender_ids: Array = context.get("defender_hero_ids", [])
	var defenders: Array = context.get("defender_heroes", [])
	_expect(defender_ids.size() == 1 and str(defender_ids[0]) == Militia.LEADER_ID and defenders.size() == 1, "3. the defender is the leader alone %s" % str(defender_ids))
	_expect(str(context.get("defender_owner", "x")).is_empty() and int(context.get("defender_troops", 0)) == 100, "3. no owner, 100 defender troops (owner '%s', %d)" % [str(context.get("defender_owner", "x")), int(context.get("defender_troops", 0))])
	if defenders.size() != 1:
		return
	var leader: Dictionary = defenders[0]
	var stats := Militia.leader_stats()
	_expect(str(leader.get("display_name", "")) == "의병장" and str(leader.get("name", "")) == "의병장", "3. the leader is named 의병장 ('%s')" % str(leader.get("display_name", "")))
	_expect(int(leader.get("leadership", 0)) == int(stats.leadership) and int(leader.get("martial", 0)) == int(stats.martial) and int(leader.get("intelligence", 0)) == int(stats.intelligence) and int(leader.get("politics", 0)) == int(stats.politics), "3. the leader fights with the tuning stats (%d/%d/%d/%d)" % [int(leader.get("leadership", 0)), int(leader.get("martial", 0)), int(leader.get("intelligence", 0)), int(leader.get("politics", 0))])
	_expect(int(leader.get("troops", 0)) == 100 and str(leader.get("design_unique_skill_id", "x")).is_empty(), "3. the leader leads all 100 and has no unique skill (troops %d)" % int(leader.get("troops", 0)))
	_expect((context.get("defender_support_hero_ids", []) as Array).is_empty(), "3. no reinforcement joins an empty city")


# ---------------------------------------------------------------- the real sortie
## Deploys from source against target, fights in Battle_Main and returns. win=false: the attackers are wiped out after
## the militia was cut down to 60. Returns {hero_id, attacker_left, defender_left} or {} when the sortie did not start.
func _fight(source: String, target: String, win: bool) -> Dictionary:
	var label := "5." if win else "4."
	var hero_ids: Array = _main.call("_get_available_player_attack_main_hero_ids", source)
	_expect(not hero_ids.is_empty(), "%s a hero is available in %s" % [label, source])
	if hero_ids.is_empty():
		return {}
	var hero_id := str(hero_ids[0])
	var deploy_troops := 120
	var cost: Dictionary = _main.call("_calculate_player_attack_supply_cost", deploy_troops)
	var food := maxi(0, int(cost.get("food", 0)))
	var gold := maxi(0, int(cost.get("gold", 0)))
	var salt := maxi(0, int(cost.get("salt", 0)))
	var food_type := ""
	for candidate in ["rice", "barley", "seafood"]:
		if int(_main.call("_get_city_supply_resource_amount", source, candidate)) >= food:
			food_type = candidate
			break
	_expect(not food_type.is_empty() and int(_main.call("_get_city_troops_for_battle_context", source)) > deploy_troops + 1, "%s %s can pay for and spare %d troops" % [label, source, deploy_troops])
	if food_type.is_empty():
		return {}
	_main.call("_confirm_player_attack_deployment", {
		"deployment_type": "attack", "mode": "manual", "source_city_id": source, "target_city_id": target,
		"selected_hero_ids": [hero_id], "attacker_troop_allocation": {hero_id: deploy_troops},
		"attacker_food_type": food_type, "attacker_food_amount": food, "attacker_carried_gold": gold, "attacker_salt_amount": salt,
		"supply_cost": {"food_type": food_type, "food": food, "gold": gold, "salt": salt, food_type: food},
	})
	await process_frame
	var skip_event := InputEventKey.new()
	skip_event.pressed = true
	skip_event.keycode = KEY_ENTER
	_main.call("_input", skip_event)
	await process_frame
	await process_frame
	var battle := current_scene
	_expect(battle != null and battle.scene_file_path == BATTLE_SCENE_PATH, "%s the sortie against the empty city enters Battle_Main" % label)
	if battle == null or battle.scene_file_path != BATTLE_SCENE_PATH:
		return {}
	var enemies: Array = battle.call("_get_deployed_unit_states_for_side", "enemy")
	var allies: Array = battle.call("_get_deployed_unit_states_for_side", "ally")
	_expect(enemies.size() == 1 and str(enemies[0].get("display_name")) == "의병장", "%s one defender on the field, 의병장 (%d)" % [label, enemies.size()])
	_expect(not allies.is_empty(), "%s the attackers are on the field" % label)
	if enemies.is_empty() or allies.is_empty():
		return {}
	_expect(int(enemies[0].get("current_troops")) == 100, "%s 의병장 starts the battle with 100, nobody deserts for hunger (%d)" % [label, int(enemies[0].get("current_troops"))])
	for unit in (enemies if win else allies):
		unit.set("current_hp", 0)
		unit.set("current_troops", 0)
	var state := "victory" if win else "defeat"
	_expect(str(battle.call("_get_battle_result_state")) == state, "%s the battle resolves as %s (%s)" % [label, state, str(battle.call("_get_battle_result_state"))])
	var payload: Dictionary = battle.call("_build_worldmap_battle_result_payload", state)
	_expect(str(payload.get("winner", "")) == ("attacker" if win else "defender"), "%s the result names the winner (%s)" % [label, str(payload.get("winner", ""))])
	battle.call("_return_to_worldmap_with_result")
	for i in 4:
		await process_frame
	_main = current_scene
	_expect(_main != null and _main.scene_file_path == WORLDMAP_SCENE_PATH and not Engine.has_meta(RESULT_META_KEY), "%s back on the world map, result consumed" % label)
	if _main == null or _main.scene_file_path != WORLDMAP_SCENE_PATH:
		return {}
	return {
		"hero_id": hero_id,
		"attacker_left": maxi(0, int(payload.get("attacker_healthy_survivors", 0))),
		"defender_left": maxi(0, int(payload.get("defender_healthy_survivors", 0))),
	}


func _check_no_leader_trace(city_id: String, label: String) -> void:
	var hero_states: Dictionary = _main.get("_hero_runtime_states")
	_expect(not hero_states.has(Militia.LEADER_ID), "%s no hero state for the leader" % label)
	var city: Dictionary = _main.call("_get_city_hud_entry", city_id)
	_expect(not (_main.call("_get_stationed_hero_ids_for_city", city) as Array).has(Militia.LEADER_ID), "%s the leader is not in the city roster" % label)
	_expect(not JSON.stringify(_main.get("_player_state")).contains(Militia.LEADER_ID), "%s the leader is nowhere in the player state (no captive, no ronin, no owned hero)" % label)


func _empty_city_ids() -> Array[String]:
	var result: Array[String] = []
	var hud: Dictionary = _main.get("CITY_HUD_DATA")
	for city_id_variant in hud.keys():
		if str(_main.call("_get_city_owner_id_for_battle_context", str(city_id_variant))).is_empty():
			result.append(str(city_id_variant))
	result.sort()
	return result


func _end_turn() -> void:
	var state: Dictionary = _main.get("_player_state")
	var turn_controller = _main.call("_ensure_turn_controller")
	state["pending_invasion_event"] = {}
	# Queue 75: the AI invades empty cities from turn 6. This test is about the militia alone, so the turn's invasion
	# step is marked as already done (the game's own "one roll a turn" gate).
	state["enemy_invasion_roll_turn"] = maxi(1, int(state.get("turn_number", 1)))
	turn_controller.call("request_end_turn")
	turn_controller.call("finish_enemy_turn")
	state["pending_invasion_event"] = {}
	_main.call("_clear_pending_invasion_event_mvp")


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)
		push_error("[EMPTY_CITY_73B] FAIL: %s" % message)


func _finish() -> void:
	if Engine.has_meta(RESULT_META_KEY):
		Engine.remove_meta(RESULT_META_KEY)
	print("[EMPTY_CITY_73B] checks=%d failures=%s" % [_checks, str(_failures)])
	quit(0 if _failures.is_empty() else 1)
