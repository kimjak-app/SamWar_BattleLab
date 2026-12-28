extends Control

const WORLD_MAP_SCENE := "res://WorldMap.tscn"
const TITLE_MENU := preload("res://scripts/ui/title_menu_640.gd")
var title_menu:Control
var back_button:Button
var _picking:=false

const BODY := preload("res://assets/ui/worldmap/confirmed623/rev625/Pretendard-Bold.otf")
const SERIF := preload("res://assets/font/noto_serif_kr/NotoSerifKR-Bold.otf")
const BLACK := preload("res://assets/font/noto_serif_kr/NotoSerifKR-Black.otf")
const CRAFT := "res://assets/ui/worldmap/crafted/"
const FACES := "res://assets/ui/worldmap/confirmed623/rev625/"
const GOLD := Color("#c0a56a")
const IVORY := Color("#fff6df")
const MUTED := Color("#a8b8b9")
const CARD := Vector2(408, 700)
## Button -> the faction it starts, in the order of the cards from left to right.
const CARDS := {"HanseongButton": "player", "PyongyangButton": "goguryeo", "GyeongjuButton": "silla", "SabiButton": "baekje_faction"}

func _get_game_session() -> Node:
	return get_node_or_null("/root/GameSession")

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_build_pick()
	title_menu=TITLE_MENU.new();title_menu.host=self;add_child(title_menu)
	resized.connect(_layout_title);_show_title()

func _text(parent: Node, text: String, at: Vector2, dims: Vector2, font_size: int, color: Color, font: Font, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = text
	label.position = at
	label.size = dims
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, .75))
	label.add_theme_constant_override("shadow_offset_y", 2)
	parent.add_child(label)
	return label

func _box(fill: Color, line: Color, radius: int, width := 1) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = line
	box.set_border_width_all(width)
	box.set_corner_radius_all(radius)
	return box

## One tall card per country: the ruler, the crest, the start city and who serves there. A click starts the game.
func _build_pick() -> void:
	var page: Control = $Panel/Margin/VBox
	_text(page, "어느 나라를 이끌까", Vector2(96, 62), Vector2(900, 70), 50, Color("#ffe3a3"), BLACK)
	_text(page, "고른 나라를 직접 다스립니다. 다른 나라는 스스로 움직입니다.", Vector2(98, 134), Vector2(1000, 36), 22, MUTED, BODY)
	var placement: Dictionary = {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/worldmap/placement_a_runtime.json"))
	if parsed is Dictionary:
		for city in parsed.get("cities", []): placement[str(city.city_id)] = city
	var people: Dictionary = {}
	parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/heroes/generated/hero_base_stats.json"))
	if parsed is Dictionary:
		for hero in parsed.get("heroes", []): people[str(hero.hero_id)] = str(hero.display_name)
	var starts: Dictionary = _get_game_session().STARTS
	var index := 0
	for key in CARDS:
		var faction: String = CARDS[key]
		var start: Dictionary = starts[faction]
		var card: Button = page.get_node(key)
		card.position = Vector2(96 + index * (CARD.x + 32), 214)
		card.size = CARD
		card.clip_contents = true
		card.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		card.add_theme_stylebox_override("normal", _box(Color(.035, .085, .10, .82), Color(.62, .53, .33, .55), 10))
		card.add_theme_stylebox_override("hover", _box(Color(.07, .15, .17, .92), Color("#e9cd88"), 10, 2))
		card.add_theme_stylebox_override("pressed", _box(Color(.20, .17, .10, .95), Color("#e9cd88"), 10, 2))
		card.add_theme_stylebox_override("focus", _box(Color(0, 0, 0, 0), Color("#e9cd88"), 10, 2))
		var ruler_id := WorldMapFactionNames.ruler_hero_id(faction)
		var path := FACES + ("monarch_yi_seong_gye.webp" if faction == "player" else "governor_" + ruler_id + ".webp")
		if ResourceLoader.exists(path):
			var ruler := TextureRect.new()
			ruler.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ruler.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ruler.mouse_filter = MOUSE_FILTER_IGNORE
			ruler.texture = load(path)
			# Yi Seong-gye's picture is cropped at the sleeve: shown a little larger, the crop lies outside the card.
			ruler.position = Vector2(-20, 8) if faction == "player" else Vector2(4, 22)
			ruler.size = Vector2(474, 632) if faction == "player" else Vector2(400, 533)
			var shader := Shader.new()
			shader.code = "shader_type canvas_item;void fragment(){vec4 c=COLOR;c.a*=1.0-smoothstep(.58,.92,UV.y);COLOR=c;}"
			var fade := ShaderMaterial.new()
			fade.shader = shader
			ruler.material = fade
			card.add_child(ruler)
		var crest := TextureRect.new()
		crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		crest.mouse_filter = MOUSE_FILTER_IGNORE
		crest.texture = load(CRAFT + "crest_" + faction + ".png")
		crest.position = Vector2(28, 446)
		crest.size = Vector2(92, 92)
		card.add_child(crest)
		_text(card, str(start.faction_label), Vector2(136, 440), Vector2(250, 62), 46, IVORY, BLACK)
		_text(card, "군주 " + WorldMapFactionNames.ruler_label(faction), Vector2(138, 498), Vector2(250, 34), 21, Color("#ffe3a3"), SERIF)
		var line := ColorRect.new()
		line.color = Color(.75, .65, .39, .5)
		line.position = Vector2(28, 556)
		line.size = Vector2(352, 1.5)
		line.mouse_filter = MOUSE_FILTER_IGNORE
		card.add_child(line)
		var names := PackedStringArray()
		for hero_id in (placement.get(str(start.city_id), {}) as Dictionary).get("stationed", []):
			if hero_id != ruler_id and people.has(str(hero_id)): names.append(people[str(hero_id)])
		_text(card, "시작 도시", Vector2(28, 570), Vector2(110, 32), 18, MUTED, BODY)
		_text(card, str(start.label), Vector2(138, 570), Vector2(240, 32), 21, IVORY, BODY)
		_text(card, "장수", Vector2(28, 606), Vector2(110, 32), 18, MUTED, BODY)
		var lines := PackedStringArray()      # three names a line, never broken inside a name
		for at in range(0, names.size(), 3): lines.append(", ".join(names.slice(at, at + 3)))
		var who := _text(card, "\n".join(lines), Vector2(138, 608), Vector2(246, 74), 19, IVORY, BODY)
		who.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		index += 1
	back_button = Button.new()
	back_button.name = "ReturnTitle"
	back_button.text = "처음 화면"
	back_button.position = Vector2(96, 960)
	back_button.size = Vector2(170, 56)
	back_button.add_theme_font_override("font", BODY)
	back_button.add_theme_font_size_override("font_size", 22)
	back_button.add_theme_color_override("font_color", IVORY)
	back_button.add_theme_stylebox_override("normal", _box(Color("#1a333c"), GOLD, 28))
	back_button.add_theme_stylebox_override("hover", _box(Color("#294d57"), GOLD, 28))
	back_button.add_theme_stylebox_override("pressed", _box(Color("#66522f"), GOLD, 28))
	back_button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	page.add_child(back_button)
	back_button.pressed.connect(_show_title)

func _layout_title()->void:
	var design:=Vector2(1920,1080);var viewport_size:=get_viewport_rect().size
	var scale_factor:=minf(viewport_size.x/design.x,viewport_size.y/design.y)
	title_menu.scale=Vector2.ONE*scale_factor;title_menu.position=(viewport_size-design*scale_factor)*.5
	# Text and frames are laid out for 1080p; draw the letters at the screen's own size.
	get_viewport().oversampling_override=maxf(scale_factor,1.0)
	$Panel.size=design
	$Panel.scale=Vector2.ONE*scale_factor
	$Panel.position=(viewport_size-design*scale_factor)*.5

func _show_title()->void:
	_picking=false;$Panel.hide();$BackgroundTexture.hide();$Backdrop.hide();title_menu.show();title_menu.refresh_save();_layout_title()

func _show_faction_pick()->void:
	_picking=true;title_menu.hide();$BackgroundTexture.show();$Backdrop.color=Color(.02,.055,.07,.80);$Backdrop.show();$Panel.show();_layout_title();call_deferred("_layout_title")
	$Panel/Margin/VBox/HanseongButton.grab_focus()

func _unhandled_key_input(event:InputEvent)->void:
	if _picking and event.is_action_pressed("ui_cancel"):
		_show_title();get_viewport().set_input_as_handled()

func _start(faction_id: String) -> void:
	if _get_game_session().request_new_game(faction_id):
		_enter_worldmap()

## The curtain covers the change; without it (tests) the scene changes at once.
func _enter_worldmap() -> void:
	var tree := get_tree()
	var go := func(): tree.change_scene_to_file(WORLD_MAP_SCENE)
	var curtain := get_node_or_null("/root/LoadingScreen")
	if curtain == null: go.call()
	else: curtain.travel([WORLD_MAP_SCENE], go, "천하를 펼치는 중")

func _on_hanseong_pressed() -> void:
	_start("player")
func _on_pyongyang_pressed() -> void:
	_start("goguryeo")
func _on_gyeongju_pressed() -> void:
	_start("silla")
func _on_sabi_pressed() -> void:
	_start("baekje_faction")
func _on_continue_pressed() -> void:
	if not _get_game_session().has_valid_save():return
	_get_game_session().request_load()
	_enter_worldmap()
