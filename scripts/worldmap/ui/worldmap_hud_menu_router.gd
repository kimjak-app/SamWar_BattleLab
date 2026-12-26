class_name WorldMapHudMenuRouter
extends Control

signal menu_closing(menu_id: StringName)
signal city_selection_observed(marker: Node)

## Queue 41 (3D HUD connection): the top menu opens the world map's existing windows instead of new UI.
##   diplomacy / intel -> CityDetailPanel on its "외교·첩보" tab (diplomacy / spy sub-tab, the real action cards)
##   trade             -> CityDetailPanel "무역 · 타국무역" tab (+ the manual trade order window for an own city)
##   system            -> save / load (the existing one-slot save functions) + sound settings
##   military          -> recruit for the selected own city (the existing recruitment request, base 100 per press;
##                        queue 69: the troops raised follow the sent officer's 지휘+무력, the population falls).
##                        Queue 65: the officer list (지휘+무력 높은 순) picks who is sent; that officer is then
##                        dispatched (파견 중) for the turns in officer_actions_tuning.json
##   personnel / info  -> "준비 중" (no window exists yet)
## The same menu again closes it, another menu switches. A city click shows CityDetailPanel for that city (its storage).
## Every window here stops the mouse, so a click on it never reaches the 3D map (which only takes unhandled input).
## Queue 43 (layout): the screen has three slots - left = the world status panel, right = the city panel, centre = the
## space between them under the top margin. The centre shows ONE menu window (CityDetailPanel or the popup; opening one
## hides the other); in the trade menu its sub-window (main's manual trade order window or internal transfer window, one
## at a time) takes CityDetailPanel's place until it closes. Each gets a vertical scroll inside, so a window taller than
## the centre slot scrolls instead of overlapping or running off the screen. A trade sub-window that main
## opens on its own (the city action "교역") switches to the trade menu, so it never shows without it. The layout is
## re-applied every frame while a centre window is shown (content and the left / right panels move).
## get_center_windows() is what the city interior picture checks to fold itself away.
## Queue 66: the city panel's "재야 장수 N명" line opens the popup with that city's ronin (name, portrait, the four
## stats). Queue 68: in an own city each ronin has a "등용" button; it shows the officer list (지력+정치 높은 순)
## and "등용 보내기" sends the chosen officer (WorldMapRecruit). The answer comes when the turn ends.

const CITY_DETAIL_MENUS := [&"diplomacy", &"intel", &"trade"]
const POPUP_MENUS := [&"system", &"military", &"personnel", &"info", &"ronin"]
const PANEL_GAP := 12.0
const UI163_PANEL := preload("res://assets/worldmap/ui/ui163/lacquer_panel.tres")
const DETAIL_PANEL_PATH := "WorldMapUI/CityDetailPanel"
const LEFT_PANEL_PATH := "WorldMapUI/LeftWorldStatusPanel"
const RIGHT_PANEL_PATH := "WorldMapUI/CityInfoPanel"
const DETAIL_CONTENT_NAME := "MarginContainer"   # CityDetailPanel's only child (main's @onready paths are resolved before we move it)
## main member, its only child (main holds both by reference), close method
const TRADE_SUB_WINDOWS := [
	["_manual_trade_order_panel", "ManualTradeOrderPanelContent", "_close_manual_trade_order_panel"],
	["_internal_trade_transfer_panel", "InternalTradeTransferPanelContent", "_close_internal_trade_transfer_panel"],
]
const SCROLL_NAME := "HudScroll"
const SUB_WINDOW_WIDTH := 600.0   # main's own width for both trade sub-windows, kept while the centre slot has room
const RECRUIT_AMOUNT := 100
const RONIN_VISIBLE_ROWS := 6   # Queue 66: more rows scroll
const RECRUIT_COMMAND := "conscript"   # Queue 65: the officer command id of 모병 (sort = 지휘+무력)
# Tab ids are worldmap_main's UNIFIED_PANEL_TAB_* / DIPLOMACY_SPY_TAB_* / CITY_DETAIL_TAB_* values.
const PLACEHOLDER_TEXT := {&"personnel": "인사 — 준비 중입니다.", &"info": "정보 — 준비 중입니다."}

var world_map: Node = null
var top_nav: Control = null
var open_menu: StringName = &""

var _popup: PanelContainer = null
var _popup_title: Label = null
var _popup_body: Label = null
var _popup_buttons: HBoxContainer = null
var _officer_picker: WorldMapOfficerPicker = null   # Queue 65: shown in the military popup
var _spy_officer_picker: WorldMapOfficerPicker = null   # Queue 70: inside main's 첩보 card (정탐 sends this officer)
var _envoy_picker: WorldMapOfficerPicker = null   # Queue 71: inside main's 외교 card (the envoy)
var _chancellor_slot: VBoxContainer = null   # Queue 72: the 재상 seat inside the tech window
var _chancellor_label: Label = null
var _chancellor_picker: WorldMapOfficerPicker = null
var _ronin_list: VBoxContainer = null               # Queue 66: the ronin of one city
var _ronin_scroll: ScrollContainer = null
var _ronin_city_id := ""
var _recruit_target := ""   # Queue 68: the ronin the officer list is open for
var _installed := false
var _detail_shown := false   # CityDetailPanel was shown by this router (a menu or a city click) and not closed since
var _detail_replaced := false   # CityDetailPanel is hidden only because a trade sub-window took its place


func install(nav: Control, map: Node) -> void:
	top_nav = nav
	world_map = map
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_popup()
	call_deferred("_connect_city_markers")
	var city_panel := world_map.get_node_or_null(RIGHT_PANEL_PATH)
	if city_panel != null and city_panel.has_signal("ronin_list_requested"):
		city_panel.connect("ronin_list_requested", open_ronin_list)
	_installed = true


## Queue 66: the city panel asked for a city's ronin. The same city again closes the list.
func open_ronin_list(city_id: String) -> void:
	if not _installed or city_id.is_empty():
		return
	var same := open_menu == &"ronin" and _ronin_city_id == city_id
	close_all()
	if same:
		return
	_ronin_city_id = city_id
	_recruit_target = ""
	_open_popup(&"ronin")


## Returns the menu that is open after the press ("" = closed).
func route(menu_id: StringName) -> StringName:
	if not _installed or world_map == null:
		return &""
	if open_menu == menu_id:
		close_all()
		return &""
	close_all()
	if CITY_DETAIL_MENUS.has(menu_id):
		_open_city_detail(menu_id)
	elif POPUP_MENUS.has(menu_id):
		_open_popup(menu_id)
	else:
		return &""
	open_menu = menu_id
	return open_menu


## Closes every centre window, also CityDetailPanel shown by a city click (queue 43: one centre window at a time).
func close_all() -> void:
	if open_menu != &"":
		menu_closing.emit(open_menu)
	if CITY_DETAIL_MENUS.has(open_menu):
		for sub in TRADE_SUB_WINDOWS:
			if world_map.has_method(sub[2]):
				world_map.call(sub[2])
		world_map.set("_unified_primary_tab", "city-detail")
	if _detail_shown:
		var panel := _city_detail_panel()
		if panel != null:
			panel.visible = false
		_detail_shown = false
	_detail_replaced = false
	if _popup != null:
		_popup.visible = false
	open_menu = &""


func get_city_detail_panel() -> Control:
	return _city_detail_panel()


func get_popup() -> PanelContainer:
	return _popup


## The centre windows on screen now (CityDetailPanel, the popup, the trade sub-window).
func get_center_windows() -> Array[Control]:
	var windows: Array[Control] = []
	for window in [_city_detail_panel() if _detail_shown else null, _popup, _trade_sub_window() if open_menu == &"trade" else null]:
		if window is Control and is_instance_valid(window) and (window as Control).is_visible_in_tree():
			windows.append(window)
	return windows


## The centre slot: between the left and right panels (their real rects, they can be dragged), from the HUD top margin
## down to PANEL_GAP above the bottom edge.
func get_center_slot() -> Rect2:
	var viewport_size := get_viewport().get_visible_rect().size
	var top := maxf(WorldMapHudPresentationController.HUD_MIN_TOP_MARGIN, viewport_size.y * WorldMapHudPresentationController.HUD_TOP_MARGIN_RATIO)
	var left := PANEL_GAP
	var right := viewport_size.x - PANEL_GAP
	var left_panel := _visible_world_control(LEFT_PANEL_PATH)
	if left_panel != null:
		left = left_panel.get_global_rect().end.x + PANEL_GAP
	var right_panel := _visible_world_control(RIGHT_PANEL_PATH)
	if right_panel != null:
		right = right_panel.get_global_rect().position.x - PANEL_GAP
	return Rect2(left, top, maxf(0.0, right - left), maxf(0.0, viewport_size.y - PANEL_GAP - top))


func _process(_delta: float) -> void:
	if not _installed or world_map == null or not is_instance_valid(world_map):
		return
	if open_menu != &"trade" and _trade_sub_window() != null:
		_adopt_trade_menu()
	_refresh_spy_officer_picker()
	_refresh_envoy_picker()
	_refresh_chancellor_slot()
	_layout_center()


## Queue 72: the 재상 seat of the tech window (main's DomesticTechTreeOverlayContent, under its header row): who sits,
## the research speed, and a list (지력 high first) to seat somebody else. A change counts from the next turn.
func _refresh_chancellor_slot() -> void:
	WorldMapChancellor.sync_office(world_map)   # a change made anywhere (the left panel's dropdown too) is noted on its turn
	if not world_map.has_method("_is_domestic_tech_tree_overlay_open_mvp") or not bool(world_map.call("_is_domestic_tech_tree_overlay_open_mvp")):
		return
	if _chancellor_slot == null or not is_instance_valid(_chancellor_slot):
		var content := world_map.find_child("DomesticTechTreeOverlayContent", true, false)
		if content == null:
			return
		_chancellor_slot = VBoxContainer.new()
		_chancellor_slot.name = "ChancellorSlot"
		_chancellor_slot.add_theme_constant_override("separation", 4)
		var row := HBoxContainer.new()
		row.name = "ChancellorSlotRow"
		row.add_theme_constant_override("separation", 8)
		_chancellor_slot.add_child(row)
		_chancellor_label = Label.new()
		_chancellor_label.name = "ChancellorSlotLabel"
		_chancellor_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(_chancellor_label)
		var change := Button.new()
		change.name = "ChancellorChangeButton"
		change.text = "재상 고르기"
		change.pressed.connect(func() -> void: _chancellor_picker.visible = not _chancellor_picker.visible)
		row.add_child(change)
		var clear := Button.new()
		clear.name = "ChancellorClearButton"
		clear.text = "비우기"
		clear.pressed.connect(func() -> void: _appoint_chancellor(""))
		row.add_child(clear)
		_chancellor_picker = WorldMapOfficerPicker.new()
		_chancellor_picker.name = "ChancellorPicker"
		_chancellor_picker.visible = false
		_chancellor_picker.officer_selected.connect(_appoint_chancellor)
		_chancellor_slot.add_child(_chancellor_picker)
		content.add_child(_chancellor_slot)
		content.move_child(_chancellor_slot, mini(1, content.get_child_count() - 1))
	var current := WorldMapChancellor.chancellor_id(world_map)
	if not current.is_empty():
		_chancellor_picker.selected_hero_id = current   # the list shows who sits; nobody is seated by opening it
	_chancellor_picker.show_rows(WorldMapChancellor.candidates(world_map), "chancellor")
	var research := WorldMapChancellor.national_research_text(world_map)
	_chancellor_label.text = WorldMapChancellor.summary_text(world_map) + ("" if research.is_empty() else "\n" + research)


func _appoint_chancellor(hero_id: String) -> void:
	if not WorldMapChancellor.appoint(world_map, hero_id):
		return
	world_map.call("_refresh_left_world_status_panel")
	if world_map.has_method("_refresh_domestic_tech_tree_overlay_mvp"):
		world_map.call("_refresh_domestic_tech_tree_overlay_mvp")


## Queue 71: the same for main's 외교 card (DiplomacyActionCard / DiplomacyActionContent): the envoy, 정치 high first.
func _refresh_envoy_picker() -> void:
	var card: Variant = world_map.get("_diplomacy_action_card")
	if not (card is Control) or not (card as Control).is_visible_in_tree():
		return
	if _envoy_picker == null or not is_instance_valid(_envoy_picker):
		var content := (card as Control).get_node_or_null("DiplomacyActionContent")
		if content == null:
			return
		_envoy_picker = WorldMapOfficerPicker.new()
		_envoy_picker.name = "EnvoyPicker"
		_envoy_picker.officer_selected.connect(func(hero_id: String) -> void:
			WorldMapEnvoyMission.requested_officer_id = hero_id
			world_map.call("_refresh_diplomacy_action_card", world_map.get("selected_city_marker")))
		content.add_child(_envoy_picker)
		content.move_child(_envoy_picker, mini(2, content.get_child_count() - 1))
	_envoy_picker.show_rows(WorldMapEnvoyMission.candidates(world_map), WorldMapEnvoyMission.COMMAND)
	WorldMapEnvoyMission.requested_officer_id = _envoy_picker.get_selected_hero_id()


## Queue 70: main builds the 첩보 card (SpyActionCard / SpyActionContent); the picker is added to it from here, under
## the status line, and the chosen officer is what 정탐 sends. Nothing is drawn while the card is hidden.
func _refresh_spy_officer_picker() -> void:
	var card: Variant = world_map.get("_spy_action_card")
	if not (card is Control) or not (card as Control).is_visible_in_tree():
		return
	if _spy_officer_picker == null or not is_instance_valid(_spy_officer_picker):
		var content := (card as Control).get_node_or_null("SpyActionContent")
		if content == null:
			return
		_spy_officer_picker = WorldMapOfficerPicker.new()
		_spy_officer_picker.name = "SpyOfficerPicker"
		_spy_officer_picker.officer_selected.connect(func(hero_id: String) -> void:
			WorldMapSpyMission.requested_officer_id = hero_id
			world_map.call("_refresh_spy_action_card", world_map.get("selected_city_marker")))
		content.add_child(_spy_officer_picker)
		content.move_child(_spy_officer_picker, mini(2, content.get_child_count() - 1))
	_spy_officer_picker.show_rows(WorldMapSpyMission.candidates(world_map), WorldMapSpyMission.COMMAND)
	WorldMapSpyMission.requested_officer_id = _spy_officer_picker.get_selected_hero_id()


## main opened a trade sub-window by itself (the city action "교역" sets the trade tab first): that is the trade menu.
func _adopt_trade_menu() -> void:
	if _popup != null:
		_popup.visible = false
	open_menu = &"trade"
	_show_city_detail_panel()


# ---------------------------------------------------------------- CityDetailPanel (diplomacy / intel / trade / city click)
func _open_city_detail(menu_id: StringName) -> void:
	match menu_id:
		&"diplomacy":
			world_map.set("_unified_primary_tab", "diplomacy-spy")
			world_map.set("_selected_diplomacy_spy_tab", "diplomacy")
		&"intel":
			world_map.set("_unified_primary_tab", "diplomacy-spy")
			world_map.set("_selected_diplomacy_spy_tab", "spy")
		&"trade":
			world_map.set("_unified_primary_tab", "trade")
			world_map.set("_selected_city_detail_tab", "external-trade")
	_show_city_detail_panel()
	if menu_id == &"trade":
		var city_id := str(world_map.get("selected_city_id"))
		if not city_id.is_empty() and bool(world_map.call("_is_city_owned_by_player_mvp", city_id)) and not (world_map.call("_get_external_trade_candidate_city_ids", city_id) as Array).is_empty():
			world_map.call("_open_manual_trade_order_panel")
			_layout_center()


func _show_city_detail_panel() -> void:
	var panel := _city_detail_panel()
	if panel == null:
		return
	if bool(world_map.get("_is_unified_city_panel_collapsed")) and world_map.has_method("_set_unified_city_panel_collapsed"):
		world_map.call("_set_unified_city_panel_collapsed", false)
	panel.visible = true
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_detail_shown = true
	world_map.call("_refresh_unified_panel_content")
	_layout_center()


## Queue 43: the menu window sits at the top right of the centre slot (left of the city panel). In the trade menu the
## trade sub-window takes CityDetailPanel's place (addendum 7: it replaces the trade tab, never covers it); when the
## sub-window closes (save / cancel) the same trade tab comes back. Each window is as tall as it needs, at most the slot
## height, and scrolls inside beyond that. The popup is centred in the slot.
func _layout_center() -> void:
	var slot := get_center_slot()
	var order := _trade_sub_window() if open_menu == &"trade" else null
	var detail := _city_detail_panel() if _detail_shown else null
	if detail != null:
		if order != null and detail.visible:
			detail.visible = false   # replaced in place by the sub-window
			_detail_replaced = true
		elif order == null and _detail_replaced:
			detail.visible = true    # the sub-window closed: the trade tab is back
			_detail_replaced = false
	if detail != null and detail.is_visible_in_tree():
		_fit_center_window(detail, _ensure_scroll(detail, DETAIL_CONTENT_NAME), slot, minf(detail.size.x, slot.size.x))
	if order != null:
		_use_common_trade_frame(order)
		order.set_anchors_preset(Control.PRESET_TOP_LEFT)
		var width := minf(SUB_WINDOW_WIDTH, slot.size.x)
		order.custom_minimum_size = Vector2(width, 0.0)
		_fit_center_window(order, _ensure_scroll(order, _sub_window_content_name(order)), slot, width)
	if _popup != null and _popup.visible:
		_place_popup()


func _use_common_trade_frame(panel: Control) -> void:
	# This layout runs each frame. Swap only the original flat frame, keeping the
	# order/transfer controls, existing content margins, and layout signals intact.
	var current := panel.get_theme_stylebox(&"panel")
	if current is StyleBoxTexture and current.texture == UI163_PANEL.texture:
		return
	var frame := UI163_PANEL.duplicate() as StyleBoxTexture
	for side: int in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		frame.set_content_margin(side, current.get_margin(side))
	panel.add_theme_stylebox_override(&"panel", frame)


## Top right of the centre slot, `width` wide (never below the content's own minimum), as tall as the content up to the
## slot height (the scroll takes the rest).
func _fit_center_window(window: Control, scroll: ScrollContainer, slot: Rect2, width: float) -> void:
	if scroll == null:
		return
	var need := _scroll_content_height(scroll) + _panel_padding(window).y
	_fit_scroll_height(window, scroll, minf(need, slot.size.y))
	window.size = Vector2(width, 0.0)   # a container never goes below its minimum: the scroll height set above
	window.position = Vector2(maxf(slot.position.x, slot.end.x - window.size.x), slot.position.y)


## Moves the panel's only content child into a vertical-only ScrollContainer (once). The content node itself is kept, so
## every reference main holds to it and to its children stays valid.
func _ensure_scroll(panel: Control, content_name: String) -> ScrollContainer:
	var existing := panel.get_node_or_null(SCROLL_NAME) as ScrollContainer
	if existing != null:
		return existing
	var content := panel.get_node_or_null(content_name) as Control
	if content == null:
		return null
	var scroll := ScrollContainer.new()
	scroll.name = SCROLL_NAME
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var index := content.get_index()
	panel.remove_child(content)
	scroll.add_child(content)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(scroll)
	panel.move_child(scroll, index)
	return scroll


func _scroll_content_height(scroll: ScrollContainer) -> float:
	var content := scroll.get_child(0) as Control if scroll.get_child_count() > 0 else null
	return content.get_combined_minimum_size().y if content != null else 0.0


## The scroll's minimum height = the panel height wanted minus the panel's own padding (never negative).
func _fit_scroll_height(panel: Control, scroll: ScrollContainer, panel_height: float) -> void:
	var height := maxf(0.0, panel_height - _panel_padding(panel).y)
	if not is_equal_approx(scroll.custom_minimum_size.y, height):
		scroll.custom_minimum_size = Vector2(0.0, height)


func _panel_padding(panel: Control) -> Vector2:
	var style := panel.get_theme_stylebox("panel")
	return style.get_minimum_size() if style != null else Vector2.ZERO


## The trade sub-window on screen (main shows at most one), else null.
func _trade_sub_window() -> Control:
	if world_map == null:
		return null
	for sub in TRADE_SUB_WINDOWS:
		var panel = world_map.get(sub[0])
		if panel is Control and is_instance_valid(panel) and (panel as Control).is_visible_in_tree():
			return panel
	return null


func _sub_window_content_name(panel: Control) -> String:
	for sub in TRADE_SUB_WINDOWS:
		if world_map.get(sub[0]) == panel:
			return sub[1]
	return ""


func _visible_world_control(path: String) -> Control:
	var node := world_map.get_node_or_null(path) as Control if world_map != null else null
	return node if node != null and node.is_visible_in_tree() else null


func _connect_city_markers() -> void:
	var city_layer := world_map.get_node_or_null("WorldMapRoot/CityLayer") if world_map != null else null
	if city_layer == null:
		return
	var callback := Callable(self, "_on_city_selected")
	for child in city_layer.get_children():
		if child.has_signal("city_selected") and not child.is_connected("city_selected", callback):
			child.connect("city_selected", callback)


## A city click shows that city in CityDetailPanel (storage etc.); an open diplomacy / intel / trade tab keeps its tab
## and follows the new target. A system / military popup refreshes for the new city.
func _on_city_selected(_marker: Node) -> void:
	city_selection_observed.emit(_marker)
	if open_menu == &"ronin":   # Queue 66: the list belongs to the city it was opened for
		close_all()
	if POPUP_MENUS.has(open_menu):
		_refresh_popup()
		return
	if open_menu == &"":
		world_map.set("_unified_primary_tab", "city-detail")
	_show_city_detail_panel()


func _city_detail_panel() -> Control:
	return world_map.get_node_or_null(DETAIL_PANEL_PATH) as Control if world_map != null else null


# ---------------------------------------------------------------- popup (system / military / placeholders)
func _build_popup() -> void:
	_popup = PanelContainer.new()
	_popup.name = "HudMenuPopup"
	_popup.visible = false
	_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	_popup.custom_minimum_size = Vector2(320.0, 0.0)
	var style := UI163_PANEL.duplicate() as StyleBoxTexture
	style.set_content_margin_all(14)
	_popup.add_theme_stylebox_override("panel", style)
	add_child(_popup)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_popup.add_child(box)
	_popup_title = Label.new()
	_popup_title.name = "Title"
	_popup_title.add_theme_font_size_override("font_size", 18)
	box.add_child(_popup_title)
	_popup_body = Label.new()
	_popup_body.name = "Body"
	_popup_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_popup_body)
	_ronin_scroll = ScrollContainer.new()
	_ronin_scroll.name = "RoninScroll"
	_ronin_scroll.visible = false
	_ronin_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(_ronin_scroll)
	_ronin_list = VBoxContainer.new()
	_ronin_list.name = "RoninList"
	_ronin_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ronin_list.add_theme_constant_override("separation", 4)
	_ronin_scroll.add_child(_ronin_list)
	_officer_picker = WorldMapOfficerPicker.new()   # under the ronin list, so 등용 reads top to bottom
	_officer_picker.visible = false
	_officer_picker.officer_selected.connect(func(_hero_id: String) -> void:
		_refresh_recruit_line()
		_refresh_military_line()
		_place_popup())
	box.add_child(_officer_picker)
	_popup_buttons = HBoxContainer.new()
	_popup_buttons.name = "Buttons"
	_popup_buttons.add_theme_constant_override("separation", 8)
	box.add_child(_popup_buttons)


func _open_popup(menu_id: StringName) -> void:
	open_menu = menu_id
	for child in _popup_buttons.get_children():
		_popup_buttons.remove_child(child)
		child.queue_free()
	match menu_id:
		&"system":
			_popup_title.text = "시스템"
			_add_button("SaveButton", "저장", _on_save_pressed)
			_add_button("LoadButton", "불러오기", _on_load_pressed)
			_add_button("SoundButton", "소리 설정", _on_sound_pressed)
		&"ronin":
			_popup_title.text = "재야 장수 · %s" % str(world_map.call("_format_city_name_by_id", _ronin_city_id, _ronin_city_id))
			_add_button("RecruitRoninButton", "등용 보내기", _on_recruit_ronin_pressed)
		&"military":
			_popup_title.text = "군사 · 모병"
			_add_button("RecruitButton", "모병", _on_recruit_pressed)
		_:
			_popup_title.text = "준비 중"
	_refresh_popup()
	_popup.visible = true
	_place_popup()


func _refresh_popup() -> void:
	if _popup == null:
		return
	match open_menu:
		&"system":
			_popup_body.text = "수동 저장 슬롯 1개(턴마다 쓰는 자동 저장과 별도).\n%s" % str(world_map.get("_save_management_status"))
		&"military":
			var city_id := str(world_map.get("selected_city_id"))
			var own := not city_id.is_empty() and bool(world_map.call("_is_city_owned_by_player_mvp", city_id))
			var recruit := _popup_buttons.get_node_or_null("RecruitButton") as Button
			var officers: Array[Dictionary] = []
			if own:
				officers = WorldMapOfficerDispatch.candidates(world_map, city_id, RECRUIT_COMMAND)
			_officer_picker.visible = own
			_officer_picker.show_rows(officers, RECRUIT_COMMAND)
			if recruit != null:
				recruit.disabled = not own or officers.is_empty()
			_refresh_military_line()
		_:
			_popup_body.text = str(PLACEHOLDER_TEXT.get(open_menu, "준비 중입니다."))
	if open_menu != &"military" and open_menu != &"ronin":
		_officer_picker.visible = false
	_ronin_scroll.visible = open_menu == &"ronin"
	if open_menu == &"ronin":
		_fill_ronin_list()
	_place_popup()


func _fill_ronin_list() -> void:
	for child in _ronin_list.get_children():
		_ronin_list.remove_child(child)
		child.queue_free()
	var rows := WorldMapRonin.city_rows(world_map, _ronin_city_id)
	var own := bool(world_map.call("_is_city_owned_by_player_mvp", _ronin_city_id))
	if not rows.any(func(row: Dictionary) -> bool: return str(row.hero_id) == _recruit_target):
		_recruit_target = ""
	for row in rows:
		var line := HBoxContainer.new()
		line.name = "Ronin_%s" % str(row.hero_id)
		line.add_theme_constant_override("separation", 8)
		var portrait := TextureRect.new()
		portrait.name = "Portrait"
		portrait.custom_minimum_size = Vector2(40.0, 40.0)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		portrait.texture = WorldMapHeroPortraitHelper.load_hero_portrait_texture(row.hero)
		line.add_child(portrait)
		var name_label := Label.new()
		name_label.name = "Name"
		name_label.custom_minimum_size = Vector2(120.0, 0.0)
		name_label.text = str(row.name)
		line.add_child(name_label)
		var stats_label := Label.new()
		stats_label.name = "Stats"
		stats_label.text = str(row.stats_text)
		line.add_child(stats_label)
		if own:   # Queue 68
			var allowed := WorldMapRecruit.check(world_map, _ronin_city_id, str(row.hero_id))
			var reason := str(allowed.reason)
			var ask := Button.new()
			ask.name = "Recruit"
			ask.text = "등용 중" if reason == "pending" else ("%d턴 뒤" % WorldMapRecruit.cooldown_left(world_map, str(row.hero_id)) if reason == "cooldown" else "등용")
			ask.disabled = not bool(allowed.ok)
			ask.tooltip_text = str(allowed.text)
			ask.toggle_mode = true
			ask.button_pressed = _recruit_target == str(row.hero_id)
			ask.pressed.connect(_on_ronin_recruit_chosen.bind(str(row.hero_id)))
			line.add_child(ask)
		_ronin_list.add_child(line)
	_ronin_scroll.custom_minimum_size = Vector2(520.0 if own else 460.0, mini(rows.size(), RONIN_VISIBLE_ROWS) * 44.0)
	var officers: Array[Dictionary] = []
	if own and not _recruit_target.is_empty():
		officers = WorldMapOfficerDispatch.candidates(world_map, _ronin_city_id, WorldMapRecruit.COMMAND)
	_officer_picker.visible = not officers.is_empty()
	if _officer_picker.visible:
		_officer_picker.show_rows(officers, WorldMapRecruit.COMMAND)
	_refresh_recruit_line(rows.size())


## The military popup's text: the city, and (queue 69) what the chosen officer would raise.
func _refresh_military_line() -> void:
	if open_menu != &"military":
		return
	var city_id := str(world_map.get("selected_city_id"))
	if city_id.is_empty() or not bool(world_map.call("_is_city_owned_by_player_mvp", city_id)):
		_popup_body.text = "내 도시를 선택하면 모병할 수 있습니다."
		return
	var troops := int(world_map.call("_get_city_troops_for_battle_context", city_id))
	var last: Dictionary = (world_map.get("_player_state") as Dictionary).get("last_recruitment_result", {})
	var line := "%s · 병력 %d · 인구 %d" % [str(world_map.call("_format_city_name_by_id", city_id, city_id)), troops, int((world_map.call("_get_city_hud_entry", city_id) as Dictionary).get("population", 0))]
	var chosen := _officer_picker.get_selected_hero_id()
	if not chosen.is_empty():
		var military: Object = world_map.call("_ensure_military_controller")
		military.set("requested_officer_id", chosen)
		var plan: Dictionary = military.call("get_recruit_plan", city_id, RECRUIT_AMOUNT)
		military.set("requested_officer_id", "")
		line += "\n예상: 병력 +%d · 인구 -%d (금 %d, 식량 %d)" % [int(plan.get("amount", 0)), int(plan.get("population_cost", 0)), RECRUIT_AMOUNT, int(RECRUIT_AMOUNT / 2.0)]
	else:
		line += "\n보낼 장수가 없습니다."
	var last_message := str(world_map.get("_save_management_status"))
	_popup_body.text = line + ("\n" + last_message if not last.is_empty() and not last_message.is_empty() else "")


## Queue 68: the text over the ronin list and the "등용 보내기" button, for the chosen ronin and officer.
func _refresh_recruit_line(ronin_count: int = -1) -> void:
	if open_menu != &"ronin":
		return
	var count := ronin_count if ronin_count >= 0 else WorldMapRonin.ids_in_city(world_map, _ronin_city_id).size()
	var own := bool(world_map.call("_is_city_owned_by_player_mvp", _ronin_city_id))
	var send := _popup_buttons.get_node_or_null("RecruitRoninButton") as Button
	var lines: Array[String] = ["어느 세력에도 속하지 않은 장수 %d명." % count]
	if not own:
		lines.append("내 성의 재야만 등용할 수 있습니다.")
	else:
		lines.append("등용: 금 %d, 장수 1명을 %d턴 보냅니다. 결과는 다음 턴에 나옵니다." % [WorldMapRecruit.gold_cost(), WorldMapOfficerDispatch.busy_turns(WorldMapRecruit.COMMAND)])
		var last := WorldMapRecruit.summary_text(WorldMapRecruit.last_results(world_map).filter(func(result) -> bool: return str((result as Dictionary).get("city_id", "")) == _ronin_city_id))
		if not last.is_empty():
			lines.append("지난 턴 — %s" % last)
	var can_ask := false
	if own and not _recruit_target.is_empty():
		var allowed := WorldMapRecruit.check(world_map, _ronin_city_id, _recruit_target)
		var officer_id := _officer_picker.get_selected_hero_id() if _officer_picker.visible else ""
		var target_name := str(HeroDefinitionRegistry.get_hero(_recruit_target).get("display_name", _recruit_target))
		if not bool(allowed.ok):
			lines.append("%s — %s" % [target_name, str(allowed.text)])
		elif not officer_id.is_empty():
			var officer: Dictionary = world_map.call("_get_hero_entry", officer_id)
			lines.append("%s에게 %s을(를) 보냅니다. 성공 확률 %d%%" % [target_name, str(officer.get("display_name", officer.get("name", officer_id))), roundi(WorldMapRecruit.chance_for(officer) * 100.0)])
			can_ask = true
	_popup_body.text = "\n".join(lines)
	if send != null:
		send.visible = own
		send.disabled = not can_ask
	_place_popup()


func _on_ronin_recruit_chosen(ronin_id: String) -> void:
	_recruit_target = "" if _recruit_target == ronin_id else ronin_id
	_refresh_popup()


func _on_recruit_ronin_pressed() -> void:
	var officer_id := _officer_picker.get_selected_hero_id() if _officer_picker.visible else ""
	if _recruit_target.is_empty() or officer_id.is_empty():
		_refresh_popup()
		return
	var result := WorldMapRecruit.start(world_map, _ronin_city_id, _recruit_target, officer_id)
	if bool(result.ok):
		_recruit_target = ""
		world_map.call("_refresh_city_hud_data_bindings")
	_refresh_popup()


func _place_popup() -> void:
	var viewport := get_viewport()
	if viewport == null or _popup == null:
		return
	var wanted := _popup.get_combined_minimum_size()
	_popup.size = wanted
	# Queue 43: centred on the screen as before, but kept inside the centre slot (clear of the left / right panels).
	var slot := get_center_slot()
	var centred := (viewport.get_visible_rect().size.x - wanted.x) * 0.5
	_popup.position = Vector2(clampf(centred, slot.position.x, maxf(slot.position.x, slot.end.x - wanted.x)), slot.position.y)


func _add_button(node_name: String, text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.custom_minimum_size = Vector2(88.0, 32.0)
	button.pressed.connect(callback)
	_popup_buttons.add_child(button)
	return button


func _on_save_pressed() -> void:
	world_map.call("_save_worldmap_manual_slot_mvp")
	_refresh_popup()


func _on_load_pressed() -> void:
	world_map.call("_load_worldmap_manual_slot_mvp")
	_refresh_popup()


func _on_sound_pressed() -> void:
	if top_nav != null and top_nav.has_method("open_audio_settings"):
		top_nav.call("open_audio_settings")


func _on_recruit_pressed() -> void:
	var city_id := str(world_map.get("selected_city_id"))
	# Queue 65: an officer has to be sent. Queue 69: the military controller raises the troops by that officer's
	# 지휘+무력, lowers the population and dispatches the officer; this window only tells it who was chosen.
	var officer_id := _officer_picker.get_selected_hero_id()
	if officer_id.is_empty() or not WorldMapOfficerDispatch.candidates(world_map, city_id, RECRUIT_COMMAND).any(func(row: Dictionary) -> bool: return str(row.hero_id) == officer_id):
		_refresh_popup()
		return
	var military: Object = world_map.call("_ensure_military_controller")
	var troops_before := int(world_map.call("_get_city_troops_for_battle_context", city_id))
	military.set("requested_officer_id", officer_id)
	world_map.call("_on_city_info_recruitment_requested", city_id, RECRUIT_AMOUNT)
	military.set("requested_officer_id", "")
	var troops_after := int(world_map.call("_get_city_troops_for_battle_context", city_id))
	if troops_after > troops_before:   # main's line says the base amount; say what was really raised
		var last: Dictionary = (world_map.get("_player_state") as Dictionary).get("last_recruitment_result", {})
		var message := "%s 모병 +%d · 병력 %d → %d · 인구 %d → %d" % [str(world_map.call("_format_city_name_by_id", city_id, city_id)), troops_after - troops_before, troops_before, troops_after, int(last.get("population_before", 0)), int(last.get("population_after", 0))]
		world_map.call("_show_city_info_recruitment_result", message)
		world_map.call("_set_save_management_status", message)
	_refresh_popup()
