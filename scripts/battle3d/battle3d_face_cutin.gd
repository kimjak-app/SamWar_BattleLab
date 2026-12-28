extends CanvasLayer
# The unique-skill cut-in of every general, unless a video is marked "featured" in its registry entry: a blade of light cuts the screen, a band opens along the
# cut, the see-through portrait rushes in with the wind, the general says the line, and the skill's name strikes.
# Lines and face positions: data/cutin/hero_face_cutins.json. Drawing only: nothing is read from the battle.
const Portraits := preload("res://scripts/worldmap_hero_portrait_helper.gd")
const Registry := preload("res://scripts/ui/cutin/korea_mvp_hero_cutin_registry.gd") # the same general under the engine's older id
const BAND_SHADER := preload("res://assets/shaders/ui/face_cutin_band.gdshader")
const DATA_PATH := "res://data/cutin/hero_face_cutins.json"
const LINE_FONT := preload("res://assets/font/noto_serif_kr/NotoSerifKR-SemiBold.otf")
const NAME_FONT := preload("res://assets/font/noto_serif_kr/NotoSerifKR-Bold.otf")
const TITLE_FONT := preload("res://assets/font/noto_serif_kr/NotoSerifKR-Black.otf")
const CREAM := Color("f4ecd8")
const GOLD := Color("e9cf8f")
const ALLY := [Color("060e1c"), Color("1d4274"), Color("8fb8ea")]
const ENEMY := [Color("190607"), Color("7a221d"), Color("f0937c")]
# Seconds of real time, whatever the battle speed is.
const OPEN_AT := 0.10
const FACE_AT := 0.12
const FACE_IN := 0.20
const LINE_AT := 0.44
const LINE_SEC := 0.75
const STRIKE_AT := 1.85
const STRIKE_IN := 0.11
const CLOSE_AT := 3.10
const DURATION := 3.40
const LONGEST_WAIT := 1.5 # how long the skill's name stays for a battle that is not ready to show the blow yet
const SLOPE := -0.105 # the cut rises to the right (enemy: to the left)
const BAND := 500.0
const FACE_HEIGHT := 292.0
const MAX_SCALE := 1.35
const LINE_WIDTH := 980.0
static var _data := {}
var playing := false
var seconds := 0.0
var battle_ready := true # the shell says when the blow can follow; until then the name stays instead of an empty pause
var _waited := 0.0
var _wind := 0.0
var _frames := 0
var _hero := ""
var _name := ""
var _line := ""
var _skill := ""
var _enemy := false
var _face := [0.51, 0.285, 0.23]
var _portrait: Texture2D
var _top_cut := false
var _struck := false
var _closed := false
var _band: Control
var _ink: Control
var k := 1.0
var view := Vector2(1920, 1080)

static func data_for(hero_id: String) -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		_data = parsed.get("heroes", {}) if parsed is Dictionary else {"": {}}
	return (_data.get(Registry.canonicalize_hero_id(hero_id), {}) as Dictionary).duplicate(true)

static func shown_skill(hero_id: String, skill: Dictionary, at_sea: bool) -> Dictionary:
	# A general whose skill goes by another name on land (김작: 이순신 is 학익진 at sea, 일휘소탕 on land). The name only: the effect is the same.
	var land: Dictionary = data_for(hero_id).get("land", {})
	var name := str(land.get("skill", ""))
	if at_sea or name == "" or str(land.get("of", "")) not in [str(skill.get("name", "")), str(skill.get("display_name", ""))]: return skill # only that one skill
	var shown := skill.duplicate(true)
	shown["name"] = name
	shown["display_name"] = name
	shown["toast_text"] = name + "!"
	return shown

static func portrait_for(hero_id: String) -> Texture2D:
	# Only a see-through picture: a square one with its wall would show as a box.
	var path: String = Portraits.get_hero_large_portrait_path({"hero_id": hero_id})
	return load(path) as Texture2D if path.contains("/governor_") or path.contains("portraits_cutout") else null

func _init() -> void:
	layer = 9
	visible = false

func _ready() -> void:
	_band = Control.new()
	_band.name = "Band"
	var material := ShaderMaterial.new()
	material.shader = BAND_SHADER
	_band.material = material
	_band.draw.connect(_draw_band)
	_ink = Control.new()
	_ink.name = "Ink"
	_ink.draw.connect(_draw_ink)
	for c: Control in [_band, _ink]:
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
	set_process(false)

func play(hero_id: String, hero_name: String, skill_name: String, enemy: bool, at_sea := false) -> bool:
	var data := data_for(hero_id)
	if not at_sea and data.has("land"): data.merge(data.land, true)
	var texture := portrait_for(hero_id)
	if data.is_empty() or texture == null: return false
	_hero = hero_id
	_name = hero_name
	_line = str(data.get("line", ""))
	_skill = skill_name
	_enemy = enemy
	_face = data.get("face", _face)
	_portrait = texture
	_top_cut = Portraits.large_portrait_top_y(texture, 1.0, 0.0) == 0.0
	seconds = 0.0
	battle_ready = true
	_waited = 0.0
	_wind = 0.0
	_frames = 0
	_struck = false
	_closed = false
	playing = true
	visible = true
	set_process(true)
	GameAudio.play_sfx("cutin_in", true)
	_refresh()
	return true

func stop() -> void:
	playing = false
	visible = false
	_portrait = null
	set_process(false)

func finished() -> bool:
	return not playing or seconds >= DURATION

func _process(delta: float) -> void:
	# The first two frames still carry the time before the cut-in and of loading the picture: they must not swallow the entry.
	_frames += 1
	var step := minf(delta / maxf(Engine.time_scale, 0.01), 0.1 if _frames > 2 else 1.0 / 60.0)
	_wind += step
	if not battle_ready and seconds + step >= CLOSE_AT - 0.05 and seconds < CLOSE_AT and _waited < LONGEST_WAIT: _waited += step
	else: seconds += step
	if not _struck and seconds >= STRIKE_AT:
		_struck = true
		GameAudio.play_sfx("skill_strike", true)
	if not _closed and seconds >= CLOSE_AT - 0.04:
		_closed = true
		GameAudio.play_sfx("cutin_out", true)
	_refresh()

func _refresh() -> void:
	view = _ink.get_viewport_rect().size
	k = minf(view.x / 1920.0, view.y / 1080.0)
	var tone: Array = ENEMY if _enemy else ALLY
	var material := _band.material as ShaderMaterial
	material.set_shader_parameter("seconds", _wind)
	material.set_shader_parameter("dark", tone[0])
	material.set_shader_parameter("lit", tone[1])
	material.set_shader_parameter("spark", tone[2])
	material.set_shader_parameter("flow", 1.0 if _enemy else -1.0)
	material.set_shader_parameter("flash", _pulse(STRIKE_AT, 0.30) * 0.75 + _pulse(FACE_AT + FACE_IN * 0.5, 0.18) * 0.35)
	_band.queue_redraw()
	_ink.queue_redraw()

static func _out(t: float, power := 4.0) -> float: # fast start, soft end
	return 1.0 - pow(1.0 - clampf(t, 0.0, 1.0), power)

static func _in(t: float, power := 3.0) -> float:
	return pow(clampf(t, 0.0, 1.0), power)

func _pulse(at: float, length: float) -> float: # 1 at `at`, gone after `length`
	return 0.0 if seconds < at else pow(maxf(0.0, 1.0 - (seconds - at) / length), 2.0)

func _closing() -> float:
	return _in((seconds - CLOSE_AT) / (DURATION - CLOSE_AT), 2.2)

func _shake() -> Vector2:
	var power := _pulse(STRIKE_AT, 0.34) * 16.0 + _pulse(FACE_AT + FACE_IN * 0.7, 0.16) * 7.0
	return Vector2(sin(seconds * 97.0), cos(seconds * 83.0)) * power * k

func _half() -> float: # half the band's height now
	var open := _out((seconds - OPEN_AT) / 0.20)
	var beat := 1.0 + 0.10 * _pulse(STRIKE_AT, 0.40)
	return BAND * 0.5 * k * open * beat * (1.0 - _closing())

func _mid(x: float) -> float: # the cut's height at x
	var slope := SLOPE * (-1.0 if _enemy else 1.0)
	return view.y * 0.52 + (x - view.x * 0.5) * slope

func _draw_band() -> void:
	var shade := _out(seconds / 0.16) * (1.0 - _closing())
	var c := _band
	# the whole battle darkens; COLOR.r tells the shader which part this is
	c.draw_rect(Rect2(Vector2.ZERO, view), Color(0, 0, 0, 0.60 * shade))
	var half := _half()
	if half < 1.0: return
	var o := _shake()
	var points := PackedVector2Array([Vector2(-60, _mid(-60) - half), Vector2(view.x + 60, _mid(view.x + 60) - half), Vector2(view.x + 60, _mid(view.x + 60) + half), Vector2(-60, _mid(-60) + half)])
	for i in 4: points[i] += o
	c.draw_polygon(points, PackedColorArray([Color(1, 0, 0, 0.97)]), PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]))

func _draw_ink() -> void:
	var c := _ink
	var tone: Array = ENEMY if _enemy else ALLY
	var o := _shake()
	var half := _half()
	if half >= 1.0:
		_draw_edge(c, tone, -half, o)
	_draw_blade(c, tone, 1) # the closing cut stays behind the face
	_draw_portrait(half, o)
	if half >= 1.0: _draw_edge(c, tone, half, o) # over the body, which ends here
	_draw_blade(c, tone, 0)
	_draw_words(c, tone, o)
	_draw_strike(c, tone, o)

func _draw_edge(c: Control, tone: Array, offset: float, o: Vector2) -> void: # a hot line with its glow
	var a := Vector2(-60, _mid(-60) + offset) + o
	var b := Vector2(view.x + 60, _mid(view.x + 60) + offset) + o
	_glow(c, a, b, 26.0, Color(tone[2], 0.30))
	c.draw_line(a, b, Color(1.0, 0.97, 0.9, 0.95), 3.0 * k, true)

func _glow(c: Control, a: Vector2, b: Vector2, width: float, color: Color) -> void:
	var n := (b - a).orthogonal().normalized() * width * k
	var clear := Color(color, 0.0)
	c.draw_polygon(PackedVector2Array([a - n, b - n, b, a]), PackedColorArray([clear, clear, color, color]))
	c.draw_polygon(PackedVector2Array([a, b, b + n, a + n]), PackedColorArray([color, color, clear, clear]))

func _draw_blade(c: Control, tone: Array, pass_index: int) -> void:
	# The cut itself: a needle of light that crosses the screen before the band opens, and once more when it closes.
	var t := seconds / 0.20 if pass_index == 0 else (seconds - (DURATION - 0.14)) / 0.14
	if t <= 0.0 or t >= 1.0: return
	var head := _out(t, 2.6) * 1.35
	var tail := _in(t, 1.6) * 1.2
	var x0 := (tail - 0.05) * view.x
	var x1 := (head - 0.05) * view.x
	if _enemy:
		x0 = view.x - x0
		x1 = view.x - x1
	var a := Vector2(x0, _mid(x0))
	var b := Vector2(x1, _mid(x1))
	var width := (1.0 - t * 0.6) * 11.0 * k
	var n := (b - a).orthogonal().normalized() * width
	var clear := Color(tone[2], 0.0)
	var warm := Color(tone[2], 0.60 * (1.0 - t))
	for way in [-1.0, 1.0]: # the glow thins out to both ends like the needle
		var top: Vector2 = a.lerp(b, 0.65) + n * way * 7.0
		c.draw_polygon(PackedVector2Array([a, top, a.lerp(b, 0.65)]), PackedColorArray([clear, clear, warm]))
		c.draw_polygon(PackedVector2Array([a.lerp(b, 0.65), top, b]), PackedColorArray([warm, clear, clear]))
	c.draw_polygon(PackedVector2Array([a, a.lerp(b, 0.7) - n, b, a.lerp(b, 0.7) + n]), PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color.WHITE]))

func _draw_portrait(half: float, o: Vector2) -> void:
	if _portrait == null or seconds < FACE_AT or half < 1.0: return
	var side := 1.0 if _enemy else -1.0
	var size := _portrait.get_size()
	var enter := _out((seconds - FACE_AT) / FACE_IN, 3.4)
	var life := clampf((seconds - FACE_AT) / (CLOSE_AT - FACE_AT), 0.0, 1.0)
	var fit := minf(FACE_HEIGHT / (float(_face[2]) * size.y), MAX_SCALE) * k * (1.0 + 0.045 * life + 0.05 * _pulse(STRIKE_AT, 0.40))
	var target := Vector2(view.x * (0.5 + side * 0.235), 0.0)
	target.x += side * lerpf(-14.0, 26.0, life) * k # never quite still
	target.y = _mid(target.x) - 46.0 * k
	var away := side * (view.x * 0.62 * (1.0 - enter) + view.x * 0.75 * _closing())
	# what it leaves behind while it rushes: three fading shapes
	var speed := (1.0 - enter) + _closing()
	for ghost in [3, 2, 1, 0]:
		if ghost > 0 and speed < 0.015: continue
		var at := target + Vector2(away + side * ghost * speed * 230.0 * k, 0) + o
		var color := Color.WHITE if ghost == 0 else Color(0.75, 0.85, 1.0, 0.30 / ghost)
		_draw_person(_ink, at, size, fit, half, o, color)

func _draw_person(c: Control, face_at: Vector2, size: Vector2, fit: float, half: float, o: Vector2, color: Color) -> void:
	# The head may rise out of the band; the body ends at the band's lower edge. The picture's own sides (and its top,
	# when the art is cut there) fade instead of ending in a straight line.
	var origin := face_at - Vector2(float(_face[0]) * size.x, float(_face[1]) * size.y) * fit
	var xs := [0.0, 0.10, 0.90, 1.0]
	for i in 3:
		var tops := []
		var lows := []
		for x: float in [xs[i], xs[i + 1]]:
			var px := origin.x + x * size.x * fit
			tops.append(Vector2(px, origin.y))
			lows.append(Vector2(px, minf(origin.y + size.y * fit, _mid(px) + half + o.y)))
		if lows[0].y <= tops[0].y + 2.0 or lows[1].y <= tops[1].y + 2.0: continue
		var alpha := [0.0 if i == 0 else 1.0, 0.0 if i == 2 else 1.0]
		var bands := [0.0, 0.10, 1.0] if _top_cut else [0.0, 1.0]
		for j in bands.size() - 1:
			var points := PackedVector2Array()
			var uvs := PackedVector2Array()
			var colors := PackedColorArray()
			for corner in [[0, j], [1, j], [1, j + 1], [0, j + 1]]:
				var p: Vector2 = (tops[corner[0]] as Vector2).lerp(lows[corner[0]], bands[corner[1]])
				points.append(p)
				uvs.append((p - origin) / (size * fit))
				colors.append(Color(color, color.a * alpha[corner[0]] * (0.0 if _top_cut and corner[1] == 0 else 1.0)))
			c.draw_polygon(points, colors, uvs, _portrait)

func _words_x() -> float: # the middle of the words: the side the general is not on
	return view.x * (0.5 + (-0.185 if _enemy else 0.185))

func _write(c: Control, font: Font, text: String, centre: Vector2, size: float, color: Color, outline := 8.0, stretch := 1.0) -> void:
	var px := maxi(1, roundi(size * k))
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var tilt := atan(SLOPE * (-1.0 if _enemy else 1.0))
	c.draw_set_transform(centre, tilt, Vector2.ONE * stretch)
	var at := Vector2(-width * 0.5, px * 0.36)
	c.draw_string_outline(font, at + Vector2(0, 3.0 * k), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, maxi(1, roundi(outline * k)), Color(0.02, 0.03, 0.05, 0.75 * color.a))
	c.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
	c.draw_set_transform(Vector2.ZERO)

func _wrap(font: Font, text: String, size: float, most: float) -> PackedStringArray:
	# One line if it fits; else two: after a comma or a full stop when both halves fit there, else where they are closest.
	var px := roundi(size * k)
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= most: return PackedStringArray([text])
	var words := text.split(" ")
	var best := PackedStringArray([text])
	var least := INF
	for i in range(1, words.size()):
		var a := " ".join(words.slice(0, i))
		var b := " ".join(words.slice(i))
		var wide := maxf(font.get_string_size(a, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x, font.get_string_size(b, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
		if wide <= most and a.right(1) in [",", ".", "!", "?"]: wide -= most # a breath in the sentence wins
		if wide < least:
			least = wide
			best = PackedStringArray([a, b])
	return best

func _at_words(offset: float, o: Vector2) -> Vector2:
	var x := _words_x()
	return Vector2(x, _mid(x) + offset * k) + o

func _draw_words(c: Control, tone: Array, o: Vector2) -> void:
	var gone := 1.0 - _in((seconds - CLOSE_AT) / 0.14, 1.0)
	if seconds < LINE_AT - 0.10 or gone <= 0.0: return
	var rise := _out((seconds - STRIKE_AT + 0.10) / 0.16, 3.0) # the line steps up to make room for the skill's name
	var lines := _wrap(LINE_FONT, _line, 64.0, LINE_WIDTH * k)
	var size := lerpf(64.0, 46.0, rise)
	var step := size * 1.32
	var middle := lerpf(30.0, -(80.0 + 16.0 * lines.size()), rise)
	var name_in := _out((seconds - LINE_AT + 0.10) / 0.18)
	var name_y := middle - step * (lines.size() - 1) * 0.5 - lerpf(84.0, 54.0, rise)
	var from := Vector2((-1.0 if _enemy else 1.0) * 90.0 * k * (1.0 - name_in), 0)
	_write(c, NAME_FONT, _name, _at_words(name_y, o) + from, lerpf(42.0, 34.0, rise), Color(tone[2].lerp(Color.WHITE, 0.35), name_in * gone), 7.0)
	var total := maxi(1, _line.length())
	var said := int(ceil(clampf((seconds - LINE_AT) / LINE_SEC, 0.0, 1.0) * total))
	for i in lines.size():
		var full: String = lines[i]
		var shown := mini(said, full.length())
		said -= full.length()
		if shown <= 0: break
		var px := roundi(size * k)
		var missing := LINE_FONT.get_string_size(full, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x - LINE_FONT.get_string_size(full.left(shown), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var tilt := Vector2.RIGHT.rotated(atan(SLOPE * (-1.0 if _enemy else 1.0)))
		_write(c, LINE_FONT, full.left(shown), _at_words(middle + (i - (lines.size() - 1) * 0.5) * step, o) - tilt * missing * 0.5, size, Color(CREAM, gone), 8.0)

func _draw_strike(c: Control, tone: Array, o: Vector2) -> void:
	if seconds < STRIKE_AT: return
	var gone := 1.0 - _in((seconds - CLOSE_AT) / 0.16, 1.0)
	if gone <= 0.0: return
	var t := _out((seconds - STRIKE_AT) / STRIKE_IN, 2.0)
	var at := _at_words(76.0, o)
	# rays of the blow behind the name
	var burst := _pulse(STRIKE_AT + 0.02, 0.45)
	if burst > 0.0:
		for i in 22:
			var angle := TAU * (i + 0.37 * sin(i * 12.9)) / 22.0
			var way := Vector2(cos(angle), sin(angle) * 0.55)
			var a := at + way * (170.0 + 330.0 * (1.0 - burst)) * k
			var b := a + way * (190.0 + 170.0 * absf(sin(i * 7.7))) * k
			var n := way.orthogonal().normalized() * (5.0 + 4.0 * absf(cos(i * 3.1))) * k * burst
			c.draw_colored_polygon(PackedVector2Array([a - n, b, a + n]), Color(tone[2].lerp(Color.WHITE, 0.6), 0.75 * burst))
	var size := 148.0
	var most := view.x * 0.44
	var width := TITLE_FONT.get_string_size(_skill, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(size * k)).x
	if width > most: size *= most / width
	var hot := _pulse(STRIKE_AT, 0.32)
	_write(c, TITLE_FONT, _skill, at, size, Color(GOLD.lerp(Color.WHITE, hot), t * gone), 16.0, lerpf(2.1, 1.0, t))
	if hot > 0.05 and t >= 1.0: # its echo runs out past the letters
		_write(c, TITLE_FONT, _skill, at, size, Color(1, 1, 1, 0.28 * hot * gone), 0.0, 1.0 + 0.35 * (1.0 - hot))
	c.draw_rect(Rect2(Vector2.ZERO, view), Color(1, 1, 1, 0.34 * _pulse(STRIKE_AT, 0.14)))
