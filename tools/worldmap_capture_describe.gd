extends RefCounted
## Queue 52: what is on the world map screen, read from the scene tree (no game code is changed or called to write).
## Used by tools/worldmap_capture.gd for the .json beside each picture, and by its test.
##   windows     - the centre windows / popups / overlays that are shown (name, path, rect)
##   buttons     - every button shown: text, enabled, rect, role, style, toggle / pressed state
##   numbers     - every shown label (2D and the 3D map's Label3D) whose text holds a number: value text, node path, the
##                 script that owns the node (the nearest ancestor with a script), rect
##   duplicates  - whole numbers of two digits or more shown by two or more nodes (the same number, not necessarily
##                 the same quantity; only_flags marks numbers that only different cities' flags share)
##   turn_button - the turn button's rect and the shown windows it overlaps
##   inputs      - every shown widget a number or a choice is entered with (SpinBox, slider, option list): its range,
##                 step and value now

const WINDOW_NAMES := ["CityDetailPanel", "HudMenuPopup", "ManualTradeOrderPanel", "InternalTradeTransferPanel", "tech_tree_overlay_mvp", "Window",
	"CityActionPanel", "PlayerAttackDeploymentPanel", "AudioSettingsPopup", "CityInfoPanel", "LeftWorldStatusPanel", "TurnSummaryPopup"]
const SIDE_PANELS := ["CityInfoPanel", "LeftWorldStatusPanel"]
const ROLE_MAIN := "주 행동"
const ROLE_CANCEL := "취소·보조"
const ROLE_TAB := "탭·옵션"
const ROLE_CLOSE := "닫기"
const ROLE_NUMBER := "숫자판"


static func shown(control: Control, screen: Rect2) -> bool:
	if not control.is_visible_in_tree(): return false
	var rect := control.get_global_rect()
	if rect.size.x < 1.0 or rect.size.y < 1.0: return false
	if not screen.intersects(rect): return false
	var node: Node = control
	while node != null:
		if node is CanvasItem and (node as CanvasItem).modulate.a * (node as CanvasItem).self_modulate.a < 0.02: return false
		if node is CanvasLayer and not (node as CanvasLayer).visible: return false
		node = node.get_parent()
	return true


static func rect_list(rect: Rect2) -> Array:
	return [snappedf(rect.position.x, 0.1), snappedf(rect.position.y, 0.1), snappedf(rect.size.x, 0.1), snappedf(rect.size.y, 0.1)]


static func owner_script(node: Node) -> String:
	var at := node
	while at != null:
		var script: Script = at.get_script()
		if script != null and not script.resource_path.is_empty(): return "%s (%s)" % [script.resource_path, at.name]
		at = at.get_parent()
	return ""


static func walk(node: Node, out: Array) -> void:
	out.append(node)
	for child in node.get_children(true):
		walk(child, out)


static func style_name(button: BaseButton) -> String:
	if not button.has_theme_stylebox_override("normal"):
		return "기본 테마"
	var box := button.get_theme_stylebox("normal")
	if box is StyleBoxFlat:
		return "StyleBoxFlat #%s%s" % [(box as StyleBoxFlat).bg_color.to_html(true), (" " + box.resource_name) if not box.resource_name.is_empty() else ""]
	if box is StyleBoxTexture:
		var texture := (box as StyleBoxTexture).texture
		return "StyleBoxTexture %s" % (texture.resource_path.get_file() if texture != null else "")
	return box.get_class()


static func role_of(button: BaseButton, text: String) -> String:
	var parent := button.get_parent()
	if parent is SpinBox: return ROLE_NUMBER
	var name := str(button.name)
	if text.contains("닫기") or text == "×" or text == "X" or name.contains("Close"): return ROLE_CLOSE
	if text.contains("취소") or name.contains("Cancel"): return ROLE_CANCEL
	if button is OptionButton or button is CheckBox or button is CheckButton or button.toggle_mode or name.contains("Tab") or (parent != null and str(parent.name).contains("Tab")): return ROLE_TAB
	# a row of buttons where one is tinted differently from the others: tabs that show the selection by colour
	if parent != null:
		var tints := {}
		var row := 0
		for sibling in parent.get_children():
			if sibling is BaseButton and (sibling as BaseButton).is_visible_in_tree() and str(sibling.name).begins_with("@"):
				row += 1
				tints[(sibling as BaseButton).modulate] = true
		if str(button.name).begins_with("@") and row >= 2 and tints.size() >= 2: return ROLE_TAB
	return ROLE_MAIN


static func button_text(button: BaseButton) -> String:
	if button is Button and not (button as Button).text.is_empty(): return (button as Button).text
	var labels := []
	for child in button.find_children("*", "Label", true, false):
		if not (child as Label).text.is_empty(): labels.append((child as Label).text)
	if not labels.is_empty(): return " ".join(labels)
	if not button.tooltip_text.is_empty(): return "(%s)" % button.tooltip_text
	return "(%s)" % button.name


static func describe(main: Node, screen_size: Vector2) -> Dictionary:
	var screen := Rect2(Vector2.ZERO, screen_size)
	var nodes := []
	walk(main, nodes)
	var windows := []
	var inputs := []
	var buttons := []
	var numbers := []
	var digits := RegEx.new()
	digits.compile("(?<![\\d.,])\\d[\\d,]*(?![\\d,]*\\.\\d)")   # whole numbers; the parts of 1.00 are not numbers of their own
	var by_number := {}
	for node in nodes:
		if node is Control and shown(node, screen):
			var control := node as Control
			var path := str(main.get_path_to(control))
			if WINDOW_NAMES.has(str(control.name)) and (control is PanelContainer or control is Panel or control.get_child_count() > 0):
				windows.append({"name": str(control.name), "path": path, "rect": rect_list(control.get_global_rect()), "side_panel": SIDE_PANELS.has(str(control.name))})
			if control is Range and not control is ScrollBar and not control is ProgressBar:
				var value_range := control as Range
				inputs.append({"widget": control.get_class(), "path": path, "min": value_range.min_value, "max": value_range.max_value, "step": value_range.step, "value": value_range.value,
					"editable": (control as SpinBox).editable if control is SpinBox else (control as Slider).editable if control is Slider else true, "rect": rect_list(control.get_global_rect()), "source_script": owner_script(control)})
			elif control is OptionButton:
				var option := control as OptionButton
				var items := []
				for i in option.item_count: items.append(option.get_item_text(i))
				inputs.append({"widget": "OptionButton", "path": path, "items": items, "value": option.get_item_text(option.selected) if option.selected >= 0 else "", "editable": not option.disabled,
					"rect": rect_list(control.get_global_rect()), "source_script": owner_script(control)})
			if control is BaseButton and (control as BaseButton).mouse_filter != Control.MOUSE_FILTER_IGNORE:
				var button := control as BaseButton
				var text := button_text(button)
				var entry := {"text": text, "path": path, "enabled": not button.disabled, "rect": rect_list(button.get_global_rect()), "role": role_of(button, text), "style": style_name(button),
					"pressed_style": button.has_theme_stylebox_override("pressed") or not button.has_theme_stylebox_override("normal"),
					"keeps_selection": button.toggle_mode or button is OptionButton, "selected_now": button.button_pressed and button.toggle_mode, "modulate": "#" + button.modulate.to_html(true)}
				if button is OptionButton:
					entry["option_selected"] = (button as OptionButton).get_item_text((button as OptionButton).selected) if (button as OptionButton).selected >= 0 else ""
					entry["option_count"] = (button as OptionButton).item_count
				buttons.append(entry)
			var value := ""
			if control is Label: value = (control as Label).text
			elif control is RichTextLabel: value = (control as RichTextLabel).get_parsed_text()
			elif control is Button: value = (control as Button).text
			elif control is LineEdit: value = (control as LineEdit).text
			if not value.is_empty() and digits.search(value) != null:
				var source := owner_script(control)
				numbers.append({"text": value, "path": path, "source_script": source, "rect": rect_list(control.get_global_rect()), "kind": control.get_class()})
				for found in digits.search_all(value):
					var token := found.get_string().replace(",", "")
					if token.length() >= 2: by_number[token] = by_number.get(token, []) + [path]
		elif node is Label3D and (node as Label3D).is_visible_in_tree() and digits.search((node as Label3D).text) != null:
			var label := node as Label3D
			var viewport := label.get_viewport()
			var camera := viewport.get_camera_3d() if viewport != null else null
			if camera == null or camera.is_position_behind(label.global_position): continue
			var point := camera.unproject_position(label.global_position)
			if not Rect2(Vector2.ZERO, Vector2(viewport.get_visible_rect().size)).has_point(point): continue
			var path3 := str(main.get_path_to(label)) if main.is_ancestor_of(label) else str(label.get_path())
			numbers.append({"text": label.text, "path": path3, "source_script": owner_script(label), "rect": [snappedf(point.x, 0.1), snappedf(point.y, 0.1), 0.0, 0.0], "kind": "Label3D"})
			for found in digits.search_all(label.text):
				var token := found.get_string().replace(",", "")
				if token.length() >= 2: by_number[token] = by_number.get(token, []) + [path3]
	var duplicates := []
	for token in by_number:
		var paths := {}
		for path in by_number[token]: paths[path] = true
		if paths.size() >= 2:
			# only_flags: every place is a 3D flag's troop plate (different cities that happen to hold the same number)
			duplicates.append({"number": token, "count": paths.size(), "paths": paths.keys(), "only_flags": paths.keys().all(func(p): return str(p).contains("Banner_"))})
	duplicates.sort_custom(func(a, b): return int(a.count) > int(b.count) or (int(a.count) == int(b.count) and str(a.number) < str(b.number)))
	var turn := {}
	var compass := main.get_node_or_null("WorldMapUI/TurnEndCompass") as Control
	if compass != null and shown(compass, screen):
		var hit := compass.find_child("TurnEndHitArea", true, false) as Control
		var rect := (hit if hit != null else compass).get_global_rect()
		var overlaps := []
		for window in windows:
			var other := Rect2(window.rect[0], window.rect[1], window.rect[2], window.rect[3])
			if other.intersects(rect):
				var cut := other.intersection(rect)
				overlaps.append({"window": window.name, "overlap_px": int(cut.size.x * cut.size.y)})
		turn = {"rect": rect_list(rect), "overlaps": overlaps}
	return {"screen": [int(screen_size.x), int(screen_size.y)], "windows": windows, "inputs": inputs, "buttons": buttons, "numbers": numbers, "duplicates": duplicates, "turn_button": turn}
