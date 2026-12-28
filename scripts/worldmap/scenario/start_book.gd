extends RefCounted
## Every country of the start placement, as the player reads it before he picks one. Counted from the placement, the general
## statistics and the roads, never written by hand: when the placement changes, the numbers and the difficulty change with it.
const PLACEMENT := "res://data/worldmap/placement_a_runtime.json"
const STATS := "res://data/heroes/generated/hero_base_stats.json"
const RULES := "res://worldmap3d/maps/eastasia/rule_data_eastasia.json"
const REALMS := "res://data/worldmap/realms.json"
const AREAS := ["한반도", "중원", "북방", "왜"]
const NORTH := ["mongol_faction", "gokturk", "uyghur", "liao", "jurchen_jin", "qing", "xixia", "tibet", "gongsun_du"]
const LEVELS := ["쉬움", "보통", "어려움", "매우 어려움", "가장 어려움"]
const BOUNDS := [.70, .55, .45, .33] ## 632
const FIRST := ["player", "goguryeo", "silla", "baekje_faction"] ## the four starts the game had: their order in saves stays

static var _nations: Dictionary = {}
static var _heroes: Dictionary = {}
static var _cities: Dictionary = {}
static var _links: Dictionary = {}


static func _read(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


## faction id -> {id, name, ruler_id, ruler, capital, capital_name, cities, heroes, troops, population, neighbours, area, score, level}
static func nations() -> Dictionary:
	if not _nations.is_empty(): return _nations
	for hero in _read(STATS).get("heroes", []): _heroes[str(hero.hero_id)] = hero
	var found := {}
	for city in _read(PLACEMENT).get("cities", []):
		_cities[str(city.city_id)] = city
		var id := str(city.faction_id)
		if id == "": continue
		if not found.has(id):
			found[id] = {"id": id, "name": WorldMapFactionNames.label(id), "ruler_id": WorldMapFactionNames.ruler_hero_id(id), "ruler": WorldMapFactionNames.ruler_label(id),
				"capital": str(city.city_id), "capital_name": str(city.name), "governor": str(city.get("governor_id", "")), "cities": [], "heroes": [], "troops": 0, "population": 0}
		var row: Dictionary = found[id]
		if bool(city.get("capital", false)) or (str(city.get("home_city", "")) != "" and str(_cities[row.capital].get("home_city", "")) == ""):
			row.capital = str(city.city_id)
			row.capital_name = str(city.name)
			row.governor = str(city.get("governor_id", ""))
		row.cities.append(str(city.city_id))
		row.heroes.append_array((city.get("stationed", []) as Array).map(func(hero): return str(hero)))
		row.troops += int(city.troops)
		row.population += int(city.population)
	var rules := _read(RULES)
	for road in (rules.get("roads", []) as Array) + (rules.get("sea_routes", []) as Array):
		for pair in [[road[0], road[1]], [road[1], road[0]]]: (_links.get_or_add(str(pair[0]), []) as Array).append(str(pair[1]))
	var realm := {}
	for key in _read(REALMS).get("realms", {}):
		for city in _read(REALMS).realms[key].cities: realm[str(city)] = key
	for id in found:
		var row: Dictionary = found[id]
		row.area = "북방" if id in NORTH else {"korea": "한반도", "japan": "왜"}.get(realm.get(row.capital, ""), "중원")
		row.neighbours = []
		row.enemy_cities = 0
		row.enemy_troops = 0
		row.empty_near = 0
		var seen := {}
		for city in row.cities:
			for near in _links.get(city, []):
				if near in row.cities or seen.has(near): continue
				seen[near] = true
				var owner := str((_cities.get(near, {}) as Dictionary).get("faction_id", ""))
				if owner == "": row.empty_near += 1
				else:
					row.enemy_cities += 1
					row.enemy_troops += int(_cities[near].troops)
					if owner not in row.neighbours: row.neighbours.append(owner)
		var might: Array = row.heroes.map(func(hero): return stat(hero, "leadership") + stat(hero, "martial"))
		might.sort()
		row.might = 0
		for value in might.slice(-3): row.might += value
	# 632: the place among all countries (0 to 1) in each point, weighed and added.
	for id in found: found[id].score = 0.0
	for point in [["troops", .25, true], ["cities", .15, true], ["heroes", .15, true], ["might", .15, true], ["population", .05, true], ["enemy_troops", .20, false], ["empty_near", .05, true]]:
		var value := func(id: String) -> float: return float(found[id][point[0]].size() if found[id][point[0]] is Array else found[id][point[0]])
		for id in found:
			var below := 0.0
			for other in found:
				if other == id: continue
				var gap: float = value.call(id) - value.call(other)
				below += .5 if gap == 0.0 else (1.0 if (gap > 0.0) == bool(point[2]) else 0.0)
			found[id].score += float(point[1]) * below / maxf(1.0, found.size() - 1.0)
	for id in found:
		var level := 0
		while level < BOUNDS.size() and found[id].score < BOUNDS[level]: level += 1
		found[id].level = level
	for id in FIRST:
		if found.has(id): _nations[id] = found[id]
	for id in found: _nations[id] = found[id]
	return _nations


## city id -> faction id, as the placement has it.
static func owners() -> Dictionary:
	var out := {}
	for id in nations():
		for city in _nations[id].cities: out[city] = id
	return out


## What the game session starts from: faction id -> {city_id, label, faction_label}.
static func starts() -> Dictionary:
	var out := {}
	for id in nations(): out[id] = {"city_id": _nations[id].capital, "label": _nations[id].capital_name, "faction_label": _nations[id].name}
	return out


static func stat(hero_id: String, key: String) -> int:
	if _heroes.is_empty(): nations()
	var hero: Dictionary = _heroes.get(hero_id, {})
	var stats: Dictionary = hero.get("stats", hero)
	return int(stats.get(key, 0))


static func hero_name(hero_id: String) -> String:
	if _heroes.is_empty(): nations()
	return str((_heroes.get(hero_id, {}) as Dictionary).get("display_name", ""))


static func area_nations(area: String) -> Array:
	return nations().keys().filter(func(id): return area == "전체" or _nations[id].area == area)
