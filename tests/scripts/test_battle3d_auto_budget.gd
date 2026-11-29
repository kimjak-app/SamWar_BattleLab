extends SceneTree
# Queue 49b (approval Drive 171): the auto battle's safety limit grows with the board.
#   1. the limit the engine gives (_get_auto_battle_max_steps) on each board, compared with the rule written here:
#      clamp(max(MIN x r, alive deployed units x 16), MIN x r, MAX x r), MIN 80, MAX 200, r = max(1, grid cells / 180).
#      On the 18x10 board r = 1: 80 and 200, as before. On pc20 (400 cells): 177 and 444.
#   2. measured on pc20, on the board's own terrain, engine alone: the win practice and the default deployment played
#      by full auto (one press) to the engine's result, per seed. The steps one auto run used are read from the
#      engine's own counter; the auto is never stopped by the limit, and the limit is at least 1.5 x the steps used.
# Run per seed (the seed files); this file runs all three.
const Profile = preload("res://scripts/battle3d/battle3d_board_profile.gd")
const World = preload("res://tests/scripts/support/battle3d_test_world.gd")
const MIN_STEPS := 80
const MAX_STEPS := 200
const PER_UNIT := 16
const MARGIN := 1.5
var h

func _initialize() -> void:
	run.call_deferred()

func seeds() -> Array:
	return [1, 2, 3]

func rule(battle: Node) -> Array:
	var grid = battle.get("battle_grid_controller")
	var r := maxf(1.0, float(grid.grid_width * grid.grid_height) / 180.0)
	var low := int(MIN_STEPS * r)
	var high := int(MAX_STEPS * r)
	var alive: int = battle.call("_get_all_alive_unit_states_from_adapter").size()
	return [clampi(maxi(low, alive * PER_UNIT), low, high), low, high, alive]

func open(setup: Dictionary) -> Node:
	if Engine.has_meta(h.SETUP_KEY): Engine.remove_meta(h.SETUP_KEY)
	if not setup.is_empty(): Engine.set_meta(h.SETUP_KEY, setup)
	return await h.open_bare(self)

func check_limit(board: String, low: int, high: int) -> void:
	Profile.override = board
	var host = await open({})
	var battle: Node = host.battle
	var want := rule(battle)
	var got: int = battle.call("_get_auto_battle_max_steps")
	h.expect(got == want[0] and want[1] == low and want[2] == high and got >= low and got <= high,
		"1. %s: the limit is %d (rule %d, minimum %d, maximum %d, %d units alive)" % [board, got, want[0], want[1], want[2], want[3]])
	await h.close_bare(self, host)

func play(label: String, setup: Dictionary, seed_value: int) -> void:
	var host = await open(setup)
	var battle: Node = host.battle
	var limit: int = battle.call("_get_auto_battle_max_steps")
	Engine.time_scale = 4.0
	seed(seed_value)
	battle.call("_toggle_full_auto_battle")
	var used := 0
	var stopped_early := false
	for i in range(120000):
		await process_frame
		used = maxi(used, int(battle.get("auto_battle_step_count")))
		limit = maxi(limit, int(battle.call("_get_auto_battle_max_steps")))
		if battle.call("_get_battle_result_state") != "": break
		if not battle.get("is_full_auto_battle_enabled"):
			stopped_early = true
			break
	Engine.time_scale = 1.0
	var result: String = battle.call("_get_battle_result_state")
	print("[AUTO_BUDGET] pc20 | %s | seed %d | result %s | round %d | steps used %d | limit %d | limit / used %.2f" % [label, seed_value, result, int(battle.get("battle_round")), used, limit, float(limit) / float(maxi(used, 1))])
	h.expect(result != "" and not stopped_early, "2. pc20 %s seed %d: one auto press plays to the engine's result (%s, round %d, auto stopped early %s)" % [label, seed_value, result, int(battle.get("battle_round")), str(stopped_early)])
	h.expect(float(limit) >= MARGIN * float(used), "2. pc20 %s seed %d: the limit %d is at least 1.5 x the %d steps used" % [label, seed_value, limit, used])
	await h.close_bare(self, host)

func run() -> void:
	h = load("res://tests/scripts/support/battle3d_scenario_harness.gd").new()
	World.real_board = true
	var asked := Profile.override
	await check_limit(Profile.DEFAULT, 80, 200)
	await check_limit(Profile.PC20, 177, 444)
	Profile.override = Profile.PC20
	for seed_value in seeds():
		await play("win practice", h.ShellScript.scenario_setup("win_practice"), seed_value)
		await play("default deployment", {}, seed_value)
	Profile.override = asked
	if Engine.has_meta(h.SETUP_KEY): Engine.remove_meta(h.SETUP_KEY)
	print("[AUTO_BUDGET] checks=", h.checks, " failures=", h.failures)
	var code := 0 if h.failures.is_empty() else 1
	h = null
	await process_frame
	quit(code)
