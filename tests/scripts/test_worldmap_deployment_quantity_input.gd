extends SceneTree

const DeploymentPanel := preload("res://scripts/player_attack_deployment_panel.gd")

var _checks := 0
var _failed := 0
var _confirmed: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var panel := DeploymentPanel.new()
	root.add_child(panel)
	panel.deployment_confirmed.connect(func(result: Dictionary) -> void: _confirmed.append(result))
	panel.open(_payload())
	await process_frame

	var hero: SpinBox = panel._hero_controls["h1"]["spin"]
	var field: Button = hero.get_meta("quantity_button")
	var dialog = panel._quantity_dialog
	if not is_instance_valid(dialog) or not field.visible:
		_check(false, "visible quantity trigger and live modal")
		quit(1)
		return
	field.pressed.emit()
	await process_frame
	_check(dialog.visible, "troop button opens the editor")
	_check(dialog._input.text == "1", "single soldier default remains one")
	dialog._on_keypad_pressed("2")
	dialog._on_keypad_pressed("7")
	_check(dialog._input.text == "27" and int(dialog._slider.value) == 27, "keypad and slider agree")
	_check(int(hero.value) == 1, "draft has not changed assignment")
	dialog._on_keypad_pressed("⌫")
	_check(dialog._input.text == "2", "delete one character")
	dialog._on_keypad_pressed("지우기")
	_check(dialog.get_ok_button().disabled, "empty input cannot be applied")
	_type(dialog, "-1")
	_check(dialog.get_ok_button().disabled, "negative input is rejected")
	_type(dialog, "72.5")
	_check(dialog.get_ok_button().disabled, "fractional input is rejected")
	_type(dialog, "121")
	_check(dialog.get_ok_button().disabled and dialog._hint.text.contains("120"), "over-limit input shows actual maximum")
	dialog._slider.value = 17
	_check(dialog._input.text == "17", "slider updates direct input")
	dialog._input.text_submitted.emit("17")
	_check(int(hero.value) == 17 and not dialog.visible, "enter applies exact non-multiple of ten")
	_check(_confirmed.is_empty(), "quantity apply does not start battle")
	field.pressed.emit()
	_type(dialog, "22")
	dialog.get_cancel_button().pressed.emit()
	await process_frame
	_check(not dialog.visible and int(hero.value) == 17, "cancel discards draft")

	_set_quantity(panel._gold_spin, dialog, 40)
	_set_quantity(panel._food_spin, dialog, 120)
	_set_quantity(panel._salt_spin, dialog, 7)
	_check(not panel._confirm_button.disabled, "valid attack assignment can open confirmation")
	panel._food_type_option.select(1)
	panel._food_type_option.item_selected.emit(1)
	_check(panel._confirm_button.disabled and panel._button_hint_label.text.contains("72"), "changed stock blocks sortie with actual limit")
	_check(panel._food_spin.get_meta("quantity_button").text.contains("120"), "previous requested quantity is still visible")
	panel._food_spin.get_meta("quantity_button").pressed.emit()
	_check(dialog._input.text == "120" and dialog.get_ok_button().disabled, "no silent acceptance of clamped value")
	_type(dialog, "72")
	dialog.get_ok_button().pressed.emit()
	_check(not panel._confirm_button.disabled and int(panel._food_spin.value) == 72, "legal revised food amount enables sortie")
	panel._confirm_button.pressed.emit()
	_check(panel._confirm_dialog.visible and _confirmed.is_empty(), "attack retains final confirmation")
	panel._confirm_dialog.get_ok_button().pressed.emit()
	_check(_confirmed.size() == 1, "final confirmation emits one deployment")
	if _confirmed.size() == 1:
		_check(_confirmed[0].attacker_food_type == "barley" and _confirmed[0].attacker_food_amount == 72 and _confirmed[0].attacker_carried_gold == 40 and _confirmed[0].attacker_salt_amount == 7, "attack payload uses applied values")

	var next_payload := _payload("defense")
	panel.open(next_payload)
	await process_frame
	# 김작 2026-12-27 09:26: a defence chooses its food; gold and salt stay an attack's cargo
	_check((panel._gold_line + panel._salt_line).all(func(node: CanvasItem) -> bool: return not node.visible) and panel._food_line.all(func(node: CanvasItem) -> bool: return node.visible), "defense does not expose expedition cargo")
	_check(int(panel._gold_spin.value) == 0 and int(panel._salt_spin.value) == 0, "defense cannot inherit attack cargo")
	hero = panel._hero_controls["h1"]["spin"]
	field = hero.get_meta("quantity_button")
	field.pressed.emit()
	_type(dialog, "23")
	dialog.get_ok_button().pressed.emit()
	var second: Dictionary = panel._hero_controls["h2"]
	var second_button: Button = second.spin.get_meta("quantity_button")
	_check(second.check.button_pressed and int(second.spin.value) > 0, "a defence starts with everyone who can stand")
	second.check.button_pressed = false
	_check(second_button.disabled, "unchecked commander cannot edit troops")
	second.check.button_pressed = true
	_check(not second_button.disabled, "selecting commander enables its quantity button")
	second.check.button_pressed = false
	panel._confirm_button.pressed.emit()
	_check(_confirmed.size() == 2, "defense still confirms through its original path")
	if _confirmed.size() == 2:
		_check(int(_confirmed[1].defender_troop_allocation.h1) == 23 and int(_confirmed[1].attacker_food_amount) == 0 and int(_confirmed[1].defence_food_amount) == int(panel._food_spin.value), "defense payload keeps exact troops and no cargo")

	field.pressed.emit()
	_type(dialog, "99")
	panel.open(_payload())
	await process_frame
	_check(not dialog.visible and panel._quantity_target == null, "reopen clears a former city's draft")
	var zero := _payload()
	zero["salt_available"] = 0
	panel.open(zero)
	_check(panel._salt_spin.get_meta("quantity_button").disabled, "zero-stock field is disabled")
	await process_frame
	print("LAYOUT: ", root.size, " ", panel.get_global_rect())
	_check(panel.get_global_rect().end.x <= root.size.x and panel.get_global_rect().end.y <= root.size.y, "panel fits test viewport")
	# 752: fewer soldiers than chosen commanders. "Fill sensibly" must not leave a chosen one without soldiers.
	var few := _payload()
	few.source_troops = 2
	few.max_deployable_troops = 1
	panel.call("open", few)
	await process_frame
	for id in ["h1", "h2"]: (panel._hero_controls[id]["check"] as CheckBox).button_pressed = true
	(panel._hero_controls["h1"]["spin"] as SpinBox).value = 1
	(panel._hero_controls["h2"]["spin"] as SpinBox).value = 0
	_check(panel._confirm_button.disabled and panel._button_hint_label.text.contains("1명 이상"), "a chosen commander without soldiers blocks the sortie")
	panel._fill_sensibly()
	var left: Array = []
	for id in ["h1", "h2"]:
		if (panel._hero_controls[id]["check"] as CheckBox).button_pressed: left.append(int((panel._hero_controls[id]["spin"] as SpinBox).value))
	_check(left == [1] and not panel._confirm_button.disabled, "filling with one soldier leaves one commander and can be sent %s %s" % [left, panel._button_hint_label.text])
	panel.queue_free()
	await process_frame
	print("DEPLOYMENT_QUANTITY: %d/%d passed" % [_checks - _failed, _checks])
	quit(0 if _failed == 0 else 1)


func _payload(kind: String = "attack") -> Dictionary:
	return {
		"deployment_type": kind, "source_city_name": "한성", "target_city_name": "개성",
		"source_troops": 300, "max_deployable_troops": 299, "gold_available": 500,
		"rice_available": 120, "barley_available": 72, "seafood_available": 0, "salt_available": 10,
		"heroes": [
			{"hero_id": "h1", "display_name": "장수 하나", "command_limit": 120},
			{"hero_id": "h2", "display_name": "장수 둘", "command_limit": 100},
		],
	}


func _type(dialog: ConfirmationDialog, value: String) -> void:
	var field: LineEdit = dialog.get("_input")
	field.text = value
	field.text_changed.emit(value)


func _set_quantity(spin: SpinBox, dialog: ConfirmationDialog, amount: int) -> void:
	var field: Button = spin.get_meta("quantity_button")
	field.pressed.emit()
	_type(dialog, str(amount))
	dialog.get_ok_button().pressed.emit()


func _check(ok: bool, scenario: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		push_error(scenario)
