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


func _ready() -> void:
	dialog_hide_on_ok = false
	get_ok_button().text = "적용"
	get_cancel_button().text = "취소"
	confirmed.connect(_apply)

	var content := VBoxContainer.new()
	content.custom_minimum_size.x = 290
	content.add_theme_constant_override("separation", 8)
	add_child(content)

	_input = LineEdit.new()
	_input.placeholder_text = "숫자 직접 입력"
	_input.max_length = 16
	_input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_input.custom_minimum_size.y = 34
	_input.text_changed.connect(_on_text_changed)
	_input.text_submitted.connect(func(_value: String) -> void: _apply())
	content.add_child(_input)

	_slider = HSlider.new()
	_slider.custom_minimum_size.y = 24
	_slider.step = 1.0
	_slider.value_changed.connect(_on_slider_changed)
	content.add_child(_slider)

	_limits = Label.new()
	_limits.add_theme_font_size_override("font_size", 13)
	content.add_child(_limits)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 5)
	content.add_child(grid)
	for label: String in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "지우기", "0", "⌫"]:
		var button := Button.new()
		button.text = label
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 30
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
