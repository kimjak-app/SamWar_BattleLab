extends CanvasLayer
## The page that comes when a land is united, when the whole world is, and when a country falls: the map in the colours of this
## very game, closing in on the land. A film can be laid under it later: assets/video/endings/<korea|china|japan|world>.ogv is
## played first when it is there (any key or click ends it); without a film the page simply opens.
signal closed

const Kit := preload("res://scripts/ui/page_kit.gd")
const NationMap := preload("res://scripts/ui/nation_map.gd")
const Goal := preload("res://scripts/worldmap/scenario/scenario_goal.gd")
const FILM := "res://assets/video/endings/%s.ogv"
const DESIGN := Vector2(1920, 1080)
const VIEWS := {"korea": [Vector2(.655, .44), .42], "china": [Vector2(.47, .52), .66], "japan": [Vector2(.80, .47), .46], "world": [Vector2(.585, .50), 1.06]}
const WORDS := {
	"korea": "백두에서 탐라까지, 갈라졌던 깃발이 하나로 모였다.\n성문은 열렸고 장터에는 사람이 돌아왔다.\n이제 바다 건너와 서쪽 대륙이 우리를 바라본다.",
	"china": "황하와 장강 사이에서 이어지던 싸움이 멎었다.\n수많은 영웅이 다투던 중원에 주인은 하나뿐이다.\n남은 땅의 군주들이 밤마다 이쪽 하늘을 살핀다.",
	"japan": "섬과 섬을 가르던 봉화가 꺼지고 바닷길이 열렸다.\n칼을 겨누던 다이묘들이 한 깃발 아래 무릎을 꿇었다.\n이제 배들은 서쪽 바다를 향해 돛을 올린다.",
	"world": "한반도와 중원과 왜, 세 땅이 처음으로 한 이름을 부른다.\n누구도 해내지 못한 일을 우리가 해냈다.\n오늘부터의 역사는 그대가 쓴 이름으로 시작된다.",
	"fall": "마지막 성의 깃발이 내려갔다.\n남은 장수들은 말없이 흩어졌고, 이름만이 바람에 남았다.\n그러나 이 땅의 이야기는 다시 시작할 수 있다.",
}

var page: Control
var map: NationMap
var film: VideoStreamPlayer
var buttons: Array[Button] = []
var _time := 0.0
var _view: Array
var _main: Node


func _ready() -> void:
	layer = 110
	process_mode = PROCESS_MODE_ALWAYS


## row: {realm, turn, seen} of the player's state.
func open_realm(main: Node, row: Dictionary) -> void:
	_build(main, str(row.realm), "%s 통일" % Goal.realms()[row.realm].name, int(row.turn), [["계속하기", func():
		row.seen = true
		_close()]])


func open_end(main: Node) -> void:
	var won: bool = str((main._player_state.get("game_outcome", {}) as Dictionary).get("status", "")) == "victory"
	for row in main._player_state.get(Goal.UNIFIED_KEY, []): row.seen = true
	var turn := maxi(1, int((main._player_state.get("game_outcome", {}) as Dictionary).get("resolved_turn", main._player_state.get("turn_number", 1))))
	var home := ["처음 화면으로", func(): main._on_t05_outcome_new_game_pressed()]
	if won:
		_build(main, "world", "천하통일", turn, [["저장", func():
			main._on_t05_outcome_save_pressed()
			buttons[0].get_child(0).text = "저장했습니다"
			buttons[0].disabled = true], home])
	else:
		_build(main, "fall", "세력 멸망", turn, [home])


func _build(main: Node, key: String, title: String, turn: int, choices: Array) -> void:
	_main = main
	var kit := Kit.new()
	page = kit
	page.name = "Page"
	page.size = DESIGN
	page.texture_filter = Control.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(page)
	var stop := ColorRect.new()
	stop.color = NationMap.SEA
	stop.position = Vector2(-2000, -2000)
	stop.size = Vector2(5920, 5080)
	stop.mouse_filter = Control.MOUSE_FILTER_STOP
	page.add_child(stop)
	map = NationMap.new()
	page.add_child(map)
	var owners := {}
	var ours: Array[String] = []
	var player := str(main._get_current_player_faction_id())
	var troops := 0
	for city in main.CITY_HUD_DATA:
		owners[city] = main._get_city_owner_id_for_battle_context(city)
		if owners[city] == player:
			ours.append(city)
			troops += maxi(0, int(main._get_city_troops_for_battle_context(city)))
	var generals: int = main._hero_runtime_states.values().filter(func(hero): return hero is Dictionary and str(hero.get("faction_id", "")) == player).size()
	map.show_owners(owners)
	map.choose(player)
	_view = VIEWS.get(key, VIEWS.world)
	var ink := Color(.018, .050, .066)
	kit.shade(page, Vector2(-1000, -600), Vector2(2150, 2280), Vector2(0, .5), Vector2(1, .5), [0.0, .72, 1.0], [Color(ink, .97), Color(ink, .84), Color(ink, 0)])
	kit.shade(page, Vector2(-1000, 700), Vector2(4000, 900), Vector2(.5, 0), Vector2(.5, 1), [0.0, .4, 1.0], [Color(ink, 0), Color(ink, .75), ink])
	var fall := key == "fall"
	kit.picture(page, load(Kit.CREST % player), Vector2(120, 196), Vector2(116, 116))
	kit.text(page, "%s · 제 %d턴" % [main._format_faction_label(player), turn], Vector2(262, 200), Vector2(700, 40), 27, Kit.GOLD, Kit.SERIF)
	kit.text(page, title, Vector2(258, 232), Vector2(900, 100), 70, Color("#c9d0d2") if fall else Kit.PALE, Kit.BLACK)
	var story := kit.text(page, WORDS[key], Vector2(124, 372), Vector2(900, 200), 27, Kit.IVORY, Kit.SERIF)
	story.add_theme_constant_override("line_spacing", 14)
	if not fall:
		var i := 0
		for fact in [["성", "%d곳" % ours.size()], ["장수", "%d명" % generals], ["병력", Kit.comma(troops)]]:
			kit.text(page, fact[0], Vector2(124 + i * 190, 590), Vector2(170, 28), 19, Kit.MUTED, Kit.TEXT)
			kit.text(page, fact[1], Vector2(124 + i * 190, 616), Vector2(180, 50), 34)
			i += 1
		i = 0
		for realm in Goal.realms():
			var cities: Array = Goal.realms()[realm].cities
			var held := cities.filter(func(city): return owners.get(str(city), "") == player).size()
			var done: bool = held == cities.size()
			var x := 124.0 + i * 236.0
			kit.text(page, Goal.realms()[realm].name, Vector2(x, 712), Vector2(130, 36), 24, Kit.PALE if done else Kit.IVORY, Kit.SERIF)
			kit.text(page, "통일" if done else "%d / %d" % [held, cities.size()], Vector2(x + 90, 716), Vector2(120, 32), 20, Kit.PALE if done else Kit.MUTED, Kit.BODY, HORIZONTAL_ALIGNMENT_RIGHT)
			for full in [true, false]:
				var bar := ColorRect.new()
				bar.color = Color(.4, .39, .32, .6) if full else Color("#e0bb67")
				bar.position = Vector2(x, 754)
				bar.size = Vector2(210.0 * (1.0 if full else float(held) / cities.size()), 5)
				bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
				page.add_child(bar)
			i += 1
	for i in choices.size():
		var button := kit.button(page, Vector2(124 + i * 296, 856), Vector2(276, 78), choices[i][1], kit.box(Color("#1a333c"), Kit.GOLD, 39, 2), kit.box(Color("#294d57"), Kit.PALE, 39, 2))
		button.name = "Choice%d" % i
		kit.text(button, choices[i][0], Vector2(0, 18), Vector2(276, 44), 27, Kit.IVORY, Kit.SERIF, HORIZONTAL_ALIGNMENT_CENTER)
		buttons.append(button)
	_process(0.0)
	page.modulate.a = 0.0
	var path := FILM % key
	if ResourceLoader.exists(path) and DisplayServer.get_name() != "headless":
		film = VideoStreamPlayer.new()
		film.name = "Film"
		film.stream = load(path)
		film.expand = true
		film.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(film)
		film.finished.connect(_open_page)
		film.play()
	else:
		_open_page()


func _open_page() -> void:
	if film != null:
		film.queue_free()
		film = null
	_time = 0.0
	create_tween().tween_property(page, "modulate:a", 1.0, .8)


## Nothing under the page hears a key; Enter and the space bar press its first button.
func _input(event: InputEvent) -> void:
	if not (event is InputEventKey or (film != null and event is InputEventMouseButton)): return
	get_viewport().set_input_as_handled()
	if not event.pressed or event.is_echo(): return
	if film != null: _open_page()
	elif event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] and _time > .8 and buttons.size() == 1: buttons[0].pressed.emit()


func _process(delta: float) -> void:
	if page == null: return
	_time += delta
	var screen := get_viewport().get_visible_rect().size
	var fit := minf(screen.x / DESIGN.x, screen.y / DESIGN.y)
	page.scale = Vector2.ONE * fit
	page.position = (screen - DESIGN * fit) * .5
	var way := 1.0 - pow(1.0 - clampf(_time / 6.0, 0.0, 1.0), 3.0) # closes in, then goes on very slowly
	map.look_at_place(_view[0], _view[1] * (lerpf(1.35, 1.0, way) - minf(_time, 60.0) * .0006), Vector2(1360, 540))


func _close() -> void:
	closed.emit()
	name = "Closing"
	var fade := create_tween()
	fade.tween_property(page, "modulate:a", 0.0, .35)
	fade.tween_callback(func():
		queue_free()
		Goal.show_next(_main))
