class_name WorldMapOfficerPicker
extends VBoxContainer

## Queue 65: the one officer list every "send an officer" command shows. show_rows() takes the rows of
## WorldMapOfficerDispatch.candidates() (already sorted) and draws one line per officer - small portrait, name and
## the command's score ("등용 199"). One line is always selected (the first = the best) unless the list is empty.
## Look (Drive 173): dark ink rows, thin bronze line, the selected row keeps a teal tint and a check mark.

signal officer_selected(hero_id: String)

const ROW_HEIGHT := 40.0
const PORTRAIT_SIZE := 34.0
const INK := Color(0.09, 0.115, 0.135, 0.96)
const INK_HOVER := Color(0.12, 0.155, 0.18, 0.98)
const TEAL := Color(0.10, 0.30, 0.31, 0.98)
const BRONZE := Color(0.60, 0.47, 0.27, 0.9)
const TEXT := Color(0.90, 0.88, 0.82)
const TEXT_SELECTED := Color(0.62, 0.93, 0.88)

var command_id := ""
var selected_hero_id := ""

var _title: Label = null
var _scroll: ScrollContainer = null
var _list: VBoxContainer = null
var _empty: Label = null
var _signature := ""


func _init() -> void:
	name = "OfficerPicker"
	add_theme_constant_override("separation", 4)
	_title = Label.new()
	_title.name = "PickerTitle"
	add_child(_title)
	_scroll = ScrollContainer.new()
	_scroll.name = "PickerScroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_list = VBoxContainer.new()
	_list.name = "PickerRows"
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 2)
	_scroll.add_child(_list)
	_empty = Label.new()
	_empty.name = "PickerEmpty"
	_empty.text = "보낼 수 있는 장수가 없습니다. (부상·포로·파견 중 제외)"
	_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty.visible = false
	add_child(_empty)


## Redraws only when the officers, their order or their scores changed, so calling it every refresh keeps the
## player's selection and never rebuilds the rows under the mouse.
func show_rows(rows: Array[Dictionary], command: String) -> void:
	var signature := command
	for row in rows:
		signature += "|%s:%s" % [str(row.hero_id), str(row.score_text)]
	if signature == _signature:
		return
	_signature = signature
	command_id = command
	_title.text = "보낼 장수 · %s 높은 순" % _criteria_text(command)
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var ids: Array[String] = []
	for row in rows:
		ids.append(str(row.hero_id))
		_list.add_child(_build_row(row))
	if not ids.has(selected_hero_id):
		selected_hero_id = ids[0] if not ids.is_empty() else ""
	_empty.visible = ids.is_empty()
	_scroll.visible = not ids.is_empty()
	var visible_rows := mini(ids.size(), maxi(1, int(WorldMapOfficerDispatch.tuning_number("picker", "max_visible_rows", 5.0))))
	_scroll.custom_minimum_size = Vector2(300.0, visible_rows * (ROW_HEIGHT + 2.0))
	_refresh_selection()


func get_selected_hero_id() -> String:
	return selected_hero_id


func get_row_ids() -> Array[String]:
	var ids: Array[String] = []
	for child in _list.get_children():
		if not child.is_queued_for_deletion():
			ids.append(str(child.get_meta("hero_id", "")))
	return ids


func get_row_texts() -> Array[String]:
	var texts: Array[String] = []
	for child in _list.get_children():
		if not child.is_queued_for_deletion():
			texts.append("%s %s" % [str(child.get_meta("hero_name", "")), str(child.get_meta("score_text", ""))])
	return texts


func select(hero_id: String) -> bool:
	if not get_row_ids().has(hero_id):
		return false
	selected_hero_id = hero_id
	_refresh_selection()
	officer_selected.emit(hero_id)
	return true


func _criteria_text(command: String) -> String:
	var parts: Array[String] = []
	for field in (WorldMapOfficerDispatch.COMMANDS.get(command, {}) as Dictionary).get("score", []):
		parts.append(str(WorldMapOfficerDispatch.STAT_LABELS.get(field, field)))
	return "+".join(parts)


func _build_row(row: Dictionary) -> Button:
	var button := Button.new()
	button.name = "Row_%s" % str(row.hero_id)
	button.set_meta("hero_id", str(row.hero_id))
	button.set_meta("hero_name", str(row.name))
	button.set_meta("score_text", str(row.score_text))
	button.custom_minimum_size = Vector2(0.0, ROW_HEIGHT)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_ALL
	button.pressed.connect(select.bind(str(row.hero_id)))
	var line := HBoxContainer.new()
	line.name = "Line"
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.set_anchors_preset(Control.PRESET_FULL_RECT)
	line.offset_left = 6.0
	line.offset_right = -8.0
	line.add_theme_constant_override("separation", 8)
	button.add_child(line)
	var portrait := TextureRect.new()
	portrait.name = "Portrait"
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.custom_minimum_size = Vector2(PORTRAIT_SIZE, PORTRAIT_SIZE)
	portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.texture = WorldMapHeroPortraitHelper.load_hero_portrait_texture(row.get("hero", {}))
	line.add_child(portrait)
	var name_label := Label.new()
	name_label.name = "Name"
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.text = str(row.name)
	line.add_child(name_label)
	var score_label := Label.new()
	score_label.name = "Score"
	score_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	score_label.text = str(row.score_text)
	line.add_child(score_label)
	return button


func _refresh_selection() -> void:
	for child in _list.get_children():
		if child.is_queued_for_deletion():
			continue
		var button := child as Button
		var selected := str(button.get_meta("hero_id", "")) == selected_hero_id
		button.add_theme_stylebox_override("normal", _row_style(TEAL if selected else INK))
		button.add_theme_stylebox_override("hover", _row_style(TEAL if selected else INK_HOVER))
		button.add_theme_stylebox_override("pressed", _row_style(INK_HOVER))
		button.add_theme_stylebox_override("focus", _row_style(TEAL if selected else INK_HOVER))
		var name_label := button.get_node("Line/Name") as Label
		name_label.text = ("✓ " if selected else "") + str(button.get_meta("hero_name", ""))
		for label_name in ["Line/Name", "Line/Score"]:
			(button.get_node(label_name) as Label).add_theme_color_override("font_color", TEXT_SELECTED if selected else TEXT)


func _row_style(colour: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = colour
	style.border_color = BRONZE
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	return style
