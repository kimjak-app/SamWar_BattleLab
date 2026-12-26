extends ConfirmationDialog
## One draft for the keyboard, keypad and slider. Only Apply emits a value.

signal quantity_applied(amount: int)

var _input: LineEdit
var _slider: HSlider
var _hint: Label
var _limits: Label
var _maximum := 0
var _syncing := false
var _replace_next_digit := true


## The look shared by the number window and the final confirmation: dark ink, thin brass line, the game's own letters.
static func window_theme() -> Theme:
	var body: Font = preload("res://assets/ui/worldmap/confirmed623/rev625/Pretendard-Bold.otf")
	var serif: Font = preload("res://assets/font/noto_serif_kr/NotoSerifKR-Bold.otf")
	var gold := Color("#c0a56a")
	var ivory := Color("#fff6df")
	var theme := Theme.new()
	theme.default_font = body
	theme.default_font_size = 20
	var make := func(fill: Color, line: Color, radius: int, pad: int) -> StyleBoxFlat:
		var box := StyleBoxFlat.new()
		box.bg_color = fill
		box.border_color = line
		box.set_border_width_all(1)
		box.set_corner_radius_all(radius)
		box.set_content_margin_all(pad)
		return box
	theme.set_stylebox("panel", "AcceptDialog", make.call(Color("#13242b"), Color(0, 0, 0, 0), 0, 18))
	var frame: StyleBoxFlat = make.call(Color("#13242b"), gold, 10, 0)
	frame.expand_margin_top = 46
	frame.set_border_width_all(2)
	frame.expand_margin_left = 4
	frame.expand_margin_right = 4
	frame.expand_margin_bottom = 4
	frame.shadow_color = Color(0, 0, 0, .55)
	frame.shadow_size = 22
	theme.set_stylebox("embedded_border", "Window", frame)
	theme.set_stylebox("embedded_unfocused_border", "Window", frame)
	theme.set_font("title_font", "Window", serif)
	theme.set_font_size("title_font_size", "Window", 24)
	theme.set_color("title_color", "Window", Color("#ffe3a3"))
	theme.set_constant("title_height", "Window", 46)
	theme.set_stylebox("normal", "Button", make.call(Color("#1a333c"), gold.darkened(.25), 8, 8))
	theme.set_stylebox("hover", "Button", make.call(Color("#294d57"), gold, 8, 8))
	theme.set_stylebox("pressed", "Button", make.call(Color("#66522f"), gold, 8, 8))
	theme.set_stylebox("disabled", "Button", make.call(Color(.05, .09, .1, .9), Color(.34, .39, .38, .5), 8, 8))
	theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	theme.set_color("font_color", "Button", ivory)
	theme.set_color("font_hover_color", "Button", ivory)
	theme.set_color("font_pressed_color", "Button", ivory)
	theme.set_color("font_disabled_color", "Button", Color("#7c8b8c"))
	theme.set_font_size("font_size", "Button", 22)
	theme.set_color("font_color", "Label", ivory)
	theme.set_stylebox("normal", "LineEdit", make.call(Color(.012, .035, .045, 1), gold, 6, 8))
	theme.set_stylebox("focus", "LineEdit", make.call(Color(0, 0, 0, 0), Color("#e9cd88"), 6, 8))
	theme.set_color("font_color", "LineEdit", ivory)
	theme.set_color("font_selected_color", "LineEdit", Color("#13242b"))
	theme.set_color("selection_color", "LineEdit", Color("#e9cd88"))
	theme.set_stylebox("slider", "HSlider", make.call(Color(.10, .16, .17, 1), Color(.29, .34, .34, .8), 5, 3))
	theme.set_stylebox("grabber_area", "HSlider", make.call(Color("#bd9c52"), Color("#bd9c52"), 5, 3))
	theme.set_stylebox("grabber_area_highlight", "HSlider", make.call(Color("#e3c46f"), Color("#e3c46f"), 5, 3))
	return theme


func _ready() -> void:
	theme = window_theme()
	dialog_hide_on_ok = false
	get_ok_button().text = "적용"
	get_cancel_button().text = "취소"
	for button in [get_ok_button(), get_cancel_button()]:
		button.custom_minimum_size = Vector2(150, 48)
	confirmed.connect(_apply)

	var content := VBoxContainer.new()
	content.custom_minimum_size.x = 380
	content.add_theme_constant_override("separation", 12)
	add_child(content)

	_input = LineEdit.new()
	_input.placeholder_text = "숫자 직접 입력"
	_input.max_length = 16
	_input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_input.custom_minimum_size.y = 58
	_input.add_theme_font_size_override("font_size", 34)
	_input.text_changed.connect(_on_text_changed)
	_input.text_submitted.connect(func(_value: String) -> void: _apply())
	content.add_child(_input)

	_slider = HSlider.new()
	_slider.custom_minimum_size.y = 24
	_slider.step = 1.0
	_slider.value_changed.connect(_on_slider_changed)
	content.add_child(_slider)

	_limits = Label.new()
	_limits.add_theme_font_size_override("font_size", 17)
	_limits.add_theme_color_override("font_color", Color("#a8b8b9"))
	content.add_child(_limits)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 5)
	content.add_child(grid)
	for label: String in ["7", "8", "9", "4", "5", "6", "1", "2", "3", "지우기", "0", "⌫"]:
		var button := Button.new()
		button.text = label
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 46
		button.set_meta("sfx_silent", true) # a number typed quickly makes no noise
		button.pressed.connect(_on_keypad_pressed.bind(label))
		grid.add_child(button)

	_hint = Label.new()
	_hint.custom_minimum_size.y = 24
	_hint.add_theme_color_override("font_color", Color(1.0, 0.72, 0.42))
	content.add_child(_hint)


func edit_amount(label: String, current: int, maximum: int) -> void:
	title = "%s 수량" % label
	_maximum = maxi(0, maximum)
	_syncing = true
	_slider.max_value = float(_maximum)
	_slider.editable = _maximum > 0
	_limits.text = "범위: 0 ~ %d" % _maximum
	_input.text = str(current)
	_syncing = false
	_on_text_changed(_input.text)
	_replace_next_digit = true
	popup_centered()
	_input.grab_focus()
	_input.select_all()


func _on_keypad_pressed(key: String) -> void:
	var draft := _input.text
	if key == "지우기":
		draft = ""
	elif key == "⌫":
		draft = "" if _replace_next_digit else draft.left(-1)
	elif _replace_next_digit or draft == "0":
		draft = key
	elif draft.length() < _input.max_length:
		draft += key
	_input.text = draft
	_input.caret_column = draft.length()
	_on_text_changed(draft)


func _on_text_changed(draft: String) -> void:
	if _syncing:
		return
	_replace_next_digit = false
	var amount := _parse_draft()
	if draft.is_empty():
		_hint.text = "수량을 입력해 주세요."
	elif amount < 0:
		_hint.text = "0 이상의 정수를 입력해 주세요."
	elif amount > _maximum:
		_hint.text = "최대 %d까지 입력할 수 있어요." % _maximum
	elif _maximum == 0:
		_hint.text = "선택할 수 있는 수량이 없어요."
	else:
		_hint.text = ""
	_slider.set_value_no_signal(clampf(float(amount), 0.0, float(_maximum)))
	get_ok_button().disabled = not _hint.text.is_empty()


func _on_slider_changed(amount: float) -> void:
	if _syncing:
		return
	_input.text = str(int(amount))
	_input.caret_column = _input.text.length()
	_on_text_changed(_input.text)


func _parse_draft() -> int:
	if _input.text.is_empty() or not _input.text.is_valid_int():
		return -1
	return int(_input.text)


func _apply() -> void:
	var amount := _parse_draft()
	if not visible or get_ok_button().disabled or amount < 0 or amount > _maximum:
		return
	quantity_applied.emit(amount)
	hide()
