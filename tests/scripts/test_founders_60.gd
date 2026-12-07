extends SceneTree

# Queue 60 [FOUNDERS_60]: the five founders registered and stationed (김작 12-08 00:17, Drive 266 / 276).
# Real WorldMap.tscn, new game as 조선 ("player") - the F6 path. The numbers are typed from order 60 sections 1, 2, 4.
#  1. the five heroes: stats, unit, roles, land / naval, loyalty 100, stats_approved true, unique skill (an effect type
#     the resolver already maps, action_cost 1, hp_condition null), hanja
#  2. five portraits: 512x512 RGB, <= 1 MB, the hero panel resolves them (아골타 = china_aguda)
#  3. the four cities of section 4: owner, governor, garrison of 5; city values unchanged; no city over its cap
#  4. 완안은술가 / 임득경 / 김인문 stay registered but are in no garrison and have no city in their definition
#     (they become 재야 in queue 66)
#  5. the screen names: the governor name the city panel shows is the Korean name, no hero shows as an ASCII id
#  6. totals: 56 owned / 9 unclaimed / 47 factions / 245 stationed / 248 registered / 219 unique skills

const Placement := preload("res://scripts/worldmap/worldmap_placement_a.gd")
const Checks := preload("res://tests/scripts/support/new_hero_checks.gd")
const WORLDMAP_SCENE_PATH := "res://WorldMap.tscn"
const PORTRAITS := "res://assets/heroes/portraits/"
const HEROES := {
	"seon_deok": {"name": "선덕여왕", "stats": [86, 40, 94, 96], "unit": "archer", "roles": ["commander", "support"], "land": 0.9, "naval": 0.8, "loyalty": 100,
		"skill": ["여근곡", "prediction_debuff", "single_enemy", 4, 0, 0, 3, 1], "approved": true, "city": "gyeongju", "portrait": PORTRAITS + "korea/korea_seon_deok.png", "hanja": "善德女王"},
	"nurhaci": {"name": "누르하치", "stats": [95, 90, 82, 86], "unit": "cavalry", "roles": ["commander", "mobile"], "land": 1.25, "naval": 0.7, "loyalty": 100,
		"skill": ["사르후", "team_command", "self_area", 0, 3, 0, 4, 2], "approved": true, "city": "hetuala", "portrait": PORTRAITS + "manchuria/manchuria_nurhaci.png", "hanja": "努爾哈赤"},
	"hong_tai_ji": {"name": "홍타이지", "stats": [90, 84, 88, 90], "unit": "gunner", "roles": ["commander", "ranged"], "land": 1.15, "naval": 0.7, "loyalty": 100,
		"skill": ["홍의포", "gunner_volley", "enemy_line", 3, 0, 88, 3, 0], "approved": true, "city": "hetuala", "portrait": PORTRAITS + "manchuria/manchuria_hong_tai_ji.png", "hanja": "皇太極"},
	"aguda": {"name": "아골타", "stats": [94, 90, 84, 80], "unit": "cavalry", "roles": ["commander", "vanguard"], "land": 1.25, "naval": 0.65, "loyalty": 100,
		"skill": ["맹안모극", "mounted_team_buff", "self_area", 0, 2, 0, 3, 2], "approved": true, "city": "huining", "portrait": PORTRAITS + "china/china_aguda.png", "hanja": "完顔阿骨打"},
	"li_yuan_hao": {"name": "이원호", "stats": [90, 86, 82, 88], "unit": "cavalry", "roles": ["commander", "assault"], "land": 1.15, "naval": 0.65, "loyalty": 100,
		"skill": ["대하칭제", "team_buff", "self_area", 0, 2, 0, 3, 2], "approved": true, "city": "xingqing", "portrait": PORTRAITS + "china/china_li_yuan_hao.png", "hanja": "李元昊"},
}
## city: [owner, owner's screen name, governor, garrison]
const CITIES := {
	"hetuala": ["qing", "청", "nurhaci", ["nurhaci", "hong_tai_ji", "yangguri", "fiongdon", "anfiyanggu"]],
	"huining": ["jurchen_jin", "금", "aguda", ["aguda", "wanyan_zonghan", "wanyan_zongwang", "wanyan_loushi", "g255_170"]],
	"xingqing": ["xixia", "서하", "li_yuan_hao", ["li_yuan_hao", "li_de_ming", "empress_liang_xia", "mozang_epang", "g255_210"]],
	"gyeongju": ["silla", "신라", "seon_deok", ["seon_deok", "kim_chun_chu", "kim_yu_sin", "jang_bo_go", "munmu_wang"]],
}
## [troops, gold, food] the cities had before this queue (unchanged by it)
const CITY_VALUES := {"hetuala": [200, 410, 260], "huining": [200, 410, 260], "xingqing": [200, 410, 260]}
const LEFT_OUT := {"g255_200": "완안은술가", "g255_238": "임득경", "kim_in_mun": "김인문"}
const SIX_CITIES := ["cheorwon 6", "gaeseong 6", "hanseong 6", "jeonju 6", "xianyang 6", "xuchang 6"]
const OWNED := 56
const UNCLAIMED_COUNT := 9
const FACTIONS := 47
const STATIONED := 245
const REGISTERED := 296
const SKILLS := 267

var _checks := 0
var _failures: Array[String] = []
var _main: Node
var _ascii_only := RegEx.create_from_string("^[\\x00-\\x7F]*$")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	for hero_id in HEROES:
		var bad := Checks.problems(hero_id, HEROES[hero_id])
		var hero := HeroDefinitionRegistry.get_hero(hero_id)
		if str(hero.get("hanja", "")) != str(HEROES[hero_id].hanja) or str(hero.get("skill_name", "")) != str(HEROES[hero_id].skill[0]):
			bad.append("hanja / skill name %s / %s" % [str(hero.get("hanja")), str(hero.get("skill_name"))])
		_expect(bad.is_empty(), "1 / 2. %s (%s) registered as order 60 sections 1-2 with its 512 portrait %s" % [hero_id, HEROES[hero_id].name, str(bad)])
	var session := root.get_node("/root/GameSession")
	session.call("request_new_game", "player")
	change_scene_to_file(WORLDMAP_SCENE_PATH)
	for i in 20:
		await process_frame
	_main = current_scene
	_expect(Placement.start_error(_main).is_empty(), "placement A applied without an error %s" % str(Placement.start_error(_main)))
	_check_cities()
	_check_left_out()
	_check_names()
	_check_totals()
	print("[FOUNDERS_60] checks=%d failures=%s" % [_checks, str(_failures)])
	quit(0 if _failures.is_empty() else 1)


# ---------------------------------------------------------------- 3
func _check_cities() -> void:
	for city_id in CITIES:
		var want: Array = CITIES[city_id]
		var bad := Checks.city_problems(_main, city_id, want[0], want[2], want[3])
		_expect(bad.is_empty() and (want[3] as Array).size() == 5 and WorldMapFactionNames.label(want[0]) == want[1], "3. %s: owner %s, governor %s, the 5 heroes of section 4 %s" % [city_id, want[1], want[2], str(bad)])
	for city_id in CITY_VALUES:
		var city: Dictionary = _main.call("_get_city_hud_entry", city_id)
		var have := [int(city.get("troops", -1)), int(city.get("gold", -1)), int(city.get("food", -1))]
		_expect(have == CITY_VALUES[city_id], "3. %s keeps its city values (troops / gold / food %s)" % [city_id, str(have)])
	var main_script: GDScript = load("res://scripts/worldmap/worldmap_main.gd")
	var legacy: Dictionary = (main_script.get_script_constant_map().get("CITY_HUD_DATA", {}) as Dictionary).get("gyeongju", {})
	var gyeongju: Dictionary = _main.call("_get_city_hud_entry", "gyeongju")
	_expect(["troops", "gold", "food", "population"].all(func(key): return gyeongju.get(key) == legacy.get(key)), "3. 경주 keeps worldmap_main.gd's troops / gold / food / population")
	var placement := Placement.load_placement(HeroDefinitionRegistry.HERO_DATA, _main.get("CITY_HUD_DATA"))
	var cap: Dictionary = placement.get("garrison_cap", {})
	var exceptions: Dictionary = cap.get("exceptions", {})
	var over: Array = placement.city_order.filter(func(c): return (placement.cities[c].stationed as Array).size() > int(exceptions.get(c, cap.get("default", 0))))
	_expect(bool(placement.ok) and int(cap.get("default", 0)) == 5 and over.is_empty() and not CITIES.keys().any(func(c): return exceptions.has(c)), "3. the cap stays 5 for the four cities, no city over its cap %s" % str(over))


# ---------------------------------------------------------------- 4
func _check_left_out() -> void:
	var totals := Checks.world_totals(_main)
	var states: Dictionary = _main.get("_hero_runtime_states")
	var owned: Array = (_main.get("_player_state") as Dictionary).get("owned_hero_ids", [])
	var bad: Array = []
	for hero_id in LEFT_OUT:
		var hero := HeroDefinitionRegistry.get_hero(hero_id)
		if hero.is_empty() or str(hero.get("display_name", "")) != LEFT_OUT[hero_id]:
			bad.append("%s not registered" % hero_id)
		if (totals.where as Dictionary).has(hero_id) or owned.has(hero_id) or not str(hero.get("assigned_city_id", "")).is_empty() or not str(hero.get("placement_id", "")).is_empty():
			bad.append("%s still placed (%s)" % [hero_id, str((totals.where as Dictionary).get(hero_id, hero.get("assigned_city_id", "")))])
		if states.has(hero_id) and not str((states[hero_id] as Dictionary).get("current_city_id", "")).is_empty():
			bad.append("%s runtime state in %s" % [hero_id, str((states[hero_id] as Dictionary).get("current_city_id", ""))])
	_expect(bad.is_empty(), "4. 완안은술가 / 임득경 / 김인문: registered, in no garrison, no city in the definition (재야 in queue 66) %s" % str(bad))


# ---------------------------------------------------------------- 5
func _check_names() -> void:
	var bad: Array = []
	for hero_id in HEROES:
		var hero := HeroDefinitionRegistry.get_hero(hero_id)
		for field in ["display_name", "name"]:
			var text := str(hero.get(field, ""))
			if text != str(HEROES[hero_id].name) or _ascii_only.search(text) != null:
				bad.append("%s %s '%s'" % [hero_id, field, text])
	for city_id in CITIES:
		var governor_name := str(_main.call("_get_hero_display_name", CITIES[city_id][2])) if _main.has_method("_get_hero_display_name") else str(HeroDefinitionRegistry.get_hero(CITIES[city_id][2]).get("display_name", ""))
		if governor_name != str(HEROES[CITIES[city_id][2]].name):
			bad.append("%s governor shows '%s'" % [city_id, governor_name])
	_expect(bad.is_empty(), "5. the five show their Korean names, never an ASCII id %s" % str(bad))
	var ascii_names: Array = HeroDefinitionRegistry.HERO_DATA.keys().filter(func(h): return _ascii_only.search(str(HeroDefinitionRegistry.HERO_DATA[h].get("display_name", ""))) != null)
	_expect(ascii_names.is_empty(), "5. no registered hero has an ASCII display name %s" % str(ascii_names.slice(0, 6)))
	_expect(WorldMapFactionNames.missing(CITIES.values().map(func(row): return row[0])).is_empty(), "5. the four owners are in the faction name table (queue 56)")


# ---------------------------------------------------------------- 6
func _check_totals() -> void:
	var totals := Checks.world_totals(_main)
	_expect([totals.owned, totals.unclaimed, totals.factions] == [OWNED, UNCLAIMED_COUNT, FACTIONS], "6. 56 owned cities, 9 unclaimed, 47 factions (%d / %d / %d)" % [totals.owned, totals.unclaimed, totals.factions])
	_expect(totals.stationed == STATIONED and (totals.duplicates as Array).is_empty(), "6. 245 stationed heroes (243 + 5 - 3), no hero in two cities %s (%d)" % [str(totals.duplicates), totals.stationed])
	_expect(HeroDefinitionRegistry.HERO_DATA.size() == REGISTERED and HeroDesignDataRegistry.ensure_loaded() and HeroDesignDataRegistry.get_all_hero_ids().size() == REGISTERED,
		"6. 296 registered heroes (%d)" % HeroDefinitionRegistry.HERO_DATA.size())
	var skills: Array = (JSON.parse_string(FileAccess.get_file_as_string("res://data/heroes/generated/hero_unique_skills.json")) as Dictionary).skills
	_expect(skills.size() == SKILLS, "6. 267 unique skills (%d)" % skills.size())
	_expect(totals.six == SIX_CITIES, "6. the 6-hero cities are unchanged %s" % str(totals.six))


func _expect(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(label)
		push_error("[FOUNDERS_60] FAIL: " + label)
