extends SceneTree

## Queue 48: the rice / barley / seafood / gold income of calculate_city_income as main 3c0a224 computed it, for the
## case grid below. test_strategic_resource_income.gd compares today's income with this file (the four older resources
## must not move by a single unit).
##   godot --headless --path . --script res://tools/make_strategic_income_snapshot.gd -- [commit] [out file]
## The economy service is read from git at <commit> (default 3c0a224), compiled as it was (its class_name line
## dropped, so it can live next to the current class) and asked for every case.

const SERVICE_PATH := "scripts/worldmap/turn/world_turn_economy_service.gd"
const DEFAULT_COMMIT := "3c0a224"
const DEFAULT_OUT := "res://tests/fixtures/strategic_income/income_snapshot_3c0a224.json"
const OLD_KEYS := ["rice", "barley", "seafood", "gold"]
const SEASONS := ["spring", "summer", "autumn", "winter"]
const TAX_LEVELS := [0, 30, 65, 100]
const SEEDS := [
	{},
	{"rice": 4, "barley": 3, "seafood": 2},
	{"rice": 1, "barley": 1, "seafood": 1, "wood": 1, "iron": 1},
	{"rice": 2, "barley": 2, "seafood": 0, "wood": 2, "iron": 1, "horses": 3},
	{"rice": 5, "barley": 0, "seafood": 4, "wood": 4, "iron": 2, "horses": 1, "salt": 2, "gold": 1},
	{"rice": 0, "barley": 5, "seafood": 3, "wood": 0, "iron": 0, "horses": 0},
]
const RATINGS := [[1, 1], [3, 2], [5, 5]]   # [population_rating, commerce_rating]
const EFFECTS := [
	{},
	{"rice_multiplier": 1.2, "barley_multiplier": 0.9, "seafood_multiplier": 1.1, "gold_multiplier": 1.15},
	{"rice_multiplier": 0.8, "barley_multiplier": 0.8, "seafood_multiplier": 0.8, "gold_multiplier": 0.8},
]


## Every case of the grid: {seed, population_rating, commerce_rating, season, tax, effects}.
static func cases() -> Array:
	var result: Array = []
	for resource_seed in SEEDS:
		for rating in RATINGS:
			for season in SEASONS:
				for tax in TAX_LEVELS:
					for effects in EFFECTS:
						result.append({"seed": resource_seed, "population_rating": rating[0], "commerce_rating": rating[1], "season": season, "tax": tax, "effects": effects})
	return result


## The four older resources of one case, in OLD_KEYS order, from an economy service instance.
static func old_income(economy: Object, case: Dictionary) -> Array:
	var city := {"resource_seed": (case.seed as Dictionary).duplicate(), "population_rating": case.population_rating, "commerce_rating": case.commerce_rating}
	var income: Dictionary = economy.call("calculate_city_income", city, {"season": case.season}, int(case.tax), (case.effects as Dictionary).duplicate())
	return OLD_KEYS.map(func(key): return int(income.get(key, -1)))


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var commit: String = args[0] if args.size() > 0 else DEFAULT_COMMIT
	var out_path: String = args[1] if args.size() > 1 else DEFAULT_OUT
	var output: Array = []
	var code := OS.execute("git", ["-C", ProjectSettings.globalize_path("res://"), "show", "%s:%s" % [commit, SERVICE_PATH]], output, true)
	if code != 0 or output.is_empty():
		print("[STRATEGIC_INCOME] cannot read %s at %s" % [SERVICE_PATH, commit])
		quit(1)
		return
	var source := str(output[0])
	var lines := source.split("\n")
	var kept: Array[String] = []
	for line in lines:
		if not line.begins_with("class_name "):
			kept.append(line)
	var script := GDScript.new()
	script.source_code = "\n".join(kept)
	if script.reload() != OK:
		print("[STRATEGIC_INCOME] the old service does not compile")
		quit(1)
		return
	var economy: Object = script.new()
	var rows: Array = []
	for case in cases():
		rows.append(old_income(economy, case))
	var full: Array = []
	OS.execute("git", ["-C", ProjectSettings.globalize_path("res://"), "rev-parse", commit], full, true)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_path.get_base_dir()))
	var file := FileAccess.open(out_path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"base_commit": str(full[0]).strip_edges() if not full.is_empty() else commit, "keys": OLD_KEYS, "case_count": rows.size(), "income": rows}))
	file.close()
	print("[STRATEGIC_INCOME] snapshot of %d cases at %s -> %s" % [rows.size(), commit, out_path])
	quit(0)
