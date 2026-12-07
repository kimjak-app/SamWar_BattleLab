extends SceneTree
# Queue 53 (B): one colour table for the world map, with a colour for every faction of placement A.
#  1. every faction_id of data/worldmap/placement_a_runtime.json (47 since queue 58) has a colour in map_config.json
#     territory.faction_palette - a missing one fails here (no quiet grey)
#  2. no faction colour is grey or near grey (grey is the unclaimed cities' colour): saturation >= 0.35
#  3. the 2D map's table (worldmap_city_marker.gd OWNER_COLORS) is the palette: same keys, same colours
#  4. faction_palette_temporary lists exactly the factions that are not among the first 13, and all of them are in the
#     palette (the temporary colours are marked as such in the data)
# The real 3D map's banners are checked in test_worldmap3d_faction_palette.gd (the C-track shards do not import worldmap3d).
const MAP_CONFIG := "res://worldmap3d/maps/eastasia/map_config.json"
const PLACEMENT := "res://data/worldmap/placement_a_runtime.json"
const MARKER_SCRIPT := "res://scripts/worldmap_city_marker.gd"
const FIRST_13 := ["goguryeo", "player", "baekje_faction", "silla", "tokugawa", "oda", "toyotomi", "kyushu_faction", "wei", "chu", "wu", "shu", "mongol_faction"]

var _checks := 0
var _failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _expect(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(label)
		printerr("[FACTION_PALETTE] FAIL: ", label)


func _same(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.004 and absf(a.g - b.g) < 0.004 and absf(a.b - b.b) < 0.004


func _run() -> void:
	var territory: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MAP_CONFIG)).territory
	var palette: Dictionary = territory.faction_palette
	var owner_of := {}
	var factions := {}
	for city in JSON.parse_string(FileAccess.get_file_as_string(PLACEMENT)).cities:
		owner_of[str(city.city_id)] = str(city.faction_id)
		factions[str(city.faction_id)] = true
	# 1
	var missing: Array = factions.keys().filter(func(f): return not palette.has(f))
	_expect(factions.size() == 47 and missing.is_empty(), "1. the %d factions of placement A all have a palette colour (missing %s)" % [factions.size(), str(missing)])
	# 2
	var grey: Array = palette.keys().filter(func(f): return Color(str(palette[f])).s < 0.35)
	_expect(grey.is_empty(), "2. no faction colour is grey or near grey (saturation < 0.35: %s)" % str(grey))
	# 3
	var owner_colors: Dictionary = load(MARKER_SCRIPT).OWNER_COLORS
	var differ: Array = palette.keys().filter(func(f): return not owner_colors.has(f) or not _same(owner_colors[f], Color(str(palette[f]))))
	_expect(owner_colors.size() == palette.size() and differ.is_empty(), "3. the 2D OWNER_COLORS is the palette (%d / %d, different %s)" % [owner_colors.size(), palette.size(), str(differ)])
	# 4
	var temporary: Array = territory.get("faction_palette_temporary", [])
	var want_temporary: Array = palette.keys().filter(func(f): return not FIRST_13.has(f))
	want_temporary.sort()
	var listed := temporary.duplicate()
	listed.sort()
	_expect(listed == want_temporary and FIRST_13.all(func(f): return palette.has(f)), "4. faction_palette_temporary = the %d factions after the first 13 (%d listed)" % [want_temporary.size(), listed.size()])
	print("[FACTION_PALETTE] checks=%d failures=%s" % [_checks, str(_failures)])
	quit(0 if _failures.is_empty() else 1)
