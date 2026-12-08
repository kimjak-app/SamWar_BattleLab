extends SceneTree

# Queue 54 [START_STOCK_54]: 한성 태수 이순신 + wood / iron / horses start stock = seed x 20 (65 cities, one rule).
# Real WorldMap.tscn, new game as 조선 ("player") - the F6 path.
#  1. unit: seed {wood 2, iron 1, horses 0, silk 3} -> stock wood 40 / iron 20 / horses 0 / silk 0; a stock that
#     already has wood 7 keeps 7; a saved stock without the keys is closed at 0 and the seeder leaves it at 0
#  2. new game, the real city stocks after apply_new_game: 한성 20/20/0, 평양 60/40/60, 상도 40/80/100,
#     전주 40/20/20, an unclaimed city 0/0/0; every one of the 65 cities = its seed x 20, silk 0;
#     gold / food / salt stock as before (the food and salt rules are not touched; queue 73b: an empty city
#     holds the militia's stores, rice 60 / salt 6)
#  3. 한성 governor = yi_sun_sin, its five heroes as before, 163 stationed heroes, no duplicate
#  4. save -> load: a changed wood stock stays; a save without wood / iron / horses keys (written before queue 54)
#     loads with 0, not with the new-game stock
#  5. the undecided-governor path ("미정 ..." keeps main's governor) still works for a city that uses it
#  6. report tables: the 40 owned cities (queue 57b: + 아이즈) (seeds, start stock, turns to wood 300)

const Placement := preload("res://scripts/worldmap/worldmap_placement_a.gd")
const OldSave := preload("res://tools/make_placement_a_old_save_baseline.gd")
const WORLDMAP_SCENE_PATH := "res://WorldMap.tscn"
const MANUAL_SAVE := "user://worldmap_manual_save.json"
const CHECKPOINT_SAVE := "user://worldmap_left_panel_state.json"
const UNDECIDED_RUNTIME := "user://placement_a_undecided_for_test.json"
const STRATEGIC := ["wood", "iron", "horses"]
const RATE := 20
const TURN_INCOME_PER_SEED := 10   # queue 48 (not changed here; used only for the "turns to wood 300" column)
const SIEGE_WOOD := 300
## Order 54 section 3-2: city -> [wood, iron, horses] start stock.
const WANT := {
	"hanseong": [20, 20, 0],
	"pyeongyang": [60, 40, 60],
	"karakorum": [40, 80, 100],
	"jeonju": [40, 20, 20],
	"changsha": [0, 0, 0],   # unclaimed (queue 59: 안시성 is 고구려's now, so the unclaimed sample is 장사)
}
const HANSEONG_HEROES := ["yi_sun_sin", "jeong_do_jeon", "kwon_yul", "gwak_jae_u", "kim_deok_ryeong", "go_gyeong_myeong"]   # queue 55: 고경명 moved in from 개성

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
	_check_unit()
	await _new_game_world()
	_check_new_game_stock()
	_check_hanseong()
	await _check_save_load()
	await _check_undecided_governor()
	_restore_saves()
	_finish()


# ---------------------------------------------------------------- 1
func _check_unit() -> void:
	var service := WorldMapCityResourceService.new()
	_expect(service.INITIAL_STRATEGIC_PER_RESOURCE_RATING == RATE, "1. the start rate is %d per seed star" % RATE)
	var seeded: Dictionary = service.build_supply_resource_defaults({"resource_seed": {"wood": 2, "iron": 1, "horses": 0, "silk": 3}})
	var stock: Dictionary = seeded.resource_stock
	var storage: Dictionary = service.get_city_storage(seeded.city_state)
	_expect(bool(seeded.changed) and int(stock.get("wood", -1)) == 40 and int(stock.get("iron", -1)) == 20 and int(stock.get("horses", -1)) == 0,
		"1. seed wood 2 / iron 1 / horses 0 -> stock 40 / 20 / 0 (%s)" % str(stock))
	_expect(not stock.has("silk") and int(storage.get("silk", -1)) == 0, "1. silk seed 3 gets no start stock (storage silk %s)" % str(storage.get("silk")))
	var kept: Dictionary = service.build_supply_resource_defaults({"resource_seed": {"wood": 2, "iron": 1, "horses": 4}, "resource_stock": {"wood": 7}}).resource_stock
	_expect(int(kept.get("wood", -1)) == 7 and int(kept.get("iron", -1)) == 20 and int(kept.get("horses", -1)) == 80,
		"1. an existing wood 7 stays 7, the missing keys are filled (%s)" % str(kept))
	var zero_kept: Dictionary = service.build_supply_resource_defaults({"resource_seed": {"wood": 3}, "resource_stock": {"wood": 0}}).resource_stock
	_expect(int(zero_kept.get("wood", -1)) == 0, "1. an existing wood 0 stays 0 (a spent stock is not refilled)")
	var closed: Dictionary = service.close_saved_start_stock({"rice": 5, "iron": 9})
	_expect(int(closed.get("wood", -1)) == 0 and int(closed.get("iron", -1)) == 9 and int(closed.get("horses", -1)) == 0 and int(closed.get("rice", -1)) == 5 and not closed.has("silk") and not closed.has("salt"),
		"1. a saved stock is closed for wood / iron / horses only (%s)" % str(closed))
	var reseeded: Dictionary = service.build_supply_resource_defaults({"resource_seed": {"wood": 3, "iron": 3, "horses": 3}, "resource_stock": closed}).resource_stock
	_expect(int(reseeded.get("wood", -1)) == 0 and int(reseeded.get("iron", -1)) == 9 and int(reseeded.get("horses", -1)) == 0, "1. the seeder leaves a closed saved stock alone (%s)" % str(reseeded))


# ---------------------------------------------------------------- 2
func _check_new_game_stock() -> void:
	var hud: Dictionary = _main.get("CITY_HUD_DATA")
	var runtime: Dictionary = _main.get("_city_runtime_states")
	var service := WorldMapCityResourceService.new()
	for city_id in WANT:
		var want: Array = WANT[city_id]
		# the warehouse the player opens (the city panel reads _get_city_storage); for a city of the new game the
		# raw runtime stock must already hold the same values (seeded in _initialize_korea_mvp_runtime_state)
		var storage: Dictionary = _main.call("_get_city_storage", city_id)
		var have := [int(storage.get("wood", -1)), int(storage.get("iron", -1)), int(storage.get("horses", -1))]
		_expect(have == want, "2. %s warehouse wood / iron / horses %s (want %s)" % [city_id, str(have), str(want)])
	var raw_bad: Array = []
	var placement := Placement.load_placement(HeroDefinitionRegistry.HERO_DATA, hud)
	for city_id in placement.city_order:
		var raw: Dictionary = (runtime.get(city_id, {}) as Dictionary).get("resource_stock", {})
		for key in STRATEGIC:
			if not raw.has(key):
				raw_bad.append("%s %s" % [city_id, key])
	_expect(placement.city_order.size() == 56 and raw_bad.is_empty(), "2. the 56 owned cities (queue 58) hold the three keys in the runtime stock right after the new game (before any warehouse is opened) %s" % str(raw_bad.slice(0, 6)))
	var bad: Array = []
	var nonzero := 0
	var unclaimed_nonzero: Array = []
	for city_id in hud:
		var entry: Dictionary = _main.call("_get_city_hud_entry", city_id)
		var seed: Dictionary = entry.get("resource_seed", {})
		var storage: Dictionary = _main.call("_get_city_storage", city_id)
		for key in STRATEGIC:
			if int(storage.get(key, -1)) != int(seed.get(key, 0)) * RATE:
				bad.append("%s %s %s (seed %s)" % [city_id, key, storage.get(key), seed.get(key)])
			if int(storage.get(key, 0)) > 0:
				nonzero += 1
				if str(entry.get("owner", "")).is_empty():
					unclaimed_nonzero.append(city_id)
		if int(storage.get("silk", -1)) != 0:
			bad.append("%s silk %s" % [city_id, storage.get("silk")])
		# the rules that are not touched: gold = city gold, food split = city food, salt = seed x 20
		var food := int(storage.get("rice", 0)) + int(storage.get("barley", 0)) + int(storage.get("seafood", 0))
		var want_food := int(entry.get("food", 0))
		var want_salt := int(seed.get("salt", 0)) * service.INITIAL_SALT_PER_RESOURCE_RATING
		if str(entry.get("owner", "")).is_empty():
			# Queue 73b: an empty city keeps the militia's own stores (임시: rice 60, salt 6), never less.
			want_food = maxi(want_food, int(WorldMapEmptyCityMilitia.supply_floor().rice))
			want_salt = maxi(want_salt, int(WorldMapEmptyCityMilitia.supply_floor().salt))
		if int(storage.get("gold", -1)) != int(entry.get("gold", 0)) or food != want_food or int(storage.get("salt", -1)) != want_salt:
			bad.append("%s gold / food / salt %s / %d / %s" % [city_id, storage.get("gold"), food, storage.get("salt")])
	_expect(hud.size() == 65 and bad.is_empty(), "2. 65 cities: wood / iron / horses = seed x %d, silk 0, gold / food / salt as before %s" % [RATE, str(bad.slice(0, 6))])
	_expect(nonzero > 0 and unclaimed_nonzero.is_empty(), "2. the 9 unclaimed cities start with 0 / 0 / 0 (their seeds are 0) %s" % str(unclaimed_nonzero.slice(0, 6)))
	_print_report_table(placement)


## Report table 1 (order 54 section 4): one line per owned city.
func _print_report_table(placement: Dictionary) -> void:
	var lines: Array[String] = ["[START_STOCK_54] table: city_id | name | owner | seed wood / iron / horses | start wood / iron / horses | turns to wood %d" % SIEGE_WOOD]
	for city_id in placement.city_order:
		var entry: Dictionary = _main.call("_get_city_hud_entry", city_id)
		var seed: Dictionary = entry.get("resource_seed", {})
		var storage: Dictionary = _main.call("_get_city_storage", city_id)
		var wood_seed := int(seed.get("wood", 0))
		var wood := int(storage.get("wood", 0))
		var turns := "-"
		if wood >= SIEGE_WOOD:
			turns = "0"
		elif wood_seed > 0:
			turns = str(int(ceil(float(SIEGE_WOOD - wood) / float(wood_seed * TURN_INCOME_PER_SEED))))
		lines.append("  %s | %s | %s | %d / %d / %d | %d / %d / %d | %s" % [city_id, str(entry.get("name", "")), str(entry.get("owner", "")),
			wood_seed, int(seed.get("iron", 0)), int(seed.get("horses", 0)), wood, int(storage.get("iron", 0)), int(storage.get("horses", 0)), turns])
	print("\n".join(lines))


# ---------------------------------------------------------------- 3
func _check_hanseong() -> void:
	var hanseong: Dictionary = _main.call("_get_city_hud_entry", "hanseong")
	_expect(str(hanseong.get("governor_id", "")) == "yi_sun_sin", "3. 한성 governor = yi_sun_sin ('%s')" % str(hanseong.get("governor_id", "")))
	var heroes: Array = (hanseong.get("stationed_hero_ids", []) as Array).duplicate()
	var want: Array = HANSEONG_HEROES.duplicate()
	heroes.sort()
	want.sort()
	_expect(heroes == want, "3. 한성 garrison is the five heroes as before + 고경명 (queue 55) %s" % str(heroes))
	var seen := {}
	var dup: Array = []
	for city_id in _main.get("CITY_HUD_DATA"):
		for hero_id in (_main.call("_get_city_hud_entry", city_id) as Dictionary).get("stationed_hero_ids", []):
			if seen.has(hero_id):
				dup.append(hero_id)
			seen[hero_id] = city_id
	_expect(seen.size() == 245 and dup.is_empty(), "3. 245 stationed heroes (queue 55: 163 + 10; queue 57: + 1; queue 58: + 68), duplicates %s (%d)" % [str(dup), seen.size()])


# ---------------------------------------------------------------- 4
func _check_save_load() -> void:
	var cities: Dictionary = _main.get("_city_runtime_states")
	((cities["hanseong"] as Dictionary)["resource_stock"] as Dictionary)["wood"] = 123
	((cities["pyeongyang"] as Dictionary)["resource_stock"] as Dictionary)["horses"] = 0   # a spent stock
	var before := _strategic_table()
	_expect(bool(_main.call("_save_worldmap_manual_slot_mvp")), "4. manual slot saved")
	var save_text := FileAccess.get_file_as_string(MANUAL_SAVE)
	await OldSave.load_through_system_menu(self, save_text)
	_main = current_scene
	var after := _strategic_table()
	_expect(JSON.stringify(after, "", true) == JSON.stringify(before, "", true) and int(after.hanseong[0]) == 123 and int(after.pyeongyang[2]) == 0,
		"4. save -> load: the saved wood / iron / horses of the 65 cities stay (한성 wood %d, 평양 horses %d)" % [int(after.hanseong[0]), int(after.pyeongyang[2])])
	# A save written before queue 54 (or before any turn wrote the keys) has no wood / iron / horses key in the city
	# stocks: those cities showed 0 and must still show 0 - the start stock is for a new game only.
	var save: Dictionary = JSON.parse_string(save_text)
	var stripped := 0
	for city_id in (save.worldmap_city_state as Dictionary):
		var saved_city: Dictionary = save.worldmap_city_state[city_id]
		if saved_city.get("resource_stock") is Dictionary:
			for key in STRATEGIC:
				if (saved_city.resource_stock as Dictionary).erase(key):
					stripped += 1
	await OldSave.load_through_system_menu(self, JSON.stringify(save))
	_main = current_scene
	var old := _strategic_table()
	var gained: Array = old.keys().filter(func(c): return old[c] != [0, 0, 0])
	_expect(stripped >= 40 * 3 and gained.is_empty(), "4. a save without the three keys (%d removed) loads with 0 / 0 / 0, no new-game stock %s" % [stripped, str(gained.slice(0, 6))])
	var hanseong_storage: Dictionary = _main.call("_get_city_storage", "hanseong")
	var saved_hanseong: Dictionary = (save.worldmap_city_state.hanseong as Dictionary).resource_stock
	_expect(int(hanseong_storage.get("gold", -1)) == int(saved_hanseong.get("gold", -2)) and int(hanseong_storage.get("salt", -1)) == int(saved_hanseong.get("salt", -2)),
		"4. that load keeps the other saved stocks (한성 gold %s, salt %s)" % [hanseong_storage.get("gold"), hanseong_storage.get("salt")])


func _strategic_table() -> Dictionary:
	var table := {}
	for city_id in _main.get("CITY_HUD_DATA"):
		var storage: Dictionary = _main.call("_get_city_storage", city_id)
		table[city_id] = [int(storage.get("wood", 0)), int(storage.get("iron", 0)), int(storage.get("horses", 0))]
	return table


# ---------------------------------------------------------------- 5
## No city is undecided any more (한성 was the only one), so the path is kept alive by a test-only runtime file:
## the committed file with 평양's governor set to "미정(시험)". 평양 then keeps the governor it has in main.
func _check_undecided_governor() -> void:
	var runtime: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Placement.RUNTIME_PATH))
	var decided := 0
	for entry in runtime.cities:
		if str(entry.governor_source).begins_with(Placement.GOVERNOR_UNDECIDED_PREFIX):
			decided += 1
		if str(entry.city_id) == "pyeongyang":
			entry["governor_id"] = ""
			entry["governor_source"] = "%s(시험)" % Placement.GOVERNOR_UNDECIDED_PREFIX
	_expect(decided == 0, "5. the committed runtime file has no undecided governor left (%d)" % decided)
	var file := FileAccess.open(UNDECIDED_RUNTIME, FileAccess.WRITE)
	file.store_string(JSON.stringify(runtime))
	file.close()
	Placement.runtime_path_override = UNDECIDED_RUNTIME
	var placement := Placement.load_placement(HeroDefinitionRegistry.HERO_DATA, _main.get("CITY_HUD_DATA"))
	_expect(bool(placement.ok) and str(placement.cities.pyeongyang.governor_id) == "", "5. an undecided governor is not a data error %s" % str(placement.errors))
	await _new_game_world()
	var main_governor := str(((_main.get("CITY_HUD_DATA") as Dictionary).pyeongyang as Dictionary).get("governor_id", ""))
	var pyeongyang: Dictionary = _main.call("_get_city_hud_entry", "pyeongyang")
	_expect(Placement.start_error(_main).is_empty() and not main_governor.is_empty() and str(pyeongyang.get("governor_id", "")) == main_governor,
		"5. an undecided city keeps main's governor (평양 '%s', main '%s')" % [str(pyeongyang.get("governor_id", "")), main_governor])
	_expect(str((_main.call("_get_city_hud_entry", "hanseong") as Dictionary).get("governor_id", "")) == "yi_sun_sin", "5. and a decided one (한성) still takes the file's governor")
	Placement.runtime_path_override = ""
	DirAccess.remove_absolute(ProjectSettings.globalize_path(UNDECIDED_RUNTIME))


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
		push_error("[START_STOCK_54] FAIL: " + label)


func _finish() -> void:
	print("[START_STOCK_54] checks=%d failures=%s" % [_checks, str(_failures)])
	quit(0 if _failures.is_empty() else 1)
