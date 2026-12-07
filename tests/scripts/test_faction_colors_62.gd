extends SceneTree

# Queue 62 [FACTION_COLORS_62]: the 34 faction colours after the first 13 are confirmed (채비서 Drive 310, checked by
# 록비서 311 and 클코치). No scene: the colour table is data.
#  1. the 34 keys carry exactly the confirmed HEX values
#  2. the first 13 keys are unchanged
#  3. no colour is listed as temporary; 47 colours, all different
#  4. the 2D map reads the same table (worldmap_city_marker.gd OWNER_COLORS = the palette)
#  5. OKLab x100: every pair is at least 8 apart, except the two pairs among the fixed 13 that the coaches accepted
#     (백제 - 고구려, 오다 - 촉); every pair with a confirmed colour is at least 8 (lowest 8.10, 서량 - 토번)
#  6. neighbouring factions of the start placement (4 nearest owned cities + road / sea links) are at least 14 apart
#  7. recorded, not asserted: how far each colour is from the unclaimed cities' grey

const MAP_CONFIG := "res://worldmap3d/maps/eastasia/map_config.json"
const PLACEMENT := "res://data/worldmap/placement_a_runtime.json"
const MARKERS := "res://worldmap3d/maps/eastasia/markers.json"
const RULES := "res://worldmap3d/maps/eastasia/rule_data_eastasia.json"
const MARKER_SCRIPT := "res://scripts/worldmap_city_marker.gd"
const CONFIRMED := {
	"gaya": "#89D1FA", "goryeo": "#19EBFA", "balhae": "#0040BF", "tamna": "#5C15D7", "taebong": "#464279", "hubaekje": "#2A86A8",
	"gongsun_zan": "#99A811", "jurchen_jin": "#11A86B", "nanman": "#86BFB4", "southern_han": "#737942", "gokturk": "#7B9C6D", "dong_zhuo": "#434A00",
	"ming": "#307972", "xiliang": "#0A6159", "xixia": "#00D7C1", "sun_jian": "#69BF7A", "song": "#BABF86", "wuge": "#0A610A",
	"wuyue": "#2FFA19", "liao": "#5A6118", "gongsun_du": "#9FE2CE", "yuan_shao": "#19FACD", "uyghur": "#CCE200", "liu_biao": "#64FA82",
	"zhang_jiao": "#00D715", "qing": "#8ECB33", "tibet": "#004A3B", "han": "#12B412", "takeda": "#CB33C6", "date": "#6D1B52",
	"mori": "#6D3F1B", "uesugi": "#E29FCC", "chosokabe": "#FA64C8", "hojo": "#903D3A",
}
const FIXED_13 := {
	"goguryeo": "#9B6BE0", "player": "#2F6BFF", "baekje_faction": "#B07CF0", "silla": "#E0559A", "tokugawa": "#FF7A1A", "oda": "#FFD84A", "toyotomi": "#E8505B",
	"kyushu_faction": "#C98A4A", "wei": "#62A6F2", "chu": "#2E7D32", "wu": "#C8283C", "shu": "#E2C23A", "mongol_faction": "#17B3B0",
}
const ACCEPTED_CLOSE_PAIRS := ["baekje_faction/goguryeo", "oda/shu"]

var _checks := 0
var _failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var territory: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MAP_CONFIG)).territory
	var palette: Dictionary = territory.faction_palette
	# 1, 2
	var wrong: Array = []
	for faction_id in CONFIRMED:
		if str(palette.get(faction_id, "")).to_upper() != str(CONFIRMED[faction_id]):
			wrong.append("%s %s" % [faction_id, str(palette.get(faction_id, "missing"))])
	_expect(CONFIRMED.size() == 34 and wrong.is_empty(), "1. the 34 confirmed colours are in the palette %s" % str(wrong))
	var changed: Array = []
	for faction_id in FIXED_13:
		if str(palette.get(faction_id, "")).to_upper() != str(FIXED_13[faction_id]):
			changed.append("%s %s" % [faction_id, str(palette.get(faction_id, "missing"))])
	_expect(FIXED_13.size() == 13 and changed.is_empty(), "2. the first 13 colours are unchanged %s" % str(changed))
	# 3
	var distinct := {}
	for faction_id in palette:
		distinct[str(palette[faction_id]).to_upper()] = true
	_expect((territory.get("faction_palette_temporary", ["?"]) as Array).is_empty(), "3. no colour is listed as temporary %s" % str(territory.get("faction_palette_temporary", [])))
	_expect(palette.size() == 47 and distinct.size() == 47 and palette.keys().all(func(f): return CONFIRMED.has(f) or FIXED_13.has(f)), "3. 47 colours = 13 + 34, all different (%d, %d distinct)" % [palette.size(), distinct.size()])
	# 4
	var owner_colors: Dictionary = load(MARKER_SCRIPT).OWNER_COLORS
	var differ: Array = palette.keys().filter(func(f): return not owner_colors.has(f) or not (owner_colors[f] as Color).is_equal_approx(Color(str(palette[f]))))
	_expect(owner_colors.size() == palette.size() and differ.is_empty(), "4. the 2D map's colours are the palette (%d / %d, different %s)" % [owner_colors.size(), palette.size(), str(differ)])
	# 5
	var ids: Array = palette.keys()
	ids.sort()
	var close: Array = []
	var lowest := 1000.0
	var lowest_pair := ""
	var lowest_confirmed := 1000.0
	var lowest_confirmed_pair := ""
	var pairs := 0
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var gap := WorldMapFactionColorDistance.distance(Color(str(palette[ids[i]])), Color(str(palette[ids[j]])))
			var pair := "%s/%s" % [ids[i], ids[j]]
			pairs += 1
			if gap < lowest:
				lowest = gap
				lowest_pair = pair
			if (CONFIRMED.has(ids[i]) or CONFIRMED.has(ids[j])) and gap < lowest_confirmed:
				lowest_confirmed = gap
				lowest_confirmed_pair = pair
			if gap < WorldMapFactionColorDistance.MIN_PAIR:
				close.append(pair)
	_expect(pairs == 1081 and close == ACCEPTED_CLOSE_PAIRS, "5. of the 1081 pairs only the two accepted ones among the fixed 13 are under 8 %s" % str(close))
	_expect(lowest_confirmed >= WorldMapFactionColorDistance.MIN_PAIR and absf(lowest_confirmed - 8.10) < 0.005 and lowest_confirmed_pair == "tibet/xiliang", "5. every pair with a confirmed colour is at least 8: lowest %.2f (%s)" % [lowest_confirmed, lowest_confirmed_pair])
	_expect(absf(lowest - 5.77) < 0.005 and lowest_pair == "baekje_faction/goguryeo" and absf(WorldMapFactionColorDistance.distance(Color("#FFD84A"), Color("#E2C23A")) - 7.32) < 0.005, "5. the accepted pairs: 백제 - 고구려 %.2f, 오다 - 촉 7.32" % lowest)
	# 6
	var markers: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MARKERS)).markers
	var rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RULES))
	var owner_of := {}
	for city in JSON.parse_string(FileAccess.get_file_as_string(PLACEMENT)).cities:
		if not str(city.faction_id).is_empty() and markers.has(str(city.city_id)):
			owner_of[str(city.city_id)] = str(city.faction_id)
	var at := {}
	for city_id in owner_of:
		at[city_id] = Vector2(float(markers[city_id].x_km), float(markers[city_id].z_km))
	var neighbours := {}
	for city_id in owner_of:
		var others: Array = owner_of.keys().filter(func(c): return c != city_id)
		others.sort_custom(func(a, b): return (at[a] as Vector2).distance_to(at[city_id]) < (at[b] as Vector2).distance_to(at[city_id]))
		var near: Array = others.slice(0, 4)
		for link in (rules.get("roads", []) as Array) + (rules.get("sea_routes", []) as Array):
			if str(link[0]) == city_id and owner_of.has(str(link[1])):
				near.append(str(link[1]))
			elif str(link[1]) == city_id and owner_of.has(str(link[0])):
				near.append(str(link[0]))
		for other in near:
			if owner_of[other] != owner_of[city_id]:
				var a := str(owner_of[city_id])
				var b := str(owner_of[other])
				neighbours["%s/%s" % ([a, b] if a < b else [b, a])] = true
	var near_close: Array = []
	var near_lowest := 1000.0
	var near_lowest_pair := ""
	for pair in neighbours:
		var parts := str(pair).split("/")
		var gap := WorldMapFactionColorDistance.distance(Color(str(palette[parts[0]])), Color(str(palette[parts[1]])))
		if gap < near_lowest:
			near_lowest = gap
			near_lowest_pair = str(pair)
		if gap < WorldMapFactionColorDistance.MIN_NEIGHBOUR:
			near_close.append("%s %.2f" % [pair, gap])
	_expect(owner_of.size() == 56 and neighbours.size() >= 100 and near_close.is_empty(), "6. the %d neighbour pairs of the start placement are at least 14 apart %s" % [neighbours.size(), str(near_close)])
	_expect(absf(near_lowest - 14.46) < 0.005 and near_lowest_pair == "chu/gokturk", "6. the closest neighbours: 초 - 돌궐 %.2f (%s)" % [near_lowest, near_lowest_pair])
	# 7 (recorded)
	var grey_rows: Array = []
	for faction_id in ids:
		grey_rows.append([WorldMapFactionColorDistance.distance(Color(str(palette[faction_id])), Color.GRAY), faction_id])
	grey_rows.sort_custom(func(a, b): return a[0] < b[0])
	var lines: Array[String] = []
	for row in grey_rows.slice(0, 5):
		lines.append("%s %.2f" % [row[1], row[0]])
	print("[FACTION_COLORS_62] closest to the unclaimed grey (recorded): %s" % ", ".join(lines))
	print("[FACTION_COLORS_62] pairs=%d lowest=%.2f (%s) lowest_with_confirmed=%.2f (%s) neighbours=%d lowest=%.2f (%s)" % [pairs, lowest, lowest_pair, lowest_confirmed, lowest_confirmed_pair, neighbours.size(), near_lowest, near_lowest_pair])
	print("[FACTION_COLORS_62] checks=%d failures=%s" % [_checks, str(_failures)])
	quit(0 if _failures.is_empty() else 1)


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)
		push_error("[FACTION_COLORS_62] FAIL: %s" % message)
