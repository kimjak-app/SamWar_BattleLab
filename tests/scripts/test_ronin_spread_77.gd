extends SceneTree

# Queue 77 [RONIN_SPREAD_77]: the 12 ronin who all waited in 장사 are spread out. Real WorldMap.tscn, new game.
#  1. cap: every city that holds one of the 12 has at most city_cap (3) ronin in all, rule 2 / 3 never put more than
#     3 in a city, the 12 sit in 4 cities; only the two rule-1 base cities (한성 5, 경주 4) are above 3, as before
#  2. group: all 12 are in a city of the 대륙 group, a real city of the map, and the running game agrees
#  3. rule: a rule-2 row is in a city nobody owns, a rule-3 row only exists once the unclaimed cities of the group
#     are full, and its city is the first one below the cap in the officer's near_cities line
#  4. the other 39: hero -> city is what queue 66 wrote, in the same order
#  5. save: a save made before this queue (the 12 in 장사) keeps them in 장사 after the load; a save without the
#     list starts from the new table

const WORLDMAP_SCENE_PATH := "res://WorldMap.tscn"
const DATA := "res://data/worldmap/ronin_placement.json"
const TUNING := "res://data/worldmap/officer_actions_tuning.json"
const GROUP := "대륙"
const OLD_CITY := "changsha"
const TWELVE := ["wang_ben", "yu_liao", "han_qin_hu", "lai_hu_er", "wei_zheng", "qin_shubao", "wei_xu", "song_xian", "chen_gui", "li_guang", "li_ling", "li_guangli"]
const REST := {"kim_jong_seo": "hanseong", "ryu_seong_ryong": "hanseong", "sejong": "hanseong", "yi_bang_won": "hanseong", "choe_mu_seon": "hanseong", "yang_gyu": "gaeseong", "gang_min_cheom": "gaeseong", "gwan_chang": "gyeongju", "choe_chi_won": "gyeongju", "al_cheon": "gyeongju", "do_chim": "sabi", "geom_mo_jam": "sabi", "sa_taek_ji_jeok": "sabi", "chu_heo_jo": "jeonju", "eun_bu": "cheorwon", "ha_ji_wang": "goryeong", "gu_hyeong_wang": "goryeong", "kim_seo_hyeon": "goryeong", "go_sin_geol": "jeju", "bu_eon_gyeong": "jeju", "dae_gwang_hyeon": "sanggyeong_yongcheonbu", "jeong_hyo_gongju": "sanggyeong_yongcheonbu", "matsuda_norihide": "odawara", "obaiin": "odawara", "hojo_ujikuni": "odawara", "yoshida_shigetoshi": "tosa", "hisatake_chikanao": "tosa", "amakasu_kagemochi": "echigo", "nagao_masakage": "echigo", "mori_motokiyo": "hiroshima", "sanjo_no_kata": "kofu", "wakisaka_yasuharu": "osaka", "kato_yoshiaki": "osaka", "ding_feng": "jianye", "liu_bing_zhong": "karakorum", "chabi": "karakorum", "g255_200": "huining", "g255_238": "xingqing", "kim_in_mun": "gyeongju"}

var _checks := 0
var _failures: Array[String] = []
var _main: Node
var _rows: Array = []
var _rule := {}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	_rows = (parsed as Dictionary).get("ronin", []) if parsed is Dictionary else []
	var tuning: Variant = JSON.parse_string(FileAccess.get_file_as_string(TUNING))
	_rule = (tuning as Dictionary).get("ronin", {}) if tuning is Dictionary else {}
	_expect(bool(root.get_node("/root/GameSession").call("request_new_game", "player")), "new game requested")
	_expect(change_scene_to_file(WORLDMAP_SCENE_PATH) == OK, "WorldMap scene transition starts")
	for i in 8:
		await process_frame
	_main = current_scene
	_expect(_main != null and _main.scene_file_path == WORLDMAP_SCENE_PATH, "WorldMap scene loaded")
	if _main == null:
		_finish()
		return
	_check_cap()
	_check_group()
	_check_rule()
	_check_rest()
	_check_save()
	_finish()


func _by_id() -> Dictionary:
	var result := {}
	for row in _rows:
		result[str(row.hero_id)] = row
	return result


func _owned(city_id: String) -> bool:
	var owner := str(_main.call("_get_city_owner_id_for_battle_context", city_id))
	return not owner.is_empty() and owner != "neutral" and owner != "none"


# ---------------------------------------------------------------- 1
func _check_cap() -> void:
	var cap := int(_rule.get("city_cap", 0))
	_expect(cap == 3, "1. city_cap is 3 (%d)" % cap)
	var by_id := _by_id()
	_expect(TWELVE.all(func(h): return by_id.has(h)) and _rows.size() == TWELVE.size() + REST.size(), "1. the 12 and the 39 are the whole list (%d)" % _rows.size())
	var all_in := {}       # every ronin of a city
	var steered := {}      # the ones rule 2 / 3 placed
	var twelve_in := {}
	for row in _rows:
		var city_id := str(row.city_id)
		all_in[city_id] = int(all_in.get(city_id, 0)) + 1
		if int(row.rule) != 1:
			steered[city_id] = int(steered.get(city_id, 0)) + 1
		if TWELVE.has(str(row.hero_id)):
			twelve_in[city_id] = int(twelve_in.get(city_id, 0)) + 1
	var over := twelve_in.keys().filter(func(c): return int(all_in[c]) > cap)
	_expect(over.is_empty(), "1. every city that holds one of the 12 has at most %d ronin in all %s" % [cap, str(over)])
	_expect(steered.keys().all(func(c): return int(steered[c]) <= cap), "1. rule 2 / 3 put at most %d in a city %s" % [cap, str(steered)])
	_expect(twelve_in.size() == 4 and int(twelve_in.get(OLD_CITY, 0)) == 3, "1. the 12 are in %d cities, 장사 keeps %d" % [twelve_in.size(), int(twelve_in.get(OLD_CITY, 0))])
	var above := all_in.keys().filter(func(c): return int(all_in[c]) > cap)
	above.sort()
	_expect(above == ["gyeongju", "hanseong"], "1. only the two rule-1 base cities hold more than %d (not touched by this queue) %s" % [cap, str(above)])
	print("[RONIN_SPREAD_77] the 12: %s" % str(twelve_in))
	for hero_id in TWELVE:
		var row: Dictionary = by_id.get(hero_id, {})
		print("[RONIN_SPREAD_77]   %s (%s) rule %d -> %s %s" % [str(row.get("name", "")), str(row.get("roster_faction", "")), int(row.get("rule", 0)), str(row.get("city_name", "")), str(row.get("city_id", ""))])


# ---------------------------------------------------------------- 2
func _check_group() -> void:
	var markers: Dictionary = _main.get("_city_markers_by_id")
	var by_id := _by_id()
	var wrong := []
	for hero_id in TWELVE:
		var row: Dictionary = by_id.get(hero_id, {})
		var city_id := str(row.get("city_id", ""))
		if not markers.has(city_id) or WorldMapRecruit.city_group(city_id) != GROUP or str(row.get("group", "")) != GROUP:
			wrong.append("%s: %s (%s)" % [hero_id, city_id, WorldMapRecruit.city_group(city_id)])
	_expect(wrong.is_empty(), "2. all 12 are in a 대륙 city of the map %s" % str(wrong))
	_expect(TWELVE.all(func(h): return WorldMapRonin.is_ronin(_main, h) and WorldMapRonin.city_of(_main, h) == str((by_id[h] as Dictionary).city_id)), "2. the running game puts the 12 where the data file says")
	var counted := 0
	var seen := {}
	for hero_id in TWELVE:
		var city_id := WorldMapRonin.city_of(_main, hero_id)
		if not seen.has(city_id):
			seen[city_id] = true
			counted += WorldMapRonin.ids_in_city(_main, city_id).size()
	_expect(counted == TWELVE.size(), "2. those cities hold the 12 and no other ronin (%d)" % counted)


# ---------------------------------------------------------------- 3
func _check_rule() -> void:
	var near: Dictionary = _rule.get("near_cities", {})
	var markers: Dictionary = _main.get("_city_markers_by_id")
	var unknown := []
	for faction in near:
		for city_id in near[faction]:
			if not markers.has(str(city_id)) or WorldMapRecruit.city_group(str(city_id)) != GROUP:
				unknown.append("%s: %s" % [str(faction), str(city_id)])
	_expect(unknown.is_empty() and near.size() == 5, "3. near_cities names 대륙 cities of the map for the 5 roster factions %s" % str(unknown))
	var by_id := _by_id()
	var wrong := []
	var filled := {}
	var cap := int(_rule.get("city_cap", 0))
	var empty_cities := markers.keys().filter(func(c): return WorldMapRecruit.city_group(str(c)) == GROUP and not _owned(str(c)))
	for row in _rows:
		if int(row.rule) != 1 and not TWELVE.has(str(row.hero_id)):
			wrong.append("%s: rule %d outside the 12" % [str(row.hero_id), int(row.rule)])
	for hero_id in TWELVE:           # the list's order = the order the tool placed them in
		var row: Dictionary = by_id.get(hero_id, {})
		var city_id := str(row.get("city_id", ""))
		match int(row.get("rule", 0)):
			2:
				if _owned(city_id):
					wrong.append("%s: rule 2 in an owned city %s" % [hero_id, city_id])
			3:
				if empty_cities.any(func(c): return int(filled.get(str(c), 0)) < cap):
					wrong.append("%s: rule 3 while an unclaimed city has room" % hero_id)
				var line: Array = near.get(str(row.get("roster_faction", "")), [])
				var want := ""
				for candidate in line:
					if int(filled.get(str(candidate), 0)) < cap:
						want = str(candidate)
						break
				if want.is_empty() or want != city_id:
					wrong.append("%s: rule 3 in %s, the near line gives '%s'" % [hero_id, city_id, want])
			_:
				wrong.append("%s: rule %d" % [hero_id, int(row.get("rule", 0))])
		filled[city_id] = int(filled.get(city_id, 0)) + 1
	_expect(wrong.is_empty(), "3. rule 2 = an unclaimed city, rule 3 = the first near city below the cap once the unclaimed ones are full %s" % str(wrong.slice(0, 8)))
	_expect(empty_cities.size() == 1 and str(empty_cities[0]) == OLD_CITY, "3. 장사 is the only unclaimed 대륙 city as the game starts %s" % str(empty_cities))


# ---------------------------------------------------------------- 4
func _check_rest() -> void:
	var moved := []
	var order := []
	for row in _rows:
		var hero_id := str(row.hero_id)
		if TWELVE.has(hero_id):
			continue
		order.append(hero_id)
		if str(REST.get(hero_id, "")) != str(row.city_id) or int(row.rule) != 1:
			moved.append("%s: %s -> %s" % [hero_id, str(REST.get(hero_id, "")), str(row.city_id)])
	_expect(moved.is_empty() and order.size() == REST.size(), "4. the other 39 are where queue 66 put them, all by rule 1 %s" % str(moved.slice(0, 8)))
	_expect(order == REST.keys(), "4. the other 39 keep their order in the list")
	_expect(_rows.map(func(row): return str(row.hero_id)).slice(_rows.size() - 3) == ["g255_200", "g255_238", "kim_in_mun"], "4. the three of queue 60 still close the list")


# ---------------------------------------------------------------- 5
func _check_save() -> void:
	var start := WorldMapRonin.initial()
	var saved: Dictionary = JSON.parse_string(JSON.stringify(_main.call("_serialize_worldmap_state")))
	var list: Dictionary = (saved["player_state"] as Dictionary)[WorldMapRonin.STATE_KEY]
	for hero_id in TWELVE:
		list[hero_id] = OLD_CITY       # what a save made before this queue holds
	_expect(bool(_main.call("_apply_worldmap_state", saved.duplicate(true))), "5. a save made before this queue loads")
	_expect(TWELVE.all(func(h): return WorldMapRonin.city_of(_main, h) == OLD_CITY) and WorldMapRonin.ids_in_city(_main, OLD_CITY).size() == TWELVE.size(), "5. the saved places win: the 12 are still in 장사 (%d)" % WorldMapRonin.ids_in_city(_main, OLD_CITY).size())
	_expect(REST.keys().all(func(h): return WorldMapRonin.city_of(_main, h) == str(REST[h])) and WorldMapRonin.state(_main).size() == start.size(), "5. the other 39 of that save are where they were")
	var again: Dictionary = JSON.parse_string(JSON.stringify(_main.call("_serialize_worldmap_state")))
	_expect(TWELVE.all(func(h): return str(((again["player_state"] as Dictionary)[WorldMapRonin.STATE_KEY] as Dictionary).get(h, "")) == OLD_CITY), "5. saving again keeps the saved places")
	var no_list := saved.duplicate(true)
	(no_list["player_state"] as Dictionary).erase(WorldMapRonin.STATE_KEY)
	_expect(bool(_main.call("_apply_worldmap_state", no_list.duplicate(true))), "5. a save without the list loads")
	_expect(WorldMapRonin.state(_main) == start and WorldMapRonin.ids_in_city(_main, OLD_CITY).size() == 3, "5. a save without the list starts from the new table (장사 %d)" % WorldMapRonin.ids_in_city(_main, OLD_CITY).size())


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)
		push_error("[RONIN_SPREAD_77] FAIL: %s" % message)


func _finish() -> void:
	print("[RONIN_SPREAD_77] checks=%d failures=%s" % [_checks, str(_failures)])
	quit(0 if _failures.is_empty() else 1)
