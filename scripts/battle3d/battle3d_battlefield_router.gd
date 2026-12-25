extends RefCounted
## Which 3D battlefield a worldmap battle opens on. The table is data/battle3d/city_battlefields.json; nothing about a
## battlefield lives in worldmap_main.gd. Only a manual player attack on a listed city on a desktop build is routed;
## every other battle keeps the scene it always had.
const BoardProfile = preload("res://scripts/battle3d/battle3d_board_profile.gd")
const TABLE := "res://data/battle3d/city_battlefields.json"
const CITIES := "res://worldmap3d/maps/eastasia/rule_data_eastasia.json"
const SHELL_SCENE := "res://scenes/battle3d/Battle3D_ScenarioShell.tscn"

## Tests set this: a headless run is never routed otherwise (the existing suites keep their battle scene).
static var allow_headless := false


## The board profile for a battle context, or "" (not routed).
static func profile_for(context: Dictionary) -> String:
	if OS.has_feature("mobile") or OS.has_feature("web"): return ""
	if DisplayServer.get_name() == "headless" and not allow_headless: return ""
	if str(context.get("type", "")) != "attack" or str(context.get("source", "")) != "player_attack": return ""
	if str(context.get("mode", "")) != "manual": return ""
	var table: Variant = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	if not table is Dictionary or not (table as Dictionary).get("cities") is Dictionary: return ""
	var city := str(context.get("target_city_id", context.get("defender_city_id", "")))
	var profile := str(table.cities.get(city, ""))
	return profile if BoardProfile.has_board(profile) and BoardProfile.files_present(profile) else ""


## Whose castle the attacked city has: its own building_style on the world map ("cn", "kr", "jp"), "" = not known.
static func castle_for(context: Dictionary) -> String:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(CITIES))
	if not data is Dictionary: return ""
	var id := str(context.get("target_city_id", context.get("defender_city_id", "")))
	for city in data.get("cities", []):
		if str(city.id) == id: return str(city.get("building_style", ""))
	return ""


static func scene_for(context: Dictionary, default_scene: String) -> String:
	return SHELL_SCENE if profile_for(context) != "" and ResourceLoader.exists(SHELL_SCENE) else default_scene
