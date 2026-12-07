extends SceneTree

# Queue 59 [YANGMANCHUN_59]: 양만춘 registered, 안시성 = 고구려's second city (김작 12-03 17:03, stats approved 12-04).
# Real WorldMap.tscn, new game as 조선 ("player") - the F6 path. The numbers are typed from order 59 section 1.
#  1. 양만춘: A, 88 / 80 / 84 / 76, infantry, commander / support, land 1.10, naval 0.80, loyalty 100, stats_approved true,
#     안시성 수성 = team_guard / self_area, range 0, radius 2, power 0, momentum 3, duration 3 (a type the resolver maps)
#  2. portrait korea_yang_man_chun.png: 512x512 RGB, <= 1 MB, the hero panel resolves it
#  3. 안시성: owner goguryeo ("고구려"), governor 양만춘, garrison 1; 소성 요새형 values (국내성's row): troops 120,
#     population 20000, gold 270, food 180, wood / iron / horses stock = seed x 20
#  4. totals: 56 owned cities, 9 unclaimed, 47 factions, 243 stationed, 243 registered, 214 unique skills; the 6-hero
#     cities are unchanged
#  5. 고구려 has a direction to a foreign city from 안시성 (상경 요, 요동 양평 요동 공손, 상도 몽골)

const Placement := preload("res://scripts/worldmap/worldmap_placement_a.gd")
const Checks := preload("res://tests/scripts/support/new_hero_checks.gd")
const WORLDMAP_SCENE_PATH := "res://WorldMap.tscn"
const HERO_ID := "yang_man_chun"
const CITY_ID := "ansiseong"
const SPEC := {
	"name": "양만춘", "stats": [88, 80, 84, 76], "unit": "infantry", "roles": ["commander", "support"], "land": 1.1, "naval": 0.8, "loyalty": 100,
	"skill": ["안시성 수성", "team_guard", "self_area", 0, 2, 0, 3, 3], "approved": true, "city": "ansiseong",
	"portrait": "res://assets/heroes/portraits/korea/korea_yang_man_chun.png",
}
const SIX_CITIES := ["cheorwon 6", "gaeseong 6", "hanseong 6", "jeonju 6", "xianyang 6", "xuchang 6"]
const OWNED := 56
const UNCLAIMED_COUNT := 9
const FACTIONS := 47
const STATIONED := 245
const REGISTERED := 248
const SKILLS := 219

var _checks := 0
var _failures: Array[String] = []
var _main: Node


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	var bad := Checks.problems(HERO_ID, SPEC)
	_expect(bad.is_empty(), "1 / 2. 양만춘 registered as order 59 section 1 with the 512 portrait %s" % str(bad))
	var hero := HeroDefinitionRegistry.get_hero(HERO_ID)
	_expect(str(hero.get("hanja", "")) == "楊萬春" and str(hero.get("skill_name", "")) == "안시성 수성", "1. hanja 楊萬春, skill name 안시성 수성 (%s, %s)" % [str(hero.get("hanja")), str(hero.get("skill_name"))])
	var session := root.get_node("/root/GameSession")
	session.call("request_new_game", "player")
	change_scene_to_file(WORLDMAP_SCENE_PATH)
	for i in 20:
		await process_frame
	_main = current_scene
	_expect(Placement.start_error(_main).is_empty(), "placement A applied without an error %s" % str(Placement.start_error(_main)))
	_check_city()
	_check_totals()
	var targets := Checks.foreign_targets(_main, "goguryeo")
	var from_ansi: Array = targets.filter(func(t): return str(t).begins_with("ansiseong->"))
	from_ansi.sort()
	_expect(from_ansi == ["ansiseong->karakorum", "ansiseong->liaodong", "ansiseong->shangjing"], "5. 고구려 can march from 안시성 to 상도 / 요동 양평 / 상경 %s" % str(from_ansi))
	print("[YANGMANCHUN_59] 고구려 directions: %s" % str(targets))
	print("[YANGMANCHUN_59] checks=%d failures=%s" % [_checks, str(_failures)])
	quit(0 if _failures.is_empty() else 1)


# ---------------------------------------------------------------- 3
func _check_city() -> void:
	var bad := Checks.city_problems(_main, CITY_ID, "goguryeo", HERO_ID, [HERO_ID])
	_expect(bad.is_empty() and WorldMapFactionNames.label("goguryeo") == "고구려", "3. 안시성: owner 고구려, governor 양만춘, garrison 1 with its runtime state there %s" % str(bad))
	var city: Dictionary = _main.call("_get_city_hud_entry", CITY_ID)
	var have := [int(city.get("troops", -1)), int(city.get("population", -1)), int(city.get("gold", -1)), int(city.get("food", -1))]
	_expect(have == [120, 20000, 270, 180], "3. 안시성 = 소성 요새형: troops 120, population 20000, gold 270, food 180 %s" % str(have))
	var other: Dictionary = _main.call("_get_city_hud_entry", "gungnaeseong")
	var same: bool = ["troops", "population", "gold", "food", "population_rating", "commerce_rating", "resource_seed"].all(func(key): return city.get(key) == other.get(key))
	_expect(same, "3. 안시성 carries the same values as 국내성 (the other 소성 요새형)")
	var seed: Dictionary = city.get("resource_seed", {})
	var storage: Dictionary = _main.call("_get_city_storage", CITY_ID)
	var stock := [int(storage.get("wood", -1)), int(storage.get("iron", -1)), int(storage.get("horses", -1))]
	_expect(stock == [int(seed.get("wood", 0)) * 20, int(seed.get("iron", 0)) * 20, int(seed.get("horses", 0)) * 20] and stock == [20, 40, 20], "3. 안시성 warehouse wood / iron / horses = seed x 20 = 20 / 40 / 20 %s" % str(stock))
	_expect(not bool(city.get("capital", true)), "3. 안시성 is not a capital")


# ---------------------------------------------------------------- 4
func _check_totals() -> void:
	var totals := Checks.world_totals(_main)
	_expect([totals.owned, totals.unclaimed, totals.factions] == [OWNED, UNCLAIMED_COUNT, FACTIONS], "4. 56 owned cities, 9 unclaimed, 47 factions (%d / %d / %d)" % [totals.owned, totals.unclaimed, totals.factions])
	_expect(totals.stationed == STATIONED and (totals.duplicates as Array).is_empty(), "4. 245 stationed heroes, no hero in two cities %s (%d)" % [str(totals.duplicates), totals.stationed])
	_expect(HeroDefinitionRegistry.HERO_DATA.size() == REGISTERED and HeroDesignDataRegistry.ensure_loaded() and HeroDesignDataRegistry.get_all_hero_ids().size() == REGISTERED,
		"4. 248 registered heroes (%d)" % HeroDefinitionRegistry.HERO_DATA.size())
	var skills: Array = (JSON.parse_string(FileAccess.get_file_as_string("res://data/heroes/generated/hero_unique_skills.json")) as Dictionary).skills
	_expect(skills.size() == SKILLS, "4. 219 unique skills (%d)" % skills.size())
	_expect(totals.six == SIX_CITIES, "4. the 6-hero cities are unchanged %s" % str(totals.six))
	var placement := Placement.load_placement(HeroDefinitionRegistry.HERO_DATA, _main.get("CITY_HUD_DATA"))
	_expect(bool(placement.ok) and placement.city_order.has(CITY_ID) and str(placement.cities[CITY_ID].faction_id) == "goguryeo", "4. the placement data lists 안시성 as 고구려's")


func _expect(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(label)
		push_error("[YANGMANCHUN_59] FAIL: " + label)
