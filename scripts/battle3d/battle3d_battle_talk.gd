extends CanvasLayer
## The generals' lines on the confirmed battle screen (658, step 2). It watches what the lab has already shown (attacks,
## retreats, arrivals, statuses, the result) and speaks over it. It never sends a command, never waits for the engine and
## picks lines with its own random generator, so the battle runs the same with or without it. Text: data/battle3d/
## battle_lines.json ([ours, theirs] pairs; a general's own lines are shared by both sides).
## Not spoken, because the battle does not report them: 식량, 성벽, 궁궐, 언덕·숲 (see NOT_REPORTED).
const HeroData := preload("res://scripts/battle3d/battle3d_hero_data_reader.gd")
const LINES := "res://data/battle3d/battle_lines.json"
const SOUND := "res://assets/battle3d/battle_hud/sound/"
const NOT_REPORTED := ["식량이 바닥날 때", "성벽이 무너질 때", "궁궐이 위험할 때", "언덕이나 숲을 차지했을 때"]
const IN_SEC := 0.42
const OUT_SEC := 0.34
const HOLD := {"start": 1.55, "attack": 1.35, "moment": 1.35, "retreat": 1.9, "win": 1.9}
const BAND_TOP := 440.0
const BAND_HIGH := 250.0
const FACE := 620.0
const PER_ROUND := 2 # attack and moment lines in one turn
const PER_MOMENT := 2 # one kind of moment per side in one battle
const LAST_TURNS := 4

var enabled := true
var hud # the battlefield HUD: its text, picture and scale helpers
var random := RandomNumberGenerator.new()
var spoken: Array = [] # {kind, moment, id, side, text}, in order (for the tests)
var scene := {} # the lines on screen: {kind, people: [...], step, at}
var waiting := {} # what the last look found, highest rank first in _offer
var after: Callable # called once when the scene ends (the retreat command)
var canvas: Control
var catcher: Control
var player: AudioStreamPlayer
var _data := {}
var _used := {} # list key -> used indexes
var _moments := {} # "side:moment" -> count
var _in_round := {}
var _seen := {}
var _lab: Node


func _init() -> void:
	name = "BattleTalk"
	layer = 7 # over the HUD, under the cut-ins


func _ready() -> void:
	random.randomize()
	_data = JSON.parse_string(FileAccess.get_file_as_string(LINES))
	catcher = Control.new()
	catcher.set_anchors_preset(Control.PRESET_FULL_RECT)
	catcher.gui_input.connect(func(event): if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT: skip())
	catcher.visible = false
	add_child(catcher)
	canvas = Control.new()
	canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.draw.connect(_draw_scene)
	add_child(canvas)
	player = AudioStreamPlayer.new()
	player.bus = "SamWarSFX" if AudioServer.get_bus_index("SamWarSFX") >= 0 else "Master" # the sound-effect volume setting
	add_child(player)


func reset() -> void:
	scene = {}
	waiting = {}
	after = Callable()
	_lab = null
	_seen = {}
	_used = {}
	_moments = {}
	_in_round = {}
	spoken = []
	catcher.visible = false
	canvas.queue_redraw()


func busy() -> bool:
	return not scene.is_empty() or not waiting.is_empty()


# ---------------------------------------------------------------- watching

## Every frame while the battle screen is up. quiet: fast speed or auto (only the start, retreats and the win speak).
func watch(lab: Node, quiet: bool) -> void:
	if not enabled: return
	if lab != _lab:
		reset()
		_lab = lab
		_seen = _look(lab)
		_open(lab)
		return
	var now := _look(lab)
	_compare(lab, _seen, now, quiet)
	_seen = now
	if scene.is_empty() and not waiting.is_empty() and not lab.hud_cutin_hold:
		var next: Dictionary = waiting
		waiting = {}
		_show(next)


func _look(lab: Node) -> Dictionary:
	var units := {}
	for id in lab.display_values:
		var value: Dictionary = lab.display_values[id]
		var bad := {}
		for row in hud.statuses(lab, id): bad[row.id] = true
		units[id] = {"troops": int(value.current_troops), "most": int(value.max_troops), "ally": value.side == "ally", "here": lab.views.has(id) and lab.views[id].visible, "status": bad}
	return {"units": units, "hits": lab.damage_presentations.size(), "enemy_hits": lab.enemy_damage_presentations.size(), "round": lab.current_round, "result": lab.battle_result}


func _open(lab: Node) -> void:
	# One of each side: a pair with a line for each other, else those with a line of their own, else the first general.
	var here := {"ally": [], "enemy": []}
	for side in here:
		for id in (lab.hud_ally_unit_ids() if side == "ally" else lab.hud_enemy_unit_ids()):
			if lab.views.has(id) and lab.views[id].visible: here[side].append(id)
	if here.ally.is_empty() or here.enemy.is_empty(): return
	var people := []
	for ours in here.ally:
		for theirs in here.enemy:
			for pair in _data["시작_맞수"]:
				if not people.is_empty(): continue
				if _is(ours, pair.first) and _is(theirs, pair.second): people = [_person(ours, pair.first_line), _person(theirs, pair.second_line)]
				elif _is(ours, pair.second) and _is(theirs, pair.first): people = [_person(theirs, pair.first_line), _person(ours, pair.second_line)]
	if people.is_empty():
		for side in ["ally", "enemy"]:
			var own: Array = here[side].filter(func(id): return not _own_lines("시작_장수전용", id).is_empty())
			var id: String = here[side][0] if own.is_empty() else own[0]
			people.append(_person(id, _pick_for("시작", id)))
	waiting = {"kind": "start", "moment": "", "people": people}


func _compare(lab: Node, before: Dictionary, now: Dictionary, quiet: bool) -> void:
	if now.result != before.result and now.result in ["victory", "defeat"]:
		var side_ours: bool = now.result == "victory"
		for id in now.units:
			if now.units[id].ally == side_ours and now.units[id].here and now.units[id].troops > 0:
				waiting = {"kind": "win", "moment": "", "people": [_person(id, _pick("승리", _data["승리"][0 if side_ours else 1]))]}
				return
	for id in now.units:
		if before.units.has(id) and before.units[id].troops > 0 and now.units[id].troops <= 0:
			_offer({"kind": "retreat", "moment": "", "people": [_person(id, _pick_for("퇴각_전투", id))]})
	if quiet or not now.result.is_empty(): return
	for id in now.units:
		var unit: Dictionary = now.units[id]
		var was: Dictionary = before.units.get(id, unit)
		if not unit.here or unit.troops <= 0: continue
		if not was.here and was.troops > 0: _moment("지원군이 왔을 때", id)
		if was.troops * 2 > was.most and unit.troops * 2 <= unit.most: _moment("병력이 절반 아래로 줄었을 때", id)
		for status in ["burn", "confusion"]:
			if unit.status.has(status) and not was.status.has(status): _moment("혼란이나 불에 당했을 때", id)
		if unit.status.has("defend") and not was.status.has("defend"): _moment("방어하거나 기다릴 때", id)
	if now.round != before.round and now.round == BattleHudStateAdapter.MAX_TURN - LAST_TURNS + 1: _moment("턴이 얼마 안 남았을 때", _first(now, true))
	if now.round != before.round and now.round > 2:
		var force := {true: 0, false: 0}
		for id in now.units:
			if now.units[id].here: force[now.units[id].ally] += now.units[id].troops
		for ours in [true, false]:
			if force[ours] >= force[not ours] * 2 and force[not ours] > 0:
				_moment("우리가 크게 이기고 있을 때" if random.randf() < 0.5 else "크게 밀리고 있을 때", _first(now, ours), _first(now, not ours))
	for i in range(before.hits, now.hits): _attack(lab.damage_presentations[i])
	for i in range(before.enemy_hits, now.enemy_hits): _attack(lab.enemy_damage_presentations[i])


func _first(look: Dictionary, ours: bool) -> String:
	for id in look.units:
		if look.units[id].ally == ours and look.units[id].here and look.units[id].troops > 0: return id
	return ""


func _attack(event: Dictionary) -> void:
	# About one attack in four speaks; from the side or behind and a finishing blow, about one in two.
	var last := int(event.get("troops_after", event.get("target_troops_after", 1))) <= 0
	var angle := str(event.get("angle_type", "front")) != "front"
	if random.randf() >= (0.5 if last or angle else 0.25) or _full(): return
	var id: String = event.attacker_id
	var line := ""
	if last or angle:
		var name_key := "마지막 일격" if last else "옆·뒤에서 칠 때"
		line = _pick("공격_상황:" + name_key + str(_ally(id)), _data["공격_상황"][name_key][0 if _ally(id) else 1])
	else: line = _pick_for("공격", id)
	_offer({"kind": "attack", "moment": "", "people": [_person(id, line)]})


func _moment(moment: String, id: String, other := "") -> void:
	# `other`: the losing side's general, who speaks the losing line instead.
	if moment == "크게 밀리고 있을 때" and not other.is_empty(): id = other
	if id.is_empty() or _full(): return
	var key := "%s:%s" % [_ally(id), moment]
	if int(_moments.get(key, 0)) >= PER_MOMENT: return
	_offer({"kind": "moment", "moment": moment, "key": key, "people": [_person(id, _pick("전투중:" + key, _data["전투중"][moment][0 if _ally(id) else 1]))]})


func _full() -> bool:
	return int(_in_round.get(_lab.current_round, 0)) >= PER_ROUND


const RANK := {"win": 4, "start": 3, "retreat": 2, "moment": 1, "attack": 0}

func _offer(next: Dictionary) -> void:
	# Several at once: only the highest. A line on screen is not cut, and only a retreat or the win waits behind it.
	if not scene.is_empty() and RANK[next.kind] < RANK.retreat: return
	if waiting.is_empty() or RANK[next.kind] > RANK[waiting.kind]: waiting = next


# ---------------------------------------------------------------- lines

func _ally(id: String) -> bool:
	return _lab.display_values.get(id, {}).get("side", "") == "ally"


func _hero(id: String) -> String:
	return HeroData.resolve_hero_id(_lab.hud_hero_id(id), id)


func _is(id: String, hero: String) -> bool:
	return _hero(id) == hero


func _own_lines(table: String, id: String) -> Array:
	return _data.get(table, {}).get(_hero(id), [])


## 군주 when the unit is its nation's ruler, else the highest of 무력, 통솔, 지력, 정치 (the earlier one when equal).
func manner(id: String) -> String:
	var faction: String = hud.state.get("names", {}).get("ally_faction" if _ally(id) else "enemy_faction", "")
	if not faction.is_empty() and WorldMapFactionNames.confirmed_ruler_label(faction) == _lab.hud_display_name(id): return "군주"
	var stats: Dictionary = HeroData.base_stats(_hero(id)).get("stats", {})
	var best := "명장"
	var most := -1
	for pair in [["맹장", "martial"], ["명장", "leadership"], ["책사", "intelligence"], ["문관", "politics"]]:
		if int(stats.get(pair[1], -1)) > most:
			most = int(stats.get(pair[1], -1))
			best = pair[0]
	return best


func _pick_for(table: String, id: String) -> String:
	# A general's own lines come first; when they are used up, the lines of the general's manner.
	var own_table := "퇴각_장수전용" if table == "퇴각_전투" else table + "_장수전용"
	var own := _own_lines(own_table, id)
	if not own.is_empty() and (_used.get(own_table + _hero(id), []) as Array).size() < own.size(): return _pick(own_table + _hero(id), own)
	var kind := manner(id)
	return _pick("%s:%s:%s" % [table, kind, _ally(id)], _data[table][kind][0 if _ally(id) else 1])


func _pick(key: String, lines: Array) -> String:
	# Never the same line twice in a battle until all of its list were spoken.
	var used: Array = _used.get(key, [])
	if used.size() >= lines.size(): used = []
	var left := range(lines.size()).filter(func(i): return not used.has(i))
	var index: int = left[random.randi() % left.size()]
	_used[key] = used + [index]
	return str(lines[index])


func _person(id: String, text: String) -> Dictionary:
	return {"id": id, "ally": _ally(id), "name": _lab.hud_display_name(id), "hero": _hero(id), "text": text}


# ---------------------------------------------------------------- on screen

## The player's retreat: a general under the commander speaks ("명대로 물러납니다"), then `then` runs (at once when lines are off).
func say_retreat(lab: Node, then: Callable) -> void:
	if not enabled or lab != _lab:
		then.call()
		return
	if after.is_valid(): return
	var look := _look(lab)
	var standing: Array = look.units.keys().filter(func(unit): return look.units[unit].ally and look.units[unit].here and look.units[unit].troops > 0)
	var id: String = "" if standing.is_empty() else (standing[0] if standing.size() == 1 else standing[1])
	if id.is_empty():
		then.call()
		return
	after = then
	waiting = {}
	_show({"kind": "retreat", "moment": "명령", "people": [_person(id, _pick("퇴각_명령", _data["퇴각_명령"][0]))]})


func _show(next: Dictionary) -> void:
	scene = next
	scene.step = 0
	scene.at = Time.get_ticks_msec()
	scene.stage = "in"
	if next.kind in ["attack", "moment"]: _in_round[_lab.current_round] = int(_in_round.get(_lab.current_round, 0)) + 1
	if next.has("key"): _moments[next.key] = int(_moments.get(next.key, 0)) + 1
	for person in next.people: spoken.append({"kind": next.kind, "moment": next.moment, "id": person.id, "ally": person.ally, "text": person.text})
	catcher.visible = true
	_sound("talk_in", scene.people[0].ally, 1.0)


func skip() -> void:
	if scene.is_empty() or scene.stage == "out": return
	if scene.kind == "start" and scene.step == 0: _next_speaker()
	else: _leave()


func _next_speaker() -> void:
	scene.step = 1
	scene.stage = "hold"
	scene.at = Time.get_ticks_msec()


func _leave() -> void:
	scene.stage = "out"
	scene.at = Time.get_ticks_msec()
	_sound("talk_out", scene.people[0].ally, 0.86 if scene.kind == "retreat" else 1.0)


func _process(_delta: float) -> void:
	if scene.is_empty(): return
	var spent := (Time.get_ticks_msec() - int(scene.at)) / 1000.0
	match scene.stage:
		"in":
			if spent >= IN_SEC:
				scene.stage = "hold"
				scene.at = Time.get_ticks_msec()
		"hold":
			if spent >= HOLD[scene.kind]:
				if scene.kind == "start" and scene.step == 0: _next_speaker()
				else: _leave()
		"out":
			if spent >= OUT_SEC:
				scene = {}
				catcher.visible = false
				var then := after
				after = Callable()
				if then.is_valid(): then.call()
	if is_inside_tree(): canvas.queue_redraw()


func _sound(file: String, from_left: bool, pitch: float) -> void:
	# The recording moves left to right; the other side gets it with the channels swapped.
	var stream: AudioStreamWAV = load(SOUND + file + ".wav")
	if stream == null: return
	if not from_left:
		if not _data.has("_swapped"): _data["_swapped"] = {}
		if not _data._swapped.has(file):
			var copy: AudioStreamWAV = stream.duplicate()
			if copy.stereo and copy.format == AudioStreamWAV.FORMAT_16_BITS:
				var bytes := copy.data
				for i in range(0, bytes.size() - 3, 4):
					var frame := bytes.decode_u32(i)
					bytes.encode_u32(i, ((frame & 0xFFFF) << 16) | (frame >> 16))
				copy.data = bytes
			_data._swapped[file] = copy
		stream = _data._swapped[file]
	player.stream = stream
	player.pitch_scale = pitch
	player.play()


func _slide(person: Dictionary) -> float:
	# Sheet units from the resting place. In: fast, then soft. Out: through to the far side; a retreat goes back.
	var spent := (Time.get_ticks_msec() - int(scene.at)) / 1000.0
	var from := -1.0 if person.ally else 1.0
	if scene.stage == "in": return from * 1150.0 * pow(1.0 - clampf(spent / IN_SEC, 0, 1), 3.0)
	if scene.stage == "out":
		var way := from if scene.kind == "retreat" or scene.kind == "start" else -from
		return way * 1500.0 * pow(clampf(spent / OUT_SEC, 0, 1), 2.4)
	return 0.0


func _draw_scene() -> void:
	if scene.is_empty() or hud.state.is_empty(): return
	var k: float = hud.k
	var wide: float = hud._sheet_size().x
	var spent := (Time.get_ticks_msec() - int(scene.at)) / 1000.0
	var fade := 1.0
	if scene.stage == "in": fade = clampf(spent / IN_SEC, 0, 1)
	if scene.stage == "out": fade = 1.0 - clampf(spent / OUT_SEC, 0, 1)
	var both: bool = scene.people.size() > 1
	_band(wide, fade, both)
	for i in scene.people.size():
		var person: Dictionary = scene.people[i]
		var shift := _slide(person)
		var rest: float
		if both: rest = 150.0 if person.ally else wide - 150.0 - FACE
		else: rest = 270.0 if person.ally else wide - 270.0 - FACE
		var tone := Color.WHITE if not both or i == int(scene.step) else Color(0.42, 0.42, 0.45)
		var ghosts := 3 if absf(shift) > 12.0 else 0
		for ghost in range(ghosts, -1, -1):
			var trail := shift * (1.0 + ghost * 0.10) + (signf(shift) * ghost * 16.0)
			_face(person, rest + trail, Color(tone, (1.0 if ghost == 0 else 0.20) * fade))
	var speaker: Dictionary = scene.people[int(scene.step)]
	var shift := _slide(speaker) * 0.55
	var label: String = speaker.name + (" · 부대 퇴각" if scene.kind == "retreat" else "")
	var tint: Color = (hud.ALLY if speaker.ally else hud.ENEMY).lightened(0.3)
	if both:
		var middle := wide * 0.5 + shift
		_line_block(speaker.text, Vector2(middle, 0), 1, 500.0, label, Color(tint, fade), fade)
	elif speaker.ally: _line_block(speaker.text, Vector2(270.0 + FACE + 10.0 + shift, 0), 0, 760.0, label, Color(tint, fade), fade)
	else: _line_block(speaker.text, Vector2(wide - 270.0 - FACE - 10.0 + shift, 0), 2, 760.0, label, Color(tint, fade), fade)


func _band(wide: float, fade: float, both: bool) -> void:
	# No frame: the colour runs out at both ends.
	var k: float = hud.k
	var ink := Color(0.02, 0.07, 0.11)
	var ours := Color("1f56a8")
	var theirs := Color("9a2f26")
	var stops := []
	if both: stops = [[0.0, Color(ours, 0.0)], [0.10, Color(ours, 0.62)], [0.36, Color(ink, 0.90)], [0.64, Color(ink, 0.90)], [0.90, Color(theirs, 0.62)], [1.0, Color(theirs, 0.0)]]
	elif scene.people[0].ally: stops = [[0.0, Color(ours, 0.0)], [0.14, Color(ours, 0.66)], [0.42, Color(ink, 0.90)], [0.70, Color(ink, 0.80)], [0.96, Color(ink, 0.0)]]
	else: stops = [[0.04, Color(ink, 0.0)], [0.30, Color(ink, 0.80)], [0.58, Color(ink, 0.90)], [0.86, Color(theirs, 0.66)], [1.0, Color(theirs, 0.0)]]
	for i in stops.size() - 1:
		var a: Color = stops[i][1]
		var b: Color = stops[i + 1][1]
		var x0: float = stops[i][0] * wide * k
		var x1: float = stops[i + 1][0] * wide * k
		var y0 := BAND_TOP * k
		var y1 := (BAND_TOP + BAND_HIGH) * k
		var soft := 26.0 * k
		for part in [[y0 - soft, y0, 0.0, 1.0], [y0, y1, 1.0, 1.0], [y1, y1 + soft, 1.0, 0.0]]:
			canvas.draw_polygon(PackedVector2Array([Vector2(x0, part[0]), Vector2(x1, part[0]), Vector2(x1, part[1]), Vector2(x0, part[1])]),
				PackedColorArray([Color(a, a.a * part[2] * fade), Color(b, b.a * part[2] * fade), Color(b, b.a * part[3] * fade), Color(a, a.a * part[3] * fade)]))


func _face(person: Dictionary, x: float, tone: Color) -> void:
	# The see-through portrait standing on the band's lower edge, its bottom and its cut sides faded.
	var k: float = hud.k
	var texture: Texture2D = hud._large_portrait(person.hero)
	var bottom := BAND_TOP + BAND_HIGH + 14.0
	if texture == null:
		texture = _lab.hud_portrait(person.id)
		if texture == null: return
		hud._disc(canvas, Vector2(x + FACE * 0.5, bottom - 190), 170, texture, tone, true)
		hud._ring(canvas, Vector2(x + FACE * 0.5, bottom - 190), 171, Color(hud.GOLD, tone.a), 3)
		return
	var ratio := texture.get_height() / float(texture.get_width())
	var shown := minf(1.0, 1.0 / ratio) # the upper square of a tall picture
	var xs := [0.0, 0.12, 0.88, 1.0]
	var ys := [0.0, 0.06, 0.82, 1.0]
	for i in 3:
		for j in 3:
			var points := PackedVector2Array()
			var uvs := PackedVector2Array()
			var colors := PackedColorArray()
			for corner in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]:
				var at := Vector2(xs[corner.x], ys[corner.y])
				points.append(Vector2(x + at.x * FACE, bottom - FACE + at.y * FACE) * k)
				uvs.append(Vector2(at.x, at.y * shown))
				colors.append(Color(tone, 0.0 if corner.x in [0, 3] or corner.y in [0, 3] else tone.a))
			canvas.draw_polygon(points, colors, uvs, texture)


func _line_block(text: String, at: Vector2, align: int, width: float, label: String, tint: Color, fade: float) -> void:
	var size := 34.0 if align == 1 else 38.0
	var rows := wrapped(text, width, size)
	var y := BAND_TOP + BAND_HIGH * 0.5 - rows.size() * 27.0 + 8.0
	hud._text(canvas, Vector2(at.x, y - 12.0), label, hud.SERIF, 24, tint, align)
	for row in rows:
		y += 52.0
		hud._text(canvas, Vector2(at.x, y - 8.0), row, hud.SERIF, size, Color(1, 1, 1, fade), align)


## Rows that fit `width`; a new sentence starts a new row when the text is long.
func wrapped(text: String, width: float, size: float) -> Array:
	var rows := []
	var row := ""
	for word in text.split(" "):
		var longer: String = word if row.is_empty() else row + " " + word
		var broken: bool = not row.is_empty() and (hud.SERIF.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(size)).x > width or (text.length() > 14 and row.right(1) in [".", "!", "?"]))
		if broken:
			rows.append(row)
			row = word
		else: row = longer
	rows.append(row)
	return rows
