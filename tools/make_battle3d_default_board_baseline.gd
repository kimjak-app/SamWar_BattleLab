extends SceneTree

## Queue 49: records the default 18x10 battle as main had it before the board profile. Run ONCE on main 6206562 with
## tests/scripts/support/battle3d_default_board_capture.gd copied in:
##   godot --headless --path <6206562 checkout> --script res://tools/make_battle3d_default_board_baseline.gd -- <out file>
## The scenario shell's default battle on a 1280x800 root (as the battle3d test harnesses use), 60 frames after the
## battle is ready, then battle3d_default_board_capture.capture(lab).

const Capture := preload("res://tests/scripts/support/battle3d_default_board_capture.gd")
const SHELL_SCENE := "res://scenes/battle3d/Battle3D_ScenarioShell.tscn"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if not args.is_empty() else ProjectSettings.globalize_path("user://battle3d_default_board_baseline.json")
	root.size = Vector2i(1280, 800)
	var shell: Node = (load(SHELL_SCENE) as PackedScene).instantiate()
	root.add_child(shell)
	await process_frame
	shell.call("start_scenario", "default")
	var lab: Node = shell.get("lab")
	while not bool(lab.get("ready_for_input")):
		await process_frame
	for i in 60:
		await process_frame
	var baseline := Capture.capture(lab)
	var commit: Array = []
	OS.execute("git", ["-C", ProjectSettings.globalize_path("res://"), "rev-parse", "HEAD"], commit, true)
	baseline["base_commit"] = str(commit[0]).strip_edges() if not commit.is_empty() else "unknown"
	var file := FileAccess.open(out, FileAccess.WRITE)
	file.store_string(JSON.stringify(baseline, "  ", true))
	file.close()
	print("[PC20_BOARD] default-board baseline (%s) -> %s" % [baseline.base_commit, out])
	quit(0)
