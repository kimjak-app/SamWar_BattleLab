extends SceneTree
# T2: two 6-cell forest groves and 32 pines. For each grove combination of the report (C4b, the default, =
# terrain_types.json read as it is; C1 and C4 written over it by tests/scripts/support/battle3d_t2_groves.gd) on a board
# built with the default settings, the grove being the board's own play-area forest cells:
#   - the cells the lab would hand the engine (the play area's forest cells, as the lab reads them) = the combination's
#     12 cells, and an engine grid given them blocks 12;
#   - 32 trees (16 a grove, 2-3 a cell), triangles <= 16,000 in all (counted from the mesh's own arrays);
#   - every tree stands on a grove cell of the play area (none off the board or on river/ford); its crown (the radius of
#     the mesh's own vertices around its axis x the tree's scale) reaches at most 0.5 m into any non-grove cell; trees of
#     one cell are >= 1.2 m apart; a second build gives the same trees;
#   - every start and reinforcement arrival cell of the default battle (read from the engine) is >= 2 cells from the
#     grove (not on it, not beside it); no grove cell is a cell the scenario harnesses fix for far units ((0..3,9),
#     (14..17,0));
#   - the default (C4b): no grove cell on the play area's edge (row 0 or 9, column 0 or 17);
#   - T2 split, every combination: no grove cell was river or ford (the 0dd9239 play-area types, tests/data); with the
#     grove blocked, a 4-way search from the first ally's start reaches every other play cell (no cell cut off); and the
#     engine's own move search (BattleMovementQueryService.find_move_path, the grove handed through set_blocked_cells)
#     finds the two main engagement routes (이순신's start -> 관우's, 관우's -> 이순신's) with exactly the search's step count,
#     on no grove cell.
# Queue 49b: the same test on another board (pc20). C4b / C4 / C1, the 12 cells, 32 trees as two groves of 16 and the
# edge rule are the 18x10 board's design and stay as they were on the default board. On another board there is one
# case, OWN: the board as its terrain file gives it, and what was a number here is read:
#   - the grove = the forest cells of the profile's terrain file over the profile's play area; the cells handed to the
#     engine grid (and blocked in the reach and route checks) = that file's cells of the profile's blocked types;
#   - the tree count = the builder's own forest_tree_count, shared evenly: the groves (4-neighbour groups, found here)
#     differ by at most one tree, and so do the cells of one grove (on the default board that is 16 a grove, 2-3 a cell);
#   - the unit count = the file's start_cells, and every unit stands on one of them;
#   - the edge rule: that board's forest may touch its edge (scenery forest of the default board is in its play area),
#     so the check there is that the default groves (C4b) are still forest, off the edge, and that the file's
#     changed_cells list changes no forest cell;
#   - "was river or ford": the 0dd9239 types inside their 18x10 area, the default board's terrain file outside it.
# Every tree on a forest cell of the play area, the crown overhang, the spacing, the triangle budget, the second build,
# the distance from the start cells, the harnesses' fixed cells, the reach and the engine routes run on both boards.
const Profile = preload("res://scripts/battle3d/battle3d_board_profile.gd")
const OWN := "own" # not the default board: the board's own terrain file, no combination written over it
const Board = preload("res://scripts/battle3d/lab_heightfield.gd")
const Builder = preload("res://scripts/battle3d/terrain_board_builder.gd")
const Host := preload("res://scripts/battle3d/battle3d_engine_host.gd")
const Groves = preload("res://tests/scripts/support/battle3d_t2_groves.gd")
const FIXED := [Rect2i(0, 9, 4, 1), Rect2i(14, 0, 4, 1)] # (0..3,9) and (14..17,0)
const OLD_TYPES := "res://tests/data/block7_old_play_area_0dd9239.json"
const TREES := 32
const TREES_MAX := 16000
const OVERHANG := 0.5
const SPACING := 1.2
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", label)

func triangles(mesh: Mesh) -> int:
	var total := 0
	for s in range(mesh.get_surface_count()):
		var arrays := mesh.surface_get_arrays(s)
		var indices = arrays[Mesh.ARRAY_INDEX]
		total += (indices.size() if indices != null and indices.size() > 0 else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return total

func crown(mesh: Mesh) -> float:
	var r := 0.0
	for s in range(mesh.get_surface_count()):
		for v in (mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
			r = maxf(r, Vector2(v.x, v.z).length())
	return r

func build(combo: String) -> Dictionary:
	var board = Board.new()
	if combo != Groves.DEFAULT and combo != OWN: Groves.apply(board, combo) # the default is the file itself
	var field = Builder.new()
	field.play_cells = board.PLAY_SIZE
	field.setup_from_board(board)
	root.add_child(field)
	await process_frame
	var mm: MultiMesh = field.forest_multimesh.multimesh
	var out := {"board":board, "transforms":field.forest_tree_transforms.duplicate(), "count":mm.instance_count, "mesh":mm.mesh, "tree_count":field.forest_tree_count}
	field.queue_free()
	await process_frame
	return out

func lab_forest(board) -> Array:
	# As the lab reads them (battle3d_engine_play.gd forest_cells): play-area cells whose terrain is forest.
	var out := []
	for y in range(board.PLAY_SIZE.y):
		for x in range(board.PLAY_SIZE.x):
			if board.terrain(Vector2i(x, y)) == "forest": out.append(Vector2i(x, y))
	return out

func lab_blocked(board) -> Array:
	# As the lab hands them (battle3d_engine_play.gd blocked_cells): play-area cells of the profile's blocked types.
	# The default board blocks the forest only: the same cells as lab_forest().
	var out := []
	for y in range(board.PLAY_SIZE.y):
		for x in range(board.PLAY_SIZE.x):
			if Profile.blocked_types().has(board.terrain(Vector2i(x, y))): out.append(Vector2i(x, y))
	return out

func file_cells(file: Dictionary, types: Array) -> Array:
	# Read from the terrain file itself, not through the board: the profile's play-area cells of these types.
	var out := []
	for y in range(Profile.play_cells().y):
		for x in range(Profile.play_cells().x):
			if types.has(String(file.cells[y][x])): out.append(Vector2i(x, y))
	return out

func groves_of(cells: Array) -> Array:
	# The test's own grouping: 4-neighbour groups of cells.
	var left := {}
	for c in cells: left[c] = true
	var out := []
	for start in cells:
		if not left.has(start): continue
		var grove := []
		var todo := [start]
		left.erase(start)
		while not todo.is_empty():
			var c: Vector2i = todo.pop_back()
			grove.append(c)
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if left.has(c + d):
					left.erase(c + d)
					todo.append(c + d)
		out.append(grove)
	return out

func unit_cells() -> Array:
	var host := Host.new()
	root.add_child(host)
	await host.initialized
	await process_frame
	var out := []
	for u in host.battle.all_battle_unit_states: out.append([u.unit_id, u.grid_cell])
	var iso = host.battle.get("_iso_grid_controller")
	host.free()
	if is_instance_valid(iso) and iso.get_parent() == null: iso.free()
	await process_frame
	return out

func steps(from: Vector2i, blocked: Dictionary, size: Vector2i) -> Dictionary:
	# The test's own 4-way search: cell -> fewest steps from `from`, never entering a blocked cell.
	var dist := {from: 0}
	var queue := [from]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if n.x < 0 or n.y < 0 or n.x >= size.x or n.y >= size.y or blocked.has(n) or dist.has(n): continue
			dist[n] = dist[c] + 1
			queue.append(n)
	return dist

func engine_route(from: Vector2i, to: Vector2i, grove: Array, size: Vector2i) -> Array:
	var grid := BattleGridController.new()
	grid.grid_width = size.x
	grid.grid_height = size.y
	grid.set_blocked_cells(grove)
	var mover := BattleUnitState.new()
	mover.grid_cell = from
	mover.move_range = 99
	mover.current_hp = 100
	mover.max_hp = 100
	mover.current_troops = 100
	mover.max_troops = 100
	var alone: Array[BattleUnitState] = [mover]
	var path: Array = BattleMovementQueryService.new().find_move_path(from, to, mover, 99, grid, alone, false)
	grid.free()
	return path

func run() -> void:
	var units := await unit_cells()
	var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OLD_TYPES))
	var old_types: Array = old.types
	var old_area := Rect2i(0, 0, int(old.play_size[0]), int(old.play_size[1]))
	var is_default := Profile.is_default()
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Profile.terrain_path()))
	var default_cells: Array = JSON.parse_string(FileAccess.get_file_as_string(Profile.PROFILES[Profile.DEFAULT].terrain_path)).cells
	var changed := {} # the board's own record of the cells it changed from the default terrain file: cell -> [from, to]
	for change in file.get("changed_cells", []): changed[Vector2i(int(change.cell[0]), int(change.cell[1]))] = [String(change.from), String(change.to)]
	var starts := [] # the file's start cells (a board that lists them)
	for side in ["ally", "enemy"]:
		for c in file.get("start_cells", {}).get(side, []): starts.append(Vector2i(int(c[0]), int(c[1])))
	var summary := {}
	for combo in (Groves.COMBOS.keys() if is_default else [OWN]):
		var b: Dictionary = await build(combo)
		var board = b.board
		var handed := lab_forest(board)
		var grove: Array = handed
		var in_grove := {}
		for c in grove: in_grove[c] = true
		var grid := BattleGridController.new()
		grid.grid_width = board.PLAY_SIZE.x
		grid.grid_height = board.PLAY_SIZE.y
		# The default board: the combination's 12 cells, which are all it blocks. Another board: read from its file.
		var want_grove: Array = Groves.cells(combo) if is_default else file_cells(file, ["forest"])
		var want_blocked: Array = want_grove if is_default else file_cells(file, Profile.blocked_types())
		var blocked := lab_blocked(board)
		var in_blocked := {}
		for c in blocked: in_blocked[c] = true
		grid.set_blocked_cells(blocked)
		var grove_ok: bool = handed.size() == want_grove.size() and (handed.size() == 12 or not is_default) and want_grove.all(func(c): return handed.has(c))
		var blocked_ok: bool = blocked.size() == want_blocked.size() and want_blocked.all(func(c): return in_blocked.has(c)) and grid.blocked_cells.size() == want_blocked.size()
		expect(grove_ok and blocked_ok, "%s: the lab hands the engine the %d grove cells (handed %s, blocked %d of %d)" % [combo, want_grove.size(), str(handed), grid.blocked_cells.size(), want_blocked.size()])
		grid.free()
		var mesh: Mesh = b.mesh
		var per_tree := triangles(mesh)
		var radius := crown(mesh)
		var ts: Array = b.transforms
		var want_trees: int = TREES if is_default else int(b.tree_count) # another board: the builder's own count
		expect(b.count == want_trees and ts.size() == want_trees and per_tree * b.count <= TREES_MAX, "%s: %d trees (MultiMesh %d) x %d triangles = %d <= %d" % [combo, ts.size(), b.count, per_tree, per_tree * b.count, TREES_MAX])
		var by_cell := {}
		var off := []
		var over := []
		var worst := 0.0
		for t in ts:
			var p := Vector2(t.origin.x, t.origin.z)
			var cell := Vector2i(floori(p.x / board.CELL), floori(p.y / board.CELL))
			var kind: String = board.terrain(cell)
			if not board.valid(cell) or not in_grove.has(cell) or kind == "river" or kind == "ford": off.append([cell, kind])
			by_cell[cell] = by_cell.get(cell, []) + [p]
			var r: float = radius * t.basis.get_scale().x
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					var n := cell + Vector2i(dx, dy)
					if in_grove.has(n): continue
					var lo: Vector2 = Vector2(n) * board.CELL
					var d: float = p.distance_to(p.clamp(lo, lo + Vector2(board.CELL, board.CELL)))
					worst = maxf(worst, r - d)
					if r - d > OVERHANG + 0.0001: over.append([cell, n, snappedf(r - d, 0.001)])
		expect(off.is_empty(), "%s: every tree on a grove cell of the play area, none off the board or on river/ford (%s)" % [combo, str(off)])
		expect(over.is_empty(), "%s: no crown (radius %.3f m x scale) reaches more than %.1f m into a non-grove cell (worst %.3f m; %s)" % [combo, radius, OVERHANG, worst, str(over.slice(0, 4))])
		var counts := []
		var close := []
		for c in grove:
			var ps: Array = by_cell.get(c, [])
			counts.append(ps.size())
			for i in range(ps.size()):
				for j in range(i + 1, ps.size()):
					if ps[i].distance_to(ps[j]) < SPACING: close.append([c, snappedf(ps[i].distance_to(ps[j]), 0.001)])
		var left := 0
		for c in grove:
			if c.x <= 8: left += by_cell.get(c, []).size()
		if is_default:
			expect(counts.all(func(n): return n >= 2 and n <= 3) and left == 16, "%s: 2-3 trees a cell %s, 16 a grove (left %d)" % [combo, str(counts), left])
		else:
			# The same rule with nothing written: the trees are shared evenly between the groves and, in a grove,
			# between its cells (neither differs by more than one), and every tree is counted in a grove.
			var per_grove := []
			var uneven := []
			for g in groves_of(grove):
				var in_cells: Array = g.map(func(c): return by_cell.get(c, []).size())
				per_grove.append(in_cells.reduce(func(a, n): return a + n, 0))
				if in_cells.max() - in_cells.min() > 1: uneven.append([g[0], in_cells])
			var planted: int = per_grove.reduce(func(a, n): return a + n, 0)
			expect(not per_grove.is_empty() and planted == want_trees and per_grove.max() - per_grove.min() <= 1 and uneven.is_empty(), "%s: %d trees shared evenly between %d groves %s and between a grove's cells %s (uneven %s)" % [combo, want_trees, per_grove.size(), str(per_grove), str(counts), str(uneven)])
		expect(close.is_empty(), "%s: trees of one cell >= %.1f m apart (%s)" % [combo, SPACING, str(close)])
		var again: Dictionary = await build(combo)
		expect(again.transforms == ts, "%s: a second build gives the same %d trees" % [combo, ts.size()])
		var near := []
		for u in units:
			for c in grove:
				if absi(u[1].x - c.x) + absi(u[1].y - c.y) < 2: near.append([u[0], u[1], c])
		# The default board: 10 units. Another board: as many as its file lists start cells, each unit on one of them.
		var units_ok: bool = units.size() == 10 if is_default else (not starts.is_empty() and units.size() == starts.size() and units.all(func(u): return starts.has(u[1])))
		expect(units_ok and near.is_empty(), "%s: the %d start/arrival cells are >= 2 cells from the grove (%s)" % [combo, units.size(), str(near)])
		var fixed := grove.filter(func(c): return FIXED.any(func(r): return r.has_point(c)))
		expect(fixed.is_empty(), "%s: no grove cell on the harnesses' fixed far-unit cells (0..3,9)/(14..17,0) (%s)" % [combo, str(fixed)])
		if combo == Groves.DEFAULT:
			var edge := grove.filter(func(c): return c.x == 0 or c.y == 0 or c.x == board.PLAY_SIZE.x - 1 or c.y == board.PLAY_SIZE.y - 1)
			expect(edge.is_empty(), "%s (default): no grove cell on the play area's edge (%s)" % [combo, str(edge)])
		elif combo == OWN:
			# Queue 49b: the edge rule is the default groves' (C4b). This board's own forest may stand on its edge; what
			# is checked is that the default groves are forest here too, off this play area's edge, and that the file
			# lists no change of a forest cell.
			var default_grove: Array = Groves.cells(Groves.DEFAULT)
			var edge := default_grove.filter(func(c): return c.x == 0 or c.y == 0 or c.x == board.PLAY_SIZE.x - 1 or c.y == board.PLAY_SIZE.y - 1)
			var forest_changes := changed.keys().filter(func(c): return changed[c].has("forest"))
			var still_forest: bool = default_grove.all(func(c): return in_grove.has(c))
			expect(still_forest and edge.is_empty() and forest_changes.is_empty(), "%s: the default groves are forest here, none on the play area's edge (%s), no listed change of a forest cell (%s)" % [combo, str(edge), str(forest_changes)])
		# Inside the 0dd9239 area its types; outside it (another board's wider play area) the default board's terrain file.
		var wet := grove.filter(func(c): return [String(old_types[c.y][c.x] if old_area.has_point(c) else default_cells[c.y][c.x]), changed.get(c, [""])[0]].any(func(kind): return kind in ["river", "ford"]))
		expect(wet.is_empty(), "%s: no grove cell was river or ford (%s)" % [combo, str(wet)])
		var size: Vector2i = board.PLAY_SIZE
		var cell_of := {}
		for u in units: cell_of[u[0]] = u[1]
		var yi: Vector2i = cell_of.get("yi_sunsin", Vector2i(-1, -1))
		var guan: Vector2i = cell_of.get("guan_yu", Vector2i(-1, -1))
		# Queue 49b: blocked = the grove on the default board; another board blocks its other blocked types as well.
		var from_yi := steps(yi, in_blocked, size)
		expect(from_yi.size() == size.x * size.y - blocked.size(), "%s: from 이순신 %s the search reaches all %d other play cells (reached %d)" % [combo, yi, size.x * size.y - blocked.size(), from_yi.size()])
		var routes := []
		for pair in [[yi, guan], [guan, yi]]:
			var path := engine_route(pair[0], pair[1], blocked, size)
			var want: int = steps(pair[0], in_blocked, size).get(pair[1], -1)
			routes.append([pair[0], pair[1], path.size() - 1, want])
			expect(want > 0 and path.size() - 1 == want and path.front() == pair[0] and path.back() == pair[1] and not path.any(func(c): return in_blocked.has(c)),
				"%s: the engine's move search %s -> %s takes %d steps = the search's %d, on no grove cell" % [combo, pair[0], pair[1], path.size() - 1, want])
		summary[combo] = {"routes":routes, "trees":ts.size(), "tris":per_tree * b.count, "worst_overhang":snappedf(worst, 0.001), "per_cell":counts}
	print("[T2_FOREST_GROVES] %s: %d checks, %d failures; %s" % ["PASS" if failures == 0 else "FAIL", checks, failures, summary])
	quit(0 if failures == 0 else 1)
