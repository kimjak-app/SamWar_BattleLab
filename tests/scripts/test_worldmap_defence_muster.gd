extends SceneTree
# A defence with helpers of a neighbouring city and a chosen food (defence_muster_service.gd), through the deployment, the 3D
# battle and the settlement: nobody and nothing is lost or made up. And the marks that say whose sea it is.
const Router := preload("res://scripts/battle3d/battle3d_battlefield_router.gd")
const Muster := preload("res://scripts/worldmap/military/defence_muster_service.gd")
var checks := 0
var failures := 0
var map: Node
var hud: Control

func _initialize() -> void: call_deferred("_run")

func _expect(ok: bool, tag: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("[MUSTER] FAIL " + tag)

func _frames(count: int) -> void:
	for i in count: await process_frame

func _troops(id: String) -> int: return int(map.call("_get_city_troops_for_battle_context", id))
func _heroes(id: String) -> Array: return map.call("_get_city_stationed_hero_ids_for_battle_context", id)
func _food(id: String) -> Array: return ["rice", "barley", "seafood"].map(func(f): return int(map.call("_get_city_supply_resource_amount", id, f)))

func _city(id: String, troops: int, rice: int, barley: int, fish: int) -> void:
	map.call("_set_city_runtime_troops", id, troops)
	map.call("_get_mutable_city_runtime_state", id)["resource_stock"] = {"rice": rice, "barley": barley, "seafood": fish, "gold": 3000, "salt": 300, "wood": 0, "iron": 0, "horses": 0, "silk": 0}

func _run() -> void:
	Router.allow_headless = true
	root.size = Vector2i(1920, 1080)
	for end in ["won", "lost"]: await _case(end)
	await _told()
	Router.allow_headless = false
	print("[MUSTER] checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)

## Which reports of a spy give the exact number, and the words when the officers fight alone.
func _told() -> void:
	for from in ["gaeseong", "hanseong"]:
		root.get_node("GameSession").request_new_game("baekje_faction")
		change_scene_to_file("res://WorldMap.tscn")
		await _frames(60)
		map = current_scene
		hud = map.get_node("TopNavCanvas/TopNav/Hud623")
		var state: Dictionary = map.get("_player_state")
		state["turn_number"] = 80
		_city(from, 900, 3000, 0, 0)
		_city("sabi", 300, 900, 260, 1500)
		for seen in [[80, ["resources"], {"resources": {"gold": 900}}, false], [80, ["troops_estimated"], {"troops_estimated": 1000}, false], [1, ["troops"], {"troops": 900}, false], [80, ["troops"], {"troops": 900}, true]]:
			state["city_intel"] = {from: {"turn": seen[0], "city_id": from, "fields": seen[1], "payload": seen[2]}}
			map.call("_create_pending_invasion_event_mvp", from, "sabi")
			map.call("_refresh_left_world_status_panel")
			await _frames(8)
			hud.invasion_window.finish()
			await _frames(4)
			_expect(hud.invasion_window.visible and hud.invasion_window.known == seen[3] and hud.invasion_window.report.text.contains("899") == seen[3], "%s, spy report %s of turn %d: %s" % [from, seen[1], seen[0], hud.invasion_window.report.text])
		hud.invasion_window._leave_to_officers()
		await _frames(20)
		var summary: Dictionary = map.get("_last_invasion_result_summary")
		_expect(not bool(map.call("_has_pending_invasion_event_mvp")) and not str(summary).contains("사비을 ") and str(summary).contains("사비를 "), from + ", left to the officers: " + str(summary.get("message_title", "")) + str(summary.get("message_lines", [])))


func _case(end: String) -> void:
	var tag := end + ": "
	root.get_node("GameSession").request_new_game("baekje_faction")
	change_scene_to_file("res://WorldMap.tscn")
	await _frames(60)
	map = current_scene
	hud = map.get_node("TopNavCanvas/TopNav/Hud623")
	var state: Dictionary = map.get("_player_state")
	state["turn_number"] = 8
	map.call("_set_city_runtime_owner", "hanseong", "baekje_faction")
	map.call("_set_city_runtime_owner", "naju", "baekje_faction")
	_city("gaeseong", 900, 3000, 0, 0)
	_city("sabi", 300, 900, 260, 1500)
	_city("hanseong", 700, 100, 100, 100)
	_city("naju", 1, 0, 0, 0)
	if end == "won":
		state["held_seas"] = {"gaeseong|sabi": {"owner": "baekje_faction", "from": 1}, "jeju|naju": {"owner": "no_such_nation", "from": 1}}
		await _frames(60)
		var marks: Dictionary = hud.sea_marks.marks
		_expect(marks.size() == 27 and marks["gaeseong|sabi"].owner == "baekje_faction" and marks["jeju|naju"].owner == "", tag + "the sea is marked for its holder, a dead nation holds none")
		_expect(marks["gaeseong|sabi"].node.get_children().filter(func(n): return n.has_meta("ship")).size() == 2 and marks["jeju|naju"].node.get_child_count() == 1, tag + "ships for a held sea, a rose for nobody's")
		for key in marks: _expect(hud.host.get("adapter").root3d.geo.height_at(marks[key].at) <= 0.0, tag + key + " is marked on water")
		var coast := {}
		for key in marks:
			for id in marks[key].cities: coast[id] = true
		_expect(hud.sea_marks.ports.size() == coast.size() and coast.size() == 22, tag + "every city with a sea route shows its harbour (%d)" % hud.sea_marks.ports.size())
		for one in hud.sea_marks.ports:
			for two in hud.sea_marks.ports: _expect(one == two or hud.sea_marks.ports[one].distance_to(hud.sea_marks.ports[two]) > 15.0, tag + "%s and %s have harbours of their own" % [one, two])
		for id in coast: _expect(bool(map.call("_is_city_coastal_for_city_tech", id)), tag + "%s has a harbour and can build ships" % id)
		_expect(not bool(map.call("_is_city_coastal_for_city_tech", "luoyang")), tag + "an inland city has none")
		_expect((map.call("_get_city_neighbors_mvp", "sabi") as Array).has("pengcheng") and hud.port_labels["pengcheng"].get_child(0).get_child(1).text == "등주 포구", tag + "Shandong's harbour is Pengcheng's and reaches Sabi")
		_expect(hud.port_labels["gyeongju"].get_child(0).get_child(1).text == "부산포", tag + "Busan is Gyeongju's harbour")
		hud.port_labels["naju"].pressed.emit()
		await _frames(4)
		_expect(map.get("selected_city_marker").city_id == "naju", tag + "pressing a harbour selects its castle")
		state["held_seas"] = {}
	var before := _heroes("hanseong").duplicate()
	map.call("_create_pending_invasion_event_mvp", "gaeseong", "sabi")
	map.call("_refresh_left_world_status_panel")
	await _frames(8)
	hud.invasion_window.choose("castle")
	await _frames(8)
	var panel: Control = map.get("_player_attack_deployment_panel")
	var rows: Dictionary = panel._hero_controls
	var guests: Array = rows.keys().filter(func(id): return rows[id].home != "")
	var own: Array = rows.keys().filter(func(id): return rows[id].home == "")
	_expect(not guests.is_empty() and guests.all(func(id): return rows[id].home == "hanseong"), tag + "only the neighbour with soldiers to spare can help %s" % str(guests))
	_expect(panel._collect_deployment().helper_homes.is_empty() and panel._selected_food_type() == "seafood" and not panel._confirm_button.disabled, tag + "nobody is called unasked; the largest store that lasts is proposed")
	rows[guests[0]].check.button_pressed = true
	_expect(panel._confirm_button.disabled, tag + "six commanders are too many")
	for id in own.slice(2): rows[id].check.button_pressed = false
	rows[guests[1]].check.button_pressed = true
	panel._pick_food(0)
	panel._food_spin.value = 400
	var order: Dictionary = panel._collect_deployment()
	_expect(not panel._confirm_button.disabled and order.helper_homes.size() == 2 and order.defence_food_type == "rice" and order.defence_food_amount == 400, tag + "the order")
	var called := int(order.defender_troop_allocation[guests[0]]) + int(order.defender_troop_allocation[guests[1]])
	_expect(called == 699, tag + "the helpers bring all but one (%d)" % called)
	var greedy: Dictionary = order.duplicate(true)
	greedy.defender_troop_allocation[guests[0]] = 700
	_expect(not Muster.validate(map, greedy).ok and _troops("hanseong") == 700 and _troops("sabi") == 300 and _heroes("hanseong") == before, tag + "a wrong order moves nobody")
	var unlisted: Dictionary = order.duplicate(true)
	unlisted.selected_hero_ids.erase(unlisted.helper_homes.keys()[0])
	_expect(not Muster.validate(map, unlisted).ok and _troops("hanseong") == 700 and _troops("sabi") == 300, tag + "a helper who was not chosen does not march")
	Muster.validate(map, order)
	_expect(_troops("hanseong") == 1 and _troops("sabi") == 999, tag + "a good order marches them in")
	Muster.recall(map)
	_expect(_troops("hanseong") == 700 and _troops("sabi") == 300 and _heroes("hanseong").size() == before.size(), tag + "called off, they are home again")
	map.call("_confirm_defense_deployment", order)
	var skip := InputEventKey.new()
	skip.pressed = true
	skip.keycode = KEY_ENTER
	map.call("_input", skip)
	await _frames(6)
	var shell := current_scene
	_expect(shell.scene_file_path == Router.SHELL_SCENE, tag + "the battle opens")
	if shell.scene_file_path != Router.SHELL_SCENE: return
	for i in 900:
		await process_frame
		if shell.lab != null and shell.lab.ready_for_input: break
	var lab: Node = shell.lab
	var context: Dictionary = lab.engine.worldmap_battle_context
	_expect(int(context.defender_food_amount) == 400 and context.defender_hero_ids.has(guests[0]) and context.defender_hero_ids.size() == 4, tag + "chosen food and helpers are in the battle")
	for unit in lab.queries.alive_units:
		if (unit.side == "enemy") == (end == "won"):
			unit.current_hp = 0
			unit.current_troops = 0
	lab.engine.call("_handle_battle_end_guard", "test")
	for i in 3000:
		await process_frame
		if current_scene != shell or not lab.battle_result.is_empty(): break
	await _frames(400)
	if is_instance_valid(shell) and current_scene == shell: shell.return_to_worldmap()
	await _frames(60)
	map = current_scene
	hud = map.get_node("TopNavCanvas/TopNav/Hud623")
	var owner := str(map.call("_get_city_owner_id_for_battle_context", "sabi"))
	var summary: Dictionary = map.get("_last_invasion_result_summary")
	print("[MUSTER] ", end, " sabi=", owner, " ", _troops("sabi"), " hanseong=", _troops("hanseong"), " ", _heroes("hanseong"), " food=", _food("sabi"), " ", summary.get("message_lines", []))
	_expect(not bool(map.call("_has_pending_invasion_event_mvp")), tag + "the invasion is over")
	var food := _food("sabi")
	if end == "won":
		_expect(_troops("sabi") == 300 and _troops("hanseong") == 700, tag + "every soldier is back in his own city (%d, %d)" % [_troops("sabi"), _troops("hanseong")])
		_expect(food[0] > 500 and food[0] <= 900 and food[1] == 260 and food[2] == 1500, tag + "only the chosen food was eaten %s" % str(food))
		_expect(str(summary.get("message_lines", [])).contains("돌아갔습니다"), tag + "the report says so")
	if end == "lost": _expect(owner == "goryeo", tag + "the city is lost (%s)" % owner)
	if end == "won":
		var after := _heroes("hanseong")
		_expect(before.all(func(id): return after.has(id)), tag + "the commanders are home")
	for id in before: _expect(["hanseong", "sabi", "naju", "gaeseong"].filter(func(c): return _heroes(c).has(id)).size() <= 1, tag + "%s is in one place" % id)
