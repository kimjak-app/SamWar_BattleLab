extends SceneTree

# Queue 44: the battle3d engine capture tool (tools/battle3d_capture.gd) and the in-board painted ground uniforms.
# Only what runs without a window:
#  1. the shader's new uniforms default to off (use_board_paint_tex = false, board_paint_world_size = 60); a builder
#     without a paint texture writes use_board_paint_tex = false and leaves every existing default as before
#     (border on, outer ground 220, outer ground on); a builder given a paint texture and the switch passes both
#  2. argument parsing: camera B = 록비서's numbers exactly (yaw 0.32, distance 43, height 28, focus (27, 0, 5.5),
#     size 42, pitch ~33°); --border off -> show_border_line false; the other options and bad values
#  3. a headless run of the tool prints the "화면이 있는 실행 필요" notice and exits with code 2
# Queue 44b (guide + billboard props):
#  4. defaults are queue 44's: --guide off, no props.json = no node added (the builder's node count unchanged)
#  5. --guide: parsed as a flag, the four output names, the .json keys; a headless --guide run exits with code 2
#  6. coordinates: the board corners and both bridge ends, mapped to guide pixels, equal the shader UV formulas
#     (board: xz / 60; outer: (xz - play_center) / outer_size + 0.5) within 1 px; the bridge ends match the built bridge
#  7. props.json: 5 good entries -> 5 props whose VISIBLE foot sits on the terrain (0.05 m) - transparent rows under the
#     foot skipped, or "base_px" given by hand (채비서 108) - Y-fixed billboards with alpha cut;
#     a missing image and an entry outside the outer ground are skipped with one warning each
# Queue 44c (border on both materials + the real battle scene as an experiment):
#  8. --border off / on written AFTER the terrain is built reaches the ground AND the water material, and the .json's
#     "applied" (border_ground, border_water) is what the two materials hold; no option = border on, as in queue 44
#  9. the new options (--focus, --view-size, --tag, --scene, --hud, --play) parse, default to off and name the output
# 10. the experiment is off unless the tool asks: on a real battle scene (Battle3D_EnginePlayLab) a run without picture
#     options leaves the node count and every shader value of both materials as they were; --border off then reaches
#     both of its materials; no game script loads the capture files
# Queue 49: 11. --board default18x10|pc20 and --camera C (the whole pc20 board); queue 49b: both are the defaults

const Board = preload("res://scripts/battle3d/lab_heightfield.gd")
const Builder = preload("res://scripts/battle3d/terrain_board_builder.gd")
const Profile = preload("res://scripts/battle3d/battle3d_board_profile.gd")
const Capture = preload("res://tools/battle3d_capture.gd")
const SHADER_PATH := "res://scripts/battle3d/eastwar_terrain_20x20.gdshader"
const Layers = preload("res://tools/battle3d_capture_layers.gd")
const PROPS_DIR := "user://battle3d_capture_props_test"
const LAB_SCENE := "res://scenes/battle3d/Battle3D_EnginePlayLab.tscn"
const GAME_SCRIPTS := ["res://scripts/battle3d/lab_presentation.gd", "res://scripts/battle3d/battle3d_engine_play.gd",
	"res://scripts/battle3d/battle3d_scenario_shell.gd", "res://scripts/battle3d/terrain_board_builder.gd", "res://scripts/battle3d/terrain_preview.gd"]

var _checks := 0
var _failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_check_shader_defaults()
	_check_builder()
	_check_args()
	_check_headless_exit()
	_check_guide_and_props()
	_check_border_both_materials()
	_check_44c_options()
	_check_board_and_camera_c()
	await _check_battle_scene_untouched()
	_finish()


## 1. the uniforms as declared in the shader source (the defaults the material uses when nothing is set)
func _check_shader_defaults() -> void:
	var code := FileAccess.get_file_as_string(SHADER_PATH)
	_expect(code.contains("uniform bool use_board_paint_tex = false;"), "1. shader: use_board_paint_tex defaults to false")
	_expect(code.contains("uniform sampler2D board_paint_tex : source_color, filter_linear_mipmap, repeat_disable;"), "1. shader: board_paint_tex is colour, linear + mipmap, no repeat")
	_expect(code.contains("uniform float board_paint_world_size = 60.0;"), "1. shader: board_paint_world_size defaults to 60")
	_expect(code.contains("uniform float outer_ground_world_size = 220.0;") and code.contains("uniform bool show_border_line = true;"), "1. shader: outer ground 220 and border line on stay the defaults")
	_expect(code.contains("if (use_board_paint_tex) {"), "1. shader: the painted ground only runs behind the switch")
	var shader := load(SHADER_PATH) as Shader
	var names := []
	if shader != null:
		for uniform in shader.get_shader_uniform_list():
			names.append(str(uniform.get("name", "")))
	_expect(names.has("use_board_paint_tex") and names.has("board_paint_tex") and names.has("board_paint_world_size"), "1. shader compiles with the three new uniforms (%d uniforms)" % names.size())


func _check_builder() -> void:
	var plain = Builder.new()
	_expect(not bool(plain.use_board_paint_texture) and plain.board_paint_texture == null and is_equal_approx(float(plain.board_paint_world_size), 60.0), "1. builder: paint off, no texture, 60 m by default")
	plain.setup_from_board(Board.new())
	var material: ShaderMaterial = plain.shader_material
	_expect(material != null and material.get_shader_parameter("use_board_paint_tex") == false and material.get_shader_parameter("board_paint_tex") == null,
		"1. builder without a paint texture: use_board_paint_tex false, no board_paint_tex (%s)" % str(material.get_shader_parameter("use_board_paint_tex") if material != null else "no material"))
	_expect(material != null and material.get_shader_parameter("show_border_line") == true and is_equal_approx(float(material.get_shader_parameter("outer_ground_world_size")), 220.0)
		and material.get_shader_parameter("use_outer_ground_tex") == true, "1. builder: border on, outer ground 220 and on, as before")
	plain.free()
	# switch on but no texture: stays off (nothing to sample)
	var no_tex = Builder.new()
	no_tex.use_board_paint_texture = true
	no_tex.setup_from_board(Board.new())
	_expect(no_tex.shader_material.get_shader_parameter("use_board_paint_tex") == false, "1. builder: switch on without a texture stays off")
	no_tex.free()
	var painted = Builder.new()
	var image := Image.create(8, 8, false, Image.FORMAT_RGB8)
	image.fill(Color(0.5, 0.25, 0.1))
	var texture := ImageTexture.create_from_image(image)
	painted.use_board_paint_texture = true
	painted.board_paint_texture = texture
	painted.board_paint_world_size = 54.0
	painted.setup_from_board(Board.new())
	_expect(painted.shader_material.get_shader_parameter("use_board_paint_tex") == true and painted.shader_material.get_shader_parameter("board_paint_tex") == texture
		and is_equal_approx(float(painted.shader_material.get_shader_parameter("board_paint_world_size")), 54.0), "1. builder: switch + texture + size are passed to the shader")
	painted.free()


## 2. arguments and the camera numbers
func _check_args() -> void:
	var defaults: Dictionary = Capture.parse_args(PackedStringArray())
	_expect(not defaults.has("error") and defaults.camera == "C" and defaults.size == Vector2i(1920, 1080) and defaults.border == true and defaults.units == true
		and defaults.trees == true and str(defaults.paint).is_empty() and is_equal_approx(float(defaults.outer_size), 220.0), "2. no arguments: camera C (queue 49b), 1920x1080, border on, units / trees on, no paint, outer 220")
	var b: Dictionary = Capture.CAMERAS["B"]
	_expect(is_equal_approx(float(b.yaw), 0.32) and is_equal_approx(float(b.distance), 43.0) and is_equal_approx(float(b.height), 28.0) and b.focus == Vector3(27.0, 0.0, 5.5) and is_equal_approx(float(b.size), 42.0),
		"2. camera B = yaw 0.32, distance 43, height 28, focus (27, 0, 5.5), size 42")
	var pose: Dictionary = Capture.camera_pose("B")
	var want := Vector3(27.0 + sin(0.32) * 43.0, 28.0, 5.5 + cos(0.32) * 43.0)
	_expect((pose.position as Vector3).is_equal_approx(want) and absf(float(pose.pitch_degrees) - 33.07) < 0.05 and is_equal_approx(float(pose.size), 42.0),
		"2. camera B pose %s, pitch %.2f°" % [str(pose.position), float(pose.pitch_degrees)])
	var a: Dictionary = Capture.camera_pose("A")
	_expect((a.position as Vector3).is_equal_approx(Vector3(30.0 + sin(0.32) * 43.0, 40.0, 30.0 + cos(0.32) * 43.0)) and is_equal_approx(float(a.size), 60.0), "2. camera A = the preview's start view")
	var off: Dictionary = Capture.parse_args(PackedStringArray(["--camera", "B", "--size", "1920x1080", "--border", "off", "--paint", "C:/art", "--out", "C:/out"]))
	_expect(not off.has("error") and off.border == false and Capture.shader_overrides(off).show_border_line == false and off.paint == "C:/art" and off.out == "C:/out",
		"2. --border off -> show_border_line false; --paint / --out kept")
	var more: Dictionary = Capture.parse_args(PackedStringArray(["--camera", "a", "--size", "1280x720", "--units", "off", "--trees", "off", "--outer-size", "180"]))
	_expect(not more.has("error") and more.camera == "A" and more.size == Vector2i(1280, 720) and more.units == false and more.trees == false and is_equal_approx(float(more.outer_size), 180.0)
		and is_equal_approx(float(Capture.shader_overrides(more).outer_ground_world_size), 180.0), "2. camera A, 1280x720, units / trees off, outer 180")
	_expect(Capture.output_stem(off) == "battle3d_camB_1920x1080_border_off_paint" and Capture.output_stem(more) == "battle3d_camA_1280x720_border_on_outer180_nounits_notrees",
		"2. output names (%s, %s)" % [Capture.output_stem(off), Capture.output_stem(more)])
	for bad in [["--camera", "D"], ["--board", "pc18"], ["--size", "big"], ["--border", "maybe"], ["--outer-size", "-5"], ["--wat", "1"]]:
		_expect(Capture.parse_args(PackedStringArray(bad)).has("error"), "2. bad argument rejected: %s" % " ".join(bad))


## 3. the tool run headless: notice + exit code 2
func _check_headless_exit() -> void:
	var output: Array = []
	var code := OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://tools/battle3d_capture.gd", "--", "--camera", "B"], output, true)
	var text := "\n".join(output)
	_expect(code == Capture.EXIT_NEEDS_WINDOW, "3. headless run exits with code 2 (got %d)" % code)
	# the Korean part can come back in the console code page on Windows; the English tail is ASCII everywhere
	_expect(text.contains("[BATTLE3D_CAPTURE]") and (text.contains("화면이 있는 실행 필요") or text.contains("headless display has no renderer")), "3. headless run prints the notice")


## 4-7: queue 44b
func _check_guide_and_props() -> void:
	var defaults: Dictionary = Capture.parse_args(PackedStringArray())
	_expect(defaults.guide == false, "4. --guide is off by default")
	var builder = Builder.new()
	builder.setup_from_board(Board.new())
	var before := _count_nodes(builder)
	var none: Dictionary = Layers.add_props(builder, "", Callable(builder, "sample_smooth_height_at_world"), 220.0, Layers.play_center(builder))
	var empty_dir: Dictionary = Layers.add_props(builder, ProjectSettings.globalize_path("user://"), Callable(builder, "sample_smooth_height_at_world"), 220.0, Layers.play_center(builder))
	_expect(int(none.count) == 0 and none.root == null and int(empty_dir.count) == 0 and empty_dir.root == null and _count_nodes(builder) == before,
		"4. no props.json: no node added (%d nodes before and after)" % before)
	# 5. --guide
	var guide: Dictionary = Capture.parse_args(PackedStringArray(["--guide", "--outer-size", "180", "--out", "C:/guide"]))
	_expect(not guide.has("error") and guide.guide == true and is_equal_approx(float(guide.outer_size), 180.0) and guide.out == "C:/guide", "5. --guide is a flag; --outer-size / --out still read after it")
	_expect(Capture.guide_files() == ["guide_board_60m.png", "guide_board_60m.json", "guide_outer.png", "guide_outer.json"], "5. guide output names %s" % str(Capture.guide_files()))
	var center: Vector2 = Layers.play_center(builder)
	var info_board: Dictionary = Layers.guide_info("board", 180.0, center)
	var info_outer: Dictionary = Layers.guide_info("outer", 180.0, center)
	var keys := ["kind", "origin_m", "size_m", "axes", "resolution", "shader_uv", "play_center_m", "legend"]
	_expect(keys.all(func(k): return info_board.has(k) and info_outer.has(k)), "5. guide .json keys %s" % str(keys))
	_expect(info_board.origin_m == [0.0, 0.0] and is_equal_approx(float(info_board.size_m), 60.0) and info_board.resolution == [2048, 2048]
		and info_outer.origin_m == [center.x - 90.0, center.y - 90.0] and is_equal_approx(float(info_outer.size_m), 180.0),
		"5. guide origins / sizes: board (0,0) 60 m, outer %s 180 m around the play centre %s" % [str(info_outer.origin_m), str(center)])
	var output: Array = []
	var code := OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://tools/battle3d_capture.gd", "--", "--guide"], output, true)
	_expect(code == Capture.EXIT_NEEDS_WINDOW, "5. headless --guide exits with code 2 (got %d)" % code)
	# 6. coordinates
	var res := 2048.0
	var worst := 0.0
	var points: Array = [Vector2(0, 0), Vector2(60, 0), Vector2(0, 60), Vector2(60, 60)]
	for ends in Layers.bridge_ends(builder):
		points.append(ends[0])
		points.append(ends[1])
	for point in points:
		var shader_board: Vector2 = (point / 60.0) * res                                   # board_paint_tex UV * res
		var shader_outer: Vector2 = ((point - center) / 180.0 + Vector2(0.5, 0.5)) * res   # outer_ground_tex UV * res
		worst = maxf(worst, Layers.board_pixel(point.x, point.y).distance_to(shader_board))
		worst = maxf(worst, Layers.outer_pixel(point.x, point.y, 180.0, center).distance_to(shader_outer))
	_expect(points.size() == 6 and worst <= 1.0, "6. corners + bridge ends: guide pixel = shader UV within 1 px (worst %.3f px, %d points)" % [worst, points.size()])
	_expect(Layers.board_pixel(60, 60) == Vector2(2048, 2048) and Layers.outer_pixel(center.x, center.y, 180.0, center) == Vector2(1024, 1024), "6. board corner (60,60) = pixel 2048; the play centre = outer pixel 1024")
	var bridge_root: Node = builder.get("bridges_root")
	var bridge: Node3D = bridge_root.get_child(0) if bridge_root != null and bridge_root.get_child_count() > 0 else null
	var ends0: Array = Layers.bridge_ends(builder)[0] if not Layers.bridge_ends(builder).is_empty() else []
	_expect(bridge != null and ends0.size() == 2 and absf((ends0[0] + ends0[1]).x * 0.5 - bridge.position.x) < 0.01 and absf(ends0[0].y - bridge.position.z) < 0.01,
		"6. the guide's bridge ends are the two ends of the built bridge (%s)" % str(bridge.position if bridge != null else "none"))
	# 7. props
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PROPS_DIR))
	var tree := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	tree.fill(Color(0.2, 0.5, 0.2, 1.0))
	tree.save_png(ProjectSettings.globalize_path(PROPS_DIR + "/tree_a.png"))
	var entries := [
		{"image": "tree_a.png", "x": 12.5, "z": 30.0, "height_m": 4.0, "anchor": "bottom", "shadow": true},
		{"image": "tree_a.png", "x": 40.0, "z": 8.0, "height_m": 3.0, "anchor": "bottom", "shadow": false},
		{"image": "tree_a.png", "x": 27.0, "z": 50.0, "height_m": 5.0, "anchor": "bottom", "shadow": true},
		{"image": "missing.png", "x": 10.0, "z": 10.0, "height_m": 3.0},
		{"image": "tree_a.png", "x": 500.0, "z": 10.0, "height_m": 3.0},
		# 채비서 108: a picture with 3 transparent rows under its foot, and a foot given by hand ("base_px")
		{"image": "tree_pad.png", "x": 20.0, "z": 20.0, "height_m": 4.0, "anchor": "bottom", "shadow": true},
		{"image": "tree_a.png", "x": 33.0, "z": 25.0, "height_m": 4.0, "anchor": "bottom", "base_px": 2},
	]
	var padded := Image.create(8, 10, false, Image.FORMAT_RGBA8)
	padded.fill(Color(0, 0, 0, 0))
	padded.fill_rect(Rect2i(0, 0, 8, 7), Color(0.2, 0.5, 0.2, 1.0))
	padded.set_pixel(3, 7, Color(0.2, 0.5, 0.2, 0.3))   # a faint pixel the alpha cut drops: not the foot
	padded.save_png(ProjectSettings.globalize_path(PROPS_DIR + "/tree_pad.png"))
	var want_foot := {"Prop_0": [8, 0], "Prop_1": [8, 0], "Prop_2": [8, 0], "Prop_5": [10, 3], "Prop_6": [8, 2]}   # [image height, foot rows]
	var file := FileAccess.open(PROPS_DIR + "/props.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(entries))
	file.close()
	var height_at := Callable(builder, "sample_smooth_height_at_world")
	var props: Dictionary = Layers.add_props(builder, ProjectSettings.globalize_path(PROPS_DIR), height_at, 180.0, center)
	var root3d: Node3D = props.root
	_expect(int(props.count) == 5 and root3d != null and root3d.get_child_count() == 5, "7. 5 good entries -> 5 props (%d)" % int(props.count))
	_expect((props.warnings as Array).size() == 2, "7. the missing image and the far entry are skipped with one warning each %s" % str(props.warnings))
	_expect(Layers.transparent_bottom_rows(padded) == 3 and Layers.transparent_bottom_rows(tree) == 0, "7. transparent rows under the foot: 3 (padded, faint pixel ignored), 0 (opaque)")
	var base_bad: Array = []
	if root3d != null:
		for prop in root3d.get_children():
			var sprite := prop.get_node("Picture") as Sprite3D
			var foot: Array = want_foot.get(prop.name, [0, 0])
			# the visible foot: the image's lower edge raised by the transparent / given rows
			var visible_foot: float = (prop as Node3D).position.y + sprite.position.y - sprite.pixel_size * float(foot[0]) * 0.5 + sprite.pixel_size * float(foot[1])
			var ground := float(height_at.call((prop as Node3D).position.x, (prop as Node3D).position.z))
			if absf(visible_foot - ground) > 0.05 or int(prop.get_meta("base_px", -1)) != int(foot[1]) or sprite.billboard != BaseMaterial3D.BILLBOARD_FIXED_Y or sprite.alpha_cut != SpriteBase3D.ALPHA_CUT_DISCARD:
				base_bad.append("%s foot %.3f ground %.3f rows %s" % [prop.name, visible_foot, ground, str(prop.get_meta("base_px", -1))])
		_expect(base_bad.is_empty(), "7. each picture's VISIBLE foot stands on the terrain (within 0.05 m; padded and base_px pictures too), Y-fixed billboard, alpha cut %s" % str(base_bad))
		_expect(root3d.get_node("Prop_0").has_node("GroundShadow") and not root3d.get_node("Prop_1").has_node("GroundShadow"), "7. shadow: true lays a ground shadow, false does not")
	builder.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROPS_DIR + "/props.json"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROPS_DIR + "/tree_a.png"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROPS_DIR + "/tree_pad.png"))


## 8. the border option on a terrain that is already built (the capture tool's order: scene first, options after)
func _check_border_both_materials() -> void:
	var builder = Builder.new()
	builder.setup_from_board(Board.new())
	var ground: ShaderMaterial = builder.shader_material
	var water: ShaderMaterial = builder.water_shader_material
	_expect(ground != null and water != null and ground != water and ground.get_shader_parameter("show_border_line") == true and water.get_shader_parameter("show_border_line") == true,
		"8. a built terrain has two materials, both with the border on")
	for on in [false, true, false]:
		var options: Dictionary = Capture.parse_args(PackedStringArray(["--border", "on" if on else "off"]))
		var applied: Dictionary = Layers.apply_experiment(builder, builder, Capture.experiment_options(options))
		var record: Dictionary = Capture.capture_record(options, applied, {})
		_expect(ground.get_shader_parameter("show_border_line") == on and water.get_shader_parameter("show_border_line") == on and bool(builder.show_border_line) == on,
			"8. --border %s: ground and water material both %s (ground %s, water %s)" % ["on" if on else "off", str(on), str(ground.get_shader_parameter("show_border_line")), str(water.get_shader_parameter("show_border_line"))])
		_expect(record.applied.border_ground == on and record.applied.border_water == on and Layers.read_border(builder) == record.applied,
			"8. --border %s: the .json applied values are the two materials' own (%s)" % ["on" if on else "off", str(record.applied)])
	builder.free()
	var plain = Builder.new()
	plain.setup_from_board(Board.new())
	var defaults: Dictionary = Capture.parse_args(PackedStringArray())
	var applied_default: Dictionary = Layers.apply_experiment(plain, plain, Capture.experiment_options(defaults))
	var record_default: Dictionary = Capture.capture_record(defaults, applied_default, {})
	_expect(defaults.border == true and record_default.applied == {"border_ground": true, "border_water": true} and is_equal_approx(float(plain.shader_material.get_shader_parameter("outer_ground_world_size")), 220.0)
		and plain.shader_material.get_shader_parameter("use_board_paint_tex") == false and not applied_default.has("props"),
		"8. no option: border on (both), outer ground 220, no paint, no props - queue 44's defaults %s" % str(record_default.applied))
	plain.free()


## 9. the queue 44c options
func _check_44c_options() -> void:
	var defaults: Dictionary = Capture.parse_args(PackedStringArray())
	_expect(defaults.scene == "preview" and defaults.hud == true and (defaults.play as Array).is_empty() and defaults.focus == Capture.NO_FOCUS and is_zero_approx(float(defaults.view_size)) and str(defaults.tag).is_empty(),
		"9. defaults: the preview scene, no play steps, the camera's own focus and size, no tag")
	_expect(Capture.camera_pose("B", defaults).position == Capture.camera_pose("B").position and is_equal_approx(float(Capture.camera_pose("B", defaults).size), 42.0), "9. no --focus / --view-size: camera B unchanged")
	var close: Dictionary = Capture.parse_args(PackedStringArray(["--focus", "27.5,16.5", "--view-size", "14", "--tag", "bridge", "--border", "off"]))
	var pose: Dictionary = Capture.camera_pose("B", close)
	_expect(not close.has("error") and pose.focus == Vector3(27.5, 0.0, 16.5) and is_equal_approx(float(pose.size), 14.0) and (pose.position as Vector3).is_equal_approx(Vector3(27.5 + sin(0.32) * 43.0, 28.0, 16.5 + cos(0.32) * 43.0))
		and absf(float(pose.pitch_degrees) - 33.07) < 0.05, "9. --focus / --view-size move and narrow camera B, same angles")
	_expect(Capture.output_stem(close) == "battle3d_camC_1920x1080_border_off_bridge", "9. --tag in the output name (%s)" % Capture.output_stem(close))
	var battle: Dictionary = Capture.parse_args(PackedStringArray(["--scene", "battle", "--hud", "off", "--play", "place gwon_yul 10,8;select 10,8; move 10,9 ;face right;wait;defend;speed", "--tag", "forest"]))
	var steps: Array = battle.play
	_expect(not battle.has("error") and battle.scene == "battle" and battle.hud == false and steps.size() == 7 and steps[0] == {"step": "place", "unit_id": "gwon_yul", "cell": Vector2i(10, 8)}
		and steps[1] == {"step": "select", "cell": Vector2i(10, 8)} and steps[2] == {"step": "move", "cell": Vector2i(10, 9)} and steps[3] == {"step": "face", "facing": "right"} and steps[4] == {"step": "wait"},
		"9. --scene battle, --hud off, --play steps %s" % str(steps))
	var hover: Array = Capture.parse_play("select 10,8;hover 12,9")
	_expect(hover.size() == 2 and hover[1] == {"step": "hover", "cell": Vector2i(12, 9)} and Capture.parse_play("hover").is_empty(), "9. --play hover C,R (queue 50: the mouse over a cell) %s" % str(hover))
	_expect(Capture.output_stem(battle) == "battle3d_battle_1920x1080_border_on_nohud_forest", "9. battle output name (%s)" % Capture.output_stem(battle))
	_expect(Capture.experiment_options(battle).is_empty() and Capture.experiment_options(defaults).keys() == ["border", "outer_size", "paint", "trees"],
		"9. a battle run without picture options hands the picture layer nothing; the preview gets all four")
	for bad in [["--scene", "world"], ["--hud", "maybe"], ["--focus", "27"], ["--view-size", "0"], ["--tag", "a/b"], ["--play", "jump 1,2"], ["--play", "select 1"], ["--play", "face north"], ["--play", "wait now"], ["--play", "place 3,4"]]:
		_expect(Capture.parse_args(PackedStringArray(bad)).has("error"), "9. bad argument rejected: %s" % " ".join(bad))


## 11. queue 49: --board and --camera C
func _check_board_and_camera_c() -> void:
	var defaults: Dictionary = Capture.parse_args(PackedStringArray())
	_expect(defaults.board == Profile.PC20 and defaults.camera == "C" and Capture.output_stem(defaults) == "battle3d_camC_1920x1080_border_on", "11. no --board / --camera: pc20 and camera C (queue 49b), no board tag in the name (%s)" % Capture.output_stem(defaults))
	var old: Dictionary = Capture.parse_args(PackedStringArray(["--board", "default18x10", "--camera", "B"]))
	_expect(not old.has("error") and old.board == Profile.DEFAULT and old.camera == "B" and Capture.output_stem(old) == "battle3d_camB_1920x1080_border_on_default18x10" and Capture.capture_record(old, {}, {}).board == "default18x10",
		"11. --board default18x10 --camera B: the regression board, named in the output (%s)" % Capture.output_stem(old))
	var pc: Dictionary = Capture.parse_args(PackedStringArray(["--board", "pc20", "--camera", "c"]))
	var pose: Dictionary = Capture.camera_pose("C")
	_expect(not pc.has("error") and pc.board == "pc20" and pc.camera == "C" and Capture.output_stem(pc) == Capture.output_stem(defaults), "11. --board pc20 --camera C = the defaults (%s)" % Capture.output_stem(pc))
	_expect(pose.focus == Vector3(30.0, 0.0, 30.0) and is_equal_approx(float(pose.size), 48.0) and (pose.position as Vector3).is_equal_approx(Vector3(30.0 + sin(0.32) * 43.0, 28.0, 30.0 + cos(0.32) * 43.0))
		and absf(float(pose.pitch_degrees) - 33.07) < 0.05, "11. camera C = camera B's angles on the pc20 board centre (30, 0, 30), size 48")
	_expect(Capture.capture_record(pc, {}, {}).board == "pc20" and Capture.capture_record(defaults, {}, {}).board == "pc20", "11. the .json names the board")
	# 12. queue 50b: camera P (the game's battle camera on pc20), --band-check, the band measure
	var play: Dictionary = Capture.parse_args(PackedStringArray(["--camera", "p", "--band-check", "--tag", "x"]))
	var play_pose: Dictionary = Capture.camera_pose("P")
	_expect(not play.has("error") and play.camera == "P" and bool(play.band_check) and str(play.tag) == "x" and not bool(defaults.band_check) and Capture.parse_args(PackedStringArray(["--camera", "Q"])).has("error"),
		"12. --camera P and the flag --band-check are read (the option after the flag too); --camera Q is an error")
	_expect(play_pose.focus == Vector3(30.0, 0.0, 30.0) and is_equal_approx(float(play_pose.size), Profile.PROFILES[Profile.PC20].zoom_max) and (play_pose.position as Vector3).is_equal_approx(Vector3(30.0 + sin(0.32) * 43.0, 40.0, 30.0 + cos(0.32) * 43.0))
		and absf(float(play_pose.pitch_degrees) - 42.93) < 0.05, "12. camera P = lab_presentation's camera at the start on pc20 (focus + (sin 0.32 x 43, 40, cos 0.32 x 43), size = the pc20 zoom_max, pitch %.2f)" % float(play_pose.pitch_degrees))
	var paint := Color("806336")
	var same := Capture.band_tint_difference(paint * 0.9, paint, paint * 0.95, paint)
	var green := Capture.band_tint_difference(Color("675a39"), paint, Color("7a5f34"), Color("816131"))
	_expect(same < 0.001 and green > Capture.BAND_TOLERANCE and Capture.BAND_TOLERANCE > 0.0 and Capture.BAND_NEAR < 3.0 and Capture.BAND_FAR > 3.0,
		"12. the band measure: the painting under a darker light = %.3f, the measured green band (before the fix) = %.3f > the tolerance %.2f" % [same, green, Capture.BAND_TOLERANCE])


## 10. the real battle scene with the experiment off, then with only the border asked
func _check_battle_scene_untouched() -> void:
	for path in GAME_SCRIPTS:
		_expect(not FileAccess.get_file_as_string(path).contains("battle3d_capture"), "10. %s does not load the capture files" % path.get_file())
	var lab: Node3D = (load(LAB_SCENE) as PackedScene).instantiate()
	root.add_child(lab)
	for i in 1200:
		await process_frame
		if bool(lab.get("ready_for_input")):
			break
	_expect(bool(lab.get("ready_for_input")), "10. the battle scene starts")
	var field: Node = Layers.find_field(lab)
	_expect(field != null and field.get_script() == Builder and field.get("water_shader_material") is ShaderMaterial, "10. the battle scene's terrain builder is found")
	if field == null:
		lab.queue_free()
		return
	var nodes_before := _count_nodes(lab)
	var values_before := _shader_values(field)
	var off_options: Dictionary = Capture.parse_args(PackedStringArray(["--scene", "battle"]))
	var applied: Dictionary = Layers.apply_experiment(lab, field, Capture.experiment_options(off_options))
	_expect(applied.is_empty() and _count_nodes(lab) == nodes_before and _shader_values(field) == values_before,
		"10. experiment off: the battle scene keeps its %d nodes and its %d shader values" % [nodes_before, values_before.size()])
	_expect(values_before.get("ground.show_border_line") == true and values_before.get("water.show_border_line") == true and values_before.get("ground.use_board_paint_tex") == false,
		"10. the battle scene's own values: border on (both), no painted ground")
	var border_off: Dictionary = Capture.parse_args(PackedStringArray(["--scene", "battle", "--border", "off"]))
	var applied_off: Dictionary = Layers.apply_experiment(lab, field, Capture.experiment_options(border_off))
	_expect(applied_off.border_ground == false and applied_off.border_water == false and _count_nodes(lab) == nodes_before, "10. --border off on the battle scene: both materials off, no node added %s" % str(applied_off))
	lab.queue_free()
	await process_frame


## Every uniform value of the terrain's two materials ("ground.<name>" / "water.<name>").
func _shader_values(field: Node) -> Dictionary:
	var values := {}
	for entry in [["ground", field.get("shader_material")], ["water", field.get("water_shader_material")]]:
		var material: ShaderMaterial = entry[1]
		for uniform in material.shader.get_shader_uniform_list():
			values["%s.%s" % [entry[0], uniform.name]] = material.get_shader_parameter(uniform.name)
	return values


func _count_nodes(node: Node) -> int:
	var count := 1
	for child in node.get_children():
		count += _count_nodes(child)
	return count


func _expect(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(label)
		push_error("[BATTLE3D_CAPTURE_FAIL] %s" % label)


func _finish() -> void:
	print("[BATTLE3D_CAPTURE] checks=%d failures=%s" % [_checks, str(_failures)])
	quit(0 if _failures.is_empty() else 1)
