extends "res://scripts/ui/page_kit.gd"
## The page on which a new game's country is picked (design 636, 김작 2026-12-24 and 28): the map with every country's crest, and
## the country itself on the right. Any country of the placement can be led.
signal chosen(faction_id: String, war_from: int)
signal back

const NationMap := preload("res://scripts/ui/nation_map.gd")
const Book := preload("res://scripts/worldmap/scenario/start_book.gd")
const HeroBook := preload("res://scripts/worldmap/ui/worldmap_hero_book.gd")
const LEVEL_COLOURS := [Color("#8fe0a8"), Color("#cfe08f"), Color("#f0c674"), Color("#f1a38c"), Color("#ef7f78")]
const AREAS := ["전체", "한반도", "중원", "북방", "왜"]
## What of the map a tab shows: its middle, and how much of the height, in parts of the whole.
const VIEWS := {"전체": [Vector2(.53, .50), 1.16], "한반도": [Vector2(.665, .425), .36], "중원": [Vector2(.455, .53), .62], "북방": [Vector2(.44, .24), .62], "왜": [Vector2(.845, .40), .40]}
const PLAIN := 560.0 ## the map keeps clear of the right side: its own middle is this much of the page further left
const WAR := [[11, "10턴 뒤부터", "10턴까지는 나라끼리 칠 수 없다\n주인 없는 성은 차지할 수 있다"], [1, "처음부터", "첫 턴부터 누구나 칠 수 있다\n작은 나라는 훨씬 어렵다"]]

var selected := ""
var war := 0
var area := "한반도"
var title := "천하쟁패"
var start_button: Button
var back_button: Button
var tabs: Dictionary = {}
var crests: Dictionary = {} ## faction id -> Button on the map
var war_cards: Array[Button] = []
var _map: NationMap
var _pins: Control
var _panel: Control
var _middle := Vector2(.665, .425)
var _span := .36
var _to := Vector2(.665, .425) ## where the map is going
var _to_span := .36
var _move: Tween
var _dragging := false


func _ready() -> void:
	name = "NationPick"
	size = Vector2(1920, 1080)
	clip_contents = false
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_build_map()
	_build_frame()
	_panel = Control.new()
	_panel.name = "Country"
	_panel.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_panel)
	show_area("한반도", false)
	pick("player")


# ---- the map ----

func _build_map() -> void:
	var sea := ColorRect.new()
	sea.name = "Sea"
	sea.color = NationMap.SEA
	sea.position = Vector2(-2000, -2000)
	sea.size = Vector2(5920, 5080)
	sea.mouse_filter = MOUSE_FILTER_STOP
	sea.gui_input.connect(_map_input)
	add_child(sea)
	_map = NationMap.new()
	add_child(_map)
	_map.show_owners(Book.owners())
	_pins = Control.new()
	_pins.name = "Crests"
	_pins.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_pins)
	for id in Book.nations():
		var pin := button(_pins, Vector2.ZERO, Vector2(44, 44), pick.bind(id), StyleBoxEmpty.new(), StyleBoxEmpty.new())
		pin.name = "Crest_" + id
		picture(pin, load(CREST % id), Vector2.ZERO, Vector2(44, 44)).name = "Medal"
		var label := text(pin, Book.nations()[id].name, Vector2(-60, 42), Vector2(164, 26), 18, IVORY, SERIF, HORIZONTAL_ALIGNMENT_CENTER)
		label.name = "Name"
		label.add_theme_constant_override("outline_size", 5)
		label.add_theme_color_override("font_outline_color", Color(.02, .05, .07, .85))
		crests[id] = pin


func _place_map() -> void:
	_map.look_at_place(_middle, _span, Vector2(960.0 - PLAIN * .5, 540))
	var close := clampf(.36 / _span, .35, 1.0)
	for id in crests:
		var pin: Button = crests[id]
		var big: bool = id == selected
		var width := (62.0 if big else 46.0) * lerpf(.72, 1.0, close)
		pin.size = Vector2.ONE * width
		pin.position = _map.point(Book.nations()[id].capital) - pin.size * .5
		pin.z_index = 1 if big else 0
		var medal: TextureRect = pin.get_node("Medal")
		medal.size = pin.size
		var label: Label = pin.get_node("Name")
		label.add_theme_font_size_override("font_size", roundi((24.0 if big else 18.0) * lerpf(.82, 1.0, close)))
		label.add_theme_color_override("font_color", PALE if big else IVORY)
		label.position = Vector2(width * .5 - 90.0, width - 3.0)
		label.size = Vector2(180, 30)
		label.visible = big or _span < .8
		var spot := pin.position + pin.size * .5
		pin.visible = spot.x < 1190.0 and not (spot.y < 120.0 and spot.x < 660.0) and not (spot.y > 780.0 and spot.x < 700.0) and spot.y < 1060.0 # not under the words


func _go(middle: Vector2, span: float, slowly := true) -> void:
	if _move != null: _move.kill()
	span = clampf(span, .2, 1.16)
	middle = middle.clamp(Vector2(.08, .06), Vector2(.95, .92))
	_to = middle
	_to_span = span
	if not slowly or not is_inside_tree():
		_middle = middle
		_span = span
		_place_map()
		return
	var from := _middle
	var from_span := _span
	_move = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_move.tween_method(func(way: float):
		_middle = from.lerp(middle, way)
		_span = lerpf(from_span, span, way)
		_place_map(), 0.0, 1.0, .55)


func show_area(which: String, slowly := true) -> void:
	area = which
	for name_ in tabs: tabs[name_].set_pressed_no_signal(name_ == which)
	_go(VIEWS[which][0], VIEWS[which][1], slowly)


func _map_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT: _dragging = event.pressed
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var span := clampf(_span * (.86 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.16), .2, 1.16)
			var mouse := _pins.get_local_mouse_position()
			var under := (mouse - _map.position) / _map.size
			_go(under + (_middle - under) * (span / _span), span, false)
	elif event is InputEventMouseMotion and _dragging:
		_go(_middle - event.relative / _map.size, _span, false)


# ---- the frame around it ----

func _build_frame() -> void:
	var ink := Color(.018, .050, .066)
	shade(self, Vector2(1040, -600), Vector2(1880, 2280), Vector2(0, .5), Vector2(1, .5), [0.0, .15, .24, 1.0], [Color(ink, 0), Color(ink, .82), Color(ink, .98), ink])
	shade(self, Vector2(-800, -600), Vector2(2100, 760), Vector2(.5, 0), Vector2(.5, 1), [0.0, .80, 1.0], [Color(ink, .92), Color(ink, .85), Color(ink, 0)])
	shade(self, Vector2(-800, 720), Vector2(2100, 960), Vector2(.5, 0), Vector2(.5, 1), [0.0, .16, 1.0], [Color(ink, 0), Color(ink, .85), Color(ink, .96)])
	back_button = button(self, Vector2(34, 34), Vector2(50, 50), func(): back.emit(), box(Color("#1a333c"), GOLD, 25), box(Color("#294d57"), GOLD, 25))
	back_button.name = "Back"
	text(back_button, "‹", Vector2(0, -4), Vector2(48, 50), 34, IVORY, BODY, HORIZONTAL_ALIGNMENT_CENTER)
	text(self, "나라를 고르세요", Vector2(104, 22), Vector2(700, 56), 38, IVORY, BLACK)
	text(self, title + " · 지도에서 문양을 누르면 나라가 바뀝니다", Vector2(105, 76), Vector2(760, 30), 18, MUTED, TEXT)
	text(self, "전쟁은 언제부터", Vector2(38, 806), Vector2(400, 40), 25, PALE, SERIF)
	for i in WAR.size():
		var card := button(self, Vector2(38 + i * 326, 852), Vector2(310, 132), _pick_war.bind(i), box(Color(.05, .11, .13, .92), Color(GOLD, .35), 12), box(Color(.09, .18, .20, .95), GOLD, 12), box(Color(.22, .19, .11, .95), PALE, 12, 2))
		card.toggle_mode = true
		card.name = "War%d" % i
		text(card, WAR[i][1], Vector2(24, 14), Vector2(270, 42), 27, IVORY, SERIF)
		text(card, WAR[i][2], Vector2(24, 62), Vector2(276, 60), 17, Color("#cfd8d4"), TEXT)
		war_cards.append(card)
	_pick_war(0)
	for i in AREAS.size():
		var line := box(Color(0, 0, 0, 0), PALE, 0, 0)
		line.border_width_bottom = 2
		var tab := button(self, Vector2(34 + i * 96, 1006), Vector2(88, 46), show_area.bind(AREAS[i]), StyleBoxEmpty.new(), StyleBoxEmpty.new(), line)
		tab.toggle_mode = true
		tab.name = "Area%d" % i
		tab.text = AREAS[i]
		tab.add_theme_font_override("font", SERIF)
		tab.add_theme_font_size_override("font_size", 23)
		for state in [["font_color", MUTED], ["font_hover_color", IVORY], ["font_pressed_color", PALE], ["font_hover_pressed_color", PALE]]: tab.add_theme_color_override(state[0], state[1])
		tabs[AREAS[i]] = tab


func _pick_war(which: int) -> void:
	war = which
	for i in war_cards.size(): war_cards[i].set_pressed_no_signal(i == which)


# ---- the country ----

func pick(id: String) -> void:
	if id == selected or not Book.nations().has(id): return
	selected = id
	_map.choose(id)
	_place_map()
	var home: Vector2 = _map.places[Book.nations()[id].capital]
	var pin := Vector2(960.0 - PLAIN * .5, 540) + (home - _to) * Vector2(1.5, 1.0) * 1080.0 / _to_span
	_go(_to if Rect2(60, 140, 1080, 620).has_point(pin) else home, _to_span)
	_show_country()


static func reason(row: Dictionary) -> String:
	var words: Array[String] = []
	words.append("이웃한 적 성 %d곳에 병력 %s" % [row.enemy_cities, comma(row.enemy_troops)] if row.enemy_cities > 0 else "길이 닿는 적이 없다")
	words.append("주인 없는 성 %d곳이 가깝다" % row.empty_near if row.empty_near > 0 else "바로 넓힐 빈 성이 없다")
	return " · ".join(words)


## The picture and the numbers of a country: its ruler, or the governor of the capital when the ruler is not among the generals yet.
static func figure(row: Dictionary) -> String:
	if Book.hero_name(row.ruler_id) != "" or row.id == "player": return row.ruler_id
	return str(row.governor if row.governor != "" else row.heroes[0])


func _show_country() -> void:
	for old in _panel.get_children(): old.queue_free()
	var row: Dictionary = Book.nations()[selected]
	var who := figure(row)
	var face := FACES + ("monarch_yi_seong_gye.webp" if who == "yi_seong_gye" else "governor_%s.webp" % who)
	if ResourceLoader.exists(face):
		var portrait := picture(_panel, load(face), Vector2(1290, 6), Vector2(560, 746))
		var fade := Shader.new()
		fade.code = "shader_type canvas_item;void fragment(){COLOR.a*=(1.0-smoothstep(.42,.74,UV.y))*smoothstep(0.0,.1,UV.x)*smoothstep(1.0,.9,UV.x);}"
		portrait.material = ShaderMaterial.new()
		portrait.material.shader = fade
		portrait.create_tween().tween_property(portrait, "modulate:a", 1.0, .35).from(0.0)
	picture(_panel, load(CREST % selected), Vector2(1262, 388), Vector2(92, 92))
	text(_panel, row.name, Vector2(1370, 380), Vector2(400, 74), 52, IVORY, BLACK)
	text(_panel, "수도 %s · %s" % [row.capital_name, row.area], Vector2(1372, 450), Vector2(400, 32), 21, GOLD, SERIF)
	text(_panel, "난이도", Vector2(1700, 388), Vector2(188, 26), 17, MUTED, TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
	text(_panel, Book.LEVELS[row.level], Vector2(1640, 410), Vector2(248, 40), 26, LEVEL_COLOURS[row.level], SERIF, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in 5:
		var gem := Panel.new()
		gem.size = Vector2(15, 15)
		gem.pivot_offset = gem.size * .5
		gem.rotation = PI / 4
		gem.position = Vector2(1762 + i * 27, 458)
		gem.mouse_filter = MOUSE_FILTER_IGNORE
		gem.add_theme_stylebox_override("panel", box(LEVEL_COLOURS[row.level] if i <= row.level else Color(0, 0, 0, .4), LEVEL_COLOURS[row.level] if i <= row.level else MUTED, 1))
		_panel.add_child(gem)
	var himself: bool = who == row.ruler_id
	var name_label := text(_panel, row.ruler if himself else Book.hero_name(who), Vector2(1264, 500), Vector2(600, 48), 33, IVORY, SERIF)
	var wide := SERIF.get_string_size(name_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 33).x
	text(_panel, "%s의 군주" % row.name if himself else "%s의 태수 · 군주는 %s" % [row.capital_name, row.ruler], Vector2(1280 + wide, 514), Vector2(500, 30), 18, MUTED, TEXT)
	var story := text(_panel, "", Vector2(1266, 556), Vector2(622, 150), 19, Color("#f1ead8"), TEXT)
	story.add_theme_constant_override("line_spacing", 5)
	story.text = HeroBook.by_words(HeroBook.intro(who) if who != "yi_seong_gye" else YI, TEXT, 19, 610.0)
	for i in 4:
		var amount: int = Book.stat(who, ["leadership", "martial", "intelligence", "politics"][i]) if who != "yi_seong_gye" else [96, 92, 86, 91][i]
		var x := 1266.0 + i * 158.0
		text(_panel, ["통솔", "무력", "지력", "정치"][i], Vector2(x, 719), Vector2(60, 28), 17, MUTED, TEXT)
		text(_panel, str(amount), Vector2(x + 60, 708), Vector2(74, 40), 26, IVORY, BODY, HORIZONTAL_ALIGNMENT_RIGHT)
		for full in [true, false]:
			var bar := ColorRect.new()
			bar.color = Color(.4, .39, .32, .6) if full else Color("#e0bb67")
			bar.position = Vector2(x, 748)
			bar.size = Vector2(134.0 * (1.0 if full else amount / 100.0), 4)
			bar.mouse_filter = MOUSE_FILTER_IGNORE
			_panel.add_child(bar)
	var facts := [["성", "%d곳" % row.cities.size()], ["장수", "%d명" % row.heroes.size()], ["병력", comma(row.troops)], ["백성", comma(row.population)]]
	for i in 4:
		text(_panel, facts[i][0], Vector2(1266 + [0, 96, 206, 350][i], 768), Vector2(120, 24), 16, MUTED, TEXT)
		text(_panel, facts[i][1], Vector2(1266 + [0, 96, 206, 350][i], 788), Vector2(200, 38), 26)
	text(_panel, reason(row), Vector2(1266, 830), Vector2(640, 28), 17, PALE, TEXT)
	var people: Array = row.heroes.filter(func(hero): return hero != who)
	for i in mini(6, people.size()):
		var ring := Panel.new()
		ring.position = Vector2(1266 + i * 74, 868)
		ring.size = Vector2(58, 58)
		ring.mouse_filter = MOUSE_FILTER_IGNORE
		ring.add_theme_stylebox_override("panel", box(Color("#29383e"), GOLD, 29))
		_panel.add_child(ring)
		var small := picture(_panel, HeroBook.small_face(people[i]), Vector2(1268 + i * 74, 870), Vector2(54, 54))
		var round_ := Shader.new()
		round_.code = "shader_type canvas_item;void fragment(){COLOR.a*=1.0-smoothstep(.48,.5,distance(UV,vec2(.5)));}"
		small.material = ShaderMaterial.new()
		small.material.shader = round_
		var short := Book.hero_name(people[i])
		short = short.split(" ")[-1]
		var under := text(_panel, short, Vector2(1254 + i * 74, 929), Vector2(82, 24), 14, IVORY, TEXT, HORIZONTAL_ALIGNMENT_CENTER)
		under.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text(_panel, "길이 닿는 나라" if not row.neighbours.is_empty() else "길이 닿는 나라가 없다", Vector2(1266, 968), Vector2(300, 26), 16, MUTED, TEXT)
	var x := 1266.0
	for id in row.neighbours:
		var word: String = Book.nations()[id].name
		var long := SERIF.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		if x + 46.0 + long > 1700.0: break
		var near := button(_panel, Vector2(x, 998), Vector2(46 + long, 40), pick.bind(id), StyleBoxEmpty.new(), box(Color(.13, .23, .25, .6), Color(0, 0, 0, 0), 18))
		picture(near, load(CREST % id), Vector2(0, 2), Vector2(36, 36))
		text(near, word, Vector2(42, 6), Vector2(long + 6, 28), 18, IVORY, SERIF)
		x += 62.0 + long
	start_button = button(_panel, Vector2(1716, 874), Vector2(178, 178), func(): chosen.emit(selected, WAR[war][0]), box(Color("#1a333c"), GOLD, 89, 2), box(Color("#294d57"), PALE, 89, 3))
	start_button.name = "Start"
	var sky := picture(start_button, load("res://assets/ui/turn_button/sky_1_day.png"), Vector2(8, 8), Vector2(162, 162))
	var dusk := Shader.new()
	dusk.code = "shader_type canvas_item;void fragment(){vec4 c=COLOR;c.rgb=mix(c.rgb,vec3(.015,.03,.038),smoothstep(.38,.92,UV.y)*.9);c.a*=1.0-smoothstep(.48,.5,distance(UV,vec2(.5)));COLOR=c;}"
	sky.material = ShaderMaterial.new()
	sky.material.shader = dusk
	text(start_button, "이 나라로", Vector2(0, 108), Vector2(178, 44), 27, IVORY, SERIF, HORIZONTAL_ALIGNMENT_CENTER)


const YI := "고려의 북쪽 땅에서 태어나 활과 말로 이름을 떨친 장수. 홍건적과 왜구를 거듭 물리쳤고, 황산에서는 어린 적장 아지발도를 화살로 쓰러뜨렸다. 1388년 요동으로 가던 군대를 위화도에서 되돌려 나라의 권력을 쥐었다. 1392년 새 나라를 세워 조선이라 이름하고 한양으로 도읍을 옮겼다. 말년에는 아들들의 다툼에 마음을 크게 다쳤다."
