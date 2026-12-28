extends Control
## The general's book (김작 2026-12-28): every general can be found by name, first consonants, country or skill, and read about.
## A page of the personnel window; it only shows data and changes nothing in the game.
const INTROS := "res://data/heroes/hero_intros.json"
const FACES := "res://assets/ui/worldmap/confirmed623/rev625/governor_%s.webp"
const FACE_CUTIN := "res://scripts/battle3d/battle3d_face_cutin.gd" ## read when needed: it wants the autoloads
const REGIONS := ["전체", "한반도", "중국", "북방", "일본"]
const NORTH := ["몽골", "돌궐", "위구르", "요", "금", "서하", "청", "토번"]
const INITIALS := "ㄱㄲㄴㄷㄸㄹㅁㅂㅃㅅㅆㅇㅈㅉㅊㅋㅌㅍㅎ"
const ROW := 76.0
const STORY_WIDTH := 640.0
const STORY_SIZE := 27

static var _people: Dictionary = {} ## id -> introduction row, with what the search looks at
static var _faces: Dictionary = {} ## id -> small round picture (the large ones are let go again)

var window: Control ## the personnel window: its text, button and icon helpers draw this page too
var search: LineEdit
var chips: Array[Button] = []
var region := 0
var selected := ""
var shown: Array[String] = []
var buttons: Dictionary = {}
var count_label: Label
var empty: Label
var list: Control
var scroll: ScrollContainer
var portrait: TextureRect
var name_label: Label
var hanja: Label
var from_label: Label
var skill_label: Label
var icon: TextureRect
var story: Label
var line: Label
var stats: Array[Label] = []
var bars: Array[ColorRect] = []
var _right: Control
var _center: Control


static func people() -> Dictionary:
	if _people.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(INTROS))
		var rows: Dictionary = parsed.get("heroes", {}) if parsed is Dictionary else {}
		for id in rows:
			var row: Dictionary = rows[id]
			var skill := str(HeroDesignDataRegistry.get_unique_skill_for_hero(id).get("display_name", ""))
			row["id"] = id
			row["skill"] = skill
			row["area"] = "북방" if str(row.faction) in NORTH or str(row.region) == "몽골" else str(row.region)
			row["key"] = (" ".join([row.name, row.hanja, row.faction, row.region, row.area, skill])).replace(" ", "").to_lower()
			row["initials"] = initials(str(row.name))
			_people[id] = row
	return _people


## What the player reads about a general; "" when nobody has written about him.
static func intro(id: String) -> String:
	return str((people().get(id, {}) as Dictionary).get("text", ""))


static func initials(text: String) -> String:
	var out := ""
	for letter in text:
		var code := letter.unicode_at(0)
		if code >= 0xAC00 and code <= 0xD7A3: out += INITIALS[floori((code - 0xAC00) / 588.0)]
		elif letter != " ": out += letter
	return out


## Generals of a region whose name, letters, country or skill hold the words, those whose name begins with them first.
static func find(words: String, area := "전체") -> Array[String]:
	var asked := words.replace(" ", "").to_lower()
	var only_initials := asked != "" and Array(asked.split("")).all(func(letter): return INITIALS.contains(letter))
	var found: Array[String] = []
	for id in people():
		var row: Dictionary = _people[id]
		if area != "전체" and str(row.area) != area: continue
		if asked == "" or (str(row.initials).contains(asked) if only_initials else str(row.key).contains(asked)): found.append(str(id))
	var first := func(id: String) -> bool:
		return asked != "" and (str(_people[id].initials) if only_initials else str(_people[id].name).replace(" ", "")).begins_with(asked)
	found.sort_custom(func(a, b):
		if first.call(a) != first.call(b): return first.call(a)
		return str(_people[a].name).naturalnocasecmp_to(str(_people[b].name)) < 0)
	return found


func _ready() -> void:
	name = "HeroBook"
	mouse_filter = MOUSE_FILTER_IGNORE
	_build()


func _build() -> void:
	var w = window
	w._text(self, "Title", "장수 보기", Vector2(34, 30), Vector2(350, 50), 38, w.IVORY, true)
	search = LineEdit.new()
	search.name = "Search"
	search.placeholder_text = "이름, 초성(ㅇㅅㅅ), 나라, 특기로 찾기"
	search.position = Vector2(34, 138)
	search.size = Vector2(470, 56)
	search.clear_button_enabled = true
	search.max_length = 20
	search.add_theme_font_override("font", w.BODY)
	search.add_theme_font_size_override("font_size", 23)
	search.add_theme_color_override("font_color", w.IVORY)
	search.add_theme_color_override("font_placeholder_color", w.MUTED)
	for state in ["normal", "focus"]: search.add_theme_stylebox_override(state, w._box(Color("#142228") if state == "normal" else Color("#1a333c"), w.GOLD, 8))
	search.text_changed.connect(func(_text): _list_again())
	add_child(search)
	for i in REGIONS.size():
		var chip: Button = w._button(self, "Region%d" % i, REGIONS[i], Vector2(34 + i * 95, 208), Vector2(90, 44), _pick_region.bind(i), 22)
		chip.toggle_mode = true
		chip.add_theme_font_size_override("font_size", 20)
		chips.append(chip)
	count_label = w._right_text(self, "Count", "", Vector2(300, 92), Vector2(204, 30), 19, w.MUTED)
	scroll = ScrollContainer.new()
	scroll.name = "HeroScroll"
	scroll.position = Vector2(34, 266)
	scroll.size = Vector2(478, 780)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	list = Control.new()
	list.name = "Rows"
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.mouse_filter = MOUSE_FILTER_PASS
	scroll.add_child(list)
	empty = w._text(self, "Empty", "찾는 장수가 없습니다.\n이름의 일부나 초성으로 찾아보세요.", Vector2(52, 300), Vector2(440, 90), 22, w.MUTED)
	_center = w._group("BookCenter", Vector2(500, 0), Vector2(740, 1080))
	_center.reparent(self)
	portrait = w._art(_center, "Portrait", null, Vector2(-10, 110), Vector2(727, 970))
	portrait.material = ShaderMaterial.new()
	portrait.material.shader = preload("res://assets/shaders/ui/loading_portrait_edge.gdshader")
	_right = w._group("BookRight", Vector2(1210, 0), Vector2(676, 1080))
	_right.reparent(self)
	from_label = w._text(_right, "From", "", Vector2(0, 190), Vector2(660, 34), 23, Color("#d8b978"))
	name_label = w._text(_right, "Name", "", Vector2(-3, 222), Vector2(670, 84), 60, w.IVORY, true)
	hanja = w._text(_right, "Hanja", "", Vector2(0, 306), Vector2(660, 40), 25, Color("#d8b978"), true)
	w._line(_right, Vector2(0, 356), 660)
	icon = w._art(_right, "UnitTypeIcon", null, Vector2(0, 377), Vector2(30, 30))
	skill_label = w._text(_right, "UnitAndSkill", "", Vector2(40, 373), Vector2(620, 40), 23, Color("#ffe3a3"), true)
	for i in 4:
		var x := i * 168.0
		w._text(_right, "Stat%d" % i, w.CAPTIONS[i], Vector2(x, 436), Vector2(65, 34), 18, w.MUTED)
		stats.append(w._right_text(_right, "Value%d" % i, "", Vector2(x + 65, 426), Vector2(75, 42), 30))
		for full in [true, false]:
			var bar := ColorRect.new()
			bar.color = Color(.40, .39, .32, .65) if full else Color("#e0bb67")
			bar.position = Vector2(x, 474)
			bar.size = Vector2(140 if full else 0, 4)
			bar.mouse_filter = MOUSE_FILTER_IGNORE
			_right.add_child(bar)
			if not full: bars.append(bar)
	story = w._text(_right, "Story", "", Vector2(0, 512), Vector2(STORY_WIDTH + 20, 330), STORY_SIZE, Color("#f1ead8"))
	story.add_theme_constant_override("line_spacing", 13)
	line = w._text(_right, "Line", "", Vector2(0, 872), Vector2(660, 120), 27, Color("#ffe3a3"), true)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD


func open(id := "") -> void:
	show()
	if id != "" and people().has(id): selected = id
	_list_again()


func resize_to(logical: Vector2) -> void:
	size = logical
	_right.position.x = 1210.0 + logical.x - 1920.0
	_center.position.x = 500.0 + (logical.x - 1920.0) * .5
	scroll.size.y = logical.y - 300.0


func _pick_region(i: int) -> void:
	region = i
	_list_again()


func _list_again() -> void:
	shown = find(search.text, REGIONS[region])
	for i in chips.size(): chips[i].set_pressed_no_signal(i == region)
	count_label.text = "%d명" % shown.size()
	empty.visible = shown.is_empty()
	for row in list.get_children(): row.free()
	buttons.clear()
	list.custom_minimum_size = Vector2(460, shown.size() * ROW)
	scroll.scroll_vertical = 0
	if not shown.is_empty() and selected not in shown: selected = shown[0]
	if selected in shown: scroll.set_deferred("scroll_vertical", int(maxf(0.0, shown.find(selected) * ROW - ROW * 3.0)))
	_draw_rows()
	_show()


func _process(_delta: float) -> void:
	if is_visible_in_tree(): _draw_rows()


## Only the rows in sight exist, and one new face a frame: five hundred large pictures would not fit in memory.
func _draw_rows() -> void:
	var from := maxi(0, floori(scroll.scroll_vertical / ROW) - 1)
	var to := mini(shown.size(), from + ceili(scroll.size.y / ROW) + 3)
	for id in buttons.keys():
		var at := shown.find(id)
		if at < from or at >= to:
			buttons[id].get_parent().queue_free()
			buttons.erase(id)
	var loaded := false
	for i in range(from, to):
		var id := shown[i]
		if not buttons.has(id): _row(id, i)
		var face: TextureRect = buttons[id].get_parent().get_node("Portrait")
		if face.texture == null and (_faces.has(id) or not loaded):
			loaded = loaded or not _faces.has(id)
			face.texture = small_face(id)


func _row(id: String, index: int) -> void:
	var w = window
	var row: Dictionary = _people[id]
	var holder := Control.new()
	holder.position.y = index * ROW
	holder.size = Vector2(460, ROW)
	holder.mouse_filter = MOUSE_FILTER_IGNORE
	list.add_child(holder)
	var button: Button = w._button(holder, "Hero_" + id, "", Vector2.ZERO, Vector2(460, ROW), _select.bind(id), 0)
	button.toggle_mode = true
	button.mouse_filter = MOUSE_FILTER_PASS
	button.add_theme_stylebox_override("normal", w._box(Color(.02, .055, .065, .1), Color(0, 0, 0, 0), 0))
	button.add_theme_stylebox_override("hover", w._box(Color(.13, .23, .25, .5), w.GOLD, 0))
	button.add_theme_stylebox_override("pressed", w._box(Color(.22, .19, .12, .65), w.GOLD, 0))
	button.set_pressed_no_signal(id == selected)
	buttons[id] = button
	var ring := Panel.new()
	ring.position = Vector2(12, 9)
	ring.size = Vector2(58, 58)
	ring.mouse_filter = MOUSE_FILTER_IGNORE
	ring.add_theme_stylebox_override("panel", w._box(Color("#29383e"), w.GOLD, 29))
	holder.add_child(ring)
	w._art(holder, "Portrait", null, Vector2(14, 11), Vector2(54, 54), true)
	var who: Label = w._text(holder, "HeroName", str(row.name), Vector2(86, 9), Vector2(360, 36), 24, w.IVORY, true)
	who.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var under := " · ".join([str(row.faction), str(row.skill)].filter(func(part): return part != ""))
	var small: Label = w._text(holder, "From", under, Vector2(87, 44), Vector2(360, 26), 17, w.MUTED)
	small.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	w._line(holder, Vector2(0, ROW - 1), 460)


static func small_face(id: String) -> Texture2D:
	if _faces.has(id): return _faces[id]
	_faces[id] = null
	if not ResourceLoader.exists(FACES % id): return null
	var image := (load(FACES % id) as Texture2D).get_image()
	if image.is_compressed(): image.decompress()
	var spot: Array = load(FACE_CUTIN).data_for(id).get("face", [.5, .27, .22])
	var side := int(minf(float(spot[2]) * image.get_height() * 1.75, image.get_width()))
	var corner := Vector2i(clampi(int(float(spot[0]) * image.get_width() - side * .5), 0, image.get_width() - side), clampi(int(float(spot[1]) * image.get_height() - side * .52), 0, image.get_height() - side))
	var face := image.get_region(Rect2i(corner, Vector2i(side, side)))
	face.resize(128, 128, Image.INTERPOLATE_LANCZOS)
	face.generate_mipmaps()
	_faces[id] = ImageTexture.create_from_image(face)
	return _faces[id]


func _select(id: String) -> void:
	selected = id
	for other in buttons: buttons[other].set_pressed_no_signal(other == id)
	_show()


func _show() -> void:
	var known := selected != "" and selected in shown
	_right.visible = known
	_center.visible = known
	if not known: return
	var row: Dictionary = _people[selected]
	var hero: Dictionary = window.world_map.call("_get_hero_entry", selected) if window.world_map != null else {}
	portrait.texture = load(FACES % selected) if ResourceLoader.exists(FACES % selected) else null
	from_label.text = " · ".join([str(row.area), str(row.faction)])
	name_label.text = str(row.name)
	hanja.text = str(row.hanja)
	skill_label.text = window._unit_skill(hero) if not hero.is_empty() else str(row.skill)
	icon.texture = window._unit_icon(hero)
	skill_label.position.x = 40 if icon.texture != null else 0
	for i in 4:
		var amount := WorldMapOfficerDispatch.stat(hero, window.FIELDS[i]) if not hero.is_empty() else 0
		stats[i].text = str(amount) if not hero.is_empty() else "-"
		bars[i].size.x = 140.0 * clampf(amount / 100.0, 0.0, 1.0)
	story.text = by_words(str(row.text), window.BODY, STORY_SIZE, STORY_WIDTH)
	var said := str(load(FACE_CUTIN).data_for(selected).get("line", ""))
	line.text = "“%s”" % said if said != "" else ""
	line.position.y = story.position.y + story.get_line_count() * (window.BODY.get_height(STORY_SIZE) + 13.0) + 22.0


static func by_words(text: String, font: Font, font_size: int, width: float) -> String:
	return preload("res://scripts/ui/loading_screen.gd").by_words(text, font, font_size, width)
