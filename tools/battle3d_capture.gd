extends SceneTree

## Queue 44: battle3d engine capture tool - the 20x20 terrain preview scene (Terrain20x20_Preview.tscn) as the engine
## draws it, shot from a fixed camera, so 록비서's 2.5D art can be compared with the real engine picture.
## Needs a window (a real renderer); a headless run prints a notice and exits with code 2.
##
##   godot --path . --script res://tools/battle3d_capture.gd -- --camera B --size 1920x1080 --border off \
##         --paint C:\dev\eastwar_art_local --out C:\dev\eastwar_art_local\captures
##
## Options (all optional):
##   --camera A|B|C      A = the preview's own start view (1), B = 록비서 camera B (the 18x10 board), C = the whole pc20
##                       board (default C since queue 49b: pc20 is the reference board)
##   --size WxH          window / image size (default 1920x1080)
##   --border on|off     the play-area border line (default on)
##   --paint <folder>    board_paint.png -> in-board painted ground, outer_paint.png -> outside ground (each if present).
##                       Keep this folder OUTSIDE the repository (the repo is public, the art is a draft).
##   --outer-size <m>    outside ground world size (default 220, the shader's own; 180 for the 2.5D art)
##   --units on|off      the four preview units (default on)
##   --trees on|off      forest trees (default on)
##   --out <folder>      output folder (default <repo>/../EASTWAR_battle3d_captures)
##   --band-check        queue 50b: measure the ground just outside the play border against the outside painting (see
##                       _band_check); the result goes to the .json ("band_check"), a failed side = exit code 1
##   --guide             queue 44b: instead of a camera shot, write the two top-down guide drawings for the painter
##                       (guide_board_60m.png, guide_outer.png, 2048x2048, each with a .json; see battle3d_capture_layers.gd)
## Writes <out>/battle3d_cam<A|B>_<WxH>_<options>.png and a .json next to it (camera, size, options, Godot, commit).
## Queue 44b: a props.json in the --paint folder stands upright 2D pictures (trees, rocks) on the terrain; without it,
## nothing is added (the default picture is the queue 44 one).
## Queue 44c:
##   --border on|off now reaches BOTH the ground and the water material (the water one is built before the options
##   arrive); the .json's "applied" holds show_border_line as read back from the two materials.
##   --focus X,Z         look at this world point instead of the camera's own focus (close-ups)
##   --view-size <m>     orthographic size instead of the camera's own (smaller = closer)
##   --tag <name>        added to the output name (several close-ups in one folder)
##   --scene battle      EXPERIMENT, off by default: start the real 3D battle (Battle3D_ScenarioShell, default scenario,
##                       HUD and engine as in the game) and lay the same picture layer on its terrain. The game's own
##                       camera is used (--camera is ignored; --focus / --view-size set its focus and zoom).
##   --hud on|off        battle scene: the HUD layers, unit markers, badges and grid (default on)
##   --play "<steps>"    battle scene: play through the game's own input functions before the shot, steps split by ";":
##                       hover C,R (the mouse over that cell, queue 50) |
##                       select C,R | move C,R (a click on that cell) | face up|down|left|right | wait | defend | speed
##                       place <unit_id> C,R = a FIXTURE, not a game path: writes that unit's cell on this run's engine
##                       (the default battle has no ally beside the painted forest); written to the .json as "fixture"
##                       e.g. --play "select 4,6;move 7,5;face right;wait"  (each step waits for the engine to settle)
## Queue 49:
##   --board default18x10|pc20   the board profile of this run (default: pc20, the PC 20x20 board, since queue 49b;
##                       default18x10 = the regression board, its output name carries "_default18x10")
##   --camera P          queue 50b: the game's battle camera on pc20 at its start (pitch ~42.9; C is ~33.1)
##   --camera C|P --guide  (section 11; P: queue 50b section 5) one picture from that camera with the castle's reference points marked + a .json with the
##                       screen pixel of those points and of every cell centre (guide_castle_camC_<board>.png / .json)
##   --camera C          the whole pc20 board: camera B's angles (yaw 0.32, distance 43, height 28), focus (30, 0, 30), size 48
## Game scenes and scripts are not touched: every change is made on this run's own instance.

const PREVIEW_SCENE := "res://scenes/battle3d/Terrain20x20_Preview.tscn"
const BATTLE_SCENE := "res://scenes/battle3d/Battle3D_ScenarioShell.tscn"
const BATTLE_SCENARIO := "default"
const BATTLE_READY_FRAMES := 1800
const BATTLE_SETTLE_FRAMES := 90   # the turn-start camera centring (0.35 s) and the HUD's first layout
const BATTLE_STEP_FRAMES := 3600   # the longest wait for one --play step (an enemy turn replays inside it)
const PLAY_STEPS := ["select", "move", "face", "wait", "defend", "speed", "place", "hover"]
const FACINGS := ["up", "down", "left", "right"]
const NO_FOCUS := Vector2(INF, INF)
const EXIT_NEEDS_WINDOW := 2
const EXIT_BAD_ARGS := 3
const HEADLESS_MESSAGE := "[BATTLE3D_CAPTURE] 화면이 있는 실행 필요: --headless 없이 실행하세요 (headless display has no renderer)."
const SETTLE_FRAMES := 2
const Layers := preload("res://tools/battle3d_capture_layers.gd")
const BoardProfile := preload("res://scripts/battle3d/battle3d_board_profile.gd")

## 록비서 camera B: orthographic, yaw 0.32, horizontal distance 43, height 28, focus (27, 0, 5.5), size 42 (pitch ~33°).
## A = the preview's own start view (terrain_preview.gd: board centre, yaw 0.32, distance 43, height 40, size 60).
const CAMERAS := {
	"B": {"yaw": 0.32, "distance": 43.0, "height": 28.0, "focus": Vector3(27.0, 0.0, 5.5), "size": 42.0},
	"A": {"yaw": 0.32, "distance": 43.0, "height": 40.0, "focus": Vector3(30.0, 0.0, 30.0), "size": 60.0},
	"C": {"yaw": 0.32, "distance": 43.0, "height": 28.0, "focus": Vector3(30.0, 0.0, 30.0), "size": 48.0},
	# Queue 50b (section 5): P = the game's own battle camera on pc20 at its start (lab_presentation.gd _update_camera:
	# focus + (sin(yaw) 43, 40, cos(yaw) 43), yaw 0.32, the play area's centre, zoom = the pc20 zoom_max 60) - pitch ~42.9.
	"P": {"yaw": 0.32, "distance": 43.0, "height": 40.0, "focus": Vector3(30.0, 0.0, 30.0), "size": 60.0},
}
const DEFAULTS := {
	"camera": "C", "size": Vector2i(1920, 1080), "border": true, "paint": "", "outer_size": 220.0,
	"units": true, "trees": true, "out": "", "guide": false, "band_check": false,
	"scene": "preview", "hud": true, "play": [], "focus": NO_FOCUS, "view_size": 0.0, "tag": "",
	"board": BoardProfile.PC20,
}

var _hold_lab: Node = null   # battle scene: the lab whose camera focus / zoom this run holds
var _hold_options := {}
var _hidden_hud_root: Node = null


func _initialize() -> void:
	call_deferred("_run")


## Parses the user arguments (after `--`). Returns the option dictionary, with "error" set when something is wrong.
## "given" lists the options the caller wrote (a real battle scene only gets those).
static func parse_args(args: PackedStringArray) -> Dictionary:
	var options := DEFAULTS.duplicate(true)
	var given: Array[String] = []
	options["given"] = given
	var i := 0
	while i < args.size():
		var key := args[i]
		if key == "--band-check":   # a flag: no value (queue 50b)
			options["band_check"] = true
			i += 1
			continue
		if key == "--guide":   # a flag: no value
			options["guide"] = true
			i += 1
			continue
		var value := args[i + 1] if i + 1 < args.size() else ""
		i += 2
		given.append(key.substr(2).replace("-", "_"))
		match key:
			"--camera":
				if not CAMERAS.has(value.to_upper()):
					options["error"] = "--camera must be A, B, C or P (%s)" % value
				options["camera"] = value.to_upper()
			"--size":
				var parts := value.to_lower().split("x")
				if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int() or int(parts[0]) < 64 or int(parts[1]) < 64:
					options["error"] = "--size must be WxH, e.g. 1920x1080 (%s)" % value
				else:
					options["size"] = Vector2i(int(parts[0]), int(parts[1]))
			"--border", "--units", "--trees", "--hud":
				if not ["on", "off"].has(value.to_lower()):
					options["error"] = "%s must be on or off (%s)" % [key, value]
				options[key.substr(2)] = value.to_lower() == "on"
			"--paint":
				options["paint"] = value
			"--outer-size":
				if not value.is_valid_float() or float(value) <= 0.0:
					options["error"] = "--outer-size must be a positive number (%s)" % value
				else:
					options["outer_size"] = float(value)
			"--out":
				options["out"] = value
			"--board":
				if not BoardProfile.PROFILES.has(value):
					options["error"] = "--board must be default18x10 or pc20 (%s)" % value
				options["board"] = value
			"--scene":
				if not ["preview", "battle"].has(value.to_lower()):
					options["error"] = "--scene must be preview or battle (%s)" % value
				options["scene"] = value.to_lower()
			"--play":
				var steps := parse_play(value)
				if steps.is_empty():
					options["error"] = "--play: steps are select C,R | move C,R | face up|down|left|right | wait | defend | speed, split by ; (%s)" % value
				options["play"] = steps
			"--focus":
				var point := value.split(",")
				if point.size() != 2 or not point[0].is_valid_float() or not point[1].is_valid_float():
					options["error"] = "--focus must be X,Z in metres, e.g. 27,16.5 (%s)" % value
				else:
					options["focus"] = Vector2(float(point[0]), float(point[1]))
			"--view-size":
				if not value.is_valid_float() or float(value) <= 0.0:
					options["error"] = "--view-size must be a positive number (%s)" % value
				else:
					options["view_size"] = float(value)
			"--tag":
				if value.is_empty() or not value.is_valid_filename():
					options["error"] = "--tag must be a file name part (%s)" % value
				options["tag"] = value
			_:
				options["error"] = "unknown option %s" % key
				i -= 1   # a flag without a value: re-read the next item as a key
	return options


## "select 4,6;move 7,5;face right;wait" -> [{step, cell | facing}, ...]; [] when any step is not understood.
static func parse_play(text: String) -> Array:
	var steps: Array = []
	for part in text.split(";", false):
		var words := part.strip_edges().split(" ", false)
		if words.is_empty() or not PLAY_STEPS.has(words[0]):
			return []
		var step := {"step": words[0]}
		if words[0] in ["select", "move", "place", "hover"]:
			var cell_at := 2 if words[0] == "place" else 1
			var cell := (words[cell_at] if words.size() == cell_at + 1 else "").split(",")
			if cell.size() != 2 or not cell[0].is_valid_int() or not cell[1].is_valid_int() or int(cell[0]) < 0 or int(cell[1]) < 0:
				return []
			step["cell"] = Vector2i(int(cell[0]), int(cell[1]))
			if words[0] == "place":
				step["unit_id"] = words[1]
		elif words[0] == "face":
			if words.size() != 2 or not FACINGS.has(words[1]):
				return []
			step["facing"] = words[1]
		elif words.size() != 1:
			return []
		steps.append(step)
	return steps


## The camera transform for a camera id: position = focus + (sin(yaw) d, h, cos(yaw) d), looking at the focus.
## --focus / --view-size (queue 44c close-ups) replace the focus and the size; the angles stay the camera's.
static func camera_pose(camera_id: String, options: Dictionary = {}) -> Dictionary:
	var c: Dictionary = CAMERAS[camera_id]
	var focus: Vector3 = c.focus
	var wanted: Vector2 = options.get("focus", NO_FOCUS)
	if wanted != NO_FOCUS:
		focus = Vector3(wanted.x, 0.0, wanted.y)
	var size := float(options.get("view_size", 0.0))
	if size <= 0.0:
		size = float(c.size)
	var position := focus + Vector3(sin(float(c.yaw)) * float(c.distance), float(c.height), cos(float(c.yaw)) * float(c.distance))
	return {"position": position, "focus": focus, "size": size, "pitch_degrees": rad_to_deg(atan2(float(c.height), float(c.distance)))}


## Shader parameters for the options (what the run writes on its terrain's materials; the border on both).
static func shader_overrides(options: Dictionary) -> Dictionary:
	return {"show_border_line": bool(options.border), "outer_ground_world_size": float(options.outer_size)}


## The keys Layers.apply_experiment gets. The preview gets every picture option (as queue 44 did); a real battle
## scene only gets what the caller wrote, so a run without picture options leaves the battle scene as the game shows it.
static func experiment_options(options: Dictionary) -> Dictionary:
	var result := {}
	var battle := str(options.get("scene", "preview")) == "battle"
	var given: Array = options.get("given", [])
	for key in ["border", "outer_size", "paint", "trees"]:
		if not battle or given.has(key):
			result[key] = options[key]
	return result


## The .json written next to a capture. "applied" = show_border_line as the two materials held it at the shot.
static func capture_record(options: Dictionary, applied: Dictionary, shot: Dictionary) -> Dictionary:
	var size: Vector2i = options.size
	var record := {
		"scene": str(options.get("scene", "preview")),
		"board": str(options.get("board", DEFAULTS.board)),
		"camera": str(options.camera),
		"requested_size": [size.x, size.y],
		"options": applied,
		"applied": {"border_ground": applied.get("border_ground"), "border_water": applied.get("border_water")},
	}
	record.merge(shot, true)
	return record


static func output_stem(options: Dictionary) -> String:
	var size: Vector2i = options.size
	var tags: Array[String] = ["border_%s" % ("on" if options.border else "off")]
	if not str(options.paint).is_empty():
		tags.append("paint")
	if not is_equal_approx(float(options.outer_size), 220.0):
		tags.append("outer%d" % int(options.outer_size))
	if not options.units:
		tags.append("nounits")
	if not options.trees:
		tags.append("notrees")
	if bool(options.get("props", false)):
		tags.append("props")
	var battle := str(options.get("scene", "preview")) == "battle"
	if str(options.get("board", DEFAULTS.board)) != DEFAULTS.board:
		tags.append(str(options.board))
	if battle:
		tags.append("hud" if bool(options.get("hud", true)) else "nohud")
	if not str(options.get("tag", "")).is_empty():
		tags.append(str(options.tag))
	if battle:
		return "battle3d_battle_%dx%d_%s" % [size.x, size.y, "_".join(tags)]
	return "battle3d_cam%s_%dx%d_%s" % [options.camera, size.x, size.y, "_".join(tags)]


## Queue 44b: the guide files a --guide run writes, in order (each PNG has a .json with the same stem).
static func guide_files() -> Array:
	return [Layers.GUIDE_BOARD_FILE + ".png", Layers.GUIDE_BOARD_FILE + ".json", Layers.GUIDE_OUTER_FILE + ".png", Layers.GUIDE_OUTER_FILE + ".json"]


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		print(HEADLESS_MESSAGE)
		quit(EXIT_NEEDS_WINDOW)
		return
	var options := parse_args(OS.get_cmdline_user_args())
	if options.has("error"):
		print("[BATTLE3D_CAPTURE] %s" % options.error)
		quit(EXIT_BAD_ARGS)
		return
	BoardProfile.override = str(options.board)   # before any scene is made: the heightfield reads the board once
	var size: Vector2i = options.size
	DisplayServer.window_set_size(size)
	root.size = size
	if str(options.scene) == "battle":
		await _run_battle(options)
		return
	var preview: Node3D = (load(PREVIEW_SCENE) as PackedScene).instantiate()
	root.add_child(preview)
	await process_frame
	var field: Node = preview.get("field")
	if bool(options.guide) and str(options.camera) in ["C", "P"] and (options.given as Array).has("camera"):
		await _write_camera_guide(preview, field, options)
		return
	if bool(options.guide):
		_write_guides(preview, field, options)
		return
	var applied := _apply_options(preview, field, options)
	var camera: Camera3D = preview.get("camera")
	var pose := camera_pose(str(options.camera), options)
	camera.size = float(pose.size)
	camera.position = pose.position
	camera.look_at(pose.focus)
	for i in SETTLE_FRAMES:
		await process_frame
	applied.merge(Layers.read_border(field), true)   # what the two materials hold at the shot
	var camera_values: Dictionary = CAMERAS[options.camera].duplicate()
	camera_values["focus"] = [pose.focus.x, pose.focus.y, pose.focus.z]
	camera_values["size"] = pose.size
	var extra := {}
	if bool(options.band_check):
		await RenderingServer.frame_post_draw
		extra["band_check"] = _band_check(camera, field, options, root.get_texture().get_image())
		_band_failed = not bool(extra.band_check.ok)
		print("[BATTLE3D_CAPTURE] band check %s: %s" % ["ok" if extra.band_check.ok else "FAILED", str(extra.band_check.sides)])
	extra.merge({
		"camera_values": camera_values,
		"camera_position": [pose.position.x, pose.position.y, pose.position.z],
		"pitch_degrees": pose.pitch_degrees,
	})
	await _shoot(options, applied, extra)


## Queue 50b: is the ground just outside the play border the outside painting, with no other colour mixed in?
## Per side (north, west, south, east): sample points every 3 m along the border at BAND_NEAR m outside it (where the
## green band was) and at BAND_FAR m outside (the outside painting for certain). For both rows: the picture's mean
## colour / the outside painting's mean texel colour at the same points = the light's tint. The band is clean when the
## two tints have the same green / red balance: band_tint_difference <= BAND_TOLERANCE. Points off the screen or in the
## water are left out; a side with fewer than 4 points left is reported as not checked. A side whose near row is still
## inside the board painting's range (0..board_paint_world_size: the south and east of the 18x10 board) is not checked
## either: there the board painting blends into the outside one over 3 m by design.
## Run it with --paint <folder with outer_paint.png> --trees off --units off --border off.
const BAND_NEAR := 1.5
const BAND_FAR := 5.0
const BAND_TOLERANCE := 0.03
var _band_failed := false


## How much greener (green / red) the picture is than the outside painting at the near row, against the same at the far
## row: |(picture g/r) / (painting g/r) near - the same far|. The blue channel is left out (the painting's blue is
## low, so its ratio is noise). Measured on the 18x10 board with the 116 painting: before the fix north 0.104 / west
## 0.118, after it 0.019 / 0.004.
static func band_tint_difference(picture_near: Color, texel_near: Color, picture_far: Color, texel_far: Color) -> float:
	var near := (picture_near.g / maxf(picture_near.r, 0.001)) / maxf(texel_near.g / maxf(texel_near.r, 0.001), 0.001)
	var far := (picture_far.g / maxf(picture_far.r, 0.001)) / maxf(texel_far.g / maxf(texel_far.r, 0.001), 0.001)
	return absf(near - far)


func _band_check(camera: Camera3D, field: Node, options: Dictionary, image: Image) -> Dictionary:
	var outer_path := str(options.paint).path_join("outer_paint.png")
	var outer := Image.load_from_file(outer_path) if FileAccess.file_exists(outer_path) else null
	var outer_source := outer_path
	if outer == null or outer.is_empty():   # no outside painting in the folder: the game's own outside ground texture
		var texture := field.get("outer_ground_texture") as Texture2D
		outer = texture.get_image() if texture != null else null
		outer_source = texture.resource_path if texture != null else ""
		if outer != null and outer.is_compressed():
			outer.decompress()
	if outer == null or outer.is_empty():
		return {"ok": false, "error": "no outside painting (outer_paint.png in --paint, or the field's outer_ground_texture)", "sides": {}}
	var rect: Vector4 = field.call("_get_play_rect_world")
	var centre := Vector2((rect.x + rect.z) * 0.5, (rect.y + rect.w) * 0.5)
	var outer_size := float(options.outer_size)
	var water := float(field.get("WATER_SURFACE_Y")) + 0.15
	var screen := Rect2(Vector2(4, 4), Vector2(image.get_size()) - Vector2(8, 8))
	var sides := {}
	var ok := true
	for side in ["north", "west", "south", "east"]:
		var sums := [Color(0, 0, 0), Color(0, 0, 0), Color(0, 0, 0), Color(0, 0, 0)]   # picture near, texel near, picture far, texel far
		var count := 0
		var length := (rect.z - rect.x) if side in ["north", "south"] else (rect.w - rect.y)
		var along := 1.5
		while along < length:
			var both := []
			for distance in [BAND_NEAR, BAND_FAR]:
				var xz: Vector2
				match side:
					"north": xz = Vector2(rect.x + along, rect.y - distance)
					"south": xz = Vector2(rect.x + along, rect.w + distance)
					"west": xz = Vector2(rect.x - distance, rect.y + along)
					_: xz = Vector2(rect.z + distance, rect.y + along)
				var y := float(field.call("sample_smooth_height_at_world", xz.x, xz.y))
				var pixel: Vector2 = camera.unproject_position(Vector3(xz.x, y, xz.y))
				var uv := (xz - centre) / outer_size + Vector2(0.5, 0.5)
				if y < water or not screen.has_point(pixel) or uv.x < 0.0 or uv.x > 1.0 or uv.y < 0.0 or uv.y > 1.0:
					break
				both.append([image.get_pixelv(Vector2i(pixel)), outer.get_pixelv(Vector2i(uv * Vector2(outer.get_size() - Vector2i.ONE)))])
			if both.size() == 2:
				for k in 2:
					sums[k * 2] += both[k][0]
					sums[k * 2 + 1] += both[k][1]
				count += 1
			along += 3.0
		var paint_size := float(field.get("board_paint_world_size"))
		var near_edge := {"north": rect.y - BAND_NEAR, "west": rect.x - BAND_NEAR, "south": rect.w + BAND_NEAR, "east": rect.z + BAND_NEAR}[side] as float
		if near_edge >= 0.0 and near_edge <= paint_size:
			sides[side] = {"points": count, "checked": false, "why": "inside the board painting's range (blends by design)"}
			continue
		if count < 4:
			sides[side] = {"points": count, "checked": false, "why": "fewer than 4 points on screen and out of the water"}
			continue
		var difference := band_tint_difference(sums[0] / count, sums[1] / count, sums[2] / count, sums[3] / count)
		sides[side] = {"points": count, "checked": true, "tint_difference": snappedf(difference, 0.001), "ok": difference <= BAND_TOLERANCE,
			"picture_near": (sums[0] / count).to_html(false), "outer_near": (sums[1] / count).to_html(false), "picture_far": (sums[2] / count).to_html(false), "outer_far": (sums[3] / count).to_html(false)}
		ok = ok and difference <= BAND_TOLERANCE
	return {"ok": ok, "near_m": BAND_NEAR, "far_m": BAND_FAR, "tolerance": BAND_TOLERANCE, "outer_painting": outer_source, "sides": sides}


## Renders one frame, saves <stem>.png and <stem>.json, quits.
func _shoot(options: Dictionary, applied: Dictionary, shot: Dictionary) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var out_dir := str(options.out)
	if out_dir.is_empty():
		out_dir = ProjectSettings.globalize_path("res://").path_join("../EASTWAR_battle3d_captures").simplify_path()
	DirAccess.make_dir_recursive_absolute(out_dir)
	var png_path := out_dir.path_join(output_stem(options) + ".png")
	var saved := image.save_png(png_path)
	shot["png"] = png_path
	shot["image_size"] = [image.get_width(), image.get_height()]
	shot["godot"] = Engine.get_version_info().get("string", "")
	shot["commit"] = _commit_hash()
	var record := capture_record(options, applied, shot)
	var json_file := FileAccess.open(out_dir.path_join(output_stem(options) + ".json"), FileAccess.WRITE)
	if json_file != null:
		json_file.store_string(JSON.stringify(record, "  "))
		json_file.close()
	print("[BATTLE3D_CAPTURE] %s %s %s" % ["saved" if saved == OK else "save failed", png_path, str(record.image_size)])
	quit(0 if saved == OK and not _band_failed else 1)


## Applies the options to this run's preview only. Returns what was actually applied (for the .json).
func _apply_options(preview: Node3D, field: Node, options: Dictionary) -> Dictionary:
	var applied := {"units": bool(options.units), "board_paint": "", "outer_paint": "", "overlay_text": false}
	applied.merge(Layers.apply_experiment(preview, field, experiment_options(options)), true)
	options["props"] = int(applied.get("props", 0)) > 0
	if not bool(options.units):
		for view in (preview.get("views") as Dictionary).values():
			(view as Node3D).visible = false
	# the preview's help text panel is not part of the engine picture
	for child in preview.get_children():
		if child is CanvasLayer:
			(child as CanvasLayer).visible = false
	return applied


# ---------------------------------------------------------------- queue 44c: --scene battle (experiment)
## The real battle (shell + HUD + engine), the picture layer on its terrain, the game's own clicks, one shot.
func _run_battle(options: Dictionary) -> void:
	var shell: Node = (load(BATTLE_SCENE) as PackedScene).instantiate()
	root.add_child(shell)
	await process_frame
	shell.call("start_scenario", BATTLE_SCENARIO)
	var lab: Node = null
	for i in BATTLE_READY_FRAMES:
		await process_frame
		lab = shell.get("lab")
		if lab != null and bool(lab.get("ready_for_input")):
			break
	if lab == null or not bool(lab.get("ready_for_input")):
		print("[BATTLE3D_CAPTURE] the battle scene did not become ready")
		quit(1)
		return
	var field := Layers.find_field(lab)
	var applied := Layers.apply_experiment(lab as Node3D, field, experiment_options(options))
	options["props"] = int(applied.get("props", 0)) > 0
	_hold_lab = lab
	_hold_options = options
	process_frame.connect(_hold_battle_camera)
	for i in BATTLE_SETTLE_FRAMES:
		await process_frame
	var play_log: Array = []
	for step in (options.play as Array):
		_play_step(lab, step)
		var quiet := 0
		for i in BATTLE_STEP_FRAMES:
			await process_frame
			quiet = 0 if _battle_busy(lab) else quiet + 1
			if quiet >= 20:
				break
		var line := _battle_state(lab)
		line["step"] = ("%s %s %s" % [step.step, str(step.get("unit_id", "")), str(step.get("cell", step.get("facing", "")))]).replace("  ", " ")
		if str(step.step) == "select" and not str(line.selected).is_empty():
			# the cells the engine offers this unit (the same query the lab draws its reachable marks from)
			var unit = lab.get("queries").call("find_unit", str(line.selected))
			var cells: Array = []
			for cell in (lab.get("queries").call("query", unit.unit_id, unit.grid_cell) as Dictionary).get("reachable", {}):
				cells.append("%d,%d" % [cell.x, cell.y])
			line["reachable"] = " ".join(cells)
		play_log.append(line)
		print("[BATTLE3D_CAPTURE] play %s" % JSON.stringify(line))
	var camera: Camera3D = lab.get("camera")
	applied["hud"] = bool(options.hud)
	if not bool(options.hud):
		_hidden_hud_root = shell
		RenderingServer.frame_pre_draw.connect(_hide_battle_hud)
	for i in SETTLE_FRAMES:
		await process_frame
	applied.merge(Layers.read_border(field), true)
	var focus: Vector3 = lab.get("focus")
	var engine: Node = lab.get("engine")
	var state := _battle_state(lab)
	state["scenario"] = BATTLE_SCENARIO
	state["play"] = play_log
	state["fixture"] = (options.play as Array).filter(func(step): return str(step.step) == "place").map(func(step): return "%s placed on (%d,%d) by the capture tool" % [step.unit_id, step.cell.x, step.cell.y])
	state["reachable_marks"] = (lab.get("range_view") as Node).get_child_count()
	state["status"] = str((lab.get("status") as Label).text)
	print("[BATTLE3D_CAPTURE] battle %s" % JSON.stringify(state))
	await _shoot(options, applied, {
		"camera": "game",
		"camera_values": {"yaw": float(lab.get("yaw")), "distance": 43.0, "height": 40.0, "focus": [focus.x, focus.y, focus.z], "size": camera.size},
		"camera_position": [camera.position.x, camera.position.y, camera.position.z],
		"pitch_degrees": rad_to_deg(atan2(40.0, 43.0)),
		"battle": state,
	})


## One --play step through the lab's own input functions (the same ones the mouse and the HUD buttons call).
func _play_step(lab: Node, step: Dictionary) -> void:
	match str(step.step):
		"select", "move":
			var camera: Camera3D = lab.get("camera")
			lab.call("_click_world", camera.unproject_position(lab.get("board").call("world", step.cell)))
		"hover":   # queue 50: the mouse over a cell (no click) - shows the route to a reachable cell
			var hover_camera: Camera3D = lab.get("camera")
			var motion := InputEventMouseMotion.new()
			motion.position = hover_camera.unproject_position(lab.get("board").call("world", step.cell))
			motion.global_position = motion.position
			lab.call("_unhandled_input", motion)
		"place":
			var unit = lab.get("queries").call("find_unit", str(step.unit_id))
			if unit != null:
				unit.grid_cell = step.cell
		"face":
			lab.call("confirm_facing", str(step.facing))
		"wait":
			lab.call("request_wait")
		"defend":
			lab.call("request_defend")
		"speed":
			lab.call("cycle_speed")


## Reads only: the engine is in an enemy turn or an animation, or the lab is still replaying something.
func _battle_busy(lab: Node) -> bool:
	var engine: Node = lab.get("engine")
	return str(engine.get("current_phase")) == "enemy_turn" or bool(engine.get("is_demo_animating")) 		or bool(lab.call("_enemy_presentation_busy")) or not (lab.get("playback") as Dictionary).is_empty() or bool(lab.get("hud_cutin_hold"))


func _battle_state(lab: Node) -> Dictionary:
	var engine: Node = lab.get("engine")
	var units: Array = []
	for unit in (lab.get("queries").get("alive_units") as Array):
		units.append("%s %s (%d,%d)" % [str(unit.side), str(unit.unit_id), unit.grid_cell.x, unit.grid_cell.y])
	var active = engine.get("active_unit_state")
	return {
		"round": int(lab.get("current_round")),
		"phase": str(engine.get("current_phase")),
		"active": str(active.unit_id) if active != null else "",
		"selected": str(lab.get("selected")),
		"result": str(lab.get("battle_result")),
		"rejected_clicks": int(lab.get("rejected")),
		"units": units,
		# queue 50b: what the occlusion rule fades at the shot (tree instance indices of the terrain builder, prop node names)
		"faded_trees": (lab.get("terrain_field").call("occluding_trees") as Array) if lab.get("terrain_field") != null else [],
		"faded_props": lab.get_tree().get_nodes_in_group("battle3d_scenery_occluder").filter(func(n): return bool(n.get_meta("occluder_faded", false))).map(func(n): return str(n.name)),
		"occlusion_cells": (lab.call("scenery_touch_cells") as Array).map(func(c): return [c.x, c.y]),
	}


## Before the lab's own _process each frame: keep the asked focus / zoom (the shell's turn-start centring moves them).
func _hold_battle_camera() -> void:
	if not is_instance_valid(_hold_lab):
		return
	var wanted: Vector2 = _hold_options.get("focus", NO_FOCUS)
	if wanted != NO_FOCUS:
		_hold_lab.set("focus", Vector3(wanted.x, 0.0, wanted.y))
	if float(_hold_options.get("view_size", 0.0)) > 0.0:
		_hold_lab.set("zoom", float(_hold_options.view_size))


## --hud off, right before each draw (the HUD scripts set their own visibility while they run): every screen layer,
## the 3D action badges and the grid lines. Terrain, units, props and world marks stay.
func _hide_battle_hud() -> void:
	if not is_instance_valid(_hidden_hud_root):
		return
	_hide_layers(_hidden_hud_root)
	for key in ["action_badges", "grid_view"]:
		var node = _hold_lab.get(key) if is_instance_valid(_hold_lab) else null
		if node is Node3D:
			(node as Node3D).visible = false


func _hide_layers(node: Node) -> void:
	if node is CanvasLayer:
		(node as CanvasLayer).visible = false
	for child in node.get_children():
		_hide_layers(child)


## Queue 49 (section 11): `--camera C --guide` - one camera C picture of the board with the castle's reference points
## marked, and a .json with the screen pixel of those points and of every cell centre, for fitting a castle picture.
## Capture output only; nothing of it is in the game.
func _write_camera_guide(preview: Node3D, field: Node, options: Dictionary) -> void:
	options["units"] = false
	_apply_options(preview, field, options)
	var board = preview.get("board")
	var camera: Camera3D = preview.get("camera")
	var camera_id := str(options.camera)
	var pose := camera_pose(camera_id, options)
	camera.size = float(pose.size)
	camera.position = pose.position
	camera.look_at(pose.focus)
	for i in SETTLE_FRAMES:
		await process_frame
	var castle: Dictionary = (board.terrain_data as Dictionary).get("castle", {})
	var points: Array = []   # [name, world x, world z]
	if not castle.is_empty():
		var x0 := float(int(castle.columns[0])) * 3.0
		var x1 := float(int(castle.columns[1]) + 1) * 3.0
		var z0 := float(int(castle.rows[0])) * 3.0
		var z1 := float(int(castle.rows[1]) + 1) * 3.0
		points = [["castle_corner_nw", x0, z0], ["castle_corner_ne", x1, z0], ["castle_corner_sw", x0, z1], ["castle_corner_se", x1, z1],
			["castle_south_wall_foot", (x0 + x1) * 0.5, z1], ["east_gate_cell_5_4", (float(int(castle.gate[0])) + 0.5) * 3.0, (float(int(castle.gate[1])) + 0.5) * 3.0],
			["north_arrival_cell_2_3", 7.5, 10.5],
			# queue 50b section 5: the gate's threshold on the east wall line and the cell outside it, apart from the gate cell's centre
			["east_gate_threshold", x1, (float(int(castle.gate[1])) + 0.5) * 3.0], ["east_approach_cell_centre", x1 + 1.5, (float(int(castle.gate[1])) + 0.5) * 3.0]]
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var marked := {}
	for point in points:
		var world := Vector3(float(point[1]), float(board.height(float(point[1]), float(point[2]))), float(point[2]))
		var pixel: Vector2 = camera.unproject_position(world)
		marked[str(point[0])] = {"world_m": [world.x, world.y, world.z], "pixel": [snappedf(pixel.x, 0.1), snappedf(pixel.y, 0.1)]}
		var dot := ColorRect.new()
		dot.color = Color(1.0, 0.1, 0.1)
		dot.size = Vector2(9, 9)
		dot.position = pixel - Vector2(4.5, 4.5)
		layer.add_child(dot)
		var label := Label.new()
		label.text = str(point[0])
		label.add_theme_font_size_override("font_size", 14)
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		label.add_theme_constant_override("outline_size", 5)
		# the three gate points are ~25 px apart from the play camera: their labels go to three sides
		label.position = pixel + ({"east_gate_cell_5_4": Vector2(-150, -30), "east_gate_threshold": Vector2(-40, -34), "east_approach_cell_centre": Vector2(10, -14)} as Dictionary).get(str(point[0]), Vector2(8, -10))
		layer.add_child(label)
	var cells: Array = []
	for y in board.PLAY_SIZE.y:
		for x in board.PLAY_SIZE.x:
			var centre: Vector3 = board.world(Vector2i(x, y))
			var pixel: Vector2 = camera.unproject_position(centre)
			cells.append({"cell": [x, y], "terrain": str(board.terrain(Vector2i(x, y))), "pixel": [snappedf(pixel.x, 0.1), snappedf(pixel.y, 0.1)]})
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var out_dir := str(options.out)
	if out_dir.is_empty():
		out_dir = ProjectSettings.globalize_path("res://").path_join("../EASTWAR_battle3d_guides").simplify_path()
	DirAccess.make_dir_recursive_absolute(out_dir)
	var stem := "guide_castle_cam%s_%s" % [camera_id, str(options.board)]
	var saved := image.save_png(out_dir.path_join(stem + ".png"))
	var size: Vector2i = options.size
	var info := {
		"board": str(options.board), "camera": camera_id, "camera_values": {"yaw": float(CAMERAS[camera_id].yaw), "distance": float(CAMERAS[camera_id].distance), "height": float(CAMERAS[camera_id].height), "focus": [pose.focus.x, pose.focus.y, pose.focus.z], "size": pose.size, "pitch_degrees": snappedf(float(pose.pitch_degrees), 0.01)},
		"image_size": [image.get_width(), image.get_height()], "requested_size": [size.x, size.y],
		"pixel_origin": "top-left, x right, y down; pixel = the point's ground position (terrain height included)",
		"points": marked, "cells": cells, "godot": Engine.get_version_info().get("string", ""), "commit": _commit_hash(),
	}
	var file := FileAccess.open(out_dir.path_join(stem + ".json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(info, "  "))
	file.close()
	print("[BATTLE3D_CAPTURE] camera guide %s -> %s (%d points, %d cells)" % [str(options.board), out_dir.path_join(stem + ".png"), marked.size(), cells.size()])
	quit(0 if saved == OK else 1)


## Queue 44b: the two guide drawings + their .json (origin, size, axes, resolution, legend, commit).
func _write_guides(preview: Node, field: Node, options: Dictionary) -> void:
	var out_dir := str(options.out)
	if out_dir.is_empty():
		out_dir = ProjectSettings.globalize_path("res://").path_join("../EASTWAR_battle3d_guides").simplify_path()
	DirAccess.make_dir_recursive_absolute(out_dir)
	var board = preview.get("board")
	var center := Layers.play_center(field)
	var ok := true
	for kind in ["board", "outer"]:
		var stem: String = Layers.GUIDE_BOARD_FILE if kind == "board" else Layers.GUIDE_OUTER_FILE
		var image := Layers.draw_guide(kind, board, field, float(options.outer_size))
		var saved := image.save_png(out_dir.path_join(stem + ".png"))
		ok = ok and saved == OK
		var info := Layers.guide_info(kind, float(options.outer_size), center)
		info["outer_size_m"] = float(options.outer_size)
		info["bridge_ends_m"] = Layers.bridge_ends(field).map(func(e): return [[e[0].x, e[0].y], [e[1].x, e[1].y]])
		info["godot"] = Engine.get_version_info().get("string", "")
		info["commit"] = _commit_hash()
		var file := FileAccess.open(out_dir.path_join(stem + ".json"), FileAccess.WRITE)
		file.store_string(JSON.stringify(info, "  "))
		file.close()
		print("[BATTLE3D_CAPTURE] guide %s -> %s" % [kind, out_dir.path_join(stem + ".png")])
	quit(0 if ok else 1)


func _commit_hash() -> String:
	var output: Array = []
	var code := OS.execute("git", ["-C", ProjectSettings.globalize_path("res://"), "rev-parse", "HEAD"], output, true)
	return str(output[0]).strip_edges() if code == 0 and not output.is_empty() else "unknown"
