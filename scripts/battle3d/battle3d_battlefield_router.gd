extends RefCounted
## Which 3D battlefield a worldmap battle opens on. The table is data/battle3d/city_battlefields.json; nothing about a
## battlefield lives in worldmap_main.gd. Only a battle the player leads (his attack, or the defence of his city) at a listed city on a desktop build is routed;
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
	if str(context.get("type", "")) != "attack" or str(context.get("source", "")) != "player_attack":
		if not defending(context): return ""
	if str(context.get("mode", "")) != "manual": return ""
	var table: Variant = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	if not table is Dictionary or not (table as Dictionary).get("cities") is Dictionary: return ""
	if sea_battle(context): # before the landing: ships against ships on the sea between the two cities
		var ends := [str(context.get("source_city_id", context.get("attacker_city_id", ""))), city_of(context)]
		ends.sort()
		if bool(context.get("sea_port", false)): ends = ["port"]
		var water := str((table.get("sea_battles", {}) as Dictionary).get("|".join(ends), ""))
		return water if BoardProfile.NAVAL.has(water) and BoardProfile.files_present(water) else ""
	var city := str(context.get("target_city_id", context.get("defender_city_id", "")))
	var profile := str(table.cities.get(city, ""))
	if profile != "" and comes_by_sea(context): profile = str(table.get("from_sea", profile))
	return profile if BoardProfile.has_board(profile) and BoardProfile.files_present(profile) else ""


static func city_of(context: Dictionary) -> String:
	return str(context.get("target_city_id", context.get("defender_city_id", "")))


## The worldmap says that this attack is the battle at sea before the landing (김작 2026-12-26: sea first, landing next turn).
static func sea_battle(context: Dictionary) -> bool:
	return bool(context.get("sea_battle", false)) and comes_by_sea(context)


## The ship a commander sails on: by the country of the port, the first of a side on the larger ship, Yi Sun-sin on his own.
static func ship_type(style: String, hero_id: String, index: int) -> String:
	if style == "kr": return "turtle_ship" if hero_id == "yi_sun_sin" else "panokseon"
	if style == "jp": return "atakebune" if index == 0 else "sekibune"
	return "doujian" if index % 2 == 0 else "mengchong"


## The attacked city's side of castle_for / ships_for as fleets for the engine host: {"ally": style, "enemy": style}.
static func fleets_for(context: Dictionary) -> Dictionary:
	if not sea_battle(context): return {}
	return {"ally": castle_for(context), "enemy": ships_for(context)} if defending(context) else {"ally": ships_for(context), "enemy": castle_for(context)}


## The enemy has come to a city of the player: ours stand on the castle's side.
static func defending(context: Dictionary) -> bool:
	return str(context.get("type", "")) == "defense" and str(context.get("source", "")) == "enemy_invasion" and str(context.get("player_side", "")) == "defender"


## The attacker's city and the target are joined by a sea route: they land on a beach (김작 2026-12-26). Where both a road
## and a sea route join them, the road is taken.
static func comes_by_sea(context: Dictionary) -> bool:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(CITIES))
	if not data is Dictionary: return false
	var from := str(context.get("source_city_id", context.get("attacker_city_id", "")))
	var to := str(context.get("target_city_id", context.get("defender_city_id", "")))
	var joined := func(pairs: Array) -> bool: return pairs.any(func(pair): return (str(pair[0]) == from and str(pair[1]) == to) or (str(pair[0]) == to and str(pair[1]) == from))
	return joined.call(data.get("sea_routes", [])) and not joined.call(data.get("roads", []))


## Whose castle the attacked city has: its own building_style on the world map ("cn", "kr", "jp"), "" = not known.
static func castle_for(context: Dictionary) -> String:
	return _style_of(str(context.get("target_city_id", context.get("defender_city_id", ""))))


## Whose ships brought the attacker, by the same mark of the city they sailed from.
static func ships_for(context: Dictionary) -> String:
	return _style_of(str(context.get("source_city_id", context.get("attacker_city_id", ""))))


static func _style_of(id: String) -> String:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(CITIES))
	if not data is Dictionary: return ""
	for city in data.get("cities", []):
		if str(city.id) == id: return str(city.get("building_style", ""))
	return ""


static func scene_for(context: Dictionary, default_scene: String) -> String:
	return SHELL_SCENE if profile_for(context) != "" and ResourceLoader.exists(SHELL_SCENE) else default_scene


## What the loading screen reads on another thread before the battle opens: the scene and the battlefield's own pictures.
static func files_for(context: Dictionary) -> Array[String]:
	var files: Array[String] = []
	var id := profile_for(context)
	if id == "": return files
	files.append(SHELL_SCENE)
	var folder := str(BoardProfile.profile(id).get("folder", ""))
	for place in [folder, folder + "/cards"]:
		if folder == "": break
		for file in ResourceLoader.list_directory(place):
			if file.get_extension() in ["png", "webp", "jpg", "exr", "glb", "res", "tres"]: files.append(place + "/" + file)
	return files
