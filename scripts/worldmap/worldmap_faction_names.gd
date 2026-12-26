class_name WorldMapFactionNames
extends RefCounted

## Queue 56 (FACTION_NAMES): the ONE place a faction's display name comes from - "faction_names" of the runtime
## placement file (data/worldmap/placement_a_runtime.json, built by tools/make_placement_a_runtime.py from the
## "faction": "<name> (`<id>`)" texts of the placement source). Every screen asks label(); no screen keeps its own
## name table.
##
## A faction without a name is never shown as its id: the generator refuses to build the file, a new game stops
## (WorldMapPlacementA.load_placement reports it) and label() returns MISSING_LABEL with a [FACTION_NAME_MISSING]
## error, so the gap is visible instead of looking like a name.

const MISSING_LABEL := "이름 없는 세력"

static var _names: Dictionary = {}
static var _names_path := ""
static var _reported_missing: Dictionary = {}


## {faction_id: display name} of the runtime file in use (WorldMapPlacementA.runtime_path_override, else RUNTIME_PATH).
static func names() -> Dictionary:
	var path := WorldMapPlacementA.runtime_path_override if not WorldMapPlacementA.runtime_path_override.is_empty() else WorldMapPlacementA.RUNTIME_PATH
	if path != _names_path:
		_names_path = path
		_names = read_names(JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null)
		_reported_missing.clear()
	return _names


## The faction_names table of a parsed runtime file ({} when it has none).
static func read_names(source: Variant) -> Dictionary:
	var table: Variant = (source as Dictionary).get("faction_names", {}) if source is Dictionary else {}
	var result := {}
	if table is Dictionary:
		for faction_id in table:
			var faction_name := str(table[faction_id]).strip_edges()
			if not faction_name.is_empty():
				result[str(faction_id)] = faction_name
	return result


static func has_name(faction_id: String) -> bool:
	return names().has(faction_id)


## The text a screen shows for an owner: the unclaimed-city label for "", the faction's name, or - loudly -
## MISSING_LABEL. Never the id.
static func label(faction_id: String) -> String:
	if WorldMapUnclaimedCityRules.is_unclaimed_owner(faction_id):
		return WorldMapUnclaimedCityRules.OWNER_LABEL
	var table := names()
	if table.has(faction_id):
		return str(table[faction_id])
	if not _reported_missing.has(faction_id):
		_reported_missing[faction_id] = true
		push_error("[FACTION_NAME_MISSING] no display name for faction '%s' in %s" % [faction_id, _names_path])
	return MISSING_LABEL


## Approved presentation roster: the existing worldmap HUD identifies only
## Joseon's ruler. No ruler is inferred from a governor, chancellor or founder.
static func confirmed_ruler_label(faction_id: String) -> String:
	return "이성계" if faction_id == "player" else ""


const RULERS_PATH := "res://data/worldmap/faction_rulers.json"
static var _rulers: Dictionary = {}

## Who rules a faction, for display only (data/worldmap/faction_rulers.json). "" for an unknown faction.
static func ruler_label(faction_id: String) -> String:
	return str(_ruler_row(faction_id).get("name", ""))


static func ruler_hero_id(faction_id: String) -> String:
	return str(_ruler_row(faction_id).get("hero_id", ""))


static func _ruler_row(faction_id: String) -> Dictionary:
	if _rulers.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(RULERS_PATH))
		_rulers = parsed.get("rulers", {}) if parsed is Dictionary else {}
	return _rulers.get(faction_id, {})


## The ids of `faction_ids` that have no display name (sorted) - what the tests and load_placement check.
static func missing(faction_ids: Array) -> Array[String]:
	var table := names()
	var result: Array[String] = []
	for faction_id in faction_ids:
		if not str(faction_id).is_empty() and not table.has(str(faction_id)) and not result.has(str(faction_id)):
			result.append(str(faction_id))
	result.sort()
	return result
