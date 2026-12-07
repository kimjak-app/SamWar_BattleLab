extends RefCounted

## Shared checks for the tests of a queue that registers named heroes (queue 59 양만춘, queue 60 the five founders).
## The caller types the expected numbers; nothing here reads them back from the source file the converter used.

const GENERATED := "res://data/heroes/generated/%s.json"
const TABLES := [["hero_base_stats", "heroes"], ["hero_battle_profiles", "profiles"], ["hero_unique_skills", "skills"], ["hero_initial_loyalty", "heroes"]]


## spec: {name, stats [leadership, martial, intelligence, politics], unit, roles [primary, secondary], land, naval,
##        loyalty, skill [display name, effect_type, target_mode, range, radius, power, momentum, duration],
##        approved, city, portrait}
## Returns the list of problems ([] = the hero is registered exactly as typed).
static func problems(hero_id: String, spec: Dictionary) -> Array[String]:
	var bad: Array[String] = []
	var rows := {}
	for pair in TABLES:
		rows[pair[0]] = {}
		for row in (JSON.parse_string(FileAccess.get_file_as_string(GENERATED % pair[0])) as Dictionary)[pair[1]]:
			if str(row.hero_id) == hero_id:
				rows[pair[0]] = row
	var base: Dictionary = rows.hero_base_stats
	var stats: Dictionary = base.get("stats", {})
	var multipliers: Dictionary = base.get("battle_multipliers", {})
	if str(base.get("display_name", "")) != str(spec.name) or [int(stats.get("leadership", -1)), int(stats.get("martial", -1)), int(stats.get("intelligence", -1)), int(stats.get("politics", -1))] != spec.stats:
		bad.append("base stats %s %s" % [str(base.get("display_name", "")), str(stats)])
	if not is_equal_approx(float(multipliers.get("land", -1)), float(spec.land)) or not is_equal_approx(float(multipliers.get("naval", -1)), float(spec.naval)):
		bad.append("multipliers %s" % str(multipliers))
	var profile: Dictionary = rows.hero_battle_profiles
	var skill_id := "%s_unique" % hero_id
	if [str(profile.get("unit_type", "")), str(profile.get("primary_role", "")), str(profile.get("secondary_role", "")), str(profile.get("unique_skill_id", ""))] != [spec.unit, spec.roles[0], spec.roles[1], skill_id]:
		bad.append("profile %s" % str(profile))
	if int((rows.hero_initial_loyalty as Dictionary).get("initial_loyalty", -1)) != int(spec.loyalty):
		bad.append("loyalty %s" % str(rows.hero_initial_loyalty))
	var skill: Dictionary = rows.hero_unique_skills
	var want_skill: Array = spec.skill
	if [str(skill.get("skill_id", "")), str(skill.get("display_name", "")), str(skill.get("effect_type", "")), str(skill.get("target_mode", ""))] != [skill_id, want_skill[0], want_skill[1], want_skill[2]] \
			or [int(skill.get("range", -1)), int(skill.get("radius", -1)), int(skill.get("power", -1)), int(skill.get("momentum_cost", -1)), int(skill.get("duration_turns", -1))] != want_skill.slice(3) \
			or int(skill.get("action_cost", -1)) != 1 or skill.get("hp_condition", "x") != null:
		bad.append("skill %s" % str(skill))
	var effect_type := str(want_skill[1])
	if not BattleSkillResolver.ARCHETYPE_BY_EFFECT_TYPE.has(effect_type) or not bool(BattleSkillResolver.validate_skill(HeroDesignDataRegistry.get_unique_skill(skill_id)).get("ok", false)) \
			or BattleSkillResolver.get_unimplemented_log_count(effect_type) != 0:
		bad.append("effect type %s is not one the resolver maps" % effect_type)
	var hero := HeroDefinitionRegistry.get_hero(hero_id)
	if [int(hero.get("leadership", -1)), int(hero.get("martial", -1)), int(hero.get("intelligence", -1)), int(hero.get("politics", -1))] != spec.stats or str(hero.get("unit_type", "")) != str(spec.unit) \
			or int(hero.get("initial_loyalty", -1)) != int(spec.loyalty) or str(hero.get("skill_effect_type", "")) != effect_type or int(hero.get("skill_power", -1)) != int(want_skill[5]) \
			or str(hero.get("display_name", "")) != str(spec.name):
		bad.append("runtime definition")
	if hero.has("runtime_factory_error"):
		bad.append("runtime_factory_error %s" % str(hero.get("runtime_factory_error")))
	if hero.get("stats_approved") != spec.approved:
		bad.append("stats_approved %s" % str(hero.get("stats_approved")))
	if str(hero.get("assigned_city_id", "")) != str(spec.city):
		bad.append("assigned city %s" % str(hero.get("assigned_city_id", "")))
	var portrait := str(spec.portrait)
	var image := Image.load_from_file(ProjectSettings.globalize_path(portrait)) if FileAccess.file_exists(portrait) else null
	if image == null or image.get_size() != Vector2i(512, 512) or image.get_format() != Image.FORMAT_RGB8 or FileAccess.get_file_as_bytes(portrait).size() > 1000000:
		bad.append("portrait file (512x512 RGB, <= 1 MB) %s" % portrait)
	if str(hero.get("portrait_path", "")) != portrait or WorldMapHeroPortraitHelper.get_hero_portrait_path(hero) != portrait or WorldMapHeroPortraitHelper.load_hero_portrait_texture(hero) == null:
		bad.append("portrait path %s" % str(hero.get("portrait_path", "")))
	return bad


## {owned, unclaimed, factions, stationed, six, duplicates, where} of the running world map.
static func world_totals(main: Node) -> Dictionary:
	var seen := {}
	var dup: Array = []
	var six: Array = []
	var owners := {}
	var owned := 0
	var unclaimed := 0
	for city_id in main.get("CITY_HUD_DATA"):
		var city: Dictionary = main.call("_get_city_hud_entry", city_id)
		var heroes: Array = city.get("stationed_hero_ids", [])
		for hero_id in heroes:
			if seen.has(hero_id):
				dup.append(hero_id)
			seen[hero_id] = city_id
		if heroes.size() >= 6:
			six.append("%s %d" % [city_id, heroes.size()])
		var owner_id := str(city.get("owner", ""))
		if WorldMapUnclaimedCityRules.is_unclaimed_owner(owner_id):
			unclaimed += 1
		else:
			owned += 1
			owners[owner_id] = true
	six.sort()
	return {"owned": owned, "unclaimed": unclaimed, "factions": owners.size(), "stationed": seen.size(), "six": six, "duplicates": dup, "where": seen}


## The cities of other factions a faction can march to from its own cities ("from->to").
static func foreign_targets(main: Node, faction_id: String) -> Array:
	var targets: Array = []
	for city_id in main.get("CITY_HUD_DATA"):
		if str(main.call("_get_city_owner_id_for_battle_context", city_id)) != faction_id:
			continue
		for neighbor_id in main.call("_get_city_neighbors_mvp", city_id):
			var owner := str(main.call("_get_city_owner_id_for_battle_context", neighbor_id))
			if not owner.is_empty() and owner != faction_id:
				targets.append("%s->%s" % [city_id, neighbor_id])
	return targets


## owner / governor / garrison (sorted ids) / runtime states of one city; [] = as typed.
static func city_problems(main: Node, city_id: String, owner_id: String, governor_id: String, heroes: Array) -> Array[String]:
	var bad: Array[String] = []
	var city: Dictionary = main.call("_get_city_hud_entry", city_id)
	var have: Array = (city.get("stationed_hero_ids", []) as Array).duplicate()
	var want: Array = heroes.duplicate()
	have.sort()
	want.sort()
	if str(city.get("owner", "")) != owner_id:
		bad.append("%s owner %s" % [city_id, str(city.get("owner", ""))])
	if str(city.get("governor_id", "")) != governor_id:
		bad.append("%s governor %s" % [city_id, str(city.get("governor_id", ""))])
	if have != want:
		bad.append("%s garrison %s" % [city_id, str(have)])
	var states: Dictionary = main.get("_hero_runtime_states")
	for hero_id in heroes:
		var state: Dictionary = states.get(hero_id, {})
		if str(state.get("current_city_id", "")) != city_id or str(state.get("faction_id", "")) != owner_id:
			bad.append("%s runtime state %s / %s" % [hero_id, str(state.get("current_city_id", "")), str(state.get("faction_id", ""))])
	return bad
