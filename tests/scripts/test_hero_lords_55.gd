extends SceneTree

# Queue 55 [HERO_LORDS_55]: 15 new lords + 서희 registered, portraits linked, 고려 at 개성, 조선 = 한성 only.
# Real WorldMap.tscn, new game as 조선 ("player") - the F6 path. The numbers below are typed from Drive 220 (= 212
# sections 3-4), 마초 from Drive 222, 서희 from roster_245 - not read back from the source file the tool used.
#  1. registry: 180 heroes (163 + 16 + queue 57's 다테 마사무네); the 16 are in HeroDefinitionRegistry, base stats, battle profiles, unique
#     skills and initial loyalty with the table's numbers; every one stats_approved == false; faction fields empty
#  2. the 16 unique skills use effect types the first 163 skills already use, and the battle resolver maps them
#  3. portraits: 16 files, 512x512 RGB, <= 1 MB; the hero panel's helper resolves exactly that file; no picture under
#     assets/heroes/portraits is a 2K original (no side >= 1536)
#  4. new game: the 9 cities of order section 3 (owner / governor / garrison / count); 조선 owns 한성 only, 고려 owns
#     개성 only; 174 stationed (queue 57: + 다테 마사무네), no duplicate; exactly 4 cities hold 6 heroes (queue 57 added 센다이, queue 57b took it out again) and they are the cap's exception list;
#     마등 / 마초 / 유방 / 한신 / 장량 / 소하 were registered without a city; queue 58 stations them in 하서 / 함양
#     (queue 58 totals: 242 registered, 242 stationed, 6 cities with 6 heroes)
#  5. garrison cap: default 5, exceptions 전주 / 철원 / 개성 / 한성 = 6 (data); a 6th hero in another city is a data error
#  6. faction colour: goryeo is in the palette (2D OWNER_COLORS too), not grey, listed as temporary
#  7. save -> load: 개성 stays 고려's and the garrisons of the 9 cities / the 6 unplaced stay as they were

const Placement := preload("res://scripts/worldmap/worldmap_placement_a.gd")
const OldSave := preload("res://tools/make_placement_a_old_save_baseline.gd")
const WORLDMAP_SCENE_PATH := "res://WorldMap.tscn"
const MANUAL_SAVE := "user://worldmap_manual_save.json"
const CHECKPOINT_SAVE := "user://worldmap_left_panel_state.json"
const OVER_CAP_RUNTIME := "user://placement_a_over_cap_for_test.json"
const MAP_CONFIG := "res://worldmap3d/maps/eastasia/map_config.json"
const MARKER_SCRIPT := "res://scripts/worldmap_city_marker.gd"
const PORTRAIT_ROOT := "res://assets/heroes/portraits"
const REGISTERED := 296   # queue 57: + 다테 마사무네; queue 58: + 62 (33 with a unique skill, 29 일반무장), appended after the 16
const STATIONED := 245   # queue 58: every registered hero is stationed (the 6 unplaced lords went to 함양 / 하서)
const AFTER_LORDS := 117   # heroes registered after the 16 (queue 57: 1, queue 58: 62, queue 59: 1, queue 60: 5, queue 66: 48 ronin)
const SKILLS := 267   # unique skills: the 일반무장 of queue 58 have none (Drive 241 answer)

## hero_id -> [name, leadership, martial, intelligence, politics, unit, primary, secondary, land, naval, loyalty,
##             skill name, effect_type, target_mode, range, radius, power, momentum, duration, portrait region]
const LORDS := {
	"sun_jian": ["손견", 92, 93, 74, 72, "cavalry", "assault", "commander", 1.15, 1.05, 100, "강동맹호", "charge_damage", "single_enemy", 3, 0, 92, 3, 0, "china"],
	"sun_quan": ["손권", 84, 70, 86, 94, "infantry", "commander", "support", 1.0, 1.15, 100, "수성지주", "team_support", "self_area", 0, 2, 0, 3, 2, "china"],
	"yuan_shao": ["원소", 88, 72, 76, 82, "cavalry", "commander", "support", 1.05, 0.75, 100, "사세삼공", "team_buff", "self_area", 0, 2, 0, 3, 2, "china"],
	"dong_zhuo": ["동탁", 86, 88, 70, 40, "cavalry", "assault", "commander", 1.15, 0.7, 100, "서량폭군", "fear_aoe", "self_area_enemy", 0, 2, 0, 3, 1, "china"],
	"zhang_jiao": ["장각", 82, 40, 92, 80, "archer", "tactician", "support", 0.9, 0.7, 100, "태평도", "rally_restore", "ally_area", 3, 2, 0, 3, 2, "china"],
	"sima_yi": ["사마의", 98, 60, 99, 94, "archer", "tactician", "commander", 1.0, 0.8, 90, "견벽청야", "team_guard", "self_area", 0, 3, 0, 4, 3, "china"],
	"ma_teng": ["마등", 84, 82, 62, 66, "cavalry", "commander", "assault", 1.15, 0.65, 100, "서량철기", "mounted_team_buff", "self_area", 0, 2, 0, 3, 2, "china"],
	"ma_chao": ["마초", 92, 97, 56, 42, "cavalry", "assault", "vanguard", 1.2, 0.65, 95, "금마초", "charge_line", "enemy_line", 4, 0, 98, 3, 0, "china"],   # Drive 222: S, 지휘 92, 위력 98
	"liu_bang": ["유방", 88, 68, 82, 95, "infantry", "commander", "support", 1.05, 0.8, 100, "선입관중", "team_action_buff", "self_area", 0, 3, 0, 4, 2, "china"],
	"han_xin": ["한신", 100, 86, 95, 70, "infantry", "commander", "tactician", 1.15, 0.9, 92, "십면매복", "encirclement_debuff", "enemy_area", 5, 3, 0, 4, 2, "china"],
	"zhang_liang": ["장량", 75, 38, 100, 94, "archer", "tactician", "support", 0.85, 0.75, 98, "사면초가", "aoe_debuff", "enemy_area", 5, 3, 0, 4, 2, "china"],
	"xiao_he": ["소하", 62, 30, 90, 100, "infantry", "support", "tactician", 0.8, 0.75, 100, "관중보급", "team_logistics", "self_area", 0, 3, 0, 3, 2, "china"],
	"gyeon_hwon": ["견훤", 90, 88, 76, 70, "cavalry", "commander", "assault", 1.15, 0.9, 100, "공산대첩", "charge_aoe", "enemy_area", 4, 1, 90, 3, 0, "korea"],
	"gung_ye": ["궁예", 86, 84, 82, 58, "infantry", "commander", "tactician", 1.05, 0.85, 100, "관심법", "prediction_debuff", "single_enemy", 4, 0, 0, 3, 2, "korea"],
	"wang_geon": ["왕건", 90, 80, 86, 92, "cavalry", "commander", "support", 1.05, 1.1, 100, "삼한일통", "team_morale", "self_area", 0, 3, 0, 4, 2, "korea"],
	"seo_hui": ["서희", 82, 48, 97, 96, "archer", "tactician", "support", 0.85, 0.8, 99, "강동6주", "command_debuff", "single_enemy", 4, 0, 0, 2, 2, "korea"],   # roster_245
}
const UNPLACED := ["ma_teng", "ma_chao", "liu_bang", "han_xin", "zhang_liang", "xiao_he"]
## Order section 3: city -> [owner, governor, garrison]
const CITIES := {
	"gaeseong": ["goryeo", "wang_geon", ["wang_geon", "gang_gam_chan", "choe_yeong", "yun_gwan", "cheok_jun_gyeong", "seo_hui"]],
	"hanseong": ["player", "yi_sun_sin", ["yi_sun_sin", "jeong_do_jeon", "kwon_yul", "gwak_jae_u", "kim_deok_ryeong", "go_gyeong_myeong"]],
	"jeonju": ["hubaekje", "gyeon_hwon", ["gyeon_hwon", "choe_seung_u", "geum_gang", "gong_jik", "sang_gwi", "ji_jeom"]],
	"cheorwon": ["taebong", "gung_ye", ["gung_ye", "bok_ji_gyeom", "yi_heun_am", "yun_sin_dal", "jong_gan", "hwan_seon_gil"]],
	"jiangdong": ["sun_jian", "sun_jian", ["sun_jian", "sun_quan", "cheng_pu", "sun_jing", "zu_mao"]],
	"jizhou": ["yuan_shao", "yuan_shao", ["yuan_shao", "shen_pei", "yuan_tan", "guo_tu"]],
	"changan": ["dong_zhuo", "dong_zhuo", ["dong_zhuo", "xu_rong", "zhang_ji_dongzhuo", "niu_fu", "fan_chou"]],
	"puyang": ["zhang_jiao", "zhang_jiao", ["zhang_jiao", "bo_cai", "zhang_mancheng", "han_zhong_yt"]],
	"xuchang": ["wei", "cao_ren", ["cao_ren", "xiahou_yuan", "dian_wei", "sima_yi", "jia_chong", "chen_tai"]],   # queue 58: + 가충, 진태
}
const SIX_CITIES := ["cheorwon", "gaeseong", "hanseong", "jeonju", "xianyang", "xuchang"]   # queue 57b: 센다이 is back to 5; queue 58: + 함양, 허창
## queue 58: the 6 lords that had no city now have one (마등 / 마초 하서, 유방 / 한신 / 장량 / 소하 함양)
const PLACED_BY_58 := {"ma_teng": "hexi", "ma_chao": "hexi", "liu_bang": "xianyang", "han_xin": "xianyang", "zhang_liang": "xianyang", "xiao_he": "xianyang"}

var _checks := 0
var _failures: Array[String] = []
var _main: Node
var _session: Node
var _saved_files := {}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	_session = root.get_node("/root/GameSession")
	_backup_saves()
	_check_registry()
	_check_effect_types()
	_check_portraits()
	_check_palette()
	await _new_game_world()
	_check_world("4. new game")
	_check_cap()
	await _check_save_load()
	_restore_saves()
	_finish()


# ---------------------------------------------------------------- 1
func _check_registry() -> void:
	var all_ids: Array = HeroDefinitionRegistry.HERO_DATA.keys()
	_expect(all_ids.size() == REGISTERED and all_ids.slice(REGISTERED - 16 - AFTER_LORDS, REGISTERED - AFTER_LORDS) == LORDS.keys(), "1. %d registered, the 16 appended in the order's order (%d)" % [REGISTERED, all_ids.size()])
	_expect(HeroDesignDataRegistry.ensure_loaded() and HeroDesignDataRegistry.get_load_error().is_empty() and HeroDesignDataRegistry.get_all_hero_ids().size() == REGISTERED,
		"1. design data loads with %d heroes (%s)" % [REGISTERED, HeroDesignDataRegistry.get_load_error()])
	var names := {}
	for hero_id in all_ids:
		names[str(HeroDefinitionRegistry.HERO_DATA[hero_id].get("display_name", ""))] = true
	_expect(names.size() == REGISTERED, "1. display names unique (%d)" % names.size())
	var tables := {}
	for pair in [["hero_base_stats", "heroes"], ["hero_battle_profiles", "profiles"], ["hero_unique_skills", "skills"], ["hero_initial_loyalty", "heroes"]]:
		var rows := {}
		for row in (JSON.parse_string(FileAccess.get_file_as_string("res://data/heroes/generated/%s.json" % pair[0])) as Dictionary)[pair[1]]:
			rows[str(row.hero_id)] = row
		tables[pair[0]] = rows
	for hero_id in LORDS:
		var want: Array = LORDS[hero_id]
		var bad: Array = []
		var base: Dictionary = (tables.hero_base_stats as Dictionary).get(hero_id, {})
		var profile: Dictionary = (tables.hero_battle_profiles as Dictionary).get(hero_id, {})
		var skill: Dictionary = (tables.hero_unique_skills as Dictionary).get(hero_id, {})
		var loyalty: Dictionary = (tables.hero_initial_loyalty as Dictionary).get(hero_id, {})
		var stats: Dictionary = base.get("stats", {})
		var multipliers: Dictionary = base.get("battle_multipliers", {})
		if str(base.get("display_name", "")) != want[0] or [int(stats.get("leadership", -1)), int(stats.get("martial", -1)), int(stats.get("intelligence", -1)), int(stats.get("politics", -1))] != [want[1], want[2], want[3], want[4]]:
			bad.append("base stats %s" % str(stats))
		if not is_equal_approx(float(multipliers.get("land", -1)), float(want[8])) or not is_equal_approx(float(multipliers.get("naval", -1)), float(want[9])):
			bad.append("multipliers %s" % str(multipliers))
		if [str(profile.get("unit_type", "")), str(profile.get("primary_role", "")), str(profile.get("secondary_role", "")), str(profile.get("unique_skill_id", ""))] != [want[5], want[6], want[7], "%s_unique" % hero_id]:
			bad.append("profile %s" % str(profile))
		if int(loyalty.get("initial_loyalty", -1)) != int(want[10]):
			bad.append("loyalty %s" % str(loyalty))
		if [str(skill.get("skill_id", "")), str(skill.get("display_name", "")), str(skill.get("effect_type", "")), str(skill.get("target_mode", ""))] != ["%s_unique" % hero_id, want[11], want[12], want[13]] \
				or [int(skill.get("range", -1)), int(skill.get("radius", -1)), int(skill.get("power", -1)), int(skill.get("momentum_cost", -1)), int(skill.get("duration_turns", -1))] != [want[14], want[15], want[16], want[17], want[18]]:
			bad.append("skill %s" % str(skill))
		# the composed runtime definition (what the game reads)
		var hero := HeroDefinitionRegistry.get_hero(hero_id)
		if [int(hero.get("leadership", -1)), int(hero.get("martial", -1)), int(hero.get("intelligence", -1)), int(hero.get("politics", -1))] != [want[1], want[2], want[3], want[4]] \
				or str(hero.get("unit_type", "")) != want[5] or int(hero.get("initial_loyalty", -1)) != int(want[10]) or str(hero.get("skill_effect_type", "")) != want[12] \
				or int(hero.get("skill_power", -1)) != int(want[16]) or str((hero.get("design_unique_skill", {}) as Dictionary).get("effect_type", "")) != want[12]:
			bad.append("runtime definition")
		if hero.has("runtime_factory_error"):
			bad.append("runtime_factory_error %s" % str(hero.get("runtime_factory_error")))
		if hero.get("stats_approved") != false:
			bad.append("stats_approved %s" % str(hero.get("stats_approved")))
		for field in ["faction_id", "force_id", "side", "nation"]:
			if not hero.has(field) or str(hero.get(field)) != "":
				bad.append("faction field %s" % field)
		_expect(bad.is_empty(), "1. %s (%s) registered with the table's numbers, stats_approved false %s" % [hero_id, want[0], str(bad)])


# ---------------------------------------------------------------- 2
func _check_effect_types() -> void:
	var skills: Array = (JSON.parse_string(FileAccess.get_file_as_string("res://data/heroes/generated/hero_unique_skills.json")) as Dictionary).skills
	var old_types := {}
	for i in REGISTERED - 16 - AFTER_LORDS:
		old_types[str(skills[i].effect_type)] = true
	var unknown: Array = []
	for hero_id in LORDS:
		var effect_type := str(LORDS[hero_id][12])
		var skill_def := HeroDesignDataRegistry.get_unique_skill("%s_unique" % hero_id)
		if not old_types.has(effect_type) or not BattleSkillResolver.ARCHETYPE_BY_EFFECT_TYPE.has(effect_type) or not bool(BattleSkillResolver.validate_skill(skill_def).get("ok", false)) \
				or BattleSkillResolver.get_unimplemented_log_count(effect_type) != 0:
			unknown.append("%s %s" % [hero_id, effect_type])
	_expect(skills.size() == SKILLS and unknown.is_empty(), "2. the 16 unique skills use effect types the first 163 already use and the resolver maps (0 new types) %s" % str(unknown))
	# order 1-4: 강감찬's type next to 왕건's (reported, not changed)
	print("[HERO_LORDS_55] 강감찬 effect_type=%s 왕건 effect_type=%s" % [str(HeroDefinitionRegistry.get_hero("gang_gam_chan").get("skill_effect_type")), str(HeroDefinitionRegistry.get_hero("wang_geon").get("skill_effect_type"))])


# ---------------------------------------------------------------- 3
func _check_portraits() -> void:
	var bad: Array = []
	for hero_id in LORDS:
		var want_path := "%s/%s/%s_%s.png" % [PORTRAIT_ROOT, LORDS[hero_id][19], LORDS[hero_id][19], hero_id]
		var hero := HeroDefinitionRegistry.get_hero(hero_id)
		var image := Image.load_from_file(ProjectSettings.globalize_path(want_path)) if FileAccess.file_exists(want_path) else null
		var bytes := FileAccess.get_file_as_bytes(want_path).size() if FileAccess.file_exists(want_path) else 0
		if str(hero.get("portrait_path", "")) != want_path or image == null or image.get_size() != Vector2i(512, 512) or image.get_format() != Image.FORMAT_RGB8 or bytes > 1000000 \
				or WorldMapHeroPortraitHelper.get_hero_portrait_path(hero) != want_path or WorldMapHeroPortraitHelper.load_hero_portrait_texture(hero) == null:
			bad.append(hero_id)
	_expect(bad.is_empty(), "3. 16 portraits: 512x512 RGB, <= 1 MB, and the hero panel's helper resolves that file %s" % str(bad))
	var originals: Array = []
	var files := _png_files(PORTRAIT_ROOT)
	for path in files:
		var image := Image.load_from_file(ProjectSettings.globalize_path(path))
		if image == null or maxi(image.get_width(), image.get_height()) >= 1536:
			originals.append(path)
	_expect(files.size() >= 16 and originals.is_empty(), "3. no 2K original under %s (%d pictures, none with a side >= 1536) %s" % [PORTRAIT_ROOT, files.size(), str(originals.slice(0, 6))])


func _png_files(folder: String) -> Array[String]:
	var out: Array[String] = []
	for name in DirAccess.get_files_at(folder):
		if name.ends_with(".png"):
			out.append("%s/%s" % [folder, name])
	for sub in DirAccess.get_directories_at(folder):
		out.append_array(_png_files("%s/%s" % [folder, sub]))
	return out


# ---------------------------------------------------------------- 4 / 7
func _check_world(label: String) -> void:
	_expect(Placement.start_error(_main).is_empty() and Placement.is_placement_world(_main.get("_player_state")), "%s: placement A applied without an error %s" % [label, str(Placement.start_error(_main))])
	var seen := {}
	var dup: Array = []
	var by_owner := {}
	var six: Array = []
	for city_id in _main.get("CITY_HUD_DATA"):
		var entry: Dictionary = _main.call("_get_city_hud_entry", city_id)
		var heroes: Array = entry.get("stationed_hero_ids", [])
		for hero_id in heroes:
			if seen.has(hero_id):
				dup.append(hero_id)
			seen[hero_id] = city_id
		if heroes.size() >= 6:
			six.append("%s %d" % [city_id, heroes.size()])
		var owner_id := str(entry.get("owner", ""))
		if not by_owner.has(owner_id):
			by_owner[owner_id] = []
		(by_owner[owner_id] as Array).append(city_id)
	six.sort()
	_expect(seen.size() == STATIONED and dup.is_empty(), "%s: %d stationed heroes, duplicates %s (%d)" % [label, STATIONED, str(dup), seen.size()])
	_expect(six == SIX_CITIES.map(func(c): return "%s 6" % c), "%s: exactly 전주 / 철원 / 개성 / 한성 / 함양 / 허창 hold 6 heroes, no city more %s" % [label, str(six)])
	_expect(by_owner.get("player", []) == ["hanseong"], "%s: 조선 (player) owns 한성 only %s" % [label, str(by_owner.get("player", []))])
	_expect(by_owner.get("goryeo", []) == ["gaeseong"], "%s: 고려 (goryeo) owns 개성 only %s" % [label, str(by_owner.get("goryeo", []))])
	var hero_states: Dictionary = _main.get("_hero_runtime_states")
	for city_id in CITIES:
		var want: Array = CITIES[city_id]
		var entry: Dictionary = _main.call("_get_city_hud_entry", city_id)
		var have: Array = (entry.get("stationed_hero_ids", []) as Array).duplicate()
		var want_heroes: Array = (want[2] as Array).duplicate()
		have.sort()
		want_heroes.sort()
		var states_ok: bool = (want[2] as Array).all(func(h): return str((hero_states.get(h, {}) as Dictionary).get("current_city_id", "")) == city_id and str((hero_states.get(h, {}) as Dictionary).get("faction_id", "")) == want[0])
		_expect(str(entry.get("owner", "")) == want[0] and str(entry.get("governor_id", "")) == want[1] and have == want_heroes and states_ok,
			"%s: %s owner %s, governor %s, %d heroes with their runtime state there (owner '%s', governor '%s', heroes %s)" % [label, city_id, want[0], want[1], want_heroes.size(), str(entry.get("owner", "")), str(entry.get("governor_id", "")), str(have)])
	var owned: Array = ((_main.get("_player_state") as Dictionary).get("owned_hero_ids", []) as Array).duplicate()
	var want_owned: Array = (CITIES.hanseong[2] as Array).duplicate()
	owned.sort()
	want_owned.sort()
	_expect(owned == want_owned, "%s: the player owns the six heroes of 한성 and no one else %s" % [label, str(owned)])
	var misplaced: Array = UNPLACED.filter(func(h): return str(seen.get(h, "")) != PLACED_BY_58[h] or str((hero_states.get(h, {}) as Dictionary).get("current_city_id", "")) != PLACED_BY_58[h] or str(HeroDefinitionRegistry.get_hero(h).get("assigned_city_id", "")) != PLACED_BY_58[h] or owned.has(h))
	_expect(misplaced.is_empty(), "%s: the 6 lords queue 55 left without a city are stationed in 하서 / 함양 since queue 58 (definition, garrison and runtime state agree) %s" % [label, str(misplaced)])
	var gaeseong: Dictionary = _main.call("_get_city_hud_entry", "gaeseong")
	_expect(not bool(gaeseong.get("capital", true)) and int(gaeseong.get("troops", -1)) == 120, "%s: 개성 keeps its queue-47 small-city values (troops %s, capital %s)" % [label, str(gaeseong.get("troops")), str(gaeseong.get("capital"))])


# ---------------------------------------------------------------- 5
func _check_cap() -> void:
	var hud: Dictionary = _main.get("CITY_HUD_DATA")
	var placement := Placement.load_placement(HeroDefinitionRegistry.HERO_DATA, hud)
	var cap: Dictionary = placement.get("garrison_cap", {})
	var exceptions: Dictionary = cap.get("exceptions", {})
	var exception_ids: Array = exceptions.keys()
	exception_ids.sort()
	_expect(bool(placement.ok) and int(cap.get("default", 0)) == 5 and exception_ids == SIX_CITIES and exceptions.values().all(func(v): return int(v) == 6),
		"5. garrison cap data: default 5, exceptions 전주 / 철원 / 개성 / 한성 / 함양 / 허창 = 6 (%s)" % str(cap))
	var over: Array = placement.city_order.filter(func(c): return (placement.cities[c].stationed as Array).size() > int(exceptions.get(c, cap.get("default", 0))))
	_expect(placement.city_order.size() == 56 and placement.faction_ids.size() == 47 and placement.hero_city.size() == STATIONED and over.is_empty(), "5. 56 cities, 47 factions, %d heroes, no city over its cap %s" % [STATIONED, str(over)])
	# a 6th hero in a city that is not an exception (강동 5 + 마초) is a loud data error, not a quiet 6
	var runtime: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Placement.RUNTIME_PATH))
	for entry in runtime.cities:
		if str(entry.city_id) == "jiangdong":
			(entry.stationed as Array).append("ma_chao")
	var file := FileAccess.open(OVER_CAP_RUNTIME, FileAccess.WRITE)
	file.store_string(JSON.stringify(runtime))
	file.close()
	Placement.runtime_path_override = OVER_CAP_RUNTIME
	var broken := Placement.load_placement(HeroDefinitionRegistry.HERO_DATA, hud)
	Placement.runtime_path_override = ""
	DirAccess.remove_absolute(ProjectSettings.globalize_path(OVER_CAP_RUNTIME))
	_expect(not bool(broken.ok) and (broken.errors as Array).any(func(e): return str(e).contains("jiangdong") and str(e).contains("cap")), "5. a 6th hero in 강동 (not an exception) is a data error %s" % str(broken.errors))


# ---------------------------------------------------------------- 6
func _check_palette() -> void:
	var territory: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MAP_CONFIG)).territory
	var palette: Dictionary = territory.faction_palette
	var color := Color(str(palette.get("goryeo", "#808080")))
	var owner_colors: Dictionary = load(MARKER_SCRIPT).OWNER_COLORS
	_expect(palette.has("goryeo") and color.s >= 0.35 and not (territory.get("faction_palette_temporary", []) as Array).has("goryeo") and owner_colors.has("goryeo") and (owner_colors["goryeo"] as Color).is_equal_approx(color),
		"6. goryeo has a palette colour (%s, saturation %.2f), not grey, confirmed in queue 62 (no longer temporary), the same on the 2D map" % [str(palette.get("goryeo", "missing")), color.s])


# ---------------------------------------------------------------- 7
func _check_save_load() -> void:
	_expect(bool(_main.call("_save_worldmap_manual_slot_mvp")), "7. manual slot saved")
	var save_text := FileAccess.get_file_as_string(MANUAL_SAVE)
	await OldSave.load_through_system_menu(self, save_text)
	_main = current_scene
	_check_world("7. save -> load")


# ---------------------------------------------------------------- helpers
func _new_game_world() -> void:
	_session.call("request_new_game", "player")
	change_scene_to_file(WORLDMAP_SCENE_PATH)
	for i in 20:
		await process_frame
	_main = current_scene


func _backup_saves() -> void:
	for path in [MANUAL_SAVE, CHECKPOINT_SAVE]:
		_saved_files[path] = FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else null


func _restore_saves() -> void:
	for path in _saved_files:
		if _saved_files[path] == null:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		else:
			var file := FileAccess.open(path, FileAccess.WRITE)
			file.store_string(_saved_files[path])
			file.close()


func _expect(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(label)
		push_error("[HERO_LORDS_55] FAIL: " + label)


func _finish() -> void:
	print("[HERO_LORDS_55] checks=%d failures=%s" % [_checks, str(_failures)])
	quit(0 if _failures.is_empty() else 1)
