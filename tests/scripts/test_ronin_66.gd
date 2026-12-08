extends SceneTree

# Queue 66 [RONIN_66]: 재야 (ronin) officers. Real WorldMap.tscn, new game.
#  1. registered: the 51 officers of data/worldmap/ronin_placement.json are registered heroes (48 new in this queue +
#     완안은술가 / 임득경 / 김인문), with no faction and no city of their own in the registry, and WorldMapRonin gives
#     each one a ronin_city_id. The order named 53: 조소카베 모리치카 / 조소카베 친충 were already stationed in 토사
#     by queue 58, so they stay officers of 조소카베 and are not in the list.
#  2. placement: every ronin's city is a real city; rule 1 rows sit in a city that a faction owns as the game starts,
#     rule 2 rows in a city nobody owns; the list in the running game = the data file
#  3. the garrisons did not change: the same 245 stationed officers, none of them a ronin, and no ronin is in any
#     city's garrison list, in any command's officer list (queue 65) or in the march list
#  4. portraits: every ronin has its official file (sha256 of the portrait table) and it loads
#  5. save: the list survives save -> load (through JSON text); a save without the list gets the starting list; a
#     save where one of them still sits in a garrison keeps that officer out of the list
#  6. window: the city panel shows "재야 장수 N명" for a city with ronin and nothing for a city without; pressing it
#     lists name / portrait / the four stats (지휘 무력 지력 정치), pressing again closes it

const WORLDMAP_SCENE_PATH := "res://WorldMap.tscn"
const DATA := "res://data/worldmap/ronin_placement.json"
const TABLE := "res://data/heroes/source/portrait_official_512_61_20261208.csv"
const ROOT := "res://assets/heroes/portraits"
const RONIN_COUNT := 51
const NEW_IN_66 := 48
const STATIONED := 245
const ALREADY_REGISTERED := ["g255_200", "g255_238", "kim_in_mun"]
const NOT_RONIN := ["chosokabe_morichika", "chosokabe_chikatada"]   # in Drive 250 B, stationed in 토사 since queue 58
const COMMANDS := ["recruit", "conscript", "spy", "diplomacy", "chancellor"]

var _checks := 0
var _failures: Array[String] = []
var _main: Node
var _rows: Array = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	_rows = (parsed as Dictionary).get("ronin", []) if parsed is Dictionary else []
	_check_registered()
	_expect(bool(root.get_node("/root/GameSession").call("request_new_game", "player")), "new game requested")
	_expect(change_scene_to_file(WORLDMAP_SCENE_PATH) == OK, "WorldMap scene transition starts")
	for i in 8:
		await process_frame
	_main = current_scene
	_expect(_main != null and _main.scene_file_path == WORLDMAP_SCENE_PATH, "WorldMap scene loaded")
	if _main == null:
		_finish()
		return
	_check_placement()
	_check_garrisons()
	_check_portraits()
	_check_save()
	await _check_window()
	_finish()


func _ids() -> Array:
	return _rows.map(func(row): return str(row.hero_id))


# ---------------------------------------------------------------- 1
func _check_registered() -> void:
	var ids := _ids()
	var unique := {}
	for hero_id in ids:
		unique[hero_id] = true
	_expect(_rows.size() == RONIN_COUNT and unique.size() == RONIN_COUNT and WorldMapRonin.rows().size() == RONIN_COUNT, "1. %d ronin in the data file, no one twice (%d / %d)" % [RONIN_COUNT, _rows.size(), unique.size()])
	var missing := ids.filter(func(h): return not HeroDefinitionRegistry.HERO_DATA.has(h))
	_expect(missing.is_empty(), "1. every ronin is a registered hero %s" % str(missing))
	_expect(HeroDefinitionRegistry.HERO_DATA.size() == 248 + NEW_IN_66, "1. 248 + %d = %d registered heroes (%d)" % [NEW_IN_66, 248 + NEW_IN_66, HeroDefinitionRegistry.HERO_DATA.size()])
	_expect(ALREADY_REGISTERED.all(func(h): return ids.has(h)) and NOT_RONIN.all(func(h): return not ids.has(h) and HeroDefinitionRegistry.HERO_DATA.has(h)), "1. the 3 already registered are ronin, the 2 조소카베 officers are not")
	var owned := []
	var no_city := []
	for hero_id in ids:
		var hero := HeroDefinitionRegistry.get_hero(hero_id)
		for key in ["faction_id", "force_id", "side", "nation", "assigned_city_id", "city_id", "location_city_id"]:
			if not str(hero.get(key, "")).is_empty():
				owned.append("%s.%s" % [hero_id, key])
		var shown := WorldMapRonin.definition(hero_id)
		if str(shown.get("ronin_city_id", "")).is_empty() or not str(shown.get("faction_id", "x")).is_empty():
			no_city.append(hero_id)
	_expect(owned.is_empty(), "1. no ronin has a faction or a city of its own in the registry %s" % str(owned.slice(0, 8)))
	_expect(no_city.is_empty() and WorldMapRonin.definition("yi_sun_sin").is_empty(), "1. every ronin's definition carries ronin_city_id and no faction; a stationed hero has none %s" % str(no_city.slice(0, 8)))
	var named := _rows.filter(func(row): return str(HeroDefinitionRegistry.get_hero(str(row.hero_id)).get("display_name", "")) != str(row.name) or str(row.roster_faction).is_empty()).map(func(row): return str(row.hero_id))
	_expect(named.is_empty(), "1. every ronin has a name and the roster's faction %s" % str(named))


# ---------------------------------------------------------------- 2
func _check_placement() -> void:
	var markers: Dictionary = _main.get("_city_markers_by_id")
	var wrong := []
	for row in _rows:
		var city_id := str(row.city_id)
		if not markers.has(city_id):
			wrong.append("%s: no city %s" % [str(row.hero_id), city_id])
			continue
		var owner := str(_main.call("_get_city_owner_id_for_battle_context", city_id))
		var owned := not owner.is_empty() and owner != "neutral" and owner != "none"
		if (int(row.rule) == 1 and not owned) or (int(row.rule) == 2 and owned):   # rule 3 (queue 77): owned or not
			wrong.append("%s: rule %d in %s (owner '%s')" % [str(row.hero_id), int(row.rule), city_id, owner])
	_expect(wrong.is_empty(), "2. rule 1 = a faction's city, rule 2 = an empty city %s" % str(wrong.slice(0, 8)))
	var state := WorldMapRonin.state(_main)
	_expect(state.size() == RONIN_COUNT and _rows.all(func(row): return WorldMapRonin.is_ronin(_main, str(row.hero_id)) and WorldMapRonin.city_of(_main, str(row.hero_id)) == str(row.city_id)), "2. the running game's list = the data file (%d)" % state.size())
	var per_city := {}
	for row in _rows:
		per_city[str(row.city_id)] = int(per_city.get(str(row.city_id), 0)) + 1
	_expect(per_city.keys().all(func(c): return WorldMapRonin.ids_in_city(_main, c).size() == int(per_city[c])) and WorldMapRonin.ids_in_city(_main, "no_such_city").is_empty(), "2. ids_in_city matches the data file for %d cities" % per_city.size())
	print("[RONIN_66] cities: %s" % str(per_city))


# ---------------------------------------------------------------- 3
func _check_garrisons() -> void:
	var ids := _ids()
	var stationed := {}
	var ronin_in_garrison := []
	for city_id in (_main.get("_city_markers_by_id") as Dictionary).keys():
		for hero_id in _main.call("_get_city_stationed_hero_ids_for_battle_context", str(city_id)):
			stationed[str(hero_id)] = str(city_id)
			if ids.has(str(hero_id)):
				ronin_in_garrison.append("%s in %s" % [str(hero_id), str(city_id)])
	_expect(ronin_in_garrison.is_empty(), "3. no ronin is in a city's garrison list %s" % str(ronin_in_garrison.slice(0, 8)))
	var registered_stationed := stationed.keys().filter(func(h): return HeroDefinitionRegistry.HERO_DATA.has(h))
	_expect(registered_stationed.size() == STATIONED, "3. the same %d registered officers are stationed (%d)" % [STATIONED, registered_stationed.size()])
	_expect(HeroDefinitionRegistry.HERO_DATA.size() - STATIONED == RONIN_COUNT, "3. registered - stationed = the %d ronin" % RONIN_COUNT)
	var listed := []
	var marching := []
	var service = _main.call("_ensure_player_attack_deployment_service")
	var cities := {}
	for row in _rows:
		cities[str(row.city_id)] = true
	for city_id in cities:
		for command in COMMANDS:
			for row in WorldMapOfficerDispatch.candidates(_main, city_id, command):
				if ids.has(str(row.hero_id)):
					listed.append("%s %s" % [str(row.hero_id), command])
		for hero in service.call("get_deployable_heroes", city_id):
			var hero_id := str((hero as Dictionary).get("hero_id", (hero as Dictionary).get("id", "")))
			if ids.has(hero_id):
				marching.append(hero_id)
	_expect(listed.is_empty() and marching.is_empty(), "3. no ronin in a command's officer list or in the march list (%s / %s)" % [str(listed.slice(0, 6)), str(marching.slice(0, 6))])


# ---------------------------------------------------------------- 4
func _check_portraits() -> void:
	var table := _table()
	var bad := []
	for hero_id in _ids():
		if not table.has(hero_id):
			bad.append("%s: not in the table" % hero_id)
			continue
		var path := "%s/%s/%s_%s.png" % [ROOT, table[hero_id].folder, table[hero_id].folder, hero_id]
		var hero := HeroDefinitionRegistry.get_hero(hero_id)
		if WorldMapHeroPortraitHelper.get_hero_portrait_path(hero) != path or WorldMapHeroPortraitHelper.load_hero_portrait_texture(hero) == null or FileAccess.get_sha256(path) != str(table[hero_id].sha256):
			bad.append(hero_id)
	_expect(bad.is_empty() and table.size() == HeroDefinitionRegistry.HERO_DATA.size(), "4. every ronin shows its official portrait; the table lists all %d heroes %s" % [table.size(), str(bad.slice(0, 8))])


# ---------------------------------------------------------------- 5
func _check_save() -> void:
	var taken := str(_rows[0].hero_id)
	var city := str(_rows[0].city_id)
	WorldMapRonin.state(_main).erase(taken)   # what 등용 (queue 68) will do
	var saved: Dictionary = JSON.parse_string(JSON.stringify(_main.call("_serialize_worldmap_state")))
	_expect((saved.get("player_state", {}) as Dictionary).get(WorldMapRonin.STATE_KEY, {}) is Dictionary and ((saved["player_state"] as Dictionary)[WorldMapRonin.STATE_KEY] as Dictionary).size() == RONIN_COUNT - 1, "5. the save holds the list (one officer taken out)")
	WorldMapRonin.state(_main)[taken] = city
	_expect(bool(_main.call("_apply_worldmap_state", saved.duplicate(true))), "5. the save loads")
	_expect(WorldMapRonin.state(_main).size() == RONIN_COUNT - 1 and not WorldMapRonin.is_ronin(_main, taken) and WorldMapRonin.city_of(_main, str(_rows[1].hero_id)) == str(_rows[1].city_id), "5. after the load the list is the saved one (%d)" % WorldMapRonin.state(_main).size())
	var old_save := saved.duplicate(true)
	(old_save["player_state"] as Dictionary).erase(WorldMapRonin.STATE_KEY)
	_expect(bool(_main.call("_apply_worldmap_state", old_save.duplicate(true))), "5. a save without the list loads")
	_expect(WorldMapRonin.state(_main).size() == RONIN_COUNT and WorldMapRonin.is_ronin(_main, taken), "5. a save without the list starts with all %d (%d)" % [RONIN_COUNT, WorldMapRonin.state(_main).size()])
	_expect(bool(_main.call("_apply_worldmap_state", old_save.duplicate(true))), "5. the same save loads again")
	var hero_states: Dictionary = _main.get("_hero_runtime_states")
	var before: Variant = hero_states.get(taken, null)
	hero_states[taken] = {"current_city_id": city}
	(_main.get("_player_state") as Dictionary).erase(WorldMapRonin.STATE_KEY)   # the load's panel refresh already made the list
	_expect(WorldMapRonin.state(_main).size() == RONIN_COUNT - 1 and not WorldMapRonin.is_ronin(_main, taken), "5. an officer who still sits in a garrison in that save is not put into the list")
	if before == null:
		hero_states.erase(taken)
	else:
		hero_states[taken] = before
	(_main.get("_player_state") as Dictionary).erase(WorldMapRonin.STATE_KEY)
	_expect(WorldMapRonin.state(_main).size() == RONIN_COUNT, "5. back to the starting list")


# ---------------------------------------------------------------- 6
func _check_window() -> void:
	var panel := _main.get_node_or_null("WorldMapUI/CityInfoPanel")
	var nav := _main.get_node_or_null("TopNavCanvas/TopNav")
	var router: Node = nav.get("menu_router") if nav != null else null
	_expect(panel != null and router != null, "6. the city panel and the menu router exist")
	if panel == null or router == null:
		return
	var markers: Dictionary = _main.get("_city_markers_by_id")
	var per_city := {}
	for row in _rows:
		per_city[str(row.city_id)] = int(per_city.get(str(row.city_id), 0)) + 1
	var wrong := []
	for city_id in markers:
		markers[city_id].city_selected.emit(markers[city_id])
		await process_frame
		var button := panel.find_child("RoninButton", true, false) as Button
		var count := int(per_city.get(str(city_id), 0))
		if button == null or button.visible != (count > 0) or (count > 0 and button.text != "재야 장수 %d명" % count):
			wrong.append("%s (%d): %s" % [str(city_id), count, button.text if button != null else "no button"])
	_expect(wrong.is_empty(), "6. every city: '재야 장수 N명' when it has ronin, hidden when not (%d cities) %s" % [markers.size(), str(wrong.slice(0, 8))])

	var city := "changsha" if per_city.has("changsha") else str(_rows[0].city_id)
	markers[city].city_selected.emit(markers[city])
	await process_frame
	await process_frame
	var button := panel.find_child("RoninButton", true, false) as Button
	button.pressed.emit()
	await process_frame
	var popup: Control = router.call("get_popup")
	var list := popup.find_child("RoninList", true, false) as VBoxContainer if popup != null else null
	_expect(popup != null and popup.visible and list != null and list.is_visible_in_tree() and str(router.get("open_menu")) == "ronin", "6. pressing the line opens the list")
	if list == null:
		return
	var expected := WorldMapRonin.city_rows(_main, city)
	_expect(list.get_child_count() == int(per_city[city]) and expected.size() == int(per_city[city]), "6. one row per ronin of the city (%d)" % list.get_child_count())
	var bad := []
	for row in expected:
		var line := list.get_node_or_null("Ronin_%s" % str(row.hero_id))
		var hero := HeroDefinitionRegistry.get_hero(str(row.hero_id))
		var stats: Dictionary = hero.get("stats", {}) if hero.get("stats", {}) is Dictionary else {}
		if line == null or (line.get_node("Name") as Label).text != str(hero.get("display_name", "")) or (line.get_node("Portrait") as TextureRect).texture == null:
			bad.append(str(row.hero_id))
			continue
		var text := (line.get_node("Stats") as Label).text
		if not (text.begins_with("지휘 ") and text.contains("무력 ") and text.contains("지력 ") and text.contains("정치 ")) or text.contains("통솔") or text != str(row.stats_text):
			bad.append("%s: %s" % [str(row.hero_id), text])
	_expect(bad.is_empty(), "6. each row: name, portrait, 지휘 / 무력 / 지력 / 정치 %s" % str(bad.slice(0, 6)))
	var first := expected[0] as Dictionary
	var want := "지휘 %d · 무력 %d · 지력 %d · 정치 %d" % [WorldMapOfficerDispatch.stat(first.hero, "leadership"), WorldMapOfficerDispatch.stat(first.hero, "martial"), WorldMapOfficerDispatch.stat(first.hero, "intelligence"), WorldMapOfficerDispatch.stat(first.hero, "politics")]
	_expect(str(first.stats_text) == want and WorldMapOfficerDispatch.stat(first.hero, "leadership") > 0, "6. the stats are the hero's own (%s %s)" % [str(first.name), str(first.stats_text)])
	var scroll := popup.find_child("RoninScroll", true, false) as ScrollContainer
	_expect(scroll != null and scroll.custom_minimum_size.y <= 6 * 44.0 + 0.5, "6. more than 6 rows scroll (%d rows, height %d)" % [expected.size(), int(scroll.custom_minimum_size.y) if scroll != null else -1])
	button.pressed.emit()
	await process_frame
	_expect(str(router.get("open_menu")) != "ronin", "6. pressing the line again closes the list")
	button.pressed.emit()
	await process_frame
	var other := ""
	for city_id in markers:
		if not per_city.has(str(city_id)):
			other = str(city_id)
			break
	markers[other].city_selected.emit(markers[other])
	await process_frame
	await process_frame
	_expect(str(router.get("open_menu")) != "ronin", "6. choosing another city closes the list")


func _table() -> Dictionary:
	var rows := {}
	var lines := FileAccess.get_file_as_string(TABLE).strip_edges().split("\n")
	var header := lines[0].strip_edges().split(",")
	for i in range(1, lines.size()):
		var cells := lines[i].strip_edges().split(",")
		var row := {}
		for c in header.size():
			row[header[c]] = cells[c]
		rows[str(row.hero_id)] = row
	return rows


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)
		push_error("[RONIN_66] FAIL: %s" % message)


func _finish() -> void:
	print("[RONIN_66] checks=%d failures=%s" % [_checks, str(_failures)])
	quit(0 if _failures.is_empty() else 1)
