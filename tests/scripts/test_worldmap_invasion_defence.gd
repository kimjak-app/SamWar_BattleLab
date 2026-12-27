extends SceneTree
# An enemy marches on Sabi: the invasion window on the 3D world map (what the messenger says with and without a spy, where to
# meet him), the deployment, the battle on the chosen ground with ours on the castle's side, and what is left afterwards.
const Router := preload("res://scripts/battle3d/battle3d_battlefield_router.gd")
const Profile := preload("res://scripts/battle3d/battle3d_board_profile.gd")
const Sea := preload("res://scripts/worldmap/naval_siege/sea_battle_service.gd")
const Alert := preload("res://scripts/worldmap/ui/worldmap_invasion_window_640.gd")
var checks := 0
var failures := 0
var map: Node
var hud: Control

func _initialize() -> void: call_deferred("_run")

func _expect(ok: bool, tag: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("[INVASION] FAIL " + tag)

func _frames(count: int) -> void:
	for i in count: await process_frame

func _city(id: String, troops: int) -> void:
	map.call("_set_city_runtime_troops", id, troops)
	var state: Dictionary = map.call("_get_mutable_city_runtime_state", id)
	state["resource_stock"] = {"rice": 3000, "barley": 0, "seafood": 0, "gold": 3000, "salt": 300, "wood": 0, "iron": 0, "horses": 0, "silk": 0}

func _open_map() -> void:
	var left := FileAccess.open("user://battle_runtime_resume.json", FileAccess.WRITE)
	left.store_string("{}")
	left.close()
	root.get_node("GameSession").request_new_game("baekje_faction")
	_expect(not FileAccess.file_exists("user://battle_runtime_resume.json"), "a new game drops the battle another game left")
	change_scene_to_file("res://WorldMap.tscn")
	await _frames(60)
	map = current_scene
	hud = map.get_node("TopNavCanvas/TopNav/Hud623")
	map.get("_player_state")["turn_number"] = 8

func _run() -> void:
	Router.allow_headless = true
	root.size = Vector2i(1920, 1080)
	for row in [[12345, "만 이상 왔습니다!"], [10000, "만 이상 왔습니다!"], [25000, "이만 이상 왔습니다!"], [3000, "삼천 이상 왔습니다!"], [1999, "천 이상 왔습니다!"], [999, "오백 이상 왔습니다!"], [100, "백 이상 왔습니다!"], [99, "백 명이 채 안 됩니다!"]]:
		_expect(Alert.rough(row[0]) == row[1], "%d is told as %s (%s)" % [row[0], row[1], Alert.rough(row[0])])
	# [from, where we meet him, do we win, board]
	for case in [["gaeseong", "sea", true, "bf14_estuary"], ["gaeseong", "port", false, "bf15_harbor"], ["gaeseong", "castle", false, "bf16_beach"], ["hanseong", "castle", true, "bf05_river"]]:
		await _case(case[0], case[1], case[2], case[3])
	Router.allow_headless = false
	print("[INVASION] checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _case(from: String, place: String, win: bool, board: String) -> void:
	var tag := "%s %s %s: " % [from, place, "won" if win else "lost"]
	await _open_map()
	_city(from, 900)
	_city("sabi", 300)
	var state: Dictionary = map.get("_player_state")
	var foe := str(map.call("_get_city_owner_id_for_battle_context", from))
	var event: Dictionary = map.call("_create_pending_invasion_event_mvp", from, "sabi")
	_expect(not event.is_empty(), tag + "the invasion comes")
	map.call("_refresh_left_world_status_panel")
	await _frames(8)
	if hud.active:
		var window: Control = hud.invasion_window
		_expect(window.visible and window.report.text == Alert.rough(window.troops) and window.troops > 0, tag + "the messenger reports without a number (%s)" % window.report.text)
		_expect(window.options.keys() == (["sea", "port", "castle"] if from == "gaeseong" else ["castle"]), tag + "where to meet him %s" % str(window.options.keys()))
		for card in window.options.values(): _expect(Rect2(Vector2.ZERO, window.size).encloses(Rect2(card.position, card.size)), tag + "the card is in the window")
		if from == "gaeseong":
			_expect(window.options.sea.disabled, tag + "no warships, no battle at sea")
			var known: Dictionary = state.get("city_domestic_tech_completed", {})
			var city: Dictionary = known.get("sabi", {})
			city["naval_warship_building"] = true
			known["sabi"] = city
			state["city_domestic_tech_completed"] = known
			state["city_intel"] = {"gaeseong": {"turn": 8, "city_id": "gaeseong", "fields": ["troops"], "payload": {"troops": 900}}}
			window.finish()
			await _frames(4)
			_expect(not window.options.sea.disabled and window.known and window.report.text.contains(str(window.troops)), tag + "with ships and a spy: %s" % window.report.text)
		window.choose(place)
	else:
		_expect(false, tag + "the 3D map's HUD is not on")
		return
	await _frames(8)
	var panel: Control = map.get("_player_attack_deployment_panel")
	_expect(panel.is_visible_in_tree() and not hud.invasion_window.visible, tag + "the deployment opens in its place")
	panel.close()
	await _frames(8)
	_expect(hud.invasion_window.visible, tag + "closing it asks again")
	hud.invasion_window.choose(place)
	await _frames(8)
	var order: Dictionary = panel._collect_deployment()
	var told: int = hud.invasion_window.troops
	map.call("_confirm_defense_deployment", order)
	var skip := InputEventKey.new()
	skip.pressed = true
	skip.keycode = KEY_ENTER
	map.call("_input", skip)
	await _frames(6)
	var shell := current_scene
	_expect(shell != null and shell.scene_file_path == Router.SHELL_SCENE, tag + "the 3D battlefield opens")
	if shell == null or shell.scene_file_path != Router.SHELL_SCENE: return
	for i in 900:
		await process_frame
		if shell.lab != null and shell.lab.ready_for_input: break
	var lab: Node = shell.lab
	_expect(Profile.current_id() == board, tag + "on %s (%s)" % [board, Profile.current_id()])
	var context: Dictionary = lab.engine.worldmap_battle_context
	_expect(int(context.attacker_total_allocated_troops) == told, tag + "the spy's number was right (%d, %d)" % [told, int(context.attacker_total_allocated_troops)])
	var terrain: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Profile.terrain_path()))
	var ours: Array = terrain.start_cells.enemy.map(func(c): return Vector2i(int(c[0]), int(c[1])))
	for unit in lab.queries.alive_units:
		if unit.side == "ally": _expect(ours.has(unit.grid_cell), tag + "%s stands on the castle's side" % unit.unit_id)
		_expect((unit.domain == "naval") == (place != "castle"), tag + "%s fights as %s" % [unit.unit_id, unit.unit_type])
		_expect(not lab.blocked_cells().has(unit.grid_cell), tag + "%s on open ground" % unit.unit_id)
	# the losing side is beaten here; the settlement is under test, not the balance
	for unit in lab.queries.alive_units:
		if (unit.side == "enemy") == win:
			unit.current_hp = 0
			unit.current_troops = 0
	lab.engine.call("_handle_battle_end_guard", "test")
	for i in 3000:
		await process_frame
		if not lab.battle_result.is_empty(): break
	_expect(lab.battle_result == ("victory" if win else "defeat"), tag + "the battle ends (%s)" % lab.battle_result)
	await _frames(400)
	shell.return_to_worldmap()
	await _frames(60)
	map = current_scene
	hud = map.get_node("TopNavCanvas/TopNav/Hud623")
	state = map.get("_player_state")
	var owner := str(map.call("_get_city_owner_id_for_battle_context", "sabi"))
	_expect(owner == (foe if place == "castle" and not win else "baekje_faction"), tag + "Sabi is %s" % owner)
	_expect(not bool(map.call("_has_pending_invasion_event_mvp")) and not hud.invasion_window.visible, tag + "the invasion is over and the turn can go on")
	var holder := Sea.holder(state, from, "sabi")
	_expect(holder == {"sea": "baekje_faction", "port": "", "castle": foe if from == "gaeseong" else ""}[place], tag + "the sea is held by '%s'" % holder)
	var home := int(map.call("_get_city_troops_for_battle_context", from))
	if place != "castle" and not win: _expect(home == 900, tag + "the enemy fleet is home (%d)" % home)
	if win: _expect(int(map.call("_get_city_troops_for_battle_context", "sabi")) == 300, tag + "ours are all home (%d)" % int(map.call("_get_city_troops_for_battle_context", "sabi")))
	var summary: Dictionary = map.get("_last_invasion_result_summary")
	_expect(not str(summary.get("message_title", "")).contains("사비을"), tag + "the words fit the name")
	print("[INVASION] ", tag, " sabi=", owner, " sea=", holder, " home=", home, " message=", summary.get("message_title", ""))
