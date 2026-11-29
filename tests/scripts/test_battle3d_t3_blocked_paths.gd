extends SceneTree
# T3 test 2: the 3D engine lab on the presentation default (C4b groves, the lab hands them to the engine), scenario shell
# (default battle, test_world = false). The G cases of the T2 split report, on the lab's engine:
#   - advance (7,2) toward (5,2): (6,2) is forest, the unit stays; retreat ally (8,1) by 2 -> (6,1) and enemy (10,7)
#     by 1 -> (11,7): forest, they stay; redeploy from (5,3), range 3: no forest candidate (18 of the 24 cells);
#   - after the lab syncs its views, each unit's view stands on its engine cell (no view in the forest);
#   - reinforcement arrival (record only, no code change): the four reinforcement marker cells are not blocked.
# Queue 49b: both groves stand on every board. The engine's blocked cells are the board profile's blocked types read
# from the profile's terrain file (12 grove cells on the default board; pc20 adds river, mountain and the castle), and
# the redeploy count is the diamond of range 3 around (5,3) less this file's blocked cells (18 of 24 on the default).
const Profile = preload("res://scripts/battle3d/battle3d_board_profile.gd")
var h

func file_blocked() -> Array:
	var cells: Array = JSON.parse_string(FileAccess.get_file_as_string(Profile.terrain_path())).cells
	var out := []
	for y in range(Profile.play_cells().y):
		for x in range(Profile.play_cells().x):
			if Profile.blocked_types().has(cells[y][x]): out.append(Vector2i(x, y))
	return out

func _initialize() -> void:
	run.call_deferred()

func unit(b: Node, id: String):
	for u in b.all_battle_unit_states:
		if u.unit_id == id: return u

func park(b: Node) -> void:
	var x := 0
	for u in b.all_battle_unit_states:
		u.set_grid_cell(Vector2i(x, 9))
		x += 1

func run() -> void:
	h = load("res://tests/scripts/support/battle3d_scenario_harness.gd").new()
	h.test_world = false # T3: the presentation default (terrain_types.json's C4b groves)
	await h.open_shell(self)
	root.size = Vector2i(1920, 1080)
	await h.press_scenario(self, "default")
	var lab = h.lab
	var b: Node = lab.engine
	for i in range(60): await process_frame
	var grid = b.get("battle_grid_controller")
	var forest: Array = grid.blocked_cells.keys()
	var want_blocked := file_blocked()
	var groves := forest.filter(func(c): return lab.board.terrain(c) == "forest" and Rect2i(4, 1, 3, 2).has_point(c) or Rect2i(11, 7, 3, 2).has_point(c))
	h.expect(forest.size() == want_blocked.size() and want_blocked.all(func(c): return forest.has(c)) and groves.size() == 12 and (forest.size() == 12) == Profile.is_default(),
		"the lab handed the engine the board's blocked cells, the 12 grove cells among them (%d, groves %d)" % [forest.size(), groves.size()])
	# Reinforcement arrival, recorded before any unit is moved: the marker cells.
	var arrivals := []
	for u in b.all_battle_unit_states:
		if not u.unit_id.contains("reinforce"): continue
		var m = b.call("_get_unit_marker_for_unit", u)
		var c: Vector2i = b.call("_get_cell_from_world", m.position)
		arrivals.append([u.unit_id, c])
		h.expect(not grid.is_blocked(c), "arrival (record only): %s lands on %s, not blocked" % [u.unit_id, c])
	h.expect(arrivals.size() == 4, "four reinforcement marker cells (%d)" % arrivals.size())
	var yi = unit(b, "yi_sunsin")
	var guan = unit(b, "guan_yu")
	park(b)
	yi.set_grid_cell(Vector2i(7, 2)); guan.set_grid_cell(Vector2i(5, 2))
	b.call("_apply_resolver_advance_toward_target", yi, guan)
	h.expect(yi.grid_cell == Vector2i(7, 2), "advance (7,2) toward (5,2): Yi stays off the forest (at %s)" % yi.grid_cell)
	park(b)
	yi.set_grid_cell(Vector2i(8, 1))
	b.call("_apply_resolver_retreat_move", yi, 2)
	h.expect(yi.grid_cell == Vector2i(8, 1), "ally retreat (8,1) by 2: Yi stays off (6,1) (at %s)" % yi.grid_cell)
	park(b)
	guan.set_grid_cell(Vector2i(10, 7))
	b.call("_apply_resolver_retreat_move", guan, 1)
	h.expect(guan.grid_cell == Vector2i(10, 7), "enemy retreat (10,7) by 1: Guan Yu stays off (11,7) (at %s)" % guan.grid_cell)
	park(b)
	yi.set_grid_cell(Vector2i(5, 3))
	var cand: Array = b.call("_get_post_skill_reposition_valid_cells", yi, 3)
	var diamond := []
	for dy in range(-3, 4):
		for dx in range(-3, 4):
			var c := Vector2i(5 + dx, 3 + dy)
			if absi(dx) + absi(dy) in [1, 2, 3] and grid.is_in_bounds(c) and not want_blocked.has(c): diamond.append(c)
	h.expect(cand.size() == diamond.size() and diamond.all(func(c): return cand.has(c)) and (cand.size() == 18) == Profile.is_default() and cand.all(func(c): return not grid.is_blocked(c)),
		"redeploy from (5,3) range 3: the diamond less the blocked cells (18 on the default board), none blocked (%d of %d, %s)" % [cand.size(), diamond.size(), str(cand.filter(func(c): return grid.is_blocked(c)))])
	# The lab's views follow the engine cells: none in the forest.
	park(b)
	yi.set_grid_cell(Vector2i(7, 2)); guan.set_grid_cell(Vector2i(10, 7))
	b.call("_apply_resolver_retreat_move", guan, 1)
	lab._sync_views()
	for i in range(10): await process_frame
	for u in [yi, guan]:
		var at: Vector2i = lab.board.cell_at(lab.views[u.unit_id].position)
		h.expect(at == u.grid_cell and not forest.has(at), "%s's view stands on its engine cell %s (view %s), not forest" % [u.unit_id, u.grid_cell, at])
	await h.close_shell(self)
	print("[T3_3D_BLOCKED_PATHS] checks=", h.checks, " failures=", h.failures, " forest ", forest.size(), " redeploy ", cand.size(), " arrivals ", arrivals)
	var code := 0 if h.failures.is_empty() else 1
	h = null
	await process_frame
	quit(code)
