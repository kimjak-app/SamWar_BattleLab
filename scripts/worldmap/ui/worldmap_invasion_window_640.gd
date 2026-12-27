extends Control
## An enemy marches on one of our cities (김작 2026-12-27 08:39): the camera goes to his road, a red arrow shows it, a messenger
## reports, and the player says where to meet him. Presentation only: the invasion is the existing pending event; the choice
## goes into it as "defence" (sea_battle_service.gd) and the existing defence deployment opens.
const MUSTER := preload("res://scripts/worldmap/military/defence_muster_service.gd")
const SEA := preload("res://scripts/worldmap/naval_siege/sea_battle_service.gd")
const TEXT := preload("res://scripts/worldmap/ui/worldmap_ui_text.gd")
const FORMAT := preload("res://scripts/worldmap/ui/worldmap_nation_window_640.gd")
const GOLD := Color("#e9cd88")
const MUTED := Color("#b9c6c6")
const WARN := Color("#f1a38c")
const RED := Color("#d8432f")
const ROUND := [100000, 50000, 30000, 20000, 10000, 5000, 3000, 2000, 1000, 500, 300, 200, 100]
var hud: Control
var world_map: Node
var portrait: TextureRect
var disc: Panel
var crest: TextureRect
var nation: Label
var general: Label
var road: Label
var report: Label
var source: Label
var home: Label
var options := {} # id -> Button
var auto_button: Button
var troops := 0
var known := false
var _event_id := ""
var _ends: Array = []
var _time := 0.0
var _side := 1.0


func _ready() -> void:
	name = "InvasionWindow640"
	mouse_filter = MOUSE_FILTER_STOP
	hide()
	portrait = TextureRect.new()
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	portrait.mouse_filter = MOUSE_FILTER_IGNORE
	portrait.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(portrait)
	disc = Panel.new()
	disc.position = Vector2(56, 54)
	disc.size = Vector2(92, 92)
	disc.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(disc)
	crest = TextureRect.new()
	crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crest.mouse_filter = MOUSE_FILTER_IGNORE
	disc.add_child(crest)
	nation = hud._label(self, "", Vector2(170, 46), Vector2(700, 40), 26, true)
	nation.add_theme_color_override("font_color", GOLD)
	general = hud._label(self, "", Vector2(168, 76), Vector2(900, 84), 56, true)
	road = hud._label(self, "", Vector2(60, 168), Vector2(900, 40), 27, true)
	report = hud._label(self, "", Vector2(56, 214), Vector2(900, 80), 48, true)
	report.add_theme_color_override("font_color", Color("#ffb09c"))
	source = hud._label(self, "", Vector2(60, 288), Vector2(900, 34), 20)
	source.add_theme_color_override("font_color", MUTED)


func pending() -> Dictionary:
	var event: Variant = world_map.call("_get_pending_invasion_event_mvp")
	return event if event is Dictionary else {}


## Is it time to ask? Not while the deployment, a battle's hand-over or another window of the map is in front.
func wanted() -> bool:
	if pending().is_empty() or str(pending().get("stage", "")) != "awaiting_player_choice": return false
	if world_map.call("_ensure_camera_controller").is_battle_entry_handoff_in_progress(): return false
	var panel: Variant = world_map.get("_player_attack_deployment_panel")
	if panel is Control and (panel as Control).is_visible_in_tree(): return false
	for id in ["PlayerAttackDeploymentPanel", "T03BattlePresentation", "T05OutcomePresentation"]:
		var node := world_map.get_node_or_null("WorldMapUI/" + id) as Control
		if node != null and node.is_visible_in_tree(): return false
	return true


func synchronize(logical_size: Vector2) -> void:
	size = logical_size
	var event := pending()
	var id := "%s:%s" % [event.get("transaction_id", ""), event.get("turn_number", 0)]
	if not visible:
		show()
		MUSTER.recall(world_map) # helpers of a deployment that led to no battle
		_time = 0.0
		if id != _event_id:
			_event_id = id
			var audio := get_node_or_null("/root/GameAudio")
			if audio != null: audio.play_sfx("reinforcement")
		_header(0.0)
		_fill(event)
		_look(event)
	_time += get_process_delta_time()
	_ends = [hud._screen_pos(str(event.get("attacker_city_id", ""))), hud._screen_pos(str(event.get("defender_city_id", "")))]
	queue_redraw()


func finish() -> void:
	hide()
	_header(1.0)


## The map's own nation header stands where the messenger speaks.
func _header(alpha: float) -> void:
	for node in hud.get_children():
		if node is Control and node != self and node.position.x < 700.0 and node.position.y < 220.0 and node.size.y < 400.0: node.modulate.a = alpha


## "만 이상 왔습니다": what a messenger can tell without a spy.
static func rough(count: int) -> String:
	for step in ROUND:
		if count >= step: return "%s 이상 왔습니다!" % _number_word(step)
	return "백 명이 채 안 됩니다!"


## The same for the deployment: "병력 1,234" or "오백 이상".
func spoken() -> String:
	return "병력 " + FORMAT.format_count(troops) if known else rough(troops).replace(" 왔습니다!", "").replace("이 채 안 됩니다!", " 미만")


static func _number_word(value: int) -> String:
	var unit := 10000 if value >= 10000 else (1000 if value >= 1000 else 100)
	var word: String = {10000: "만", 1000: "천", 100: "백"}[unit]
	return word if value == unit else ["", "", "이", "삼", "사", "오", "육", "칠", "팔", "구", "십"][value / unit] + word


func _fill(event: Dictionary) -> void:
	var from := str(event.get("attacker_city_id", ""))
	var to := str(event.get("defender_city_id", ""))
	var faction := str(world_map.call("_get_city_owner_id_for_battle_context", from))
	var officers: Array = WorldMapAiInvasionPolicy.expedition_officer_ids(world_map, from)
	var chief := {}
	for id in officers:
		var hero: Dictionary = world_map.call("_get_hero_entry", id)
		if chief.is_empty() or int(hero.get("leadership", 0)) > int(chief.get("leadership", 0)): chief = hero
	troops = int(event.get("attacker_troop_limit", 0))
	if troops <= 0: troops = WorldMapAiInvasionPolicy.expedition_troops(world_map, from)
	var entry: Dictionary = world_map.call("_get_city_intel_entry_for_ui", from)
	# only a spy who counted the soldiers tells the number, not one who saw the stores or guessed
	known = hud.intel_value(hud.right, from, "troops") != null and not WorldMapSpyMission.is_stale(int(entry.get("turn", 0)), WorldMapOfficerDispatch.current_turn(world_map))
	hud.dress_crest(disc, crest, faction, 92.0)
	nation.text = str(world_map.call("_format_faction_label", faction))
	general.text = str(chief.get("name", ""))
	var place := str(world_map.call("_format_city_name_by_id", from, ""))
	var target := str(world_map.call("_format_city_name_by_id", to, ""))
	var by_sea: bool = SEA.comes_by_sea(event)
	road.text = "%s에서 %s %s%s 노립니다" % [place, "바다를 건너" if by_sea else "", target, TEXT.particle(target, "을", "를")] if by_sea else "%s에서 %s%s 노립니다" % [place, target, TEXT.particle(target, "을", "를")]
	report.text = "병력 %s, 틀림없습니다!" % FORMAT.format_count(troops) if known else rough(troops)
	source.text = "%s 정탐해 둔 덕에 정확한 숫자를 알아냈다." % (place + TEXT.particle(place, "을", "를")) if known else "%s 정탐해 두면 정확한 숫자를 알 수 있다." % (place + TEXT.particle(place, "을", "를"))
	var path := WorldMapHeroPortraitHelper.get_hero_large_portrait_path(chief)
	portrait.texture = load(path) if path.contains("portraits_cutout") or path.contains("governor_") else null
	_place_portrait()
	_options(event, by_sea, to, target)


func _place_portrait() -> void:
	if portrait.texture == null: return
	portrait.size = Vector2(620, 620.0 * portrait.texture.get_height() / portrait.texture.get_width())
	portrait.position = Vector2(-36, size.y - 640)


func _options(event: Dictionary, by_sea: bool, to: String, target: String) -> void:
	for id in options: options[id].queue_free()
	options.clear()
	if home != null: home.queue_free()
	if auto_button != null: auto_button.queue_free()
	var mine := int(world_map.call("_get_city_troops_for_battle_context", to))
	var officers: Array = world_map.call("_get_available_player_attack_main_hero_ids", to)
	var x := size.x - 600.0
	var rows := []
	if by_sea:
		var ships: bool = world_map.call("_is_player_ship_unlocked_by_domestic_tech_mvp", "warship", to)
		var holder: String = SEA.holder(world_map.get("_player_state"), str(event.get("attacker_city_id", "")), to)
		var ours := holder == str(world_map.call("_get_current_player_faction_id"))
		rows.append(["sea", "바다에서 맞선다", ("우리 바다를 지킨다. 지면 바다를 빼앗긴다" if ours else "이기면 그 바다는 우리 것이 된다") if ships else "%s에서 전투선 건조를 연구해야 나갈 수 있다" % target, ships])
		rows.append(["port", "포구에서 막는다", "이기면 적은 땅을 밟지 못하고 돌아간다", true])
		rows.append(["castle", "성에서 기다린다", "병력을 나누지 않고 한 판에 끝낸다", true])
	else:
		rows.append(["castle", "성 앞에서 맞선다", "%s 앞 전장에서 막는다" % target, true])
	var y := size.y * 0.5 - (rows.size() * 128.0 + 150.0) * 0.5
	home = hud._label(self, "%s · 병력 %s · 장수 %d명" % [target, FORMAT.format_count(mine), officers.size()], Vector2(x + 4, y), Vector2(520, 44), 28, true)
	home.add_theme_color_override("font_color", GOLD)
	y += 60.0
	for row in rows:
		options[row[0]] = _card(row, Vector2(x, y), officers.is_empty())
		y += 128.0
	auto_button = _button(Vector2(x + 260, y + 10), Vector2(264, 52), Color(.03, .08, .10, .82))
	var word: Label = hud._label(auto_button, "부하에게 맡긴다", Vector2.ZERO, Vector2(264, 50), 21, true)
	word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	word.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	auto_button.tooltip_text = "직접 지휘하지 않고 결과만 받는다"
	auto_button.pressed.connect(_leave_to_officers)


func _button(at: Vector2, dims: Vector2, ground: Color) -> Button:
	var button := Button.new()
	button.position = at
	button.size = dims
	button.focus_mode = FOCUS_NONE
	for look in [["normal", ground, .55], ["hover", ground.lightened(.10), 1.0], ["pressed", ground.darkened(.2), 1.0], ["disabled", Color(ground, .55), .25]]:
		var box: StyleBoxFlat = hud._box(look[1], 8)
		box.border_color = Color(GOLD, look[2])
		button.add_theme_stylebox_override(look[0], box)
	add_child(button)
	return button


func _card(row: Array, at: Vector2, nobody: bool) -> Button:
	var card := _button(at, Vector2(524, 112), Color(.035, .10, .12, .90))
	card.disabled = nobody or not row[3]
	var head: Label = hud._label(card, row[1], Vector2(28, 14), Vector2(470, 48), 32, true)
	var line: Label = hud._label(card, row[2], Vector2(29, 65), Vector2(480, 32), 20)
	line.add_theme_color_override("font_color", WARN if not row[3] else MUTED)
	if card.disabled: head.modulate.a = .45
	card.pressed.connect(choose.bind(row[0]))
	return card


func choose(place: String) -> void:
	var event := pending()
	if event.is_empty(): return
	event["defence"] = place
	world_map.call("_on_manual_defense_pressed")


func _leave_to_officers() -> void:
	world_map.call("_on_auto_defense_pressed")


## Both cities and the way between them, a little left of the cards.
func _look(event: Dictionary) -> void:
	var adapter = hud.host.get("adapter")
	var cam = adapter.get_camera()
	if cam == null: return
	var from: Vector2 = adapter.focus_for_city(str(event.get("attacker_city_id", "")))
	var to: Vector2 = adapter.focus_for_city(str(event.get("defender_city_id", "")))
	var apart := maxf(60.0, from.distance_to(to))
	_side = 1.0
	if cam.ground_height.is_valid():
		# the arrow bows over the water when he comes by sea, over the land otherwise
		var across := (to - from).orthogonal() * .16
		var middle := (from + to) * .5
		var lower: bool = cam.ground_height.call(middle + across) < cam.ground_height.call(middle - across)
		_side = 1.0 if lower == SEA.comes_by_sea(event) else -1.0
	var zoom := clampf(log(apart * 4.4 / cam.far_distance) / log(cam.near_distance / cam.far_distance), 0.12, 0.62)
	cam.set_view((from + to) * 0.5, zoom, 0.0, false)


func _draw() -> void:
	# ground for the words on the left and the cards on the right; the road between them stays clear
	var ink := Color(.012, .032, .042)
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(1080, 0), Vector2(1080, size.y), Vector2(0, size.y)]), PackedColorArray([Color(ink, .94), Color(ink, 0), Color(ink, 0), Color(ink, .94)]))
	draw_polygon(PackedVector2Array([Vector2(size.x - 860, 0), Vector2(size.x, 0), size, Vector2(size.x - 860, size.y)]), PackedColorArray([Color(ink, 0), Color(ink, .90), Color(ink, .90), Color(ink, 0)]))
	if _ends.size() != 2 or _ends[0] == null or _ends[1] == null: return
	var from: Vector2 = _ends[0]
	var to: Vector2 = _ends[1]
	var way := to - from
	if way.length() < 24.0: return
	var bend := way.orthogonal().normalized() * way.length() * .16 * _side
	var grown := clampf(_time / 0.9, 0.0, 1.0)
	grown = 1.0 - pow(1.0 - grown, 3.0)
	var line := PackedVector2Array()
	for i in 41:
		var t := lerpf(0.06, 0.84, i / 40.0 * grown)
		line.append(from.lerp(to, t) + bend * 4.0 * t * (1.0 - t))
	_arrow(line, 19.0, Color(.10, .015, .01, .75))
	_arrow(line, 13.0, RED)
	var beat := fposmod(_time, 1.6) / 1.6
	draw_arc(to, 26.0 + 34.0 * beat, 0, TAU, 48, Color(RED, 1.0 - beat), 4.0, true)
	draw_arc(to, 26.0, 0, TAU, 48, Color("#ffd9c9"), 3.0, true)


## A stroke that swells towards its head.
func _arrow(line: PackedVector2Array, half: float, color: Color) -> void:
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in line.size():
		var side := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized().orthogonal() * half * lerpf(.22, .85, float(i) / (line.size() - 1))
		left.append(line[i] + side)
		right.append(line[i] - side)
	right.reverse()
	draw_colored_polygon(left + right, color)
	var tip := line[-1]
	var ahead := (tip - line[-4]).normalized()
	if ahead == Vector2.ZERO: return
	draw_colored_polygon(PackedVector2Array([tip + ahead * half * 2.6, tip - ahead * half * .5 + ahead.orthogonal() * half * 1.9, tip - ahead * half * .5 - ahead.orthogonal() * half * 1.9]), color)
