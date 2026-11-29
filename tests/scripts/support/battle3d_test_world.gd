extends RefCounted
# T2 split: the regression tests' world. Their expectations (goldens, round counts, the 3D == engine-alone runs) were
# recorded before any grove was blocked and last passed with the C1 groves (5a51e53); the presentation default in
# terrain_types.json (C4b) stands on the enemies' route and changes those battles. So the harnesses freeze the grove
# placement at C1: lab() writes C1 into a lab's board after it is instantiated and before it enters the tree (the board
# is made at instantiate; _ready builds the trees and hands the engine its blocked cells from it), and freeze() does the
# same for the engine-alone reference's board. Trees and blocked cells keep one source, the board. Ground heights and
# every other cell are untouched. Tests that check the presentation default itself opt out (scenario harness).
#
# Queue 49b: the same tests on another board (pc20). Two worlds there, chosen by the test before it opens anything:
#   - the fixture world (the default): a test that sets every unit on cells written in the test (the 18x10 fixtures)
#     gets the board's play area with nothing blocked but the C1 groves - the board's other blocked cells (river,
#     mountain, castle) become the kind their height gives, as the groves' old cells do. The fixtures' cells, moves and
#     goldens then mean the same on both boards; the grid, the projection and the clicks are the board's own (20x20).
#   - the board's own terrain (real_board = true): a test that starts the battle as the board starts it (no fixture:
#     the default rounds, auto battles, options) keeps the board's terrain file untouched - its river, fords, castle
#     and start cells. No golden of whole battles exists for that board; those tests compare 3D with the engine alone.
# On the default board both are what they were: the C1 groves.
const Groves = preload("res://tests/scripts/support/battle3d_t2_groves.gd")
const Profile = preload("res://scripts/battle3d/battle3d_board_profile.gd")
const GROVES := "C1"

static var real_board := false

static func freeze(board) -> void:
	if not Profile.is_default():
		if real_board: return
		var types: Array = Profile.blocked_types()
		for y in range(board.PLAY_SIZE.y):
			for x in range(board.PLAY_SIZE.x):
				var kind: String = board.terrain_cells[y][x]
				if kind != "forest" and types.has(kind): board.terrain_cells[y][x] = "hill" if board.world(Vector2i(x, y)).y > 1.5 else "plain"
	Groves.apply(board, GROVES)

## The start golden (recorded on the default board) for the current board: the same units and fields, each unit on the
## start cell the board's terrain file lists for its side (in slot order), where the file lists start cells.
static func start_golden(layout: Dictionary) -> Dictionary:
	var terrain: Variant = JSON.parse_string(FileAccess.get_file_as_string(Profile.terrain_path()))
	if not terrain is Dictionary or not (terrain as Dictionary).get("start_cells") is Dictionary: return layout
	var out := layout.duplicate(true)
	var next := {"ally": 0, "enemy": 0}
	for unit in out.units:
		if not next.has(unit.side): continue
		var cells: Array = terrain.start_cells.get(unit.side, [])
		var index: int = next[unit.side]
		next[unit.side] = index + 1
		if index < cells.size(): unit.grid_cell = [int(cells[index][0]), int(cells[index][1])]
	return out

## A first move written for the default board's start (a free cell next to a unit's start cell): the same cell there.
## On another board the start cells differ, so it is read from the engine: the first cell next to the unit (right,
## left, up, down) that is on the grid, not blocked and not occupied.
static func first_step(default_cell: Vector2i, battle: Node, unit) -> Vector2i:
	if Profile.is_default(): return default_cell
	var grid = battle.get("battle_grid_controller")
	var taken := {}
	for other in battle.get("all_battle_unit_states"):
		if other != null and other.is_alive(): taken[other.grid_cell] = true
	for step in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
		var cell: Vector2i = unit.grid_cell + step
		if grid.is_in_bounds(cell) and not grid.is_blocked(cell) and not taken.has(cell): return cell
	return unit.grid_cell

## A round limit written for the default board's start ("the enemy has done X by round N"): the same there. On
## another board the two sides start further apart, so the limit grows by the rounds the slowest enemy needs for the
## extra distance: (the closest ally-enemy pair of this battle's start - the same in the default board's start golden)
## / the smallest enemy move range, rounded up. Call it before any unit has moved.
const START_GOLDEN := "res://tests/golden/battle3d_m3_start_v0.json"

static func closest_pair(cells_by_side: Dictionary) -> int:
	var best := 1 << 30
	for a in cells_by_side.get("ally", []):
		for e in cells_by_side.get("enemy", []):
			best = mini(best, absi(a.x - e.x) + absi(a.y - e.y))
	return best

static func round_limit(default_rounds: int, battle: Node) -> int:
	if Profile.is_default(): return default_rounds
	var now := {"ally": [], "enemy": []}
	var slowest := 1 << 30
	for unit in battle.get("all_battle_unit_states"):
		if unit == null or not now.has(unit.side): continue
		now[unit.side].append(unit.grid_cell)
		if unit.side == "enemy": slowest = mini(slowest, maxi(int(unit.move_range), 1))
	var golden := {"ally": [], "enemy": []}
	for unit in JSON.parse_string(FileAccess.get_file_as_string(START_GOLDEN)).layouts.default.units:
		if golden.has(unit.side): golden[unit.side].append(Vector2i(int(unit.grid_cell[0]), int(unit.grid_cell[1])))
	var extra := maxi(closest_pair(now) - closest_pair(golden), 0)
	return default_rounds + int(ceil(float(extra) / float(slowest)))

static func lab(node: Node) -> Node:
	freeze(node.board)
	return node
