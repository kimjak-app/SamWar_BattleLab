class_name WorldMapRonin
extends RefCounted

## Queue 66: 재야 (ronin) officers - registered, belonging to no faction, waiting in a city.
## Where each one starts is data/worldmap/ronin_placement.json (built by tools/make_ronin_placement.py from the
## 임시 rule in officer_actions_tuning.json). In a running game the list lives in the player state
## ("ronin": hero id -> city id), so a later queue (등용, 68) can take an officer out of it and the save keeps it.
## A save without the list gets the starting list, minus anyone who is already stationed somewhere.
## A ronin is in no city's garrison list: not counted against the garrison cap, cannot march, cannot be sent.

const DATA_PATH := "res://data/worldmap/ronin_placement.json"
const STATE_KEY := "ronin"

static var _rows: Array = []


static func rows() -> Array:
	if _rows.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		if parsed is Dictionary and (parsed as Dictionary).get("ronin", []) is Array:
			_rows = (parsed as Dictionary).get("ronin", [])
	return _rows


static func row(hero_id: String) -> Dictionary:
	for item in rows():
		if str((item as Dictionary).get("hero_id", "")) == hero_id:
			return item
	return {}


## hero id -> city id, as the game starts.
static func initial() -> Dictionary:
	var result := {}
	for item in rows():
		result[str((item as Dictionary).get("hero_id", ""))] = str((item as Dictionary).get("city_id", ""))
	return result


## The definition a window shows: get_hero plus ronin_city_id (and no faction).
static func definition(hero_id: String) -> Dictionary:
	var hero := HeroDefinitionRegistry.get_hero(hero_id).duplicate(true)
	if hero.is_empty() or row(hero_id).is_empty():
		return {}
	hero["ronin_city_id"] = str(row(hero_id).get("city_id", ""))
	hero["faction_id"] = ""
	return hero


## The running game's list (created on first use).
static func state(worldmap: Node) -> Dictionary:
	var player_state: Variant = worldmap.get("_player_state") if worldmap != null else null
	if not player_state is Dictionary:
		return initial()
	var saved: Variant = (player_state as Dictionary).get(STATE_KEY, null)
	if saved is Dictionary:
		return saved
	var fresh := {}
	var hero_states: Variant = worldmap.get("_hero_runtime_states")
	var start := initial()
	for hero_id in start:
		var hero_state: Variant = (hero_states as Dictionary).get(hero_id, {}) if hero_states is Dictionary else {}
		if hero_state is Dictionary and not str((hero_state as Dictionary).get("current_city_id", "")).is_empty():
			continue   # an older save where this officer still sits in a garrison
		fresh[hero_id] = start[hero_id]
	(player_state as Dictionary)[STATE_KEY] = fresh
	return fresh


static func is_ronin(worldmap: Node, hero_id: String) -> bool:
	return state(worldmap).has(hero_id)


static func city_of(worldmap: Node, hero_id: String) -> String:
	return str(state(worldmap).get(hero_id, ""))


## In the data file's order.
static func ids_in_city(worldmap: Node, city_id: String) -> Array[String]:
	var ids: Array[String] = []
	var current := state(worldmap)
	for item in rows():
		var hero_id := str((item as Dictionary).get("hero_id", ""))
		if str(current.get(hero_id, "")) == city_id:
			ids.append(hero_id)
	for hero_id in current:   # anyone a later queue put into the list
		if str(current[hero_id]) == city_id and not ids.has(str(hero_id)):
			ids.append(str(hero_id))
	return ids


## Rows for a window: name, the four stats, the portrait helper's hero entry.
static func city_rows(worldmap: Node, city_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for hero_id in ids_in_city(worldmap, city_id):
		var hero := HeroDefinitionRegistry.get_hero(hero_id)
		if hero.is_empty():
			continue
		result.append({
			"hero_id": hero_id,
			"name": str(hero.get("display_name", hero.get("name", hero_id))),
			"stats_text": "지휘 %d · 무력 %d · 지력 %d · 정치 %d" % [WorldMapOfficerDispatch.stat(hero, "leadership"), WorldMapOfficerDispatch.stat(hero, "martial"), WorldMapOfficerDispatch.stat(hero, "intelligence"), WorldMapOfficerDispatch.stat(hero, "politics")],
			"roster_faction": str(row(hero_id).get("roster_faction", hero.get("roster_faction", ""))),
			"hero": hero,
		})
	return result
