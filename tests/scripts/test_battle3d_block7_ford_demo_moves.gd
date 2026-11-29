extends SceneTree
# Block 7 test 7: the river and the ford on the new board, through the demo port (lab_demo_port.gd), which reads
# board.valid() and board.terrain(). The ford cells of row 5 (read from terrain_types.json directly) can be entered and
# a route across the river at row 5 goes through one; no river cell is ever entered. The four demo units (3,5), (4,2),
# (14,6), (15,2) reach exactly the cells they reached on the old branch: tests/data/block7_old_demo_reach_0dd9239.json,
# dumped from 0dd9239 by running its own lab_demo_port.gd path_to on its own board over the 18x10 play area.
const Board = preload("res://scripts/battle3d/lab_heightfield.gd")
const Port = preload("res://scripts/battle3d/lab_demo_port.gd")
# Queue 49b: the play area, the terrain file and its ford row (`ford_row`) are the board profile's. The 0dd9239 reach
# record is the default board's: there the four units reach exactly those cells. A board whose terrain file lists its
# changes (pc20) turns no cell into river, so there every recorded cell is still reached (the board only opens cells:
# its larger play area and its extra fords).
const Profile = preload("res://scripts/battle3d/battle3d_board_profile.gd")
const FIXTURE := "res://tests/data/block7_old_demo_reach_0dd9239.json"
var PLAY: Vector2i = Profile.play_cells()
var FORD_ROW := 5
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", label)

func reachable(port, u: Dictionary) -> Array:
	var cells := []
	for y in range(PLAY.y):
		for x in range(PLAY.x):
			var c := Vector2i(x, y)
			if c != u.grid_cell and not port.path_to(u.unit_id, c).is_empty(): cells.append([x, y])
	return cells

func run() -> void:
	var board = Board.new()
	var port = Port.new()
	port.board = board
	var terrain_json: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Profile.terrain_path()))
	var types: Array = terrain_json.cells
	FORD_ROW = int(terrain_json.ford_row)
	var changes: Array = terrain_json.get("changed_cells", [])
	var fords := []
	var rivers := []
	for y in range(PLAY.y):
		for x in range(PLAY.x):
			if types[y][x] == "ford" and y == FORD_ROW: fords.append(Vector2i(x, y))
			if types[y][x] == "river": rivers.append(Vector2i(x, y))
	var other_fords := []
	for y in range(PLAY.y):
		for x in range(PLAY.x):
			if types[y][x] == "ford" and y != FORD_ROW: other_fords.append([x, y])
	var listed_fords := changes.filter(func(c): return c.to == "ford").map(func(c): return [int(c.cell[0]), int(c.cell[1])])
	expect(FORD_ROW == 5 and not fords.is_empty(), "the terrain file's ford row is 5 and has ford cells (%s)" % str(fords))
	expect(other_fords.all(func(c): return c in listed_fords) and other_fords.is_empty() == Profile.is_default(), "a ford off row 5 is one the board lists as its change (none on the default board) (%s)" % str(other_fords))
	expect(changes.all(func(c): return c.to != "river"), "the board's listed changes turn no cell into river")
	expect(not rivers.is_empty() and rivers.all(func(c): return c.y != FORD_ROW), "river cells exist and none is on row 5 (%d)" % rivers.size())
	expect(fords.all(func(c): return board.terrain(c) == "ford") and rivers.all(func(c): return board.terrain(c) == "river"), "board.terrain() agrees with the JSON for ford and river cells")
	var ally = port.by_id("lab_ally_01")
	expect(ally.grid_cell == Vector2i(3, FORD_ROW), "the ally at (3,5) stands on the ford row")
	for f in fords:
		var route: Array = port.path_to(ally.unit_id, f)
		expect(not route.is_empty() and route[-1] == f, "ford %s can be entered (route %s)" % [f, route])
	# Across: the first non-river cell east of the river on row 5.
	var east := Vector2i(-1, -1)
	for x in range(fords.map(func(c): return c.x).max() + 1, PLAY.x):
		if types[FORD_ROW][x] != "river":
			east = Vector2i(x, FORD_ROW)
			break
	var crossing: Array = port.path_to(ally.unit_id, east)
	expect(east.x >= 0 and not crossing.is_empty() and crossing.any(func(c): return c in fords), "a route across the river to %s goes through the ford (%s)" % [east, crossing])
	for u in port.units:
		var entered := rivers.filter(func(c): return not port.path_to(u.unit_id, c).is_empty())
		expect(entered.is_empty(), "%s never enters a river cell (entered %s)" % [u.unit_id, entered])
		var through := []
		for y in range(PLAY.y):
			for x in range(PLAY.x):
				for c in port.path_to(u.unit_id, Vector2i(x, y)):
					if c in rivers: through.append(c)
		expect(through.is_empty(), "%s: no route crosses a river cell (%s)" % [u.unit_id, through.slice(0, 5)])
	var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	expect(old.demo_reachable.size() == 4, "the fixture has the four demo units")
	for u in port.units:
		var key := "%d,%d" % [u.grid_cell.x, u.grid_cell.y]
		var want: Array = old.demo_reachable.get(key, {}).get("reachable", [])
		var got := reachable(port, u)
		var want_set := want.map(func(p): return Vector2i(int(p[0]), int(p[1])))
		var got_set := got.map(func(p): return Vector2i(p[0], p[1]))
		expect(old.demo_reachable.has(key) and old.demo_reachable[key].unit_id == u.unit_id and not want_set.is_empty(), "fixture entry for %s at %s" % [u.unit_id, key])
		var missing := want_set.filter(func(c): return not c in got_set)
		var extra := got_set.filter(func(c): return not c in want_set)
		if Profile.is_default():
			expect(want_set == got_set, "%s at %s reaches the same %d cells as 0dd9239 (got %d; missing %s, extra %s)" % [u.unit_id, key, want_set.size(), got_set.size(), missing, extra])
		else:
			expect(missing.is_empty() and not extra.is_empty(), "%s at %s still reaches the %d cells of 0dd9239 and more on the larger board (got %d; missing %s)" % [u.unit_id, key, want_set.size(), got_set.size(), missing])
	print("[BLOCK7_FORD_DEMO] %s: %d checks, %d failures; fords %s, river cells %d" % ["PASS" if failures == 0 else "FAIL", checks, failures, fords, rivers.size()])
	quit(0 if failures == 0 else 1)
