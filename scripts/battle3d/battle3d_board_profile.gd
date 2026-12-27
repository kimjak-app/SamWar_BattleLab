extends RefCounted

## Queue 49: the one place the 3D battle's board is chosen and described.
##   default18x10 - the board every battle has used so far (mobile, the regression board): play area 18x10 at the
##                  top-left of the 20x20 ground, terrain_types.json, the engine is handed the forest cells only.
##   pc20         - the PC board: the whole 20x20 ground (60 m x 60 m) is the play area, terrain_types_pc20.json
##                  (시안 B: a 3x3 castle, fords on rows 0 and 16), river / mountain / castle cells cannot be entered.
## The play area size is read from here by the heightfield (PLAY_SIZE), and through it by the terrain builder's
## play_cells, the click projection and - at the engine host - the engine's battle grid. Nothing else holds a size.
##
## Which board: an explicit override (tests, the capture tool) > the user argument `--board <id>` > the environment
## variable EASTWAR_BATTLE_BOARD > default18x10 on a headless run (automated tests keep the regression board unless
## they ask) and on mobile / web > pc20 on a desktop build.

const DEFAULT := "default18x10"
const PC20 := "pc20"
const BF05_RIVER := "bf05_river"   # 강과 여울 (Hanseong trial, 2026-12-25): its own folder draws it, opened by battle3d_battlefield_router.gd
const BATTLEFIELDS := "res://assets/battle3d/battlefields/"
const ENV_KEY := "EASTWAR_BATTLE_BOARD"
const ARG_KEY := "--board"
const PROFILES := {
	DEFAULT: {
		"play_cells": Vector2i(18, 10),
		"terrain_path": "res://assets/battle3d/terrain_types.json",
		"blocked_types": ["forest"],
		"zoom_max": 42.0,
	},
	PC20: {
		"play_cells": Vector2i(20, 20),
		"terrain_path": "res://assets/battle3d/terrain_types_pc20.json",
		"blocked_types": ["forest", "river", "mountain", "castle_wall", "castle_gate", "castle_keep"],
		"zoom_max": 60.0,   # the whole 60 m board in view (the preview scene's own start size)
	},
	BF05_RIVER: {
		"play_cells": Vector2i(20, 20),
		"terrain_path": BATTLEFIELDS + "bf05_river/terrain_types.json",
		"height_path": BATTLEFIELDS + "bf05_river/heightfield.json",
		"folder": BATTLEFIELDS + "bf05_river",
		"water_level_y": -0.42,
		"blocked_types": ["forest", "river", "mountain", "castle_wall", "castle_gate", "castle_keep"],
		"zoom_max": 60.0,
	},
}

## The other land battlefields (12-26): the same 20x20 board as bf05_river, each drawn from its own folder of that name.
## Only what differs is written here.
const LAND := {
	"bf01_field": {}, "bf02_hills": {}, "bf03_forest": {}, "bf04_gorge": {},
	"bf06_swamp": {"water_level_y": -0.36},
	"bf07_paddy": {"blocked_types": ["forest", "river", "mountain", "castle_wall", "castle_gate", "castle_keep", "house"]},
	"bf08_steppe": {}, "bf09_loess": {},
	"bf10_snow": {"water_level_y": -0.40},
	# landing beach: opened by where the attacker comes from (the sea), not by the city (battle3d_battlefield_router.gd)
	"bf16_beach": {"water_level_y": 0.0, "blocked_types": ["forest", "river", "mountain", "castle_wall", "castle_gate", "castle_keep", "house"]},
}

## Sea and river battlefields (12-26): the same board and drawing, but ships fight on them. Water is the open ground, every
## kind of land is closed, and the units stand on the water (their heightfield.json never goes below it).
const NAVAL := ["bf11_open_sea", "bf12_isles", "bf13_strait", "bf14_estuary", "bf15_harbor", "bf17_great_river", "bf18_korea_river"]
const NAVAL_BLOCKED := ["plain", "forest", "mountain", "reef", "house", "castle_wall", "castle_gate", "castle_keep"]

## Set by tests and by the capture tool; "" = decide from the run.
static var override := ""

## The board of the battle being opened ("" = none): set by the shell for one worldmap battle, cleared when it closes.
## An explicit request (override, argument, environment) still wins.
static var battle_board := ""
static var battle_defending := false # ours start on the castle's side of the battlefield
static var battle_fleets := {} # a worldmap battle at sea: each side's ship country, {} = no such battle
## Whose castle stands on it: "cn", "kr", "jp"; "" = the one its terrain file names.
static var battle_castle := ""
## Whose ships lie on the landing beach: the attacker's nation "cn", "kr", "jp"; "" = the ones drawn with it.
static var battle_ships := ""


static func has_board(id: String) -> bool:
	return PROFILES.has(id) or LAND.has(id) or NAVAL.has(id)


static func is_naval() -> bool:
	return NAVAL.has(current_id())


static func profile(id: String) -> Dictionary:
	if not LAND.has(id) and not NAVAL.has(id): return PROFILES.get(id, {})
	var made: Dictionary = PROFILES[BF05_RIVER].duplicate()
	made.folder = BATTLEFIELDS + id
	made.terrain_path = made.folder + "/terrain_types.json"
	made.height_path = made.folder + "/heightfield.json"
	made.merge(LAND[id] if LAND.has(id) else {"water_level_y": 0.0, "blocked_types": NAVAL_BLOCKED}, true)
	return made


static func current_id() -> String:
	if has_board(override):
		return override
	var args := OS.get_cmdline_user_args()
	var at := args.find(ARG_KEY)
	if at >= 0 and at + 1 < args.size() and has_board(args[at + 1]):
		return args[at + 1]
	var from_env := OS.get_environment(ENV_KEY)
	if has_board(from_env):
		return from_env
	if has_board(battle_board):
		return battle_board
	if DisplayServer.get_name() == "headless" or OS.has_feature("mobile") or OS.has_feature("web"):
		return DEFAULT
	return PC20


static func current() -> Dictionary:
	return profile(current_id())


static func is_default() -> bool:
	return current_id() == DEFAULT


static func play_cells() -> Vector2i:
	return current().play_cells


static func terrain_path() -> String:
	return str(current().terrain_path)


static func height_path() -> String:
	return str(current().get("height_path", "res://assets/battle3d/heightfield.json"))


static func water_level_y() -> float:
	return float(current().get("water_level_y", -0.12))


## The folder a battlefield is drawn from, "" = the terrain builder draws the board.
static func folder() -> String:
	return str(current().get("folder", ""))


static func files_present(id: String) -> bool:
	var board := profile(id)
	for key in ["terrain_path", "height_path"]:
		if board.has(key) and not FileAccess.file_exists(str(board[key])): return false
	if board.has("folder"):
		for file in ["/height_361_f32.bin", "/props.json", "/cards/cards_meta.json"]:
			if not FileAccess.file_exists(str(board.folder) + file): return false
	return true


static func blocked_types() -> Array:
	return current().blocked_types


static func zoom_max() -> float:
	return float(current().zoom_max)


## World xz of the play area's centre and of the outer painting's top-left corner, computed from the play area
## (cell 3 m): default18x10 -> (27, 15) and (-63, -75) at 180 m; pc20 -> (30, 30) and (-60, -60).
static func play_center(cell_size: float = 3.0) -> Vector2:
	return Vector2(play_cells()) * cell_size * 0.5


static func outer_origin(outer_size: float = 180.0, cell_size: float = 3.0) -> Vector2:
	return play_center(cell_size) - Vector2.ONE * outer_size * 0.5
