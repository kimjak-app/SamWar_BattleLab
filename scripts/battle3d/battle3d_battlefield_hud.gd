extends CanvasLayer
## The confirmed battle screen (658, 김작 12-24) for battles on a drawn battlefield: force bar, both rosters, the chosen
## general, status list, round command menu, forecast and the turn button. The scenario shell shows it in place of its old
## panels. It reads the lab's hud_* values only and its buttons call the callables the shell hands over. Everything is
## placed on a 1920x1080 sheet scaled by `k`, so smaller windows keep the layout. Only the buttons take the mouse.
const HeroData := preload("res://scripts/battle3d/battle3d_hero_data_reader.gd")
const Portraits := preload("res://scripts/worldmap_hero_portrait_helper.gd")
const ART := "res://assets/battle3d/battle_hud/"
const TURN_ART := "res://assets/ui/turn_button/"
const SERIF := preload("res://assets/font/noto_serif_kr/NotoSerifKR-Bold.otf")
const SANS := preload("res://assets/ui/worldmap/confirmed623/rev625/Pretendard-Bold.otf")
const SHEET := Vector2(1920, 1080)
const ALLY := Color("6fa8f5")
const ENEMY := Color("f0705f")
const ALLY_DEEP := Color("1f4f9c")
const ENEMY_DEEP := Color("8c2a26")
const CREAM := Color("f4ecd8")
const GOLD := Color("e9cf8f")
const DIM := Color("b9b4a6")
const INK := Color(0.03, 0.05, 0.07)
const GOOD := Color("2f9d6a")
const BAD := Color("c23a34")
const GAIN := Color("8fe0a8")
const LOSS := Color("ff9b88")
const TERRAIN_NAMES := {"plain": "평지", "forest": "숲", "hill": "언덕", "mountain": "산", "river": "강", "ford": "여울", "mud": "진흙", "swamp": "늪", "paddy": "논", "ice": "얼음", "house": "마을", "sea": "바다", "shallow": "얕은 물"}
const STATUS_ART := {"defend": "command/defend", "unique_attack_buff": "status/attack_defense_up", "unique_defense_buff": "status/defense_up"}
const STATUS_GOOD := ["defend", "unique_attack_buff", "unique_defense_buff"]
const RANGED := ["archer", "gunner", "mounted_archer"]
const SHIP_ICON := "unit/ship"
const CREW_ICON := "unit/infantry"
const ARC := [Vector2(-150, 43), Vector2(-84, 101), Vector2(0, 123), Vector2(84, 101), Vector2(150, 43)] # from the unit's ground point
const ARC_RADIUS := 37.0
const MARGIN := 10.0

var on_command: Callable # (name: attack / skill / strategy / defend / wait)
var on_top: Callable # (name: speed / auto / retreat / settings)
var fallback_place: Callable # (anchor, size, range_rects) -> Vector2: the old command panel's placement search
var k := 1.0
var state := {}
var plates := {} # unit_id -> {rect, unit, ...} in screen pixels
var menu_open := false
var menu_side := "" # below / above / right / left / panel
var menu_centres: Array = []
var log_open := false
var forecast := {}
var forecast_rect := Rect2()
var redraws := 0
var plate_canvas: Control
var canvas: Control
var command_buttons: Array = []
var top_buttons := {}
var end_button: RoundButton
var log_button: Button
var row_buttons := {} # "ally0" -> Button
var _art := {}
var _large := {}
var _shade: Dictionary = {}


## A round button: disc, rim, icon and caption (the caption inside for commands, under the disc for the top row).
class RoundButton extends Button:
	var hud
	var id := ""
	var radius := 37.0 # sheet units
	var icon_path := ""
	var caption := ""
	var badge := ""
	var red := false
	var lit := false
	var inside := true

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for style in ["normal", "hover", "pressed", "disabled", "focus"]: add_theme_stylebox_override(style, StyleBoxEmpty.new())
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		button_down.connect(queue_redraw)
		button_up.connect(queue_redraw)

	func place(centre: Vector2) -> void: # screen pixels
		size = Vector2.ONE * radius * 2.0 * hud.k
		position = (centre - size * 0.5).round()

	func _has_point(point: Vector2) -> bool:
		return point.distance_to(size * 0.5) <= size.x * 0.5

	func _draw() -> void:
		if id == "end": hud._draw_end_button(self)
		else: hud._draw_round_button(self)


static func unit_icon(type: String) -> String:
	return SHIP_ICON if UnitTypeContract.is_naval(type) else "unit/" + type

static func fires(type: String) -> bool:
	return RANGED.has(type) or UnitTypeContract.is_naval(type)

func _init() -> void:
	name = "BattlefieldHud"
	layer = 5
	visible = false


func _ready() -> void:
	plate_canvas = _canvas(_draw_plates)
	canvas = _canvas(_draw_sheet)
	for side in ["ally", "enemy"]:
		for index in 10:
			var row := _flat_button()
			row.pressed.connect(_on_row.bind(side, index))
			row_buttons[side + str(index)] = row
	log_button = _flat_button()
	log_button.pressed.connect(func(): log_open = not log_open; canvas.queue_redraw())
	for id in ["speed", "auto", "retreat", "settings"]:
		var button := _round(id, 23.0)
		button.inside = false
		button.icon_path = "command/" + id
		button.caption = {"speed": "빠르게", "auto": "자동", "retreat": "퇴각", "settings": "설정"}[id]
		button.pressed.connect(func(): on_top.call(id))
		top_buttons[id] = button
	for id in ["attack", "skill", "strategy", "defend", "wait"]:
		var button := _round(id, ARC_RADIUS)
		button.red = id == "attack"
		button.icon_path = "command/" + id
		button.caption = {"attack": "공격", "skill": "특기", "strategy": "책략", "defend": "방어", "wait": "대기"}[id]
		if id == "defend": button.set_meta("sfx_silent", true) # the guard stance has its own sound
		else: button.set_meta("sfx_id", "battle_order")
		button.pressed.connect(func(): on_command.call(id))
		button.visible = false
		command_buttons.append(button)
	end_button = _round("end", 84.0)
	end_button.pressed.connect(func(): on_command.call("wait"))


func _canvas(painter: Callable) -> Control:
	var node := Control.new()
	node.set_anchors_preset(Control.PRESET_FULL_RECT)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.draw.connect(painter)
	add_child(node)
	return node


func _flat_button() -> Button:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for style in ["normal", "hover", "pressed", "disabled", "focus"]: button.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	button.visible = false
	add_child(button)
	return button


func _round(id: String, radius: float) -> RoundButton:
	var button := RoundButton.new()
	button.hud = self
	button.id = id
	button.name = "Round_" + id
	button.radius = radius
	add_child(button)
	return button


func _on_row(side: String, index: int) -> void:
	var cards: Array = state.get(side, [])
	if index < cards.size(): state.lab.inspect(cards[index].id)


# ---------------------------------------------------------------- values

## Called every frame while the battle is on. `commands`: the shell's command_state().
func refresh(lab: Node, commands: Dictionary, options: Dictionary) -> void:
	var view := get_viewport().get_visible_rect().size
	k = minf(view.x / SHEET.x, view.y / SHEET.y)
	forecast = lab.attack_forecast()
	var next := _read(lab, options)
	next.view = view
	if state.is_empty() or next != state:
		state = next
		redraws += 1
		canvas.queue_redraw()
		_place_fixed()
	_place_plates(lab)
	_place_menu(lab, commands)
	_place_forecast()
	plate_canvas.queue_redraw()


func _read(lab: Node, options: Dictionary) -> Dictionary:
	var actor: String = lab.hud_active_unit_id()
	var fight := _two_sides(lab, actor)
	var shown: String = fight.ally
	var out := {"lab": lab, "round": lab.current_round, "ours": lab.hud_turn_side() == "아군 턴", "momentum": lab.momentum_display.duplicate(),
		"names": _side_names(lab), "log": lab.read_battle_log_lines(), "actor": actor, "shown": shown, "log_open": log_open}
	out.merge(options)
	for side in ["ally", "enemy"]:
		var cards := []
		var total := 0
		for id in (lab.hud_ally_unit_ids() if side == "ally" else lab.hud_enemy_unit_ids()):
			var value: Dictionary = lab.display_values.get(id, {})
			if value.is_empty(): continue
			var troops := int(value.current_troops)
			var here: bool = lab.views.has(id) and lab.views[id].visible
			if here: total += troops
			var coming: int = -1 if here or troops <= 0 else lab.arrival_turns(id)
			if not here and troops > 0 and coming < 0: continue # an empty slot of this battle
			var hull := _hull(lab, id)
			cards.append({"hull": hull[0], "hull_most": hull[1], "id": id, "name": lab.hud_display_name(id), "troops": troops, "most": maxi(1, int(value.max_troops)), "type": str(value.unit_type),
				"here": here, "coming": coming, "gone": troops <= 0, "acted": bool(value.has_acted), "status": statuses(lab, id), "chosen": id == shown or id == fight.enemy or (side == "enemy" and id == lab.enemy_actor_id)})
		out[side] = cards.filter(func(c): return c.here or c.gone) + cards.filter(func(c): return not c.here and not c.gone)
		out[side + "_total"] = total
	out.person = _person(lab, shown)
	out.rival = _person(lab, fight.enemy)
	return out


## Who stands at the bottom (김작 2026-12-27): ours on the left, and on the right the other side's general the player aims
## at, is fighting or has picked, or the one whose turn it is; nobody on the right otherwise.
func _two_sides(lab: Node, actor: String) -> Dictionary:
	var side_of := func(id: String) -> String: return str(lab.display_values.get(id, {}).get("side", ""))
	var out := {"ally": "", "enemy": ""}
	var fighting: Array = lab.action_ids if lab.action_left > 0.0 else []
	for id in [lab.inspected_id, actor] + fighting + [state.get("shown", "")]:
		if out.ally == "" and side_of.call(str(id)) == "ally": out.ally = str(id)
	var aimed: String = lab.target_id if lab.engine.get("current_phase") == "attack_select" else "" # the pointer is on it
	for id in [aimed, forecast.get("target", "")] + fighting + [lab.inspected_id, lab.enemy_actor_id]:
		if out.enemy == "" and side_of.call(str(id)) == "enemy": out.enemy = str(id)
	return out


## The engine's status rows as {id, art, good, turns, name, effect}. The effect text is the engine's own ("공/방 -10%");
## a status whose numbers the engine does not state stays blank.
static func statuses(lab: Node, unit_id: String) -> Array:
	var out := []
	for entry in lab.hud_status_entries(unit_id):
		var id := str(entry.get("id", ""))
		var text := str(entry.get("summary", ""))
		for mark in ["▲", "▼", "◆", "⚠", "◎"]: text = text.trim_prefix(mark)
		var parts := text.strip_edges().split(" · ")
		var turns := int(str(entry.get("badge", "")).lstrip("▲▼◆⚠◎"))
		out.append({"id": id, "art": STATUS_ART.get(id, "status/" + id), "good": STATUS_GOOD.has(id) or lab.engine.PRODUCTION_POSITIVE_STATUS_IDS.has(id),
			"turns": turns, "name": parts[0].replace(" %d턴" % turns, ""), "effect": parts[1] if parts.size() > 1 else ""})
	return out


static func _side_names(lab: Node) -> Dictionary:
	var context = lab.engine.get("worldmap_battle_context")
	var out := {"ally": "우리 군", "enemy": "상대 군", "ally_faction": "", "enemy_faction": ""}
	if not context is Dictionary or (context as Dictionary).is_empty(): return out
	var ours := "attacker" if str(context.get("type", "")) == "attack" else "defender"
	for pair in [["ally", ours], ["enemy", "defender" if ours == "attacker" else "attacker"]]:
		out[pair[0] + "_faction"] = str(context.get(pair[1] + "_faction_id", context.get(pair[1] + "_owner", "")))
		var label := str(context.get(pair[1] + "_faction_display_name", ""))
		if label.is_empty(): label = WorldMapFactionNames.label(out[pair[0] + "_faction"]) if out[pair[0] + "_faction"] != "" else "" # a defence comes without the names
		if not label.is_empty(): out[pair[0]] = label
	return out


## A ship's hull now and whole (김작 2026-12-27 11:46: the hull and the soldiers aboard are two numbers); [0, 0] = no ship.
static func _hull(lab: Node, id: String) -> Array:
	var unit: BattleUnitState = lab._hud_unit(id)
	return [unit.current_hull, unit.max_hull] if unit != null else [0, 0]


func _person(lab: Node, id: String) -> Dictionary:
	var value: Dictionary = lab.display_values.get(id, {})
	if id.is_empty() or value.is_empty(): return {}
	var hero := HeroData.resolve_hero_id(lab.hud_hero_id(id), id)
	var stats: Dictionary = HeroData.base_stats(hero).get("stats", {})
	var hull := _hull(lab, id)
	return {"hull": hull[0], "hull_most": hull[1], "id": id, "hero": hero, "name": lab.hud_display_name(id), "ally": value.side == "ally", "type": str(value.unit_type), "type_name": lab.hud_unit_type_name(str(value.unit_type)),
		"troops": int(value.current_troops), "most": maxi(1, int(value.max_troops)), "stats": [["통솔", stats.get("leadership")], ["무력", stats.get("martial")], ["지력", stats.get("intelligence")]],
		"terrain": lab.board.terrain(value.grid_cell), "status": statuses(lab, id)}


# ---------------------------------------------------------------- places

func _sheet_size() -> Vector2: return Vector2(state.view) / k


func row_step(side: String) -> float:
	return 62.0 if (state.get(side, []) as Array).size() <= 8 else 52.0


func _place_fixed() -> void:
	var sheet := _sheet_size()
	var x := sheet.x - 272.0
	for id in ["speed", "auto", "retreat", "settings"]:
		(top_buttons[id] as RoundButton).place(Vector2(x, 47) * k)
		x += 72.0
	top_buttons.speed.caption = "빠르게" if int(state.speed) <= 1 else "×%d" % int(state.speed)
	top_buttons.speed.lit = int(state.speed) > 1
	top_buttons.auto.lit = state.auto_on
	top_buttons.auto.disabled = state.auto_off
	top_buttons.retreat.disabled = not state.retreat_on
	top_buttons.speed.tooltip_text = "전투 속도 바꾸기"
	top_buttons.auto.tooltip_text = "자동 전투 멈추기" if state.auto_on else "자동 전투"
	top_buttons.retreat.tooltip_text = "살아남은 병력과 남은 군량을 데리고 출발한 성으로 돌아간다" if state.retreat_on else "월드맵에서 쳐들어간 전투에서만 물러날 수 있다"
	top_buttons.settings.tooltip_text = "설정"
	for id in top_buttons: top_buttons[id].queue_redraw()
	end_button.place(Vector2(sheet.x - 135, sheet.y - 128) * k)
	end_button.disabled = state.end_off
	end_button.tooltip_text = state.end_tip
	end_button.queue_redraw()
	for side in ["ally", "enemy"]:
		for index in 10:
			var button: Button = row_buttons[side + str(index)]
			var cards: Array = state[side]
			button.visible = index < cards.size() and cards[index].here
			if not button.visible: continue
			var step := row_step(side)
			button.position = Vector2(22.0 if side == "ally" else sheet.x - 278.0, 128.0 + index * step) * k
			button.size = Vector2(256, step) * k
	log_button.visible = not (state.log as Array).is_empty()
	log_button.position = Vector2(sheet.x * 0.5 - 200, sheet.y - 56) * k
	log_button.size = Vector2(600, 40) * k


## The parts of the screen the HUD covers (pixels), for the camera centring and the menu.
## With `whole`, the place of the other side's general counts while it is empty too, so that the camera's aim stays the same.
func rects(whole := false) -> Array:
	if state.is_empty(): return []
	var sheet := _sheet_size()
	var out := [Rect2(sheet.x * 0.5 - 500, 10, 1000, 104), Rect2(sheet.x - 304, 14, 290, 90), Rect2(0, sheet.y - 400, 380, 400), Rect2(380, sheet.y - 220, 400, 220),
		Rect2(sheet.x - 235, sheet.y - 285, 235, 285)]
	if whole or not (state.rival as Dictionary).is_empty(): out.append(Rect2(sheet.x - 835, sheet.y - 300, 540, 300))
	out.append(Rect2(14, 124, 266, row_step("ally") * state.ally.size() + 8))
	out.append(Rect2(sheet.x - 280, 124, 266, row_step("enemy") * state.enemy.size() + 8))
	return out.map(func(r): return Rect2(r.position * k, r.size * k))


func settings_rect() -> Rect2:
	return Rect2((top_buttons.settings as Control).position, (top_buttons.settings as Control).size)


func _place_plates(lab: Node) -> void:
	plates.clear()
	var view := Rect2(Vector2.ZERO, state.view)
	for side in ["ally", "enemy"]:
		for card in state[side]:
			if not card.here or card.gone: continue
			var world: Vector3 = lab.views[card.id].position
			if lab.camera.is_position_behind(world): continue
			var geometry: Dictionary = lab.marker_geometry(world)
			var foot: Vector2 = geometry.foot
			var up: Vector2 = geometry.body - foot
			var cell: float = geometry.cell_px
			var grow := clampf(cell / (96.0 * k), 0.68, 1.0) # smaller labels on a zoomed-out board
			var size := Vector2(154 if int(card.hull_most) > 0 else 96, 34) * k * grow
			var top := foot + up * 2.7
			var rect := Rect2(Vector2(foot.x - size.x * 0.5, top.y - size.y - 8.0 * k), size)
			if not view.grow(60).has_point(rect.get_center()): continue
			var unit := Rect2(foot.x - cell * 0.42, top.y, cell * 0.84, foot.y - top.y + cell * 0.3)
			plates[card.id] = {"rect": rect, "unit": unit, "foot": foot, "cell": cell, "grow": grow, "ally": side == "ally", "card": card, "hidden": false}
	# Nearest first; one that would cover another goes up until it is clear of those already placed.
	var order := plates.keys()
	order.sort_custom(func(a, b): return plates[a].foot.y > plates[b].foot.y)
	var placed := []
	var covered := rects()
	for id in order:
		var plate: Dictionary = plates[id]
		for attempt in order.size():
			var hit := placed.filter(func(r): return r.intersects(_plate_area(plate).grow(1.0 * k)))
			if hit.is_empty(): break
			plate.rect.position.y = hit.map(func(r): return r.position.y).min() - plate.rect.size.y - 12.0 * k * plate.grow
		placed.append(_plate_area(plate))
		plate.hidden = covered.any(func(r): return r.intersects(plate.rect)) # the roster shows it


func _place_menu(lab: Node, commands: Dictionary) -> void:
	# Open: the lab's command rule, no move cells shown (they are closed by pressing the unit again) and the unit in view.
	var id: String = state.actor
	menu_open = bool(commands.get("open", false)) and lab.range_cells.is_empty() and plates.has(id)
	for button in command_buttons: button.visible = menu_open
	if not menu_open:
		menu_side = ""
		return
	var plate: Dictionary = plates[id]
	menu_centres = _choose_menu(id, plate, commands)
	var values: Array = commands.get("buttons", [])
	var skill: Dictionary = lab.hud_unique_skill(id)
	for index in command_buttons.size():
		var button: RoundButton = command_buttons[index]
		button.place(menu_centres[index])
		var before := [button.disabled, button.caption, button.badge, button.icon_path]
		button.disabled = bool(values[index].disabled) if index < values.size() else true
		button.tooltip_text = "" if not button.disabled else str(values[index].tooltip)
		if button.id == "attack": button.icon_path = "command/attack" if fires(plate.card.type) else "command/attack_melee"
		if button.id == "skill":
			button.caption = "특기" if skill.is_empty() else str(skill.get("name", "특기"))
			button.badge = "" if skill.is_empty() else str(lab.hud_skill_cost(id))
			if not button.disabled: button.tooltip_text = str(skill.get("description", ""))
		if before != [button.disabled, button.caption, button.badge, button.icon_path]: button.queue_redraw()


func _arc(side: String, plate: Dictionary, wide: float) -> Array:
	var grow := maxf(k, float(plate.cell) / 95.0 * 0.8) * wide # a zoomed-in unit pushes the ring out
	var out := []
	for point in ARC:
		var at: Vector2 = point * grow
		match side:
			"above": at = Vector2(at.x, -at.y + (plate.rect.position.y - plate.foot.y) + 34.0 * k)
			"right": at = Vector2(absf(point.y) * grow + 30.0 * k, point.x * grow * 0.95 - 20.0 * k)
			"left": at = Vector2(-absf(point.y) * grow - 30.0 * k, point.x * grow * 0.95 - 20.0 * k)
		out.append(plate.foot + at)
	return out


func _choose_menu(id: String, plate: Dictionary, _commands: Dictionary) -> Array:
	var blocked := rects()
	for other in plates:
		blocked.append(_plate_area(plates[other]))
		if other != id: blocked.append(plates[other].unit)
	var order := ["below", "above", "right", "left"]
	if order.has(menu_side): # stay where it is while that place is clear
		order.erase(menu_side)
		order.push_front(menu_side)
	for wide in [1.0, 1.18, 1.38, 1.6]: # a wider ring goes round neighbours standing close
		for side in order:
			var centres := _arc(side, plate, wide)
			if _clear(centres, blocked):
				menu_side = side
				return centres
	menu_side = "panel"
	var step := ARC_RADIUS * 2.0 * k + 8.0 * k
	var size := Vector2(step * 3.0, step * 2.0)
	var at: Vector2 = fallback_place.call(plate.foot, size, [])
	return [Vector2(0.5, 0.5), Vector2(1.5, 0.5), Vector2(2.5, 0.5), Vector2(1.0, 1.5), Vector2(2.0, 1.5)].map(func(p): return at + p * step)


func _plate_area(plate: Dictionary) -> Rect2:
	var count: int = mini(plate.card.status.size(), 4)
	return Rect2(plate.rect.position, plate.rect.size + Vector2(count * 34.0 * k * plate.grow, 10.0 * k * plate.grow))


func _clear(centres: Array, blocked: Array) -> bool:
	var view := Rect2(Vector2.ZERO, state.view).grow(-MARGIN * k)
	for centre in centres:
		var box := Rect2(centre - Vector2.ONE * ARC_RADIUS * k, Vector2.ONE * ARC_RADIUS * 2.0 * k)
		if not view.encloses(box): return false
		for rect in blocked:
			if (centre as Vector2).distance_to((centre as Vector2).clamp(rect.position, rect.end)) < ARC_RADIUS * k: return false
	return true


func _place_forecast() -> void:
	forecast_rect = Rect2()
	if forecast.is_empty() or not plates.has(forecast.target) or not plates.has(forecast.actor): return
	var target: Dictionary = plates[forecast.target]
	var size := Vector2(480, 144) * k
	var gap := 16.0 * k
	var area: Rect2 = target.unit.merge(_plate_area(target))
	var blocked := rects() + [area, plates[forecast.actor].unit.merge(plates[forecast.actor].rect)]
	var view := Rect2(Vector2.ZERO, state.view).grow(-MARGIN * k)
	var best := INF
	for at in [Vector2(area.position.x - size.x - gap, area.position.y), Vector2(area.end.x + gap, area.position.y), Vector2(area.get_center().x - size.x * 0.5, area.position.y - size.y - gap), Vector2(area.get_center().x - size.x * 0.5, area.end.y + gap)]:
		var place := Rect2(at.clamp(view.position, view.end - size), size)
		var cost := 0.0
		for rect in blocked: cost += place.intersection(rect).get_area()
		if cost < best - 0.5:
			best = cost
			forecast_rect = place


# ---------------------------------------------------------------- drawing

func art(path: String) -> Texture2D:
	if not _art.has(path):
		var full := path if path.begins_with("res://") else ART + path + ".png"
		_art[path] = load(full) if ResourceLoader.exists(full) else null
	return _art[path]


## A long name gets smaller letters, so name, type picture and troops keep to their 178 px row.
func _name_size(card: Dictionary) -> float:
	var room := 178.0 - 34.0 - SANS.get_string_size(number(card.troops), HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	return clampf(20.0 * room / maxf(1.0, SERIF.get_string_size(card.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x), 13.0, 20.0)


func _text(c: Control, at: Vector2, text: String, font: Font, size: float, color: Color, align := 0) -> float:
	# `at`: baseline on the sheet; align 0 left, 1 centre, 2 right. Returns the width on the sheet.
	var px := maxi(1, roundi(size * k))
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var pos := at * k - Vector2(width * 0.5 * align, 0)
	c.draw_string_outline(font, pos + Vector2(0, 1.0 * k), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, maxi(2, roundi(5.0 * k)), Color(INK, 0.6 * color.a))
	c.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
	return width / k


func _image(c: Control, path: String, rect: Rect2, color := Color.WHITE) -> void:
	var texture := art(path)
	if texture != null: c.draw_texture_rect(texture, Rect2(rect.position * k, rect.size * k), false, color)


func _disc(c: Control, centre: Vector2, radius: float, texture: Texture2D, color := Color.WHITE, face := false) -> void:
	# A picture cut to a circle. face: the upper middle square of a portrait.
	if texture == null: return
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	var size := texture.get_size()
	var side := minf(size.x, size.y)
	var origin := Vector2((size.x - side) * 0.5, 0.0 if face else (size.y - side) * 0.5)
	if face and texture.resource_path.contains("/heroes/portraits/"): # a half-length picture: its head only
		side *= 0.56
		origin = Vector2((size.x - side) * 0.5, size.y * 0.02)
	for i in 40:
		var turn := Vector2.from_angle(TAU * i / 40.0)
		points.append((centre + turn * radius) * k)
		uvs.append((origin + (turn * 0.5 + Vector2.ONE * 0.5) * side) / size)
	c.draw_colored_polygon(points, color, uvs, texture)


func _ring(c: Control, centre: Vector2, radius: float, color: Color, width: float) -> void:
	c.draw_arc(centre * k, radius * k, 0, TAU, 48, color, width * k, true)


func _bar(c: Control, rect: Rect2, part: float, color: Color, from_right := false) -> void:
	c.draw_rect(Rect2(rect.position * k, rect.size * k), Color(INK, 0.65))
	var width := rect.size.x * clampf(part, 0.0, 1.0)
	c.draw_rect(Rect2(Vector2(rect.end.x - width if from_right else rect.position.x, rect.position.y) * k, Vector2(width, rect.size.y) * k), color)


func _fade(c: Control, rect: Rect2, from: Vector2, to: Vector2, strength: float) -> void:
	var key := "%s%s%s" % [from, to, strength]
	if not _shade.has(key):
		var gradient := Gradient.new()
		gradient.set_color(0, Color(0.02, 0.05, 0.06, strength))
		gradient.set_color(1, Color(0.02, 0.05, 0.06, 0.0))
		gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
		var texture := GradientTexture2D.new()
		texture.gradient = gradient
		texture.fill_from = from
		texture.fill_to = to
		_shade[key] = texture
	c.draw_texture_rect(_shade[key], Rect2(rect.position * k, rect.size * k), false)


func _status_chip(c: Control, centre: Vector2, size: float, row: Dictionary) -> void:
	var color: Color = GOOD if row.good else BAD
	var half := Vector2.ONE * size * 0.5
	if str(row.art).begins_with("status/"): _image(c, row.art, Rect2(centre - half, half * 2.0)) # its own disc / square
	elif row.good:
		c.draw_circle(centre * k, size * 0.5 * k, color, true, -1.0, true)
		_ring(c, centre, size * 0.5, color.lightened(0.45), 1.3)
	else:
		var box := StyleBoxFlat.new()
		box.bg_color = color
		box.border_color = color.lightened(0.45)
		box.set_border_width_all(maxi(1, roundi(1.3 * k)))
		box.set_corner_radius_all(roundi(6.0 * k))
		c.draw_style_box(box, Rect2((centre - half) * k, half * 2.0 * k))
	if not str(row.art).begins_with("status/"): _image(c, row.art, Rect2(centre - half * 0.72, half * 1.44))
	if int(row.turns) > 0:
		var at := centre + half * 0.78
		c.draw_circle(at * k, 7.5 * k, Color(INK, 0.95), true, -1.0, true)
		_text(c, at + Vector2(0, 4.5), str(row.turns), SANS, 12, CREAM, 1)


func _status_row(c: Control, at: Vector2, rows: Array, direction: float, size := 28.0) -> void:
	# Up to three, then "+n".
	for i in mini(3, rows.size()): _status_chip(c, at + Vector2(direction * i * (size + 6.0), 0), size, rows[i])
	if rows.size() > 3: _text(c, at + Vector2(direction * (3 * (size + 6.0) - 6.0), 5), "+%d" % (rows.size() - 3), SANS, 14, CREAM, 0 if direction > 0 else 2)


static func number(value: int) -> String:
	var text := str(absi(value))
	var at := text.length() - 3
	while at > 0:
		text = text.insert(at, ",")
		at -= 3
	return ("-" if value < 0 else "") + text


func _draw_sheet() -> void:
	if state.is_empty(): return
	var c := canvas
	var sheet := _sheet_size()
	_fade(c, Rect2(0, 0, sheet.x, 150), Vector2(0, 0), Vector2(0, 1), 0.72)
	_fade(c, Rect2(0, 0, 400, sheet.y), Vector2(0, 0), Vector2(1, 0), 0.72)
	_fade(c, Rect2(sheet.x - 400, 0, 400, sheet.y), Vector2(1, 0), Vector2(0, 0), 0.72)
	_fade(c, Rect2(0, sheet.y - 330, sheet.x, 330), Vector2(0, 1), Vector2(0, 0), 0.86)
	_draw_top(c, sheet)
	_draw_roster(c, sheet, "ally")
	_draw_roster(c, sheet, "enemy")
	_draw_person(c, sheet)
	_draw_rival(c, sheet)
	_text(c, Vector2(sheet.x - 135, sheet.y - 240), "차례 넘기기", SERIF, 23, GOLD if not state.end_off else Color(DIM, 0.6), 1)


func _draw_top(c: Control, sheet: Vector2) -> void:
	var mid := sheet.x * 0.5
	for side in ["ally", "enemy"]:
		var ally: bool = side == "ally"
		var d := -1.0 if ally else 1.0
		var at := Vector2(mid + d * 459.0, 60)
		c.draw_circle(at * k, 32.0 * k, ALLY_DEEP if ally else ENEMY_DEEP, true, -1.0, true)
		var medal := "res://assets/ui/worldmap/crafted/crest_%s.png" % str(state.names[side + "_faction"]) # the world map's medallion
		if not _large.has(medal): _large[medal] = load(medal) if ResourceLoader.exists(medal) else null # kept: a picture let go after drawing turns white
		if _large[medal] != null: c.draw_texture_rect(_large[medal], Rect2((at - Vector2(33, 33)) * k, Vector2(66, 66) * k), false)
		else:
			var crest := WorldMapCrestCatalog.texture_for_faction(state.names[side + "_faction"])
			if crest != null: c.draw_texture_rect(crest, Rect2((at - Vector2(23, 23)) * k, Vector2(46, 46) * k), false, CREAM)
		_ring(c, at, 32, GOLD, 2.5)
		var x := mid + d * 408.0
		var troops := number(state[side + "_total"])
		if ally:
			var wide := _text(c, Vector2(x, 54), state.names.ally, SERIF, 24, CREAM)
			_text(c, Vector2(x + wide + 14, 55), troops, SANS, 28, Color.WHITE)
		else:
			var wide := _text(c, Vector2(x, 54), state.names.enemy, SERIF, 24, CREAM, 2)
			_text(c, Vector2(x - wide - 14, 55), troops, SANS, 28, Color.WHITE, 2)
		for i in 10:
			var p := Vector2(mid + (-399.0 if ally else 210.0) + i * 21.0, 83) * k
			var r := 7.0 * k
			var points := PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)])
			if i < int(state.momentum[side]): c.draw_colored_polygon(points, (ALLY if ally else ENEMY).lightened(0.12))
			else: c.draw_colored_polygon(points, Color(INK, 0.6))
			points.append(points[0])
			c.draw_polyline(points, Color(CREAM, 0.55), 1.2 * k, true)
	var turn := str(state.round)
	var number_width := SERIF.get_string_size(turn, HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x
	var rest := "/ %d턴" % BattleHudStateAdapter.MAX_TURN
	var left := mid - (number_width + 8.0 + SERIF.get_string_size(rest, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x) * 0.5
	_text(c, Vector2(left, 61), turn, SERIF, 44, GOLD)
	_text(c, Vector2(left + number_width + 8.0, 60), rest, SERIF, 21, CREAM)
	_text(c, Vector2(mid, 91), "우리 차례" if state.ours else "상대 차례", SERIF, 17, ALLY.lightened(0.2) if state.ours else ENEMY.lightened(0.2), 1)
	var all := float(maxi(1, int(state.ally_total) + int(state.enemy_total)))
	var rect := Rect2(mid - 490, 100, 980, 6)
	c.draw_rect(Rect2(rect.position * k, rect.size * k), ENEMY)
	var split := rect.size.x * float(state.ally_total) / all
	c.draw_rect(Rect2(rect.position * k, Vector2(split, 6) * k), ALLY)
	c.draw_rect(Rect2(Vector2(rect.position.x + split - 1.5, 98) * k, Vector2(3, 10) * k), CREAM)


func _draw_roster(c: Control, sheet: Vector2, side: String) -> void:
	var ally := side == "ally"
	var step := row_step(side)
	var waiting := []
	var y := 159.0
	for card in state[side]:
		if not card.here and not card.gone:
			waiting.append(card)
			continue
		var fade := 0.42 if card.gone else (0.55 if card.acted else 1.0)
		var tone := Color(1, 1, 1, fade)
		if card.chosen: _glow(c, Rect2(22.0 if ally else sheet.x - 278.0, y - step * 0.5 + 1, 256, step - 2), ally)
		var face := Vector2(56.0 if ally else sheet.x - 56.0, y)
		c.draw_circle(face * k, 26.0 * k, Color(ALLY_DEEP if ally else ENEMY_DEEP, fade), true, -1.0, true)
		_disc(c, face, 25, state.lab.hud_portrait(card.id), Color(0.55, 0.55, 0.55, 0.9) if card.gone or card.acted else Color.WHITE, true)
		_ring(c, face, 26, GOLD if card.chosen else Color(CREAM, 0.55), 2.0)
		var icon := unit_icon(str(card.type))
		var troops_color := LOSS if float(card.troops) / card.most < 0.5 else Color.WHITE
		if ally:
			var wide := _text(c, Vector2(93, y + 3), card.name, SERIF, _name_size(card), CREAM * tone)
			if not card.gone: _image(c, icon, Rect2(93 + wide + 6, y - 15, 21, 21), Color(GOLD, fade))
			if not card.gone: _text(c, Vector2(270, y + 3), number(card.troops), SANS, 20, troops_color * tone, 2)
			if int(card.hull_most) > 0:
				_bar(c, Rect2(93, y + 11, 178, 4), float(card.hull) / card.hull_most, Color(GOLD, fade))
				_bar(c, Rect2(93, y + 18, 178, 4), float(card.troops) / card.most, Color(ALLY, fade))
			else: _bar(c, Rect2(93, y + 14, 178, 4), float(card.troops) / card.most, Color(ALLY, fade))
			_status_row(c, Vector2(302, y - 1), card.status, 1.0)
		else:
			var wide := _text(c, Vector2(sheet.x - 93, y + 3), card.name, SERIF, _name_size(card), CREAM * tone, 2)
			if not card.gone: _image(c, icon, Rect2(sheet.x - 93 - wide - 27, y - 15, 21, 21), Color(GOLD, fade))
			if not card.gone: _text(c, Vector2(sheet.x - 271, y + 3), number(card.troops), SANS, 20, troops_color * tone)
			if int(card.hull_most) > 0:
				_bar(c, Rect2(sheet.x - 271, y + 11, 178, 4), float(card.hull) / card.hull_most, Color(GOLD, fade), true)
				_bar(c, Rect2(sheet.x - 271, y + 18, 178, 4), float(card.troops) / card.most, Color(ENEMY, fade), true)
			else: _bar(c, Rect2(sheet.x - 271, y + 14, 178, 4), float(card.troops) / card.most, Color(ENEMY, fade), true)
			_status_row(c, Vector2(sheet.x - 302, y - 1), card.status, -1.0)
		if card.gone: _text(c, Vector2(270.0 if ally else sheet.x - 271.0, y + 4), "침몰" if int(card.hull_most) > 0 else "퇴각", SERIF, 22, CREAM, 2 if ally else 0)
		y += step
	if waiting.is_empty(): return
	var x := 56.0 if ally else sheet.x - 56.0
	for card in waiting:
		_disc(c, Vector2(x, y - 4), 19, state.lab.hud_portrait(card.id), Color(0.5, 0.5, 0.5, 0.8), true)
		_ring(c, Vector2(x, y - 4), 20, Color(CREAM, 0.35), 1.5)
		x += 46.0 if ally else -46.0
	var soonest: int = waiting.map(func(card): return card.coming).min()
	_text(c, Vector2(x - 14.0 if ally else x + 14.0, y + 2), "지원군 · %d턴 뒤 도착" % soonest if soonest > 0 else "지원군 · 곧 도착", SERIF, 15, DIM, 0 if ally else 2)


func _glow(c: Control, rect: Rect2, from_left: bool) -> void:
	var key := "glow%s" % from_left
	if not _shade.has(key):
		var gradient := Gradient.new()
		gradient.set_color(0, Color(GOLD, 0.42))
		gradient.set_color(1, Color(GOLD, 0.08))
		var texture := GradientTexture2D.new()
		texture.gradient = gradient
		texture.fill_from = Vector2(0 if from_left else 1, 0)
		texture.fill_to = Vector2(1 if from_left else 0, 0)
		_shade[key] = texture
	c.draw_texture_rect(_shade[key], Rect2(rect.position * k, rect.size * k), false)


func _large_portrait(hero: String) -> Texture2D:
	# The see-through portrait (653); null when this general has none.
	if not _large.has(hero):
		var path := Portraits.get_hero_large_portrait_path({"hero_id": hero})
		_large[hero] = load(path) if path.contains("portraits_cutout") or path.contains("governor_") else null
	return _large[hero]


func _portrait(c: Control, texture: Texture2D, rect: Rect2, both := false) -> void:
	# The picture's right edge (`both`: and its left), and its top when the art is cut there, fade instead of ending in a
	# straight line.
	if not _large.has(texture): _large[texture] = Portraits.large_portrait_top_y(texture, 1.0, 0.0) == 0.0
	var xs := [0.0, 0.14, 0.84, 1.0]
	var ys := [0.0, 0.10, 1.0]
	for i in 3:
		for j in 2:
			var points := PackedVector2Array()
			var uvs := PackedVector2Array()
			var colors := PackedColorArray()
			for corner in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]:
				var uv := Vector2(xs[corner.x], ys[corner.y])
				uvs.append(uv)
				points.append((rect.position + rect.size * uv) * k)
				colors.append(Color(1, 1, 1, 0.0 if corner.x == 3 or (both and corner.x == 0) or (corner.y == 0 and _large[texture]) else 1.0))
			c.draw_polygon(points, colors, uvs, texture)


func _draw_person(c: Control, sheet: Vector2) -> void:
	var person: Dictionary = state.person
	var bottom := sheet.y
	if not person.is_empty():
		var tone: Color = ALLY if person.ally else ENEMY
		var large := _large_portrait(person.hero)
		if large != null:
			var high := 410.0 * large.get_height() / large.get_width()
			_portrait(c, large, Rect2(-22, bottom - 402, 410, high))
		else:
			_disc(c, Vector2(200, bottom - 170), 140, state.lab.hud_portrait(person.id), Color.WHITE, true)
			_ring(c, Vector2(200, bottom - 170), 141, GOLD, 3)
		var wide := _text(c, Vector2(393, bottom - 164), person.name, SERIF, 42, Color.WHITE if person.ally else LOSS.lightened(0.25))
		_image(c, unit_icon(str(person.type)), Rect2(393 + wide + 14, bottom - 197, 30, 30), GOLD)
		_text(c, Vector2(393 + wide + 54, bottom - 173), person.type_name, SERIF, 20, GOLD)
		if int(person.hull_most) > 0:
			for line in [["배", SHIP_ICON, person.hull, person.hull_most, GOLD, 393.0], ["병사", CREW_ICON, person.troops, person.most, tone, 600.0]]:
				var from: float = line[5]
				_image(c, line[1], Rect2(from, bottom - 153, 24, 24), line[4])
				var said := _text(c, Vector2(from + 30, bottom - 134), line[0], SERIF, 17, CREAM)
				var count := _text(c, Vector2(from + 40 + said, bottom - 133), number(line[2]), SANS, 23, _low(line[2], line[3], Color.WHITE))
				_text(c, Vector2(from + 46 + said + count, bottom - 133), "/ " + number(line[3]), SANS, 15, DIM)
				_bar(c, Rect2(from, bottom - 122, 185, 7), float(line[2]) / line[3], line[4])
		else:
			_bar(c, Rect2(392, bottom - 139, 230, 8), float(person.troops) / person.most, tone)
			var count := _text(c, Vector2(636, bottom - 127), number(person.troops), SANS, 23, Color.WHITE)
			_text(c, Vector2(636 + count + 6, bottom - 127), "/ " + number(person.most), SANS, 16, DIM)
		var x := 392.0
		for pair in person.stats:
			if pair[1] == null: continue
			x += _text(c, Vector2(x, bottom - 90), pair[0], SANS, 17, DIM) + 6.0
			x += _text(c, Vector2(x, bottom - 88), str(int(pair[1])), SANS, 23, Color.WHITE) + 22.0
		if TERRAIN_NAMES.has(person.terrain):
			c.draw_line(Vector2(392, bottom - 69) * k, Vector2(780, bottom - 69) * k, Color(GOLD, 0.35), 1.0 * k)
			_image(c, "terrain/" + str(person.terrain), Rect2(392, bottom - 56, 30, 30), GOLD)
			_text(c, Vector2(434, bottom - 33), TERRAIN_NAMES[person.terrain], SERIF, 20, CREAM)
	var lines: Array = state.log
	var log_x := sheet.x * 0.5 - 180.0
	if log_open:
		for i in lines.size(): _text(c, Vector2(log_x, bottom - 32 - (lines.size() - 1 - i) * 30.0), str(lines[i]), SERIF, 17, Color(CREAM, 1.0 if i == lines.size() - 1 else 0.75))
		return
	if not lines.is_empty(): _text(c, Vector2(log_x, bottom - 32), str(lines[-1]), SERIF, 17, Color(CREAM, 0.9))
	var rows: Array = person.get("status", []).slice(0, 4)
	if rows.is_empty(): return
	var x0 := sheet.x * 0.5 - 122.0
	var top := bottom - 76.0 - rows.size() * 38.0
	_text(c, Vector2(x0, top), "지금 상태", SERIF, 18, GOLD)
	var narrow: bool = not (state.rival as Dictionary).is_empty()
	var end := x0 + (285.0 if narrow else 420.0)
	c.draw_line(Vector2(x0, top + 12) * k, Vector2(end, top + 12) * k, Color(GOLD, 0.35), 1.0 * k)
	for i in rows.size():
		var y := top + 38.0 + i * 38.0
		_status_chip(c, Vector2(x0 + 14, y - 6), 28, rows[i])
		_text(c, Vector2(x0 + 44, y), rows[i].name, SERIF, 18, CREAM)
		_text(c, Vector2(x0 + (165.0 if narrow else 192.0), y), rows[i].effect, SANS, 15, GAIN if rows[i].good else LOSS)
		if int(rows[i].turns) > 0: _text(c, Vector2(end, y), "%d턴" % rows[i].turns, SANS, 15, DIM, 2)


## The other side's general: smaller than ours, clear of the turn button, the words on the inner side.
func _draw_rival(c: Control, sheet: Vector2) -> void:
	var rival: Dictionary = state.rival
	if rival.is_empty() or log_open: return
	var bottom := sheet.y
	var left := sheet.x - 590.0
	var large := _large_portrait(rival.hero)
	if large != null:
		_portrait(c, large, Rect2(left, bottom - 292, 285, 285.0 * large.get_height() / large.get_width()), true)
	else:
		_disc(c, Vector2(left + 142, bottom - 125), 100, state.lab.hud_portrait(rival.id), Color.WHITE, true)
		_ring(c, Vector2(left + 142, bottom - 125), 101, GOLD, 2.5)
	var x := left - 4.0 # every line ends here
	var kind := _text(c, Vector2(x, bottom - 187), rival.type_name, SERIF, 16, GOLD, 2)
	_image(c, unit_icon(str(rival.type)), Rect2(x - kind - 29, bottom - 204, 22, 22), GOLD)
	var size := minf(31.0, 31.0 * 222.0 / maxf(1.0, SERIF.get_string_size(rival.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 31).x))
	_text(c, Vector2(x, bottom - 150), rival.name, SERIF, size, LOSS.lightened(0.25), 2)
	if int(rival.hull_most) > 0:
		for line in [[SHIP_ICON, rival.hull, rival.hull_most, GOLD, x - 108.0], [CREW_ICON, rival.troops, rival.most, ENEMY, x]]:
			var to: float = line[4]
			_bar(c, Rect2(to - 98, bottom - 134, 98, 6), float(line[1]) / line[2], line[3], true)
			var most := _text(c, Vector2(to, bottom - 105), "/ " + number(line[2]), SANS, 13, DIM, 2)
			var count := _text(c, Vector2(to - most - 4, bottom - 105), number(line[1]), SANS, 19, _low(line[1], line[2], Color.WHITE), 2)
			_image(c, line[0], Rect2(to - most - count - 26, bottom - 122, 18, 18), line[3])
	else:
		_bar(c, Rect2(x - 200, bottom - 134, 200, 6), float(rival.troops) / rival.most, ENEMY, true)
		var most := _text(c, Vector2(x, bottom - 105), "/ " + number(rival.most), SANS, 14, DIM, 2)
		_text(c, Vector2(x - most - 5, bottom - 105), number(rival.troops), SANS, 20, Color.WHITE, 2)
	var at := x
	for index in range(rival.stats.size() - 1, -1, -1):
		var pair: Array = rival.stats[index]
		if pair[1] == null: continue
		at -= _text(c, Vector2(at, bottom - 74), str(int(pair[1])), SANS, 19, Color.WHITE, 2) + 5.0
		at -= _text(c, Vector2(at, bottom - 75), pair[0], SANS, 14, DIM, 2) + 14.0
	_status_row(c, Vector2(x - 14, bottom - 48), rival.status.slice(0, 5), -1.0, 26.0)


func _draw_plates() -> void:
	if state.is_empty(): return
	var c := plate_canvas
	var order := plates.keys()
	order.sort_custom(func(a, b): return plates[a].foot.y < plates[b].foot.y)
	for id in order:
		var plate: Dictionary = plates[id]
		if plate.hidden: continue
		var g: float = plate.grow
		var card: Dictionary = plate.card
		var rect: Rect2 = plate.rect
		var chosen: bool = id == state.actor or card.chosen
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0.04, 0.08, 0.11, 0.86)
		box.border_color = GOLD if chosen else Color(CREAM, 0.5)
		box.set_border_width_all(maxi(1, roundi((2.0 if chosen else 1.2) * k)))
		box.set_corner_radius_all(roundi(rect.size.y * 0.5))
		c.draw_style_box(box, rect)
		var shade := Color(0.6, 0.6, 0.6) if card.acted else Color.WHITE
		var at := rect.position / k
		_disc(c, at + Vector2(17, 17) * g, 14 * g, state.lab.hud_portrait(id), shade, true)
		var ink := Color.WHITE if not card.acted else DIM
		if int(card.hull_most) > 0:
			_image(c, SHIP_ICON, Rect2(at + Vector2(33, 7) * g, Vector2(20, 20) * g), GOLD)
			_text(c, at + Vector2(55, 24) * g, number(card.hull), SANS, 18 * g, _low(card.hull, card.hull_most, ink))
			_image(c, CREW_ICON, Rect2(at + Vector2(93, 8) * g, Vector2(18, 18) * g), ALLY if plate.ally else ENEMY)
			_text(c, at + Vector2(112, 24) * g, number(card.troops), SANS, 18 * g, _low(card.troops, card.most, ink))
			_bar(c, Rect2(at + Vector2(12, 37) * g, Vector2(63, 4) * g), float(card.hull) / card.hull_most, GOLD)
			_bar(c, Rect2(at + Vector2(80, 37) * g, Vector2(63, 4) * g), float(card.troops) / card.most, ALLY if plate.ally else ENEMY)
		else:
			_text(c, at + Vector2(62, 24) * g, number(card.troops), SANS, 19 * g, ink, 1)
			_bar(c, Rect2(at + Vector2(10, 37) * g, Vector2(76, 4) * g), float(card.troops) / card.most, ALLY if plate.ally else ENEMY)
		_status_row(c, at + Vector2(172 if int(card.hull_most) > 0 else 114, 17) * g, card.status, 1.0, 28.0 * g)
	if forecast_rect.has_area(): _draw_forecast(c)


## A number under half its whole is a warning.
static func _low(now: int, most: int, ink: Color) -> Color:
	return LOSS if float(now) / maxi(1, most) < 0.5 else ink


func _draw_forecast(c: Control) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.03, 0.10, 0.12, 0.93)
	box.border_color = Color(GOLD, 0.8)
	box.set_border_width_all(maxi(1, roundi(1.6 * k)))
	box.set_corner_radius_all(roundi(12 * k))
	c.draw_style_box(box, forecast_rect)
	var at := forecast_rect.position / k
	var mine: Dictionary = plates[forecast.actor].card
	var theirs: Dictionary = plates[forecast.target].card
	for pair in [[mine, Vector2(45, 42), ALLY_DEEP], [theirs, Vector2(435, 42), ENEMY_DEEP]]:
		c.draw_circle((at + pair[1]) * k, 29.0 * k, pair[2], true, -1.0, true)
		_disc(c, at + pair[1], 28, state.lab.hud_portrait(pair[0].id), Color.WHITE, true)
		_ring(c, at + pair[1], 29, GOLD, 2)
	_text(c, at + Vector2(84, 38), mine.name, SERIF, 19, CREAM)
	_text(c, at + Vector2(84, 64), number(mine.troops), SANS, 19, Color.WHITE)
	_image(c, "command/attack" if fires(mine.type) else "command/attack_melee", Rect2(at + Vector2(188, 24), Vector2(36, 36)), GOLD)
	_text(c, at + Vector2(396, 38), theirs.name, SERIF, 19, CREAM, 2)
	if forecast.has("hull"):
		var to := 396.0
		for line in [[CREW_ICON, forecast.troops, forecast.crew_loss, ENEMY], [SHIP_ICON, forecast.hull, forecast.hull_loss, GOLD]]:
			var after := _text(c, at + Vector2(to, 64), number(int(line[1]) - int(line[2])), SANS, 17, LOSS if int(line[2]) > 0 else Color.WHITE, 2)
			var now := _text(c, at + Vector2(to - after - 4, 64), number(line[1]) + "→", SANS, 17, Color.WHITE, 2)
			_image(c, line[0], Rect2(at + Vector2(to - after - now - 25, 49), Vector2(18, 18)), line[3])
			to -= after + now + 36.0
	else:
		var wide := _text(c, at + Vector2(396, 64), number(int(forecast.troops) - int(forecast.damage)), SANS, 19, LOSS, 2)
		_text(c, at + Vector2(396 - wide - 6, 64), number(forecast.troops) + " →", SANS, 19, Color.WHITE, 2)
	var notes := PackedStringArray()
	if forecast.angle != "front": notes.append("%s 공격 %+d%%" % ["뒤에서" if forecast.angle == "back" else "옆에서", roundi((float(forecast.angle_rate) - 1.0) * 100.0)])
	else: notes.append("앞에서 공격")
	if forecast.defending: notes.append("상대가 방어 중")
	if forecast.has("hull"):
		if int(forecast.hull_loss) >= int(forecast.hull) or int(forecast.crew_loss) >= int(forecast.troops): notes.append("이 공격으로 침몰한다")
	elif int(forecast.damage) >= int(forecast.troops): notes.append("이 공격으로 무너진다")
	_text(c, at + Vector2(240, 96), " · ".join(notes), SANS, 16, GAIN if forecast.angle != "front" else CREAM, 1)
	_text(c, at + Vector2(240, 124), "%s 한 번 더 누르면 공격한다" % object_name(theirs.name), SERIF, 16, GOLD, 1)


## A name with 을 / 를.
static func object_name(text: String) -> String:
	if text.is_empty(): return text
	var code := text.unicode_at(text.length() - 1)
	var closed := code >= 0xAC00 and code <= 0xD7A3 and (code - 0xAC00) % 28 != 0
	return text + ("을" if closed else "를")


func _draw_round_button(b: RoundButton) -> void:
	var centre := b.size * 0.5 / k
	var fade := 0.42 if b.disabled else 1.0
	var hot := b.is_hovered() and not b.disabled
	var fill := Color("b8352c") if b.red else Color("16303a")
	if b.lit: fill = Color("7a5a1e")
	if hot: fill = fill.lightened(0.16)
	if b.button_pressed or (b.is_pressed() and not b.disabled): fill = fill.darkened(0.2)
	b.draw_circle((centre + Vector2(0, 3)) * k, b.radius * k, Color(0, 0, 0, 0.35 * fade), true, -1.0, true)
	b.draw_circle(centre * k, (b.radius - 1.0) * k, Color(fill, 0.94 if not b.disabled else 0.6), true, -1.0, true)
	_ring(b, centre, b.radius - 1.5, Color(GOLD if hot or b.lit else GOLD.darkened(0.12), fade), 2.2)
	if b.inside:
		_image(b, b.icon_path, Rect2(centre + Vector2(-17, -28), Vector2(34, 34)), Color(CREAM, fade))
		var size := 16.0
		while size > 10.0 and SERIF.get_string_size(b.caption, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(size * 4)).x / 4.0 > b.radius * 1.62: size -= 0.5
		_text(b, centre + Vector2(0, 23), b.caption, SERIF, size, Color(CREAM, fade), 1)
		if not b.badge.is_empty():
			var at := centre + Vector2(28, -31)
			var box := StyleBoxFlat.new()
			box.bg_color = Color("1d4c96")
			box.border_color = Color(CREAM, 0.7)
			box.set_border_width_all(1)
			box.set_corner_radius_all(roundi(12 * k))
			b.draw_style_box(box, Rect2((at - Vector2(20, 12)) * k, Vector2(40, 24) * k))
			var p := (at + Vector2(-8, 0)) * k
			var r := 5.0 * k
			b.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)]), CREAM)
			_text(b, at + Vector2(7, 5), b.badge, SANS, 15, Color.WHITE, 1)
	else:
		_image(b, b.icon_path, Rect2(centre - Vector2(14, 14), Vector2(28, 28)), Color(CREAM, fade))
		_text(b, centre + Vector2(0, 41), b.caption, SERIF, 14, Color(CREAM, fade), 1)


func _draw_end_button(b: RoundButton) -> void:
	# The worldmap's turn button pictures (512 canvas, the sky window 293 wide).
	var centre := b.size * 0.5 / k
	var tone := Color(0.55, 0.55, 0.55, 0.85) if b.disabled else (Color(1.08, 1.08, 1.08) if b.is_hovered() else Color.WHITE)
	var full := 208.0
	_disc(b, centre, full * 0.29, art(TURN_ART + "sky_1_day.png"), tone)
	_image(b, TURN_ART + "turn_btn_frame.png", Rect2(centre - Vector2.ONE * full * 0.5, Vector2.ONE * full), tone)
	var face := "turn_btn_center" + ("_pressed" if b.is_pressed() else ("_hover" if b.is_hovered() and not b.disabled else "")) + ".png"
	_image(b, TURN_ART + face, Rect2(centre - Vector2.ONE * full * 0.5, Vector2.ONE * full), tone)
