class_name PlayerAttackDeploymentPanel
extends PanelContainer

signal deployment_confirmed(deployment: Dictionary)
signal deployment_cancelled()

const BODY := preload("res://assets/ui/worldmap/confirmed623/rev625/Pretendard-Bold.otf")
const SERIF := preload("res://assets/font/noto_serif_kr/NotoSerifKR-Bold.otf")
const CRAFT := "res://assets/ui/worldmap/crafted/"
const GOLD := Color("#c0a56a")
const IVORY := Color("#fff6df")
const MUTED := Color("#a8b8b9")
const GREEN := Color("#8fe0a8")
const WARN := Color("#f1a38c")
const UNIT_KO := {"infantry": "보병", "archer": "궁병", "gunner": "총병", "gun": "총병", "cavalry": "기병", "horse_archer": "궁기병", "support": "지원"}
const QuantityDialog := preload("res://scripts/deployment_quantity_dialog.gd")
const SupplyCalculator := preload("res://scripts/t02/expedition_supply_calculator.gd")
const Muster := preload("res://scripts/worldmap/military/defence_muster_service.gd")
const ALL_FOOD_INDEX := 3 # a defence only: whatever the granary holds

var _payload: Dictionary = {}
var _hero_controls: Dictionary = {}

var _title_label: Label
var _place_heading: Label
var _way_label: Label
var _city_label: Label
var _allocation_summary_label: Label
var _hero_list: VBoxContainer
var _cargo_row: Control
var _food_type_option: OptionButton
var _gold_spin: SpinBox
var _food_spin: SpinBox
var _salt_spin: SpinBox
var _button_hint_label: Label
var _confirm_button: Button
var _cancel_button: Button
var _confirm_dialog: ConfirmationDialog
var _quantity_dialog: ConfirmationDialog
var _quantity_target: SpinBox
var _quantity_button: Button
var _unapplied_food_amount := -1

# The full-screen window: laid out for 1920 x 1080, drawn at the screen's own size.
var _canvas: Control
var _backdrop: ColorRect
var _left: Control
var _center: Control
var _right: Control
var _footer: Control
var _portrait: TextureRect
var _portrait_material: ShaderMaterial
var _round_material: ShaderMaterial
var _hero_title: Label
var _troops_big: Label
var _remain_big: Label
var _remain_caption: Label
var _source_disc: Panel
var _target_disc: Panel
var _source_label: Label
var _target_label: Label
var _source_note: Label
var _target_note: Label
var _endurance_label: Label
var _hero_heading: Label
var _fill_button: Button
var _caption: Label
var _food_buttons: Array[Button] = []
var _food_icon: TextureRect
var _focus_hero_id := ""
var _cargo_heading: Label
var _gold_line: Array[CanvasItem] = []
var _salt_line: Array[CanvasItem] = []
var _food_line: Array[CanvasItem] = []
var _tabs: Array[Button] = [] # a defence with neighbours who can help: the garrison, the neighbours
var _shown_tab := 0
var _supply_rule: Array[CanvasItem] = []
var _hero_scroll: ScrollContainer
var _filling := false


func _ready() -> void:
	visible = false
	z_index = 320
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	get_viewport().size_changed.connect(_clamp_to_viewport)
	_build_layout()
	_clamp_to_viewport()


func open(payload: Dictionary) -> void:
	_reset_quantity_editor()
	_confirm_dialog.hide()
	_payload = Muster.with_helpers(_world(), payload) if str(payload.get("deployment_type", "")) == "defense" and _world() != null else payload.duplicate(true)
	visible = true
	_clamp_to_viewport()
	_populate()
	_refresh_state()


func close() -> void:
	_reset_quantity_editor()
	_confirm_dialog.hide()
	visible = false
	_payload = {}
	_hero_controls.clear()


func _box(color: Color, border := GOLD, radius := 8) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.corner_detail = clampi(6 + radius / 4, 8, 32)
	style.content_margin_left = 12
	style.content_margin_right = 12
	return style


func _text(parent: Node, text: String, at: Vector2, dims: Vector2, font_size: int, color := IVORY, serif := false, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = text
	label.position = at
	label.size = dims
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", SERIF if serif else BODY)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _rule(parent: Node, at: Vector2, width: float) -> void:
	var line := ColorRect.new()
	line.color = Color(.75, .65, .39, .55)
	line.position = at
	line.size = Vector2(width, 1.5)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)


func _heading(parent: Node, text: String, y: float, width: float) -> Label:
	var label := _text(parent, text, Vector2(18, y), Vector2(width - 36, 40), 27, Color("#ffe3a3"), true)
	_rule(parent, Vector2(0, y + 46), width)
	return label


func _style_button(button: Button, radius := 8, font_size := 22) -> void:
	button.add_theme_font_override("font", BODY)
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", IVORY)
	button.add_theme_color_override("font_hover_color", IVORY)
	button.add_theme_color_override("font_pressed_color", IVORY)
	button.add_theme_color_override("font_disabled_color", MUTED.darkened(.25))
	button.add_theme_stylebox_override("normal", _box(Color("#1a333c"), GOLD, radius))
	button.add_theme_stylebox_override("hover", _box(Color("#294d57"), GOLD, radius))
	button.add_theme_stylebox_override("pressed", _box(Color("#66522f"), GOLD, radius))
	button.add_theme_stylebox_override("disabled", _box(Color(.035, .065, .075, .8), Color(.34, .39, .38, .5), radius))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _art(parent: Node, texture: Texture2D, at: Vector2, dims: Vector2, circle := false) -> TextureRect:
	var rect := TextureRect.new()
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if circle else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.texture = texture
	rect.position = at
	rect.size = dims
	if circle:
		rect.material = _round_material
	parent.add_child(rect)
	return rect


func _group(at: Vector2, dims: Vector2) -> Control:
	var group := Control.new()
	group.position = at
	group.size = dims
	group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(group)
	return group


## The knob, the filled bar and the trough shared by every slider of this window.
func _style_slider(slider: HSlider) -> void:
	var trough := _box(Color(.10, .16, .17, .95), Color(.29, .34, .34, .8), 5)
	trough.set_content_margin_all(3)
	var filled := _box(Color("#bd9c52"), Color("#bd9c52"), 5)
	filled.set_content_margin_all(3)
	var lit := _box(Color("#e3c46f"), Color("#e3c46f"), 5)
	lit.set_content_margin_all(3)
	slider.add_theme_stylebox_override("slider", trough)
	slider.add_theme_stylebox_override("grabber_area", filled)
	slider.add_theme_stylebox_override("grabber_area_highlight", lit)
	var knob := _knob()
	for state in ["grabber", "grabber_highlight", "grabber_disabled"]:
		slider.add_theme_icon_override(state, knob)


static var _knob_texture: Texture2D
static var _check_on: Texture2D
static var _check_off: Texture2D


static func _svg(source: String, scale := 1.0) -> Texture2D:
	var image := Image.new()
	image.load_svg_from_string(source, scale)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


static func _knob() -> Texture2D:
	if _knob_texture == null:
		_knob_texture = _svg('<svg width="24" height="24" xmlns="http://www.w3.org/2000/svg"><defs><radialGradient id="g" cx="35%" cy="30%"><stop stop-color="#fff8d8"/><stop offset="1" stop-color="#c3a35e"/></radialGradient></defs><circle cx="12" cy="12" r="10.5" fill="url(#g)" stroke="#5b4a26" stroke-width="1.2"/></svg>')
	return _knob_texture


func _build_layout() -> void:
	var round_shader := Shader.new()
	round_shader.code = "shader_type canvas_item; uniform vec2 atlas_origin=vec2(0.0); uniform vec2 atlas_scale=vec2(1.0); void fragment(){vec4 c=COLOR;float d=distance((UV-atlas_origin)/atlas_scale,vec2(.5));float w=max(fwidth(d),.0005);c.a*=1.0-smoothstep(.49-w,.49+w,d);COLOR=c;}"
	_round_material = ShaderMaterial.new()
	_round_material.shader = round_shader
	if _check_on == null:
		_check_off = _svg('<svg width="34" height="34" xmlns="http://www.w3.org/2000/svg"><circle cx="17" cy="17" r="14.5" fill="#0d1d23" stroke="#8d7d56" stroke-width="1.6"/></svg>')
		_check_on = _svg('<svg width="34" height="34" xmlns="http://www.w3.org/2000/svg"><defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop stop-color="#ecd08a"/><stop offset="1" stop-color="#a9874a"/></linearGradient></defs><circle cx="17" cy="17" r="14.5" fill="url(#g)" stroke="#fff0c4" stroke-width="1.4"/><path d="M10.5 17.5 l4.6 4.8 L24 12.4" fill="none" stroke="#1b2a2e" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/></svg>')
	# PanelContainer resets the scale of its own children, so the scaled sheet sits inside a plain holder.
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	_backdrop = ColorRect.new()
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var wash := Shader.new()
	wash.code = "shader_type canvas_item;uniform sampler2D screen_tex:hint_screen_texture,filter_linear_mipmap;void fragment(){vec3 map=textureLod(screen_tex,SCREEN_UV,4.0).rgb;float mid=smoothstep(.20,.43,UV.x)*(1.0-smoothstep(.52,.66,UV.x));vec3 ink=vec3(.027,.065,.079);COLOR=vec4(mix(ink,map*.32,mid*.72),1.0);}"
	var wash_material := ShaderMaterial.new()
	wash_material.shader = wash
	_backdrop.material = wash_material
	holder.add_child(_backdrop)
	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(_canvas)

	_center = _group(Vector2(490, 0), Vector2(720, 1080))
	var fade := Shader.new()
	fade.code = "shader_type canvas_item;uniform bool opaque_fallback=false;void fragment(){vec4 c=COLOR;float edge=smoothstep(0.0,.06,UV.x)*(1.0-smoothstep(.94,1.0,UV.x));if(opaque_fallback){edge=smoothstep(0.0,.18,UV.x)*(1.0-smoothstep(.82,1.0,UV.x))*smoothstep(0.0,.13,UV.y);}c.a*=edge*(1.0-smoothstep(.66,.97,UV.y));COLOR=c;}"
	_portrait_material = ShaderMaterial.new()
	_portrait_material.shader = fade
	_portrait = _art(_center, null, Vector2(0, 55), Vector2(720, 860))
	_portrait.material = _portrait_material
	_hero_title = _text(_center, "", Vector2(40, 735), Vector2(640, 52), 34, IVORY, true)
	_text(_center, "나가는 병력", Vector2(42, 795), Vector2(260, 30), 20, MUTED)
	_troops_big = _text(_center, "", Vector2(40, 822), Vector2(300, 84), 62)
	_remain_caption = _text(_center, "성에 남는 병력", Vector2(372, 795), Vector2(260, 30), 20, MUTED)
	_remain_big = _text(_center, "", Vector2(370, 822), Vector2(320, 84), 62, GREEN)
	_allocation_summary_label = _text(_center, "", Vector2(42, 908), Vector2(640, 34), 20, MUTED)

	_left = _group(Vector2(34, 0), Vector2(440, 1080))
	_title_label = _text(_left, "출진", Vector2(0, 28), Vector2(400, 54), 38, IVORY, true)
	_city_label = _text(_left, "", Vector2(2, 84), Vector2(430, 32), 20, MUTED)
	_place_heading = _heading(_left, "어디로 가나", 150, 440)
	_source_disc = _disc(_left, Vector2(18, 216), 72)
	_source_label = _text(_left, "", Vector2(106, 214), Vector2(320, 42), 28, IVORY, true)
	_source_note = _text(_left, "", Vector2(106, 254), Vector2(320, 32), 19, MUTED)
	_way_label = _text(_left, "↓", Vector2(38, 290), Vector2(40, 40), 26, GOLD)
	_target_disc = _disc(_left, Vector2(18, 332), 72)
	_target_label = _text(_left, "", Vector2(106, 330), Vector2(320, 42), 28, IVORY, true)
	_target_note = _text(_left, "", Vector2(106, 370), Vector2(320, 32), 19, MUTED)

	_cargo_row = Control.new()
	_cargo_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cargo_row.position = Vector2(0, 446)
	_cargo_row.size = Vector2(440, 480)
	_left.add_child(_cargo_row)
	_cargo_heading = _heading(_cargo_row, "가져갈 것", 0, 440)
	_food_type_option = OptionButton.new()
	for food_type in SupplyCalculator.FOOD_TYPES:
		_food_type_option.add_item(_food_type_label(food_type))
	_food_type_option.add_item("창고 전부")
	_food_type_option.item_selected.connect(_on_food_type_changed)
	_food_type_option.hide()
	_cargo_row.add_child(_food_type_option)
	_gold_spin = _make_cargo_spin("금")
	_food_spin = _make_cargo_spin("식량")
	_salt_spin = _make_cargo_spin("소금")
	_food_spin.set_meta("quantity_role", "food")
	_gold_line = _new_nodes(func() -> void: _cargo_line(_gold_spin, "gold", 64))
	_food_line = _new_nodes(func() -> void: _food_icon = _cargo_line(_food_spin, "rice", 154))
	for index in SupplyCalculator.FOOD_TYPES.size() + 1:
		var pick := Button.new()
		pick.toggle_mode = true
		pick.text = _food_type_option.get_item_text(index)
		pick.position = Vector2(84 + index * 100, 240)
		pick.size = Vector2(92, 36)
		pick.focus_mode = Control.FOCUS_NONE
		_style_button(pick, 18, 18)
		pick.pressed.connect(_pick_food.bind(index))
		_cargo_row.add_child(pick)
		_food_buttons.append(pick)
	_salt_line = _new_nodes(func() -> void: _cargo_line(_salt_spin, "salt", 290))
	_supply_rule = _new_nodes(func() -> void: _rule(_cargo_row, Vector2(0, 384), 440))
	for node in _food_line: node.set_meta("home_y", node.position.y)
	_endurance_label = _text(_cargo_row, "", Vector2(18, 394), Vector2(404, 60), 21, IVORY)
	_endurance_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	_right = _group(Vector2(1240, 0), Vector2(632, 1080))
	_hero_heading = _heading(_right, "누가 나갈까", 150, 632)
	_fill_button = Button.new()
	_fill_button.text = "알맞게 채우기"
	_fill_button.position = Vector2(462, 146)
	_fill_button.size = Vector2(170, 40)
	_fill_button.focus_mode = Control.FOCUS_NONE
	_style_button(_fill_button, 20, 19)
	_fill_button.tooltip_text = "고른 장수에게 병력을 고르게 나누고, 금과 식량과 소금을 싸울 수 있는 만큼 싣습니다."
	_fill_button.pressed.connect(_fill_sensibly)
	_right.add_child(_fill_button)
	for index in 2:
		var tab := Button.new()
		tab.toggle_mode = true
		tab.position = Vector2(index * 320, 200)
		tab.size = Vector2(312, 46)
		tab.focus_mode = Control.FOCUS_NONE
		_style_button(tab, 8, 21)
		tab.pressed.connect(_show_tab.bind(index))
		_right.add_child(tab)
		_tabs.append(tab)
	var scroll := ScrollContainer.new()
	_hero_scroll = scroll
	scroll.position = Vector2(0, 198)
	scroll.size = Vector2(632, 640)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_right.add_child(scroll)
	_hero_list = VBoxContainer.new()
	_hero_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hero_list.add_theme_constant_override("separation", 0)
	scroll.add_child(_hero_list)

	_footer = _group(Vector2(1240, 0), Vector2(632, 1080))
	_button_hint_label = _text(_footer, "", Vector2(0, 928), Vector2(300, 90), 19, WARN, false, HORIZONTAL_ALIGNMENT_RIGHT)
	_button_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cancel_button = Button.new()
	_cancel_button.text = "취소"
	_cancel_button.position = Vector2(318, 944)
	_cancel_button.size = Vector2(112, 54)
	_style_button(_cancel_button, 27, 22)
	_cancel_button.pressed.connect(_on_cancel_pressed)
	_footer.add_child(_cancel_button)
	_confirm_button = Button.new()
	_confirm_button.set_meta("sfx_id", "battle_order")
	_confirm_button.position = Vector2(458, 883)
	_confirm_button.size = Vector2(174, 174)
	_style_button(_confirm_button, 87)
	_confirm_button.pressed.connect(_on_confirm_pressed)
	_footer.add_child(_confirm_button)
	_art(_confirm_button, load("res://assets/ui/turn_button/sky_1_day.png"), Vector2(6, 6), Vector2(162, 162), true)
	_art(_confirm_button, load(CRAFT + "ring.png"), Vector2(-1, -1), Vector2(176, 176))
	_caption = _text(_confirm_button, "출진", Vector2(6, 100), Vector2(162, 53), 34, IVORY, true, HORIZONTAL_ALIGNMENT_CENTER)
	_caption.add_theme_color_override("font_shadow_color", Color(0, 0, 0, .85))
	_caption.add_theme_constant_override("shadow_offset_y", 3)

	_confirm_dialog = ConfirmationDialog.new()
	_confirm_dialog.title = "출진 확인"
	_confirm_dialog.confirmed.connect(_emit_confirmed_deployment)
	_confirm_dialog.theme = QuantityDialog.window_theme()
	_confirm_dialog.ok_button_text = "출진"
	_confirm_dialog.cancel_button_text = "취소"
	add_child(_confirm_dialog)
	_confirm_dialog.get_ok_button().set_meta("sfx_id", "command_confirm")
	for button in [_confirm_dialog.get_ok_button(), _confirm_dialog.get_cancel_button()]:
		button.custom_minimum_size = Vector2(150, 48)

	_quantity_dialog = QuantityDialog.new()
	_quantity_dialog.connect("quantity_applied", _apply_quantity)
	_quantity_dialog.visibility_changed.connect(_on_quantity_visibility_changed)
	add_child(_quantity_dialog)


func _disc(parent: Node, at: Vector2, diameter: float) -> Panel:
	var disc := Panel.new()
	disc.position = at
	disc.size = Vector2.ONE * diameter
	disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(disc)
	_art(disc, null, Vector2.ZERO, disc.size).name = "Crest"
	return disc


## The nodes a build step adds to the supplies, so that a line can be shown or left out as one.
func _new_nodes(build: Callable) -> Array[CanvasItem]:
	var before := _cargo_row.get_child_count()
	build.call()
	var made: Array[CanvasItem] = []
	for node in _cargo_row.get_children().slice(before):
		if not node is SpinBox: made.append(node) # the number box itself always stays hidden
	return made


## 0 = the city's own commanders, 1 = the neighbours'.
func _show_tab(index: int) -> void:
	_shown_tab = index
	for id in _hero_controls: (_hero_controls[id]["row"] as Button).visible = not _tabs[0].visible or (str(_hero_controls[id].home) != "") == (index == 1)
	for i in _tabs.size(): _tabs[i].set_pressed_no_signal(i == index)
	_hero_scroll.scroll_vertical = 0


## One supply: picture, slider, and the number that opens the keypad.
func _cargo_line(spin: SpinBox, icon: String, y: float) -> TextureRect:
	var picture := _art(_cargo_row, load(CRAFT + "res_" + icon + ".png"), Vector2(18, y + 8), Vector2(52, 52))
	_text(_cargo_row, spin.prefix.strip_edges(), Vector2(84, y), Vector2(120, 34), 21, IVORY)
	_add_quantity_field(_cargo_row, spin, "", Rect2(302, y - 2, 120, 38), Rect2(84, y + 42, 338, 26))
	return picture


func _pick_food(index: int) -> void:
	_food_type_option.select(index)
	_on_food_type_changed(index)


func _world() -> Node:
	var node := get_parent()
	while node != null and not node.has_method("_get_city_hud_entry"):
		node = node.get_parent()
	return node


func _hud() -> Control:
	var world := _world()
	return world.get_node_or_null("TopNavCanvas/TopNav/Hud623") as Control if world != null else null


func _count(value: int) -> String:
	return preload("res://scripts/worldmap/ui/worldmap_nation_window_640.gd").format_count(value)


func _show_city(city_id: String, disc: Panel) -> String:
	var world := _world()
	var hud := _hud()
	var faction := ""
	if world != null:
		faction = str(world.call("_get_city_owner_faction_id_for_trade_display", city_id))
	disc.visible = not faction.is_empty() and hud != null
	if disc.visible:
		disc.add_theme_stylebox_override("panel", _box(Color("#254652"), GOLD, 36))
		hud.call("dress_crest", disc, disc.get_node("Crest"), faction, disc.size.x)
	return str(world.call("_format_faction_label", faction)) if world != null and not faction.is_empty() else ""


func _focus_hero(hero_id: String) -> void:
	_focus_hero_id = hero_id
	for id in _hero_controls:
		(_hero_controls[id]["row"] as Button).set_pressed_no_signal(id == hero_id)
	_hero_title.text = _get_hero_display_name(hero_id) if not hero_id.is_empty() else ""
	var entry := _hero_entry(hero_id)
	var path := WorldMapHeroPortraitHelper.get_hero_large_portrait_path(entry)
	var square := path.begins_with("res://assets/heroes/portraits_cutout/")
	_portrait.texture = WorldMapHeroPortraitHelper.load_hero_large_portrait_texture(entry)
	_portrait.size = Vector2(720, 720) if square else Vector2(720, 860)
	_portrait.position.y = WorldMapHeroPortraitHelper.large_portrait_top_y(_portrait.texture, 55.0)
	_portrait_material.set_shader_parameter("opaque_fallback", not square and not path.contains("governor_"))


func _hero_entry(hero_id: String) -> Dictionary:
	var world := _world()
	return world.call("_get_hero_entry", hero_id) if world != null and not hero_id.is_empty() else {}


## Even split of the garrison over the chosen commanders, then supplies for the whole battle as far as the stores allow.
func _fill_sensibly() -> void:
	_filling = true
	_fill_home("")
	for home in _homes(): _fill_home(home)
	_filling = false
	if _is_defense_deployment(): _pick_defence_food()
	_refresh_state()


## The cities whose commanders are chosen as helpers.
func _homes() -> Array:
	var homes := []
	for hero_id in _hero_controls:
		var home := str(_hero_controls[hero_id].home)
		if home != "" and not homes.has(home) and (_hero_controls[hero_id]["check"] as CheckBox).button_pressed: homes.append(home)
	return homes


## The chosen commanders of one city ("" = the city itself) share its soldiers.
func _fill_home(home: String) -> void:
	var chosen: Array[String] = []
	for hero_id in _hero_controls:
		if str(_hero_controls[hero_id].home) == home and (_hero_controls[hero_id]["check"] as CheckBox).button_pressed:
			chosen.append(hero_id)
	if chosen.is_empty():
		return
	# An attack keeps a fifth of the garrison at home; a defence may use everyone.
	var pool := maxi(0, int(_payload.get("max_deployable_troops", 0))) if home == "" else int(_hero_controls[chosen[0]].spare)
	if not _is_defense_deployment():
		pool = mini(pool, int(floor(int(_payload.get("source_troops", 0)) * .8)))
	var food_total := int(_food_spin.max_value)
	if not _is_defense_deployment():
		pool = mini(pool, int(SupplyCalculator.deployment_limits(pool, int(_gold_spin.max_value), food_total, pool).get("maximum", 0)))
	var share := {}
	for hero_id in chosen:
		share[hero_id] = 0
	var left := pool
	while left > 0:
		var open_heroes := chosen.filter(func(id: String) -> bool: return int(share[id]) < int((_hero_controls[id]["spin"] as SpinBox).max_value))
		if open_heroes.is_empty():
			break
		var each := maxi(1, int(floor(float(left) / open_heroes.size())))
		for hero_id in open_heroes:
			var room := int((_hero_controls[hero_id]["spin"] as SpinBox).max_value) - int(share[hero_id])
			var given := mini(mini(each, room), left)
			share[hero_id] = int(share[hero_id]) + given
			left -= given
	var total := 0
	for hero_id in chosen:
		if pool > 0 and int(share[hero_id]) <= 0:
			# Fewer soldiers than commanders: one without a soldier stays home (the game refuses to send him).
			(_hero_controls[hero_id]["check"] as CheckBox).button_pressed = false
			continue
		(_hero_controls[hero_id]["spin"] as SpinBox).value = float(share[hero_id])
		total += int(share[hero_id])
	if not _is_defense_deployment():
		_unapplied_food_amount = -1
		_gold_spin.value = float(mini(int(_gold_spin.max_value), SupplyCalculator.minimum_gold(total)))
		_salt_spin.value = float(mini(int(_salt_spin.max_value), SupplyCalculator.salt_per_turn(total) * SupplyCalculator.BATTLE_MAX_TURNS))
		_food_spin.value = float(mini(food_total, SupplyCalculator.food_per_turn(total, false) * SupplyCalculator.BATTLE_MAX_TURNS))
	for spin: SpinBox in [_gold_spin, _food_spin, _salt_spin]:
		_sync_quantity_field(spin)


## A defence takes every soldier's food for the whole battle, from the largest store that lasts; else all the granary has.
func _pick_defence_food() -> void:
	var need := _whole_battle_food()
	var best := ALL_FOOD_INDEX
	var most := need - 1
	for index in SupplyCalculator.FOOD_TYPES.size():
		var held := int(_payload.get("%s_available" % SupplyCalculator.FOOD_TYPES[index], 0))
		if held > most:
			best = index
			most = held
	_pick_food(best)
	_food_spin.value = float(mini(int(_food_spin.max_value), need))
	_sync_quantity_field(_food_spin)
	_refresh_state()


func _whole_battle_food() -> int:
	return SupplyCalculator.food_per_turn(_own_and_helpers().x + _own_and_helpers().y, false) * SupplyCalculator.BATTLE_MAX_TURNS


## Soldiers chosen from the garrison (x) and from the neighbours (y).
func _own_and_helpers() -> Vector2i:
	var sums := Vector2i.ZERO
	for hero_id in _hero_controls:
		var controls: Dictionary = _hero_controls[hero_id]
		if not (controls["check"] as CheckBox).button_pressed: continue
		if str(controls.home) == "": sums.x += int((controls["spin"] as SpinBox).value)
		else: sums.y += int((controls["spin"] as SpinBox).value)
	return sums


func _populate() -> void:
	for child in _hero_list.get_children():
		_hero_list.remove_child(child)
		child.queue_free()
	_hero_controls.clear()

	var is_defense := _is_defense_deployment()
	if is_defense:
		_title_label.text = "방어"
		_caption.text = "막는다"
	else:
		_title_label.text = "출진"
		_caption.text = "출진"
	if is_defense:
		_city_label.text = "%s의 침공을 %s에서 방어" % [
			str(_payload.get("target_city_name", "침공 도시")),
			str(_payload.get("source_city_name", "방어 도시")),
		]
	else:
		_city_label.text = "%s → %s" % [
			str(_payload.get("source_city_name", "출발 도시")),
			str(_payload.get("target_city_name", "대상 도시")),
		]
	_place_heading.text = "누가 오나" if is_defense else "어디로 가나"
	_way_label.text = "↑" if is_defense else "↓"
	_hero_heading.text = "누가 막을까" if is_defense else "누가 나갈까"
	_remain_caption.text = "예비 병력" if is_defense else "성에 남는 병력"
	var source_id := str(_payload.get("source_city_id", ""))
	var target_id := str(_payload.get("target_city_id", ""))
	_source_label.text = str(_payload.get("source_city_name", ""))
	_target_label.text = str(_payload.get("target_city_name", ""))
	_source_note.text = "%s · 병력 %s" % [_show_city(source_id, _source_disc), _count(int(_payload.get("source_troops", 0)))]
	var known: Variant = null
	var hud := _hud()
	if hud != null and hud.get("right") != null:
		known = hud.call("intel_value", hud.get("right"), target_id, "troops")
	_target_note.text = "%s · 병력 %s" % [_show_city(target_id, _target_disc), "?" if known == null else _count(int(known))]
	if is_defense and hud != null and hud.get("invasion_window") != null:
		# what the messenger said, and where the player chose to meet them
		var window: Control = hud.get("invasion_window")
		_target_note.text = "%s · %s" % [_show_city(target_id, _target_disc), window.call("spoken")]
		_title_label.text = str({"sea": "바다에서 맞선다", "port": "포구에서 막는다"}.get(str(window.call("pending").get("defence", "")), "성에서 막는다"))
	_cargo_heading.text = "무엇을 먹일까" if is_defense else "가져갈 것"
	for node in _gold_line + _salt_line: node.visible = not is_defense
	for index in _food_buttons.size():
		_food_buttons[index].visible = is_defense or index < ALL_FOOD_INDEX
		_food_buttons[index].position = Vector2(index * 110, 154) if is_defense else Vector2(84 + index * 100, 240)
		_food_buttons[index].size.x = 104 if is_defense else 92
	var lift := -146.0 if is_defense else 0.0
	for node in _food_line: node.position.y = float(node.get_meta("home_y", node.position.y)) + (-90.0 if is_defense else 0.0)
	_endurance_label.position.y = 394.0 + lift - (30.0 if is_defense else 0.0)
	for node in _supply_rule: node.position.y = 384.0 + lift - (30.0 if is_defense else 0.0)
	_unapplied_food_amount = -1
	for spin: SpinBox in [_gold_spin, _food_spin, _salt_spin]:
		spin.set_value_no_signal(0.0)
	if not is_defense:
		_food_type_option.select(0)
		_gold_spin.max_value = float(maxi(0, int(_payload.get("gold_available", 0))))
		_salt_spin.max_value = float(maxi(0, int(_payload.get("salt_available", 0))))
		_update_food_spin_limit()
	for spin: SpinBox in [_gold_spin, _food_spin, _salt_spin]:
		_sync_quantity_field(spin)

	var heroes: Array = _payload.get("heroes", [])
	for index in range(heroes.size()):
		var hero: Dictionary = heroes[index]
		_add_hero_row(hero, index == 0 or (is_defense and index < Muster.MAX_COMMANDERS))
	var helpers: Array = _payload.get("helpers", [])
	for helper in helpers: _add_hero_row(helper, false)
	for tab in _tabs: tab.visible = not helpers.is_empty()
	_hero_scroll.position.y = 198.0 if helpers.is_empty() else 256.0
	_hero_scroll.size.y = 836.0 - _hero_scroll.position.y
	_show_tab(0)
	_focus_hero(str(heroes[0].get("hero_id", "")) if not heroes.is_empty() else "")
	if is_defense:
		_fill_sensibly()


func _add_hero_row(hero: Dictionary, default_selected: bool) -> void:
	var hero_id := str(hero.get("hero_id", ""))
	if hero_id.is_empty():
		return
	var row := Button.new()
	row.toggle_mode = true
	row.focus_mode = Control.FOCUS_NONE
	row.custom_minimum_size = Vector2(620, 112)
	row.add_theme_stylebox_override("normal", _box(Color(.02, .055, .065, .16), Color(.52, .48, .35, .0), 0))
	row.add_theme_stylebox_override("hover", _box(Color(.13, .23, .25, .6), Color(.52, .48, .35, .0), 0))
	row.add_theme_stylebox_override("pressed", _box(Color(.22, .19, .12, .7), GOLD, 0))
	row.add_theme_stylebox_override("hover_pressed", _box(Color(.26, .22, .14, .8), GOLD, 0))
	row.pressed.connect(_focus_hero.bind(hero_id))
	_hero_list.add_child(row)
	_rule(row, Vector2(0, 111), 620)

	var check := CheckBox.new()
	check.position = Vector2(8, 38)
	check.focus_mode = Control.FOCUS_NONE
	check.add_theme_icon_override("checked", _check_on)
	check.add_theme_icon_override("unchecked", _check_off)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		check.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	check.button_pressed = default_selected
	check.toggled.connect(_on_selection_changed.bind(hero_id))
	row.add_child(check)

	var entry := _hero_entry(hero_id)
	var face := WorldMapHeroPortraitHelper.load_hero_face_texture(entry)
	if face != null:
		var ground := Panel.new()
		ground.position = Vector2(60, 18)
		ground.size = Vector2(76, 76)
		ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ground.add_theme_stylebox_override("panel", _box(Color("#29383e"), Color("#29383e"), 38))
		row.add_child(ground)
		var side := minf(face.get_width(), face.get_height()) / 1.8
		var head := AtlasTexture.new()
		head.atlas = face
		head.region = Rect2((face.get_width() - side) * .5, maxf(0.0, (face.get_height() - side) * .12), side, side)
		var picture := _art(row, head, Vector2(60, 18), Vector2(76, 76), true)
		var own_mask := _round_material.duplicate() as ShaderMaterial
		own_mask.set_shader_parameter("atlas_origin", head.region.position / face.get_size())
		own_mask.set_shader_parameter("atlas_scale", head.region.size / face.get_size())
		picture.material = own_mask
		_art(row, load(CRAFT + "ring.png"), Vector2(57, 15), Vector2(82, 82))

	var name_label := _text(row, str(hero.get("display_name", hero_id)), Vector2(154, 10), Vector2(240, 40), 26, IVORY, true)
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var unit := str(UNIT_KO.get(str(entry.get("unit_type", "")), ""))
	var facts := PackedStringArray()
	var home := str(hero.get("home_city_id", ""))
	if home != "":
		facts.append("%s에서" % hero.get("home_city_name", ""))
	if not unit.is_empty():
		facts.append(unit)
	facts.append("통솔 %d" % int(hero.get("leadership", hero.get("command", 0))))
	facts.append("무력 %d" % (WorldMapOfficerDispatch.stat(entry, "martial") if not entry.is_empty() else int(hero.get("war", 0))))
	var facts_label := _text(row, " · ".join(facts), Vector2(154, 50), Vector2(250, 26), 18, MUTED)
	row.tooltip_text = "이끌 수 있는 병력 %d명" % int(hero.get("command_limit", 0))
	var status := _format_state_badge_for_row(str(hero.get("state_badge", "")))
	if status != "정상":
		facts_label.text += " · " + status
		facts_label.add_theme_color_override("font_color", Color("#ffc761"))

	var hero_command_limit := maxi(0, int(hero.get("command_limit", _payload.get("max_deployable_troops", 0))))
	var spare := int(_payload.get("max_deployable_troops", 0)) if home == "" else int(hero.get("home_spare_troops", 0))
	var max_for_hero := mini(hero_command_limit, maxi(0, spare))
	var spin := SpinBox.new()
	spin.min_value = 0.0
	spin.max_value = float(max_for_hero)
	spin.step = 1.0
	spin.prefix = "병력"
	spin.value = 0.0
	if default_selected and max_for_hero > 0:
		spin.value = 1.0
	spin.editable = default_selected and max_for_hero > 0
	spin.value_changed.connect(_on_troop_value_changed.bind(hero_id))
	_add_quantity_field(row, spin, name_label.text, Rect2(446, 12, 160, 42), Rect2(154, 78, 452, 26))

	_hero_controls[hero_id] = {
		"check": check,
		"row": row,
		"spin": spin,
		"command_limit": hero_command_limit,
		"home": home,
		"home_name": str(hero.get("home_city_name", "")),
		"spare": spare,
	}


func _on_selection_changed(selected: bool, hero_id: String) -> void:
	var fed := int(_food_spin.value) >= _whole_battle_food()
	var controls: Dictionary = _hero_controls.get(hero_id, {})
	var spin := controls.get("spin", null) as SpinBox
	if spin != null:
		spin.editable = selected and int(spin.max_value) > 0
		if selected and int(spin.value) <= 0:
			spin.value = 0.0
			if int(spin.max_value) > 0:
				spin.value = 1.0
		elif not selected:
			spin.value = 0.0
		_sync_quantity_field(spin)
	if str(controls.get("home", "")) != "" and not _filling:
		_filling = true
		_fill_home(str(controls.home)) # helpers bring what their city can spare
		_filling = false
		if fed: # enough for everyone stays enough
			_food_spin.value = float(mini(int(_food_spin.max_value), maxi(int(_food_spin.value), _whole_battle_food())))
			_sync_quantity_field(_food_spin)
	_refresh_state()


func _on_troop_value_changed(_value: float, _hero_id: String) -> void:
	_refresh_state()


func _make_cargo_spin(prefix_text: String) -> SpinBox:
	var spin := SpinBox.new()
	spin.min_value = 0.0
	spin.max_value = 0.0
	spin.step = 1.0
	spin.prefix = prefix_text
	spin.custom_minimum_size.x = 110.0
	spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spin.value_changed.connect(_on_cargo_value_changed)
	return spin


## `spin` keeps the value and its limits; the number button and the slider are two hands on the same value.
func _add_quantity_field(parent: Control, spin: SpinBox, hero_name: String, button_rect: Rect2, slider_rect: Rect2) -> void:
	spin.hide()
	parent.add_child(spin)
	var button := Button.new()
	button.position = button_rect.position
	button.size = button_rect.size
	_style_button(button, 6, 24)
	button.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var well := _box(Color(.012, .035, .045, .92), Color(.55, .49, .33, .8), 6)
	button.add_theme_stylebox_override("normal", well)
	parent.add_child(button)
	spin.set_meta("quantity_button", button)
	var slider := HSlider.new()
	slider.position = slider_rect.position
	slider.size = slider_rect.size
	slider.focus_mode = Control.FOCUS_NONE
	slider.step = 1.0
	_style_slider(slider)
	parent.add_child(slider)
	spin.set_meta("quantity_slider", slider)
	slider.value_changed.connect(func(value: float) -> void:
		if spin == _food_spin:
			_unapplied_food_amount = -1
		spin.value = value
		_sync_quantity_field(spin)
		_refresh_state())
	var label := spin.prefix.strip_edges()
	if not hero_name.is_empty():
		label = "%s %s" % [hero_name, label]
	button.pressed.connect(_open_quantity.bind(spin, label, button))
	spin.value_changed.connect(func(_value: float) -> void: _sync_quantity_field(spin))
	_sync_quantity_field(spin)


func _sync_quantity_field(spin: SpinBox) -> void:
	var button := spin.get_meta("quantity_button", null) as Button
	if button == null:
		return
	var pending := spin == _food_spin and _unapplied_food_amount >= 0
	var shown := _unapplied_food_amount if pending else int(spin.value)
	button.text = "%d%s" % [shown, " !" if pending else ""]
	button.disabled = not spin.editable or spin.max_value <= 0.0
	button.tooltip_text = "눌러서 숫자로 넣기 · 최대 %d" % int(spin.max_value)
	var slider := spin.get_meta("quantity_slider") as HSlider
	slider.max_value = maxf(spin.max_value, 1.0)
	slider.set_value_no_signal(spin.value)
	slider.editable = not button.disabled
	slider.modulate.a = .35 if button.disabled else 1.0


func _open_quantity(spin: SpinBox, label: String, button: Button) -> void:
	if button.disabled:
		return
	_quantity_target = spin
	_quantity_button = button
	var current := _unapplied_food_amount if spin == _food_spin and _unapplied_food_amount >= 0 else int(spin.value)
	var title := _food_type_label(_selected_food_type()) if spin == _food_spin else label
	_quantity_dialog.call("edit_amount", title, current, int(spin.max_value))


func _apply_quantity(amount: int) -> void:
	if not is_instance_valid(_quantity_target) or _payload.is_empty():
		return
	if not _quantity_target.editable or amount < 0 or amount > int(_quantity_target.max_value):
		return
	if _quantity_target == _food_spin:
		_unapplied_food_amount = -1
	_quantity_target.value = float(amount)
	_sync_quantity_field(_quantity_target)
	_refresh_state()


func _reset_quantity_editor() -> void:
	_quantity_target = null
	_quantity_button = null
	if is_instance_valid(_quantity_dialog):
		_quantity_dialog.hide()


func _on_quantity_visibility_changed() -> void:
	if _quantity_dialog.visible:
		return
	var former_button := _quantity_button
	_quantity_target = null
	_quantity_button = null
	if is_instance_valid(former_button) and former_button.is_visible_in_tree():
		_restore_quantity_focus.call_deferred(former_button)


func _restore_quantity_focus(button: Button) -> void:
	if is_instance_valid(button) and button.is_inside_tree() and button.is_visible_in_tree() and not button.disabled:
		button.grab_focus()


func _on_food_type_changed(_index: int) -> void:
	var requested := _unapplied_food_amount if _unapplied_food_amount >= 0 else int(_food_spin.value)
	_update_food_spin_limit()
	_unapplied_food_amount = requested if requested > int(_food_spin.max_value) else -1
	if _unapplied_food_amount < 0:
		_food_spin.value = float(requested)
	_sync_quantity_field(_food_spin)
	_refresh_state()


func _on_cargo_value_changed(_value: float) -> void:
	_refresh_state()


func _update_food_spin_limit() -> void:
	if _food_spin == null:
		return
	var food_type := _selected_food_type()
	var held := 0
	for kind in (SupplyCalculator.FOOD_TYPES if food_type == Muster.ALL_FOOD else [food_type]): held += maxi(0, int(_payload.get("%s_available" % kind, 0)))
	_food_spin.max_value = float(held)
	if food_type == Muster.ALL_FOOD: _food_spin.value = float(held)
	_food_spin.value = minf(_food_spin.value, _food_spin.max_value)


func _selected_food_type() -> String:
	if _food_type_option == null or _food_type_option.selected < 0:
		return "rice"
	if _food_type_option.selected == ALL_FOOD_INDEX: return Muster.ALL_FOOD
	return str(SupplyCalculator.FOOD_TYPES[_food_type_option.selected])


func _food_type_label(food_type: String) -> String:
	return str({"rice": "쌀", "barley": "보리", "seafood": "수산물"}.get(food_type, food_type))


func _refresh_state() -> void:
	if _filling: return
	var deployment := _collect_deployment()
	var selected_count := (deployment.get("selected_hero_ids", []) as Array).size()
	var total_troops := int(deployment.get("total_assigned_troops", 0))
	var source_troops := int(_payload.get("source_troops", 0))
	var max_deployable := int(_payload.get("max_deployable_troops", 0))
	var food_type := _selected_food_type()
	var loaded_gold := int(_gold_spin.value) if _gold_spin != null else 0
	var loaded_food := int(_food_spin.value) if _food_spin != null else 0
	var minimum_gold := SupplyCalculator.minimum_gold(total_troops)
	var minimum_food := SupplyCalculator.minimum_food(total_troops)
	var warnings: Array[String] = []
	if not _is_defense_deployment() and _unapplied_food_amount >= 0:
		warnings.append("%s 보유량은 %d입니다. 식량 수량을 다시 적용해 주세요." % [
			_food_type_label(food_type), int(_food_spin.max_value),
		])
	if selected_count <= 0:
		if _is_defense_deployment():
			warnings.append("방어할 장수를 1명 이상 선택해야 합니다.")
		else:
			warnings.append("출정할 장수를 1명 이상 선택해야 합니다.")
	if total_troops <= 0:
		if _is_defense_deployment():
			warnings.append("방어 병력을 배정하십시오.")
		else:
			warnings.append("출정 병력을 배정하십시오.")
	var sides := _own_and_helpers()
	if sides.x > max_deployable:
		warnings.append("도시에 최소 1명의 병력은 남겨야 합니다.")
	if sides.x > source_troops:
		warnings.append("배정 병력이 주둔 병력을 초과했습니다.")
	for hero_id_variant in _hero_controls.keys():
		var hero_id := str(hero_id_variant)
		var controls: Dictionary = _hero_controls.get(hero_id, {})
		var check := controls.get("check", null) as CheckBox
		var spin := controls.get("spin", null) as SpinBox
		if check == null or spin == null or not check.button_pressed:
			continue
		if int(spin.value) <= 0 and total_troops > 0:
			warnings.append("%s에게 병력을 1명 이상 주거나 선택을 풀어 주세요." % _get_hero_display_name(hero_id))
		var command_limit := maxi(0, int(controls.get("command_limit", 0)))
		if int(spin.value) > command_limit:
			warnings.append("%s 병력이 지휘한계를 초과했습니다." % _get_hero_display_name(hero_id))
	if _is_defense_deployment():
		if selected_count > Muster.MAX_COMMANDERS: warnings.append("한 번에 %d명까지 나갈 수 있습니다. 장수를 줄여 주세요." % Muster.MAX_COMMANDERS)
		for home in _homes():
			var called := 0
			var some := {}
			for id in _hero_controls:
				if str(_hero_controls[id].home) == home and (_hero_controls[id]["check"] as CheckBox).button_pressed:
					some = _hero_controls[id]
					called += int((some["spin"] as SpinBox).value)
			if called > int(some.spare): warnings.append("%s에서 보낼 수 있는 병력은 %s명까지입니다." % [some.home_name, _count(int(some.spare))])
		if total_troops > 0 and loaded_food < minimum_food and _granary() >= minimum_food: warnings.append("한 턴이라도 먹이려면 식량 %d이 필요합니다." % minimum_food)
	if not _is_defense_deployment():
		if loaded_gold < minimum_gold:
			warnings.append("최소 군자금 %d이 필요합니다." % minimum_gold)
		if loaded_food < minimum_food:
			warnings.append("최소 1턴 식량 %d이 필요합니다." % minimum_food)
		var current_limits := SupplyCalculator.deployment_limits(max_deployable, loaded_gold, loaded_food, max_deployable)
		if total_troops > int(current_limits.get("maximum", 0)):
			warnings.append("현재 적재한 금·식량 기준 출전 가능 상한을 초과했습니다.")
	_allocation_summary_label.text = "장수 %d명 · 보낼 수 있는 병력 최대 %s" % [selected_count, _count(max_deployable)]
	_troops_big.text = _count(total_troops)
	if _is_defense_deployment():
		_allocation_summary_label.text = "장수 %d명 · 성에서 %s%s" % [selected_count, _count(sides.x), " · 지원군 %s" % _count(sides.y) if sides.y > 0 else ""]
		var own := 0
		var called := 0
		var offered := 0
		for id in _hero_controls:
			var on: bool = (_hero_controls[id]["check"] as CheckBox).button_pressed
			if str(_hero_controls[id].home) == "": own += int(on)
			else:
				offered += 1
				called += int(on)
		_tabs[0].text = "%s · %d명 나감" % [_payload.get("source_city_name", ""), own]
		_tabs[1].text = "이웃 성 · %d명 부름" % called if called > 0 else "이웃 성에서 부르기 · %d명" % offered
	_remain_big.text = _count(maxi(0, source_troops - sides.x))
	_remain_big.add_theme_color_override("font_color", WARN if source_troops - sides.x < source_troops * .2 else GREEN)
	for index in _food_buttons.size():
		_food_buttons[index].set_pressed_no_signal(index == _food_type_option.selected)
	_food_icon.texture = load(CRAFT + "res_" + (food_type if food_type != Muster.ALL_FOOD else "rice") + ".png")
	_food_spin.get_meta("quantity_slider").editable = food_type != Muster.ALL_FOOD
	_food_spin.get_meta("quantity_button").disabled = food_type == Muster.ALL_FOOD
	var salt := int(_payload.get("salt_available", 0)) if _is_defense_deployment() else int(_salt_spin.value)
	var forecast := SupplyCalculator.predict_supply(total_troops, loaded_food, salt)
	var turns := int(forecast.get("sustained_turns", 0))
	_endurance_label.text = "" if total_troops <= 0 else ("전투가 끝날 때까지 식량이 버팁니다." if bool(forecast.get("reaches_turn_limit", false)) else "이 식량으로 %d턴 버팁니다. 전투는 최대 %d턴입니다." % [turns, SupplyCalculator.BATTLE_MAX_TURNS])
	_endurance_label.add_theme_color_override("font_color", GREEN if bool(forecast.get("reaches_turn_limit", false)) else Color("#ffc761"))
	if not _is_defense_deployment():
		_gold_spin.tooltip_text = "최소 %d / 보유 %d" % [minimum_gold, int(_gold_spin.max_value)]
		_food_spin.tooltip_text = "%s 최소 %d / 보유 %d" % [_food_type_label(food_type), minimum_food, int(_food_spin.max_value)]
		_salt_spin.tooltip_text = "보유 %d" % int(_salt_spin.max_value)
	_button_hint_label.visible = not warnings.is_empty()
	_button_hint_label.text = warnings[0] if not warnings.is_empty() else ""
	_button_hint_label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.42, 1.0))
	_confirm_button.disabled = not warnings.is_empty()


func _format_supply_line(label: String, need: int, available: int) -> String:
	var status := "부족"
	if available >= need:
		status = "충분"
	return "%s %d / 보유 %d  %s" % [label, need, available, status]


func _get_missing_supply_reasons(cost: Dictionary) -> Array[String]:
	var reasons: Array[String] = []
	if int(_payload.get("food_available", 0)) < int(cost.get("food", 0)):
		reasons.append("식량이 부족합니다.")
	if int(_payload.get("gold_available", 0)) < int(cost.get("gold", 0)):
		reasons.append("금이 부족합니다.")
	if int(_payload.get("salt_available", 0)) < int(cost.get("salt", 0)):
		reasons.append("소금이 부족합니다.")
	return reasons


func _format_state_badge_for_row(raw_badge: String) -> String:
	var badge := raw_badge.strip_edges()
	if badge.is_empty():
		return "정상"
	return badge.replace("[", "").replace("]", "").strip_edges()


func _clamp_to_viewport() -> void:
	var viewport_size := get_viewport_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0 or _canvas == null:
		return
	position = Vector2.ZERO
	size = viewport_size
	var k := minf(viewport_size.x / 1920.0, viewport_size.y / 1080.0)
	var logical := viewport_size / k
	_backdrop.size = viewport_size
	_canvas.scale = Vector2.ONE * k
	_canvas.size = logical
	var extra := logical - Vector2(1920, 1080)
	_center.position.x = 490.0 + extra.x * .5
	_right.position.x = 1240.0 + extra.x
	_footer.position = Vector2(1240.0 + extra.x, extra.y)


func _collect_deployment() -> Dictionary:
	var selected_hero_ids: Array[String] = []
	var troop_allocation := {}
	var total_troops := 0
	for hero_id_variant in _hero_controls.keys():
		var hero_id := str(hero_id_variant)
		var controls: Dictionary = _hero_controls.get(hero_id, {})
		var check := controls.get("check", null) as CheckBox
		var spin := controls.get("spin", null) as SpinBox
		if check == null or spin == null or not check.button_pressed:
			continue
		var troops := maxi(0, int(spin.value))
		var command_limit := maxi(0, int(controls.get("command_limit", spin.max_value)))
		troops = mini(troops, command_limit)
		selected_hero_ids.append(hero_id)
		troop_allocation[hero_id] = troops
		total_troops += troops
	var food_type := _selected_food_type()
	var carried_gold := int(_gold_spin.value) if _gold_spin != null else 0
	var carried_food := int(_food_spin.value) if _food_spin != null else 0
	var carried_salt := int(_salt_spin.value) if _salt_spin != null else 0
	var helper_homes := {}
	for id in selected_hero_ids:
		if str(_hero_controls[id].home) != "": helper_homes[id] = str(_hero_controls[id].home)
	var fed := carried_food # what a defence eats is no cargo
	if _is_defense_deployment(): carried_food = 0
	var supply_cost := {"food": carried_food, "gold": carried_gold, "salt": carried_salt, food_type: carried_food}
	return {
		"deployment_type": str(_payload.get("deployment_type", "attack")),
		"source_city_id": str(_payload.get("source_city_id", "")),
		"target_city_id": str(_payload.get("target_city_id", "")),
		"mode": str(_payload.get("mode", "manual")),
		"selected_hero_ids": selected_hero_ids,
		"attacker_troop_allocation": troop_allocation,
		"defender_troop_allocation": troop_allocation,
		"total_assigned_troops": total_troops,
		"supply_cost": supply_cost,
		"attacker_carried_gold": carried_gold,
		"attacker_food_type": food_type,
		"attacker_food_amount": carried_food,
		"attacker_salt_amount": carried_salt,
		"supply_source_city_id": str(_payload.get("source_city_id", "")),
		"helper_homes": helper_homes,
		"defence_food_type": food_type,
		"defence_food_amount": fed,
	}


func _granary() -> int:
	var held := 0
	for kind in SupplyCalculator.FOOD_TYPES: held += maxi(0, int(_payload.get("%s_available" % kind, 0)))
	return held


func _calculate_supply_cost(total_troops: int) -> Dictionary:
	return {"food": SupplyCalculator.minimum_food(total_troops), "gold": SupplyCalculator.minimum_gold(total_troops), "salt": 0}


func _can_pay_supply_cost(cost: Dictionary) -> bool:
	return int(_payload.get("%s_available" % _selected_food_type(), 0)) >= int(cost.get("food", 0)) \
		and int(_payload.get("gold_available", 0)) >= int(cost.get("gold", 0)) \
		and int(cost.get("salt", 0)) >= 0


func _is_defense_deployment() -> bool:
	return str(_payload.get("deployment_type", "attack")) == "defense"


func _get_hero_display_name(hero_id: String) -> String:
	var heroes: Array = _payload.get("heroes", []) + _payload.get("helpers", [])
	for hero_variant in heroes:
		if not (hero_variant is Dictionary):
			continue
		var hero: Dictionary = hero_variant
		if str(hero.get("hero_id", "")) == hero_id:
			return str(hero.get("display_name", hero_id))
	return hero_id


func _on_confirm_pressed() -> void:
	_refresh_state()
	if _confirm_button.disabled:
		return
	var deployment := _collect_deployment()
	if _is_defense_deployment():
		deployment_confirmed.emit(deployment)
		return
	_confirm_dialog.dialog_text = "금 %d, %s %d, 소금 %d\n승리하면 남은 보급은 점령 도시로 옮겨집니다. 패배하거나 30턴 제한으로 철수하면 잃습니다.\n출진할까요?" % [
		int(deployment.get("attacker_carried_gold", 0)),
		_food_type_label(str(deployment.get("attacker_food_type", "rice"))),
		int(deployment.get("attacker_food_amount", 0)),
		int(deployment.get("attacker_salt_amount", 0)),
	]
	_confirm_dialog.popup_centered()


func _emit_confirmed_deployment() -> void:
	if _payload.is_empty():
		return
	_refresh_state()
	if not _confirm_button.disabled:
		deployment_confirmed.emit(_collect_deployment())


func _on_cancel_pressed() -> void:
	deployment_cancelled.emit()
	close()
