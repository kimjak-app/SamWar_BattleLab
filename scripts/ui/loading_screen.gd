extends CanvasLayer
## The curtain between two scenes: a random general introduces himself while the next scene loads (김작 2026-12-28:
## no black screen, a random general, something always moving). Autoload "LoadingScreen".
##
## travel(scenes, go): covers the screen, reads the scenes in the background so that the picture keeps moving, calls
## go() (the caller's own scene change) and lifts when the new scene can be played. Headless runs call go() at once.

const INTROS := "res://data/heroes/hero_intros.json"
const FACES := "res://assets/ui/worldmap/confirmed623/rev625/governor_%s.webp"
const PLACES := "res://assets/ui/loading/place_%d.webp"
const WORLDMAP := "res://WorldMap.tscn"
const PLACE_COUNT := 8
const BODY := preload("res://assets/ui/worldmap/confirmed623/rev625/Pretendard-SemiBold.otf")
const SERIF := preload("res://assets/font/noto_serif_kr/NotoSerifKR-Bold.otf")
const BLACK := preload("res://assets/font/noto_serif_kr/NotoSerifKR-Black.otf")
const EDGE := preload("res://assets/shaders/ui/loading_portrait_edge.gdshader")
const GOLD := Color("#d8b978")
const IVORY := Color("#fff6df")
const DESIGN := Vector2(1920, 1080)
const STORY := Vector2(740, 420)
const STORY_SIZE := 32
const SHORTEST := 3.0 ## seconds on screen, so that a fast machine does not flash it
const EACH := 9.0 ## then the next general, when the loading is long
const LONGEST := 60.0 ## a scene that never reports ready must not keep the player out

signal lifted

var allow_headless := false ## tests
var active := false
var shown_ids: Array[String] = [] ## this session's generals, so that nobody comes twice in a row
var _people: Dictionary = {}
var _page: Control
var _stage: Control
var _place: TextureRect
var _card: Control
var _face: TextureRect
var _bar: ColorRect
var _bar_width := 0.0
var _wait: Label
var _title := ""
var _time := 0.0 ## the picture's own clock; SHORTEST goes by the real one
var _card_time := 0.0
var _held: Array[Resource] = []


func _ready() -> void:
	layer = 120
	process_mode = PROCESS_MODE_ALWAYS
	set_process(false)
	set_process_input(false)


func travel(scenes: Array, go: Callable, title := "불러오는 중") -> void:
	if DisplayServer.get_name() == "headless" and not allow_headless:
		go.call()
		return
	if active: return
	active = true
	_title = title
	_time = 0.0
	var opened := Time.get_ticks_msec()
	_build()
	_next_general()
	set_process(true)
	set_process_input(true)
	var before := get_tree().current_scene
	var mode := before.process_mode if before != null else PROCESS_MODE_INHERIT
	if before != null: before.process_mode = PROCESS_MODE_DISABLED # nothing moves on behind the curtain
	var fade := create_tween()
	fade.tween_property(_page, "modulate:a", 1.0, .25).from(0.0)
	await fade.finished
	await _read(scenes)
	while _card_time < 1.0 and Time.get_ticks_msec() - opened < 2000: # the general has come in before the new scene takes the machine
		await get_tree().process_frame
	if is_instance_valid(before): before.process_mode = mode
	go.call()
	await _settled(before)
	while Time.get_ticks_msec() - opened < SHORTEST * 1000.0: await get_tree().process_frame
	var out := create_tween()
	out.tween_property(_page, "modulate:a", 0.0, .45)
	await out.finished
	_page.queue_free()
	_page = null
	_held.clear()
	active = false
	set_process(false)
	set_process_input(false)
	lifted.emit()


## Back to the worldmap from a battle.
func go_home(go: Callable) -> void:
	travel([WORLDMAP], go, "월드맵으로 돌아가는 중")


## The big files on another thread; the scene change then finds them in memory.
func _read(paths: Array) -> void:
	var waiting: Array[String] = []
	for path in paths:
		if ResourceLoader.exists(str(path)) and ResourceLoader.load_threaded_request(str(path)) == OK: waiting.append(str(path))
	while not waiting.is_empty():
		for path in waiting.duplicate():
			var state := ResourceLoader.load_threaded_get_status(path)
			if state == ResourceLoader.THREAD_LOAD_IN_PROGRESS: continue
			waiting.erase(path)
			if state == ResourceLoader.THREAD_LOAD_LOADED: _held.append(ResourceLoader.load_threaded_get(path))
		await get_tree().process_frame


func _settled(before: Node) -> void:
	var start := Time.get_ticks_msec()
	var frames := 0
	while Time.get_ticks_msec() - start < LONGEST * 1000.0:
		await get_tree().process_frame
		frames += 1
		var scene := get_tree().current_scene
		if is_instance_valid(before) and scene == before:
			if frames > 30: return # the change was refused; the caller has said why
			continue
		if scene == null: continue
		var lab: Variant = scene.get("lab")
		if lab is Node and is_instance_valid(lab) and "ready_for_input" in lab and not lab.ready_for_input: continue
		break
	for i in 6: await get_tree().process_frame # the first heavy frames stay behind the curtain


func _input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	delta = minf(delta, .05) # after a long frame the picture goes on from where it was
	_time += delta
	_card_time += delta
	if get_index() != get_parent().get_child_count() - 1: get_parent().move_child(self, -1) # first to see the input
	var view := get_viewport().get_visible_rect().size
	_page.size = view
	var ratio := minf(view.x / DESIGN.x, view.y / DESIGN.y)
	_stage.scale = Vector2.ONE * ratio
	_stage.position = (view - DESIGN * ratio) * .5
	var zoom := maxf(view.x / 1920.0, view.y / 1080.0) * (1.08 + .05 * sin(_time * .16))
	_place.size = DESIGN * zoom
	_place.position = (view - _place.size) * .5 + Vector2(sin(_time * .22), cos(_time * .17)) * view * .022
	var breath := 1.0 + .012 * sin(_card_time * .9) + .004 * minf(_card_time, EACH)
	_face.scale = Vector2.ONE * breath
	_face.position.x = 70.0 + 10.0 * sin(_card_time * .45)
	_bar.position.x = fmod(_time * 520.0, _bar_width + 260.0) - 260.0
	_wait.text = _title + ".".repeat(1 + int(_time * 2.0) % 3)
	if _card_time > EACH: _next_general()


func _people_ready() -> Array:
	if _people.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(INTROS))
		var all: Dictionary = parsed.get("heroes", {}) if parsed is Dictionary else {}
		for id in all:
			if ResourceLoader.exists(FACES % id): _people[id] = all[id]
	return _people.keys()


func pick() -> String:
	var ids := _people_ready().filter(func(id): return id not in shown_ids)
	if ids.is_empty():
		shown_ids.clear()
		ids = _people_ready()
	var id := str(ids.pick_random()) if not ids.is_empty() else ""
	shown_ids.append(id)
	return id


## Lines that break between words: the engine breaks Korean after any syllable.
static func by_words(text: String, font: Font, font_size: int, width: float) -> String:
	var lines: Array[String] = [""]
	for word in text.split(" ", false):
		var longer := (lines[-1] + " " + word).strip_edges()
		if lines[-1] == "" or font.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= width: lines[-1] = longer
		else: lines.append(word)
	return "\n".join(lines)


func _build() -> void:
	_page = Control.new()
	_page.mouse_filter = Control.MOUSE_FILTER_STOP
	_page.modulate.a = 0.0
	_page.size = get_viewport().get_visible_rect().size
	add_child(_page)
	var back := ColorRect.new()
	back.color = Color("#0b1418")
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	_page.add_child(back)
	_place = TextureRect.new()
	_place.texture = load(PLACES % (randi() % PLACE_COUNT))
	_place.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_page.add_child(_place)
	_shade(Vector2(0, .5), Vector2(1, .5), [Color(.02, .05, .06, .12), Color(.02, .05, .06, .62), Color(.02, .05, .06, .78)])
	_shade(Vector2(.5, 0), Vector2(.5, 1), [Color(0, .02, .03, .45), Color(0, 0, 0, 0), Color(0, .02, .03, .8)])
	_embers()
	_stage = Control.new()
	_stage.size = DESIGN
	_page.add_child(_stage)
	var line := ColorRect.new()
	line.position = Vector2(960, 1000)
	line.size = Vector2(840, 3)
	line.color = Color(GOLD, .22)
	line.clip_contents = true
	_stage.add_child(line)
	_bar_width = line.size.x
	_bar = ColorRect.new()
	_bar.size = Vector2(260, 3)
	_bar.color = GOLD
	line.add_child(_bar)
	_wait = _text(_stage, "", Vector2(960, 952), Vector2(840, 36), 22, Color("#cbbd98"), BODY)


func _shade(from: Vector2, to: Vector2, colors: Array) -> void:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, .5, 1.0])
	ramp.colors = PackedColorArray(colors)
	var texture := GradientTexture2D.new()
	texture.gradient = ramp
	texture.fill_from = from
	texture.fill_to = to
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_page.add_child(rect)


func _embers() -> void:
	var glow := Gradient.new()
	glow.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var dot := GradientTexture2D.new()
	dot.gradient = glow
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(.5, .5)
	dot.fill_to = Vector2(.5, 0)
	dot.width = 16
	dot.height = 16
	var life := Gradient.new()
	life.offsets = PackedFloat32Array([0.0, .2, .75, 1.0])
	life.colors = PackedColorArray([Color(1, .72, .35, 0), Color(1, .72, .35, .75), Color(1, .55, .25, .5), Color(1, .4, .2, 0)])
	var sparks := CPUParticles2D.new()
	sparks.texture = dot
	sparks.amount = 46
	sparks.lifetime = 7.0
	sparks.preprocess = 6.0
	sparks.position = Vector2(_page.size.x * .5, _page.size.y + 20.0)
	sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	sparks.emission_rect_extents = Vector2(_page.size.x * .55, 10)
	sparks.direction = Vector2(.35, -1)
	sparks.spread = 18.0
	sparks.gravity = Vector2(6, -8)
	sparks.initial_velocity_min = 50.0
	sparks.initial_velocity_max = 150.0
	sparks.scale_amount_min = .15
	sparks.scale_amount_max = .55
	sparks.color_ramp = life
	_page.add_child(sparks)


func _next_general() -> void:
	var id := pick()
	_card_time = 0.0
	if is_instance_valid(_card):
		var old := _card
		var leave := create_tween().set_parallel()
		leave.tween_property(old, "modulate:a", 0.0, .35)
		leave.tween_property(old, "position:x", -60.0, .35)
		leave.chain().tween_callback(old.queue_free)
	_card = Control.new()
	_card.size = DESIGN
	_stage.add_child(_card)
	var who: Dictionary = _people.get(id, {})
	var sign := str(who.get("hanja", "")).left(4)
	var ghost := _text(_card, sign, Vector2(900, 60), Vector2(980, 420), 270 if sign.length() < 4 else 215, Color(GOLD, .055), BLACK, HORIZONTAL_ALIGNMENT_RIGHT)
	_face = TextureRect.new()
	_face.texture = load(FACES % id) if id != "" else null
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_face.size = Vector2(795, 1060)
	_face.position = Vector2(70, 30)
	_face.pivot_offset = Vector2(397, 1060)
	_face.material = ShaderMaterial.new()
	_face.material.shader = EDGE
	_card.add_child(_face)
	var words := Control.new()
	words.size = DESIGN
	_card.add_child(words)
	var from := " · ".join([str(who.get("region", "")), str(who.get("faction", ""))].filter(func(part): return part != ""))
	_text(words, from, Vector2(960, 312), Vector2(840, 40), 26, GOLD, BODY)
	var name_label := _text(words, str(who.get("name", "")), Vector2(956, 352), Vector2(860, 110), 78, IVORY, BLACK)
	var wide := name_label.get_theme_font("font").get_string_size(name_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 78).x
	if wide < 560.0: _text(words, str(who.get("hanja", "")), Vector2(984 + wide, 384), Vector2(400, 64), 34, Color(GOLD, .85), SERIF)
	var rule := ColorRect.new()
	rule.position = Vector2(960, 478)
	rule.color = Color(GOLD, .7)
	rule.size = Vector2(0, 2)
	words.add_child(rule)
	var story := _text(words, "", Vector2(960, 508), STORY, STORY_SIZE, Color("#f1ead8"), BODY)
	story.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	story.autowrap_mode = TextServer.AUTOWRAP_WORD
	story.text = by_words(str(who.get("text", "")), BODY, STORY_SIZE, STORY.x) # after the wrapping: before it the label would grow to one long line
	story.add_theme_constant_override("line_spacing", 13)
	var enter := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	enter.tween_property(_face, "modulate:a", 1.0, .6).from(0.0)
	enter.tween_property(_card, "position:x", 0.0, .8).from(-70.0)
	enter.tween_property(words, "position:x", 0.0, .8).from(130.0)
	enter.tween_property(words, "modulate:a", 1.0, .7).from(0.0)
	enter.tween_property(rule, "size:x", 840.0, 1.1)
	enter.tween_property(ghost, "position:x", 860.0, EACH).from(940.0).set_trans(Tween.TRANS_LINEAR)


func _text(parent: Node, text: String, at: Vector2, dims: Vector2, font_size: int, color: Color, font: Font, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = text
	label.position = at
	label.size = dims
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, .7 * color.a))
	label.add_theme_constant_override("shadow_offset_y", 2)
	parent.add_child(label)
	return label
