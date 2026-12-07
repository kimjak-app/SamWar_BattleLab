extends SceneTree

# Queue 57 [MASAMUNE_57]: 다테 마사무네 registered, 다테 moved 아이즈 -> 센다이.
# Queue 57b (Drive 242): 아이즈 is 다테's second city again with 오니니와 쓰나모토; 센다이 holds 5 (test_aizu_57b.gd).
# Real WorldMap.tscn, new game as 조선 ("player") - the F6 path. The numbers below are typed from order 57
# (sections 1 and 3), not read back from the source file the tool used.
#  1. registry: date_masamune in HeroDefinitionRegistry, base stats, battle profile, unique skill, initial loyalty with
#     the order's numbers; stats_approved == false; the skill's effect type is one the resolver already maps
#  2. portrait: assets/heroes/portraits/japan/japan_date_masamune.png, 512x512 RGB, <= 1 MB; the hero panel's helper
#     resolves exactly that file
#  3. new game: 센다이 owner date / governor date_masamune / 5 heroes; 아이즈 owner date / 오니니와 쓰나모토 alone;
#     exactly 6 cities hold 6 heroes (queue 58: + 함양, 허창); no hero in two cities
#  4. 센다이 gold 320, food 340, troops 200; wood / iron / horses stock 40 / 20 / 20
#  5. the faction name 다테 comes from the queue-56 table (WorldMapFactionNames), also on the 센다이 panel text
#  6. 47 factions (date still one of them), 55 owned cities (queue 58)

const Placement := preload("res://scripts/worldmap/worldmap_placement_a.gd")
const WORLDMAP_SCENE_PATH := "res://WorldMap.tscn"
const HERO_ID := "date_masamune"
const PORTRAIT := "res://assets/heroes/portraits/japan/japan_date_masamune.png"
const SENDAI_HEROES := ["date_masamune", "rusu_masakage", "date_hidemune", "shiroishi_munenao", "harada_munetane"]
const SIX_CITIES := ["cheorwon 6", "gaeseong 6", "hanseong 6", "jeonju 6", "xianyang 6", "xuchang 6"]   # queue 58: + 함양, 허창

var _checks := 0
var _failures: Array[String] = []
var _main: Node


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	_check_registry()
	_check_portrait()
	root.get_node("/root/GameSession").call("request_new_game", "player")
	change_scene_to_file(WORLDMAP_SCENE_PATH)
	for i in 20:
		await process_frame
	_main = current_scene
	_check_world()
	_check_values()
	_check_faction()
	print("[MASAMUNE_57] checks=%d failures=%s" % [_checks, str(_failures)])
	quit(0 if _failures.is_empty() else 1)


# ---------------------------------------------------------------- 1
func _check_registry() -> void:
	var rows := {}
	for pair in [["hero_base_stats", "heroes"], ["hero_battle_profiles", "profiles"], ["hero_unique_skills", "skills"], ["hero_initial_loyalty", "heroes"]]:
		rows[pair[0]] = {}
		for row in (JSON.parse_string(FileAccess.get_file_as_string("res://data/heroes/generated/%s.json" % pair[0])) as Dictionary)[pair[1]]:
			if str(row.hero_id) == HERO_ID:
				rows[pair[0]] = row
	var base: Dictionary = rows.hero_base_stats
	var stats: Dictionary = base.get("stats", {})
	var multipliers: Dictionary = base.get("battle_multipliers", {})
	_expect(str(base.get("display_name", "")) == "다테 마사무네" and [int(stats.get("leadership", -1)), int(stats.get("martial", -1)), int(stats.get("intelligence", -1)), int(stats.get("politics", -1))] == [90, 86, 88, 84]
			and is_equal_approx(float(multipliers.get("land", -1)), 1.2) and is_equal_approx(float(multipliers.get("naval", -1)), 0.8),
		"1. base stats 90 / 86 / 88 / 84, land 1.2, naval 0.8 (%s %s)" % [str(stats), str(multipliers)])
	var profile: Dictionary = rows.hero_battle_profiles
	_expect([str(profile.get("unit_type", "")), str(profile.get("primary_role", "")), str(profile.get("secondary_role", "")), str(profile.get("unique_skill_id", ""))] == ["cavalry", "commander", "assault", "date_masamune_unique"],
		"1. battle profile cavalry, commander / assault (%s)" % str(profile))
	_expect(int((rows.hero_initial_loyalty as Dictionary).get("initial_loyalty", -1)) == 100, "1. initial loyalty 100 (%s)" % str(rows.hero_initial_loyalty))
	var skill: Dictionary = rows.hero_unique_skills
	_expect([str(skill.get("skill_id", "")), str(skill.get("display_name", "")), str(skill.get("effect_type", "")), str(skill.get("target_mode", ""))] == ["date_masamune_unique", "독안룡", "gunner_volley", "enemy_line"]
			and [int(skill.get("range", -1)), int(skill.get("radius", -1)), int(skill.get("power", -1)), int(skill.get("momentum_cost", -1)), int(skill.get("duration_turns", -1))] == [3, 0, 90, 3, 0]
			and str(skill.get("description", "")) == "기마철포대의 직선 관통 사격, 방어 무시",
		"1. unique skill 독안룡: gunner_volley / enemy_line, range 3, radius 0, power 90, momentum 3, duration 0 (%s)" % str(skill))
	var skill_def := HeroDesignDataRegistry.get_unique_skill("date_masamune_unique")
	_expect(BattleSkillResolver.ARCHETYPE_BY_EFFECT_TYPE.has("gunner_volley") and bool(BattleSkillResolver.validate_skill(skill_def).get("ok", false)) and BattleSkillResolver.get_unimplemented_log_count("gunner_volley") == 0,
		"1. gunner_volley is an effect type the resolver already maps (no new type)")
	var hero := HeroDefinitionRegistry.get_hero(HERO_ID)
	var all_ids: Array = HeroDefinitionRegistry.HERO_DATA.keys()
	_expect(all_ids.size() == 243 and all_ids[179] == HERO_ID and HeroDesignDataRegistry.ensure_loaded() and HeroDesignDataRegistry.get_all_hero_ids().size() == 243,
		"1. 243 heroes registered, 다테 마사무네 the 180th, before the 62 of queue 58 (%d)" % all_ids.size())
	_expect([int(hero.get("leadership", -1)), int(hero.get("martial", -1)), int(hero.get("intelligence", -1)), int(hero.get("politics", -1))] == [90, 86, 88, 84] and str(hero.get("unit_type", "")) == "cavalry"
			and int(hero.get("initial_loyalty", -1)) == 100 and str(hero.get("skill_effect_type", "")) == "gunner_volley" and int(hero.get("skill_power", -1)) == 90 and not hero.has("runtime_factory_error"),
		"1. the runtime definition the game reads holds the same numbers (%s)" % str(hero.get("runtime_factory_error", "")))
	_expect(hero.get("stats_approved") == false and str(hero.get("assigned_city_id", "")) == "sendai", "1. stats_approved false, assigned city sendai (%s, %s)" % [str(hero.get("stats_approved")), str(hero.get("assigned_city_id"))])
	for other_id in SENDAI_HEROES:
		if str(HeroDefinitionRegistry.get_hero(other_id).get("assigned_city_id", "")) != "sendai":
			_expect(false, "1. %s is assigned to sendai in the definition" % other_id)


# ---------------------------------------------------------------- 2
func _check_portrait() -> void:
	var hero := HeroDefinitionRegistry.get_hero(HERO_ID)
	var image := Image.load_from_file(ProjectSettings.globalize_path(PORTRAIT)) if FileAccess.file_exists(PORTRAIT) else null
	_expect(image != null and image.get_size() == Vector2i(512, 512) and image.get_format() == Image.FORMAT_RGB8 and FileAccess.get_file_as_bytes(PORTRAIT).size() <= 1000000,
		"2. portrait file is 512x512 RGB, <= 1 MB")
	_expect(str(hero.get("portrait_path", "")) == PORTRAIT and WorldMapHeroPortraitHelper.get_hero_portrait_path(hero) == PORTRAIT and WorldMapHeroPortraitHelper.load_hero_portrait_texture(hero) != null,
		"2. the hero panel's helper resolves that file (%s)" % str(hero.get("portrait_path", "")))


# ---------------------------------------------------------------- 3
func _check_world() -> void:
	_expect(Placement.start_error(_main).is_empty(), "3. placement A applied without an error %s" % str(Placement.start_error(_main)))
	var seen := {}
	var dup: Array = []
	var six: Array = []
	for city_id in _main.get("CITY_HUD_DATA"):
		var heroes: Array = (_main.call("_get_city_hud_entry", city_id) as Dictionary).get("stationed_hero_ids", [])
		for hero_id in heroes:
			if seen.has(hero_id):
				dup.append(hero_id)
			seen[hero_id] = city_id
		if heroes.size() >= 6:
			six.append("%s %d" % [city_id, heroes.size()])
	six.sort()
	_expect(seen.size() == 243 and dup.is_empty(), "3. 243 stationed heroes, no hero in two cities %s (%d)" % [str(dup), seen.size()])
	_expect(six == SIX_CITIES, "3. exactly 6 cities hold 6 heroes (전주 / 철원 / 개성 / 한성 / 함양 / 허창) %s" % str(six))
	var sendai: Dictionary = _main.call("_get_city_hud_entry", "sendai")
	var have: Array = (sendai.get("stationed_hero_ids", []) as Array).duplicate()
	var want: Array = SENDAI_HEROES.duplicate()
	have.sort()
	want.sort()
	var states: Dictionary = _main.get("_hero_runtime_states")
	var states_ok: bool = SENDAI_HEROES.all(func(h): return str((states.get(h, {}) as Dictionary).get("current_city_id", "")) == "sendai" and str((states.get(h, {}) as Dictionary).get("faction_id", "")) == "date")
	_expect(str(sendai.get("owner", "")) == "date" and str(sendai.get("governor_id", "")) == HERO_ID and have == want and states_ok,
		"3. 센다이: owner date, governor date_masamune, the 5 heroes with their runtime state there (owner '%s', governor '%s', %s)" % [str(sendai.get("owner", "")), str(sendai.get("governor_id", "")), str(have)])
	var aizu: Dictionary = _main.call("_get_city_hud_entry", "aizu")
	_expect(str(aizu.get("owner", "")) == "date" and aizu.get("stationed_hero_ids", []) == ["oniniwa_tsunamoto"] and int(aizu.get("troops", -1)) == 120 and str(aizu.get("governor_id", "")) == "oniniwa_tsunamoto",
		"3. 아이즈 (queue 57b): owner date, 오니니와 쓰나모토 alone as governor, troops 120 (owner '%s', heroes %s, troops %s)" % [str(aizu.get("owner", "")), str(aizu.get("stationed_hero_ids")), str(aizu.get("troops"))])


# ---------------------------------------------------------------- 4
func _check_values() -> void:
	var sendai: Dictionary = _main.call("_get_city_hud_entry", "sendai")
	_expect([int(sendai.get("gold", -1)), int(sendai.get("food", -1)), int(sendai.get("troops", -1))] == [320, 340, 200],
		"4. 센다이 gold 320, food 340, troops 200 (%s / %s / %s)" % [str(sendai.get("gold")), str(sendai.get("food")), str(sendai.get("troops"))])
	var storage: Dictionary = _main.call("_get_city_storage", "sendai")
	var have := [int(storage.get("wood", -1)), int(storage.get("iron", -1)), int(storage.get("horses", -1))]
	_expect(have == [40, 20, 20], "4. 센다이 warehouse wood / iron / horses 40 / 20 / 20 %s" % str(have))


# ---------------------------------------------------------------- 5 / 6
func _check_faction() -> void:
	_expect(WorldMapFactionNames.label("date") == "다테" and str(WorldMapFactionNames.names().get("date", "")) == "다테", "5. the faction name table says 다테 (%s)" % WorldMapFactionNames.label("date"))
	_expect(str(_main.call("_format_faction_label", "date")) == "다테", "5. the map's owner label for 센다이's owner is 다테 (%s)" % str(_main.call("_format_faction_label", "date")))
	var placement := Placement.load_placement(HeroDefinitionRegistry.HERO_DATA, _main.get("CITY_HUD_DATA"))
	_expect(bool(placement.ok) and placement.faction_ids.size() == 47 and placement.faction_ids.has("date") and placement.city_order.size() == 56 and placement.city_order.has("sendai") and placement.city_order.has("aizu")
			and WorldMapFactionNames.names().size() == 47,
		"6. 47 factions (date one of them), 56 owned cities with 센다이 and 아이즈 (%d / %d)" % [placement.faction_ids.size(), placement.city_order.size()])
	var owners := {}
	for city_id in _main.get("CITY_HUD_DATA"):
		var owner_id := str((_main.call("_get_city_hud_entry", city_id) as Dictionary).get("owner", ""))
		if not WorldMapUnclaimedCityRules.is_unclaimed_owner(owner_id):
			owners[owner_id] = true
	_expect(owners.size() == 47, "6. the new game's cities are owned by 47 factions (%d)" % owners.size())


func _expect(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(label)
		push_error("[MASAMUNE_57] FAIL: " + label)
