extends SceneTree
## Every country can be led (김작 2026-12-28): the country page, the start of each country, the truce, the three lands and the endings.
var checks := 0
var failed := 0
var Goal: GDScript
var Book: GDScript
var Ai: GDScript
var main: Node

func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		print("[ALL_NATIONS] FAIL ", what)

func _initialize() -> void: call_deferred("_run")

func frames(count: int) -> void:
	for i in count: await process_frame

func own(cities: Array, owner: String) -> void:
	for city in cities: main._set_city_runtime_owner(str(city), owner)
	main._rebuild_occupation_runtime_indexes_mvp()

func _run() -> void:
	Goal = load("res://scripts/worldmap/scenario/scenario_goal.gd")
	Book = load("res://scripts/worldmap/scenario/start_book.gd")
	Ai = load("res://scripts/worldmap/ai/ai_invasion_policy.gd")
	root.size = Vector2i(1920, 1080)
	var nations: Dictionary = Book.nations()
	var session := root.get_node("GameSession")
	expect(nations.size() == 47 and session.STARTS.keys() == nations.keys(), "47 countries, all of them starts")
	expect(session.STARTS.keys().slice(0, 4) == ["player", "goguryeo", "silla", "baekje_faction"], "the first four starts keep their order")
	var areas := 0
	for area in Book.AREAS: areas += Book.area_nations(area).size()
	expect(areas == 47, "every country lies in one area")
	var all: Array = []
	for realm in Goal.realms().values(): all.append_array(realm.cities)
	expect(all.size() == 52, "52 cities in the three lands")

	change_scene_to_file("res://NewGameFactionSelect.tscn")
	await frames(10)
	current_scene._show_faction_pick()
	await frames(5)
	var page = current_scene.nation_pick
	expect(page.is_visible_in_tree() and page.crests.size() == 47 and page.selected == "player", "the country page with 47 crests")
	for id in nations:
		page.pick(id)
		var row: Dictionary = nations[id]
		expect(page.selected == id and page.start_button != null and page._map.places.has(row.capital), id + ": can be picked")
		expect(row.name != "" and row.ruler != "" and row.heroes.size() >= 1 and row.troops > 0 and row.level in range(5), id + ": name, ruler, generals, troops")
		var who: String = page.figure(row)
		expect(ResourceLoader.exists(page.FACES + ("monarch_yi_seong_gye.webp" if who == "yi_seong_gye" else "governor_%s.webp" % who)), id + ": a portrait")
		expect(who == "yi_seong_gye" or load("res://scripts/worldmap/ui/worldmap_hero_book.gd").intro(who) != "", id + ": an introduction")
	page.pick("shu")
	page._pick_war(1)
	page.start_button.pressed.emit()
	await frames(30)
	main = current_scene
	expect(main.scene_file_path == "res://WorldMap.tscn" and main._get_current_player_faction_id() == "shu", "the button starts the country that was picked")
	expect(Goal.war_from(main._player_state) == 1, "war from the first turn")

	var seeder: Node = root.find_child("*Seeder*", true, false)
	for id in nations:
		session.request_new_game(id, 11)
		session.consume_new_game_faction_id()
		main._initialize_korea_mvp_new_game(id)
		seeder._seed_missing_registered_heroes(main)
		var state: Dictionary = main._player_state
		var row: Dictionary = nations[id]
		var cities: Array = row.cities.duplicate()
		cities.sort()
		expect(state.player_faction_id == id and state.owned_city_ids == cities, "%s: its own cities %s" % [id, state.owned_city_ids])
		expect(state.capital_city_id == row.capital and session.ai_faction_ids.size() == 46 and not id in session.ai_faction_ids, id + ": its capital, 46 others")
		expect(state.owned_hero_ids.size() == row.heroes.size(), "%s: %d generals of %d" % [id, state.owned_hero_ids.size(), row.heroes.size()])
		expect(state.game_outcome.status == "active" and Goal.steps(main) == 1 and Goal.waiting(state).is_empty(), id + ": the game is open")
		for near in row.neighbours.slice(0, 1):
			var target: String = nations[near].cities.filter(func(city): return row.cities.any(func(mine): return city in Book._links.get(mine, [])))[0]
			expect("11턴부터" in main._get_player_attack_block_reason(target), id + ": the truce holds against " + near)
		if not id in ["shu", "oda", "taebong", "mongol_faction"]: continue # ending a turn takes long; four countries stand for the rest
		var ends = main._ensure_turn_controller()
		ends.request_end_turn()
		ends.finish_enemy_turn()
		expect(int(state.turn_number) == 2 or int(main._player_state.turn_number) == 2, id + ": the first turn ends")

	# The truce of the others, and its end.
	session.request_new_game("player", 11)
	session.consume_new_game_faction_id()
	main._initialize_korea_mvp_new_game("player")
	var held: Array = Ai.invasion_pairs(main)
	expect(held.all(func(pair): return pair.defender_owner == ""), "in the truce the others only take empty land")
	main._player_state.turn_number = 11
	expect(not Goal.truce(main._player_state) and Ai.invasion_pairs(main).any(func(pair): return pair.defender_owner != ""), "from turn 11 they attack each other")
	expect(not "11턴부터" in main._get_player_attack_block_reason("cheorwon"), "and so can we")
	main._player_state.erase("war_from_turn")
	main._player_state.turn_number = 1
	expect(not Goal.truce(main._player_state), "an old game has no truce for us")

	# The three lands.
	var korea: Array = Goal.realms().korea.cities
	own(korea.slice(0, 4), "player")
	expect(main._player_state.game_outcome.status == "active", "the four old cities no longer end the game")
	own(korea, "player")
	expect(main._player_state.game_outcome.status == "active" and Goal.steps(main) == 2, "한반도 통일 does not end the game")
	expect(Goal.waiting(main._player_state).get("realm", "") == "korea", "it is written down")
	await frames(3)
	expect(main.has_node("RealmEnding") and main.get_node("RealmEnding").buttons.size() == 1, "its ending comes")
	main.get_node("RealmEnding").buttons[0].pressed.emit()
	await frames(60)
	await create_timer(.6).timeout
	expect(not main.has_node("RealmEnding") and Goal.waiting(main._player_state).is_empty(), "the game goes on after it")
	own([korea[0]], "goguryeo")
	own([korea[0]], "player")
	expect(main._player_state.unified_realms.size() == 1, "won back: no second ending")
	own(Goal.realms().japan.cities, "player")
	expect(Goal.steps(main) == 3, "two lands")
	await frames(3)
	own(Goal.realms().china.cities, "player")
	expect(main._player_state.game_outcome.status == "victory" and Goal.steps(main) == 4, "all three lands: victory, without the 13 cities outside them")
	await frames(3)
	expect(main._t05_outcome_presentation_root.visible and main._t05_outcome_presentation_root.has_node("Ending"), "the last page")
	expect(main._t05_outcome_presentation_root.get_node("Ending").buttons.size() == 2, "save, or go to the first page")

	main._initialize_korea_mvp_new_game("shu")
	own(Goal.realms().china.cities + Goal.realms().korea.cities, "wei")
	expect(main._player_state.game_outcome.status == "defeat" and Goal.steps(main) == 0, "no city left: defeat, for a country outside Korea too")
	print("[ALL_NATIONS] checks=%d failed=%d" % [checks, failed])
	quit(0 if failed == 0 else 1)
