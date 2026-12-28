extends Node
# M5-b: scenario start screen, result overlay and new battle around the M3-M5
# 3D lab. A scenario is only an engine start setup (`samwar_battle_setup`, read
# once by the engine in `_ready`); the shell sets it right before it creates a
# new lab and never writes engine state. The result overlay shows engine values
# only (the lab's `battle_ended` result, its round from the engine events and
# the allied units the engine still has alive). A new battle frees the whole lab
# (engine host included) and creates a fresh one; nothing is carried over.
const LAB_SCENE := "res://scenes/battle3d/Battle3D_EnginePlayLab.tscn"
const TOP_HUD_SCENE := "res://scenes/battle3d/Battle3D_TopHud.tscn"
const Adapter = preload("res://scripts/battle3d/battle3d_unit_adapter.gd")
const BoardProfile = preload("res://scripts/battle3d/battle3d_board_profile.gd")
const BattlefieldRouter = preload("res://scripts/battle3d/battle3d_battlefield_router.gd")
const BattlefieldHud = preload("res://scripts/battle3d/battle3d_battlefield_hud.gd")
const BATTLEFIELD_LAB := "res://scripts/battle3d/battle3d_battlefield_lab.gd"
const BattleTalk = preload("res://scripts/battle3d/battle3d_battle_talk.gd")
var battle_talk: CanvasLayer # 658 step 2: the generals' lines, on the same battles only
var battlefield_hud: CanvasLayer # 658: the confirmed battle screen, only on a drawn battlefield (else hidden, the old HUD below)
const SETUP_KEY := "samwar_battle_setup"
# M7-1: a worldmap battle context waiting in this meta starts the lab at once (no start panel). The engine reads and
# removes it in its _ready (the shell never reads or removes it) and applies it before the lab draws the units.
const CONTEXT_KEY := "samwar_worldmap_battle_context"
const RESULT_KEY := "samwar_worldmap_battle_result" # M7-2: set by the engine on its return
const WIN_PRACTICE_RATIO := 0.25
const ENEMY_IDS := ["guan_yu", "zhang_fei", "xiahou_dun", "enemy_reinforce_01_demo", "enemy_reinforce_02_test_unit"]
const SCENARIO_ORDER := ["default", "win_practice"]
const SCENARIO_LABELS := {"default":"기본 배치", "win_practice":"승리 연습 (적 병력 1/4)"}
## The naval trial (Battle3D_NavalTrial.tscn, F6): the start panel lists the sea and river battlefields of this table.
@export var naval_trial := false
const NAVAL_TRIAL := "res://data/battle3d/naval_trial.json"
const NAVAL_SLOTS := {"ally": ["yi_sunsin", "jeong_dojeon", "gwon_yul", "ally_reinforce_01_demo", "ally_reinforce_02_test_unit"], "enemy": ENEMY_IDS}
var lab: Node = null
var scenario := ""
var layer: CanvasLayer
var start_panel: VBoxContainer
var scenario_buttons := {}
var result_panel: VBoxContainer
var result_label: Label
var restart_button: Button
var choose_button: Button
var worldmap_button: Button # M7-2: back to the worldmap with the result (context mode only)
var result_text := ""
var lab_count := 0
var retreat_pressed_frame := -1 # M7-4: the frame of the last retreat press (one frame off after it)
var worldmap_context_mode := false # M7-1: the lab was started from a worldmap battle context (M7-2 takes it over)
# HUD spike: the 2D top HUD as an overlay (layer 5, under the shell's layer 10).
# It shows the lab's momentum_display and current_round only (no engine call).
# The lab's own round/momentum text labels sat in the same screen area; the
# shell moves them (position and size only) to two lines right under the HUD
# frame, each as wide as its text and centred on the HUD. They stay visible.
# The lab's left info panel grows with the selected unit's status list; when it
# reaches under the labels they shift right of it (same gap).
const LAB_LABEL_GAP := 6.0 # below the HUD frame
var top_hud # Battle3D_TopHud.tscn (CanvasLayer with battle3d_top_hud.gd)
# HUD block 1: the 2D top command buttons (option, speed, auto, end turn,
# retreat) in the 2D row (layer 6). They call the lab's own functions only. The
# lab's auto and speed buttons are moved off-screen (kept for the lab tests);
# the lab's option box opens under the option button, closed by default.
# The lab's debug "부대 상태" text (roster_label) is moved off-screen the same way:
# its text keeps updating for the lab tests; the 2D rosters take its place.
const TopCommands = preload("res://scripts/battle3d/battle3d_top_commands.gd")
const LAB_OFFSCREEN_X := 4000.0
const OPTION_BOX_GAP := 6.0 # below the command row
# HUD block 6a: the option box opens clear of the HUD (rosters, current-actor panel, log, top HUD, top commands): under
# the option button, moved left past what it would cover; it is drawn above every HUD layer in any case.
const OPTION_LAYER := 20 # the HUD uses 5-10
var top_commands: CanvasLayer
var commands_lab: Node = null # the lab whose controls were last moved
# HUD block 2: the 2D battle log panel (layer 5). Its lines come from one place,
# `log_lines()`: the lab's read of the engine's 2D log (shown at once, not held
# back for the 3D replay). Shown and hidden with the top HUD, like the 2D.
const LOG_HUD_SCENE := "res://scenes/battle3d/Battle3D_LogHud.tscn"
var log_hud # Battle3D_LogHud.tscn (CanvasLayer with battle3d_log_hud.gd)
# HUD block 3: the 2D enemy roster (layer 5). The cards are built in one place,
# `enemy_cards()`, from the lab's values (views, display_values, enemy_actor_id)
# and the lab's four approved reads (hud_display_name, hud_portrait,
# hud_troop_icon, hud_status_summary). Shown and hidden with the top HUD.
const ENEMY_ROSTER_SCENE := "res://scenes/battle3d/Battle3D_EnemyRosterHud.tscn"
var enemy_roster # Battle3D_EnemyRosterHud.tscn (CanvasLayer with battle3d_enemy_roster_hud.gd)
# HUD block 4-1: the 2D ally roster and current-actor panel (layer 5). The ally
# cards are built in one place, `ally_cards()` (like `enemy_cards()`, plus the
# ready icon from the lab's _can_use_unique_skill read and the gold frame on
# the lab's hud_ally_actor_id), and the actor values in one place,
# `current_actor()`: the engine's active unit, the lab's reads (N1-N3, N5, N6,
# the unique skill) and the hero data reader (registry stats, profile, skill,
# current-actor portrait). Shown and hidden with the top HUD.
const ALLY_ROSTER_SCENE := "res://scenes/battle3d/Battle3D_AllyRosterHud.tscn"
const CURRENT_ACTOR_SCENE := "res://scenes/battle3d/Battle3D_CurrentActorHud.tscn"
const HeroData = preload("res://scripts/battle3d/battle3d_hero_data_reader.gd")
var ally_roster # Battle3D_AllyRosterHud.tscn (CanvasLayer with battle3d_ally_roster_hud.gd)
var actor_hud # Battle3D_CurrentActorHud.tscn (CanvasLayer with battle3d_current_actor_hud.gd)
# HUD block 4-2: the 2D floating command panel and facing arrows (layer 7). Its
# state is built in one place, `command_state()`: the lab's open rule, the
# lab's own (hidden) buttons' disabled/tooltip, the unique skill name and its N7
# cost, and screen points from the lab camera (the unit model, the move-range
# cells, the four neighbour cells). Its buttons call only the lab's request_*
# and confirm_facing. The lab's five buttons and facing row move off-screen and
# its info box is hidden (kept, still updated) in `_place_lab_commands`.
const COMMAND_PANEL_SCENE := "res://scenes/battle3d/Battle3D_CommandPanel.tscn"
const PANEL_ANCHOR_HEIGHT := 1.6 # metres above the unit model's root: the panel follows the model, not the cell
const FACING_ARROW_SCALE := 0.96 # 2D FACING_ARROW_BUTTON_SIZE_SCALE
const FACING_OFFSETS := {"up":Vector2i(0, -1), "down":Vector2i(0, 1), "left":Vector2i(-1, 0), "right":Vector2i(1, 0)} # 2D grid directions
const FACING_TEXT := {"up":"↑", "down":"↓", "left":"←", "right":"→"}
var command_panel # Battle3D_CommandPanel.tscn (CanvasLayer with battle3d_command_panel.gd)

# HUD block 5: the 2D hero cut-in, battle toasts, still skill toast and ending
# video (layers 8-9). The lab records each presented skill_cast and holds its
# skill events while a cut-in plays (lab.hud_cutin_enabled); the shell plays the
# registry's video for the caster (the cut-in reader; the hero id from the
# lab's unique-skill read, the 2D owner match with N6) and releases the hold
# once the cut-in schedule ended and the cast's next event has arrived. Rounds
# and arrivals come from the lab's own event reads; the ending video plays
# before the result panel.
const CUTIN_TOAST_SCENE := "res://scenes/battle3d/Battle3D_CutinToastHud.tscn"
const CutinReader = preload("res://scripts/battle3d/battle3d_cutin_reader.gd")
const CUTIN_EVENT_WAIT_SEC := 8.0 # after the cut-in schedule, the longest wait for the cast's next event (then released anyway)
var cutin_hud # Battle3D_CutinToastHud.tscn (Node with battle3d_cutin_toast_hud.gd)
var cast_cursor := 0
var toasted_round := 0
var arrival_cursor := 0
var toasted_arrival_rounds := {}
var pulsed_side := "" # block 6a: the turn side the roster banner last pulsed for
var ending_started := false
var cutin_log: Array = [] # per cast: {caster, skill_id, route ("video"/"face"/"still"), owner}
# HUD block 4-3: the camera centres the acting ally in the screen area the HUD leaves free, once per ally turn
# (round + unit), with a short ease. Not during auto, a cut-in, the enemy turn or its replay; the player's own camera
# input (WASD/arrows, Q/E, Home, wheel, middle drag) stops it for that turn. Enemy turns are not followed.
const CameraCenter = preload("res://scripts/battle3d/battle3d_camera_center.gd")
const CAMERA_CENTER_SEC := 0.35
const CAMERA_KEYS := [KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_Q, KEY_E, KEY_HOME]
var centred_turn := "" # the ally turn ("round:unit") the camera was last centred for
var manual_camera_turn := "" # the ally turn in which the player moved the camera
var camera_tween: Tween
var manual_round := -1 # the round in which the player took the camera on auto or in the enemy turn
var camera_target := Vector3.INF # the focus the last centring went to (for tests)

func _ready() -> void:
	layer = CanvasLayer.new()
	layer.layer = 10 # above the lab's own UI layers
	add_child(layer)
	top_hud = load(TOP_HUD_SCENE).instantiate()
	top_hud.visible = false
	top_hud.refresh = _refresh_top_hud
	add_child(top_hud)
	top_commands = TopCommands.new()
	top_commands.layer = 6
	top_commands.visible = false
	top_commands.on_option = toggle_option_box
	top_commands.on_speed = func(): lab.cycle_speed()
	top_commands.on_auto = func(): lab.request_auto()
	top_commands.on_end_turn = func(): lab.request_wait()
	top_commands.on_retreat = retreat # M7-4
	add_child(top_commands)
	log_hud = load(LOG_HUD_SCENE).instantiate()
	log_hud.visible = false
	add_child(log_hud)
	enemy_roster = load(ENEMY_ROSTER_SCENE).instantiate()
	enemy_roster.visible = false
	add_child(enemy_roster)
	ally_roster = load(ALLY_ROSTER_SCENE).instantiate()
	ally_roster.visible = false
	add_child(ally_roster)
	actor_hud = load(CURRENT_ACTOR_SCENE).instantiate()
	actor_hud.visible = false
	add_child(actor_hud)
	command_panel = load(COMMAND_PANEL_SCENE).instantiate()
	command_panel.on_attack = func(): lab.request_attack()
	command_panel.on_skill = func(): lab.request_skill()
	command_panel.on_strategy = func(): lab.request_strategy()
	command_panel.on_defend = func(): lab.request_defend()
	command_panel.on_wait = func(): lab.request_wait()
	command_panel.on_facing = func(direction: String): lab.confirm_facing(direction)
	add_child(command_panel)
	cutin_hud = load(CUTIN_TOAST_SCENE).instantiate()
	cutin_hud.on_ending_done = _on_ending_done
	add_child(cutin_hud)
	battlefield_hud = BattlefieldHud.new()
	battlefield_hud.on_command = _on_battlefield_command
	battlefield_hud.on_top = _on_battlefield_top
	battlefield_hud.fallback_place = command_panel.choose_position
	add_child(battlefield_hud)
	battle_talk = BattleTalk.new()
	battle_talk.hud = battlefield_hud
	add_child(battle_talk)
	start_panel = VBoxContainer.new()
	start_panel.position = Vector2(500,260)
	layer.add_child(start_panel)
	var title := Label.new()
	title.text = "EASTWAR 3D 전투 · 시나리오 선택"
	title.add_theme_font_size_override("font_size",32)
	start_panel.add_child(title)
	var choices := {}
	for id in SCENARIO_ORDER: choices[id] = SCENARIO_LABELS[id]
	if naval_trial:
		title.text = "EASTWAR 해전 연습"
		choices = {}
		for battle in _naval_table().battles: choices[battle.board] = battle.title
	for id in choices:
		var button := Button.new()
		button.text = choices[id]
		button.custom_minimum_size = Vector2(320,48)
		button.pressed.connect(start_scenario.bind(id))
		start_panel.add_child(button)
		scenario_buttons[id] = button
	result_panel = VBoxContainer.new()
	result_panel.position = Vector2(470,470)
	result_panel.visible = false
	layer.add_child(result_panel)
	result_label = Label.new()
	result_label.add_theme_font_size_override("font_size",28)
	result_label.add_theme_color_override("font_outline_color",Color.BLACK)
	result_label.add_theme_constant_override("outline_size",8)
	result_panel.add_child(result_label)
	var row := HBoxContainer.new()
	result_panel.add_child(row)
	restart_button = Button.new()
	restart_button.text = "다시 시작"
	restart_button.custom_minimum_size = Vector2(160,44)
	restart_button.pressed.connect(restart)
	row.add_child(restart_button)
	choose_button = Button.new()
	choose_button.text = "시나리오 선택"
	choose_button.custom_minimum_size = Vector2(160,44)
	choose_button.pressed.connect(choose_scenario)
	row.add_child(choose_button)
	worldmap_button = Button.new()
	worldmap_button.text = "월드맵으로"
	worldmap_button.custom_minimum_size = Vector2(160,44)
	worldmap_button.pressed.connect(return_to_worldmap)
	row.add_child(worldmap_button)
	if Engine.has_meta(CONTEXT_KEY): start_worldmap_context()

func create_lab() -> Node:
	# Test shells may swap the lab's engine host for an observing one before it enters the tree.
	var node: Node = load(LAB_SCENE).instantiate()
	if on_battlefield(): node.set_script(load(BATTLEFIELD_LAB)) # 658: the same lab with the confirmed press order
	return node

static func on_battlefield() -> bool:
	return not BoardProfile.folder().is_empty()

func _on_battlefield_command(id: String) -> void:
	match id:
		"attack": lab.request_attack()
		"skill": lab.request_skill()
		"strategy": lab.request_strategy()
		"defend": lab.request_defend()
		"wait": lab.request_wait()

func _on_battlefield_top(id: String) -> void:
	match id:
		"speed": lab.cycle_speed()
		"auto": lab.request_auto()
		"retreat":
			if retreat_available(): battle_talk.say_retreat(lab, retreat)
		"settings": toggle_option_box()

func _battlefield_hud_on() -> bool:
	return battlefield_hud != null and lab != null and is_instance_valid(lab) and lab.has_method("attack_forecast")

func _refresh_battlefield_hud(live: bool) -> void:
	# 658: the new screen in place of the old panels; the facing arrows, cut-ins, toasts and camera centring stay.
	for old in [top_hud, log_hud, enemy_roster, ally_roster, actor_hud, top_commands]: old.visible = false
	battlefield_hud.visible = live
	command_panel.visible = live
	lab.unit_markers.visible = false
	if lab.turn_label != null: _place_lab_top_labels()
	if commands_lab != lab and lab.ready_for_input: _place_lab_commands()
	if live:
		var commands := command_state()
		if not battle_talk.scene.is_empty(): commands.open = false # nothing shows through a general's line
		battlefield_hud.refresh(lab, commands, {"speed":int(lab.SPEED_STEPS[lab.speed_index]), "auto_on":bool(lab.engine.get("is_full_auto_battle_enabled")), "auto_off":lab.auto_button.disabled,
			"end_off":lab.wait_button.disabled, "end_tip":"차례 넘기기" if not lab.wait_button.disabled else lab.wait_button.tooltip_text, "retreat_on":retreat_available()})
		commands.open = false # the round menu replaces the old panel; the arrows are the old ones
		command_panel.show_state(commands)
	if lab.ready_for_input and not _curtain_down(): battle_talk.watch(lab, lab.speed_index > 0 or bool(lab.engine.get("is_full_auto_battle_enabled")))
	_refresh_cutin_toasts()
	_refresh_camera_center()
	_follow_action()

static func scenario_setup(id: String) -> Dictionary:
	# The engine start setup of a scenario ({} = the untouched default battle).
	if id != "win_practice": return {}
	var overrides := {}
	for unit_id in ENEMY_IDS: overrides[unit_id] = {"troops_ratio":WIN_PRACTICE_RATIO}
	return {"unit_overrides":overrides}

static func _naval_table() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(NAVAL_TRIAL))

## The engine start setup of one trial battle: every slot is a ship from the first round, turned as the board says.
static func naval_setup(board_id: String) -> Dictionary:
	var table := _naval_table()
	var terrain: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(str(BoardProfile.profile(board_id).terrain_path)))
	var overrides := {}
	for battle in table.battles:
		if battle.board != board_id: continue
		for side in NAVAL_SLOTS:
			var fleet: Array = table.fleets[battle[side]]
			for index in NAVAL_SLOTS[side].size():
				var ship: Dictionary = fleet[index]
				overrides[NAVAL_SLOTS[side][index]] = {"unit_type": ship.unit_type, "hero_id": ship.hero_id, "troops": int(ship.troops), "facing": terrain.facing[side]}
	return {"battle_type": "naval", "unit_overrides": overrides, "arrival_round_overrides": {"ally_reinforce_01": 0, "ally_reinforce_02": 0, "enemy_reinforce_01": 0, "enemy_reinforce_02": 0}}

func start_scenario(id: String) -> void:
	if naval_trial and BoardProfile.NAVAL.has(id):
		_close_lab()
		scenario = id
		worldmap_context_mode = false
		BoardProfile.battle_board = id
		Engine.set_meta(SETUP_KEY, naval_setup(id)) # read and removed by the engine in its _ready
		_open_lab()
		return
	if not SCENARIO_LABELS.has(id): return
	_close_lab()
	scenario = id
	worldmap_context_mode = false
	var setup := scenario_setup(id)
	if not setup.is_empty(): Engine.set_meta(SETUP_KEY, setup) # read and removed by the engine in its _ready
	_open_lab()

func start_worldmap_context() -> void:
	# M7-1: never a scenario setup here (the engine reads a setup after the context and could override its troops).
	# The new battle / scenario buttons are hidden: the context meta is consumed, so it cannot be restarted.
	_close_lab() # also drops a stale setup meta
	scenario = ""
	worldmap_context_mode = true
	var context: Variant = Engine.get_meta(CONTEXT_KEY, {}) # looked at only; the engine still reads and removes it
	BoardProfile.battle_board = BattlefieldRouter.profile_for(context) if context is Dictionary else ""
	BoardProfile.battle_castle = BattlefieldRouter.castle_for(context) if BoardProfile.battle_board != "" else ""
	BoardProfile.battle_ships = BattlefieldRouter.ships_for(context) if BoardProfile.battle_board != "" else ""
	BoardProfile.battle_defending = BattlefieldRouter.defending(context) if BoardProfile.battle_board != "" else false
	BoardProfile.battle_fleets = BattlefieldRouter.fleets_for(context) if BoardProfile.is_naval() else {}
	_open_lab()
	if worldmap_context_applied():
		if context is Dictionary and str(context.get("sea_note", "")) != "": lab.engine.call("_append_battle_log", context.sea_note)
		return
	push_warning("[BATTLE3D_CONTEXT] worldmap battle context not applied; back to the start panel")
	worldmap_context_mode = false
	_close_lab()
	_show_result_buttons()
	start_panel.visible = true

func worldmap_context_applied() -> bool:
	# Engine reads only: the context it kept, and both sides of its context roster filled from context heroes (an empty or
	# broken context leaves the engine on its own test battle, which the shell cannot tell apart otherwise).
	var context = lab.engine.get("worldmap_battle_context")
	var summary = lab.engine.get("worldmap_context_roster_summary")
	if not context is Dictionary or context.is_empty() or not summary is Dictionary: return false
	for side in ["ally", "enemy"]:
		var roster: Dictionary = summary.get(side, {})
		if (roster.get("requested_hero_ids", []) as Array).is_empty() or int(roster.get("resolved_count", 0)) <= 0: return false
	return true

func _show_result_buttons() -> void:
	restart_button.visible = not worldmap_context_mode
	choose_button.visible = not worldmap_context_mode
	worldmap_button.visible = worldmap_context_mode
	worldmap_button.disabled = false

func _open_lab() -> void:
	_show_result_buttons()
	lab = create_lab()
	lab.hud_cutin_enabled = true
	lab.edge_scrolled.connect(_on_edge_scrolled) # block 4-4
	add_child(lab)
	lab_count += 1
	start_panel.visible = false
	result_panel.visible = false
	result_text = ""

func restart() -> void:
	if worldmap_context_mode: return # the context was consumed by the engine
	start_scenario(scenario)

func retreat_available() -> bool:
	# M7-4: context mode, the engine's attack-context rule with no result yet, and not in the frame of a press.
	return worldmap_context_mode and lab != null and is_instance_valid(lab) and lab.hud_retreat_available() 		and Engine.get_process_frames() != retreat_pressed_frame

func retreat() -> void:
	# M7-4: one press, one engine retreat. The engine returns to the worldmap in the same call, or only logs (then the
	# button comes back on the next frame's refresh).
	if not retreat_available(): return
	retreat_pressed_frame = Engine.get_process_frames()
	top_commands.show_retreat_state(false)
	_behind_curtain(_retreat_now)

func _retreat_now() -> void:
	if lab == null or not is_instance_valid(lab) or not lab.hud_retreat_available(): return # the battle ended behind the curtain
	var at_sea := not BoardProfile.battle_fleets.is_empty() # cleared when the engine leaves this scene
	var orders: Dictionary = (lab.engine.get("worldmap_battle_context") as Dictionary).duplicate()
	var ashore := int((lab.engine.get("worldmap_battle_context") as Dictionary).get("sea_ashore", 0))
	var port := bool((lab.engine.get("worldmap_battle_context") as Dictionary).get("sea_port", false))
	lab.request_retreat()
	if at_sea: _mark_sea_result(ashore, port)
	_mark_defence_result(orders)

## The food left in the granary and the neighbours' helpers of a defence (defence_muster_service.gd).
func _mark_defence_result(orders: Dictionary) -> void:
	if Engine.has_meta(RESULT_KEY) and Engine.get_meta(RESULT_KEY) is Dictionary: preload("res://scripts/worldmap/military/defence_muster_service.gd").mark_result(Engine.get_meta(RESULT_KEY), orders)

func _mark_sea_result(ashore: int, port: bool) -> void:
	# A battle at sea takes no city: to the worldmap the fleet comes home, whoever won ("sea_won" tells).
	if not Engine.has_meta(RESULT_KEY): return
	var result: Variant = Engine.get_meta(RESULT_KEY)
	if not result is Dictionary: return
	result["sea_battle"] = true
	result["sea_port"] = port
	result["defender_healthy_survivors"] = int(result.get("defender_healthy_survivors", 0)) + ashore # the garrison that did not sail
	result["sea_won"] = str(result.get("winner", "")) == "attacker"
	if not result.sea_won: return # a lost battle is settled as any lost attack
	result["result"] = "retreat"
	result["winner"] = ""
	result["winner_side"] = ""

func _curtain_down() -> bool:
	# The first words wait until the loading screen has lifted.
	var curtain := get_node_or_null("/root/LoadingScreen")
	return curtain != null and curtain.active

func _behind_curtain(go: Callable) -> void:
	# The loading screen between the battle and the worldmap; without it, and in a headless run, go is called at once.
	var curtain := get_node_or_null("/root/LoadingScreen")
	if curtain == null: go.call()
	else: curtain.travel(["res://WorldMap.tscn"], go, "월드맵으로 돌아가는 중")

func return_to_worldmap() -> void:
	# M7-2: one press, one engine return. The engine sets the result meta and changes the scene in the same call, or only
	# logs and stays (no context / no result): then the button is usable again.
	if not worldmap_context_mode or worldmap_button.disabled or lab == null or not is_instance_valid(lab): return
	worldmap_button.disabled = true
	_behind_curtain(_return_now)

func _return_now() -> void:
	var before = Engine.get_meta(RESULT_KEY) if Engine.has_meta(RESULT_KEY) else null
	var at_sea := not BoardProfile.battle_fleets.is_empty() # cleared when the engine leaves this scene
	var orders: Dictionary = (lab.engine.get("worldmap_battle_context") as Dictionary).duplicate()
	var ashore := int((lab.engine.get("worldmap_battle_context") as Dictionary).get("sea_ashore", 0))
	var port := bool((lab.engine.get("worldmap_battle_context") as Dictionary).get("sea_port", false))
	lab.request_return_to_worldmap()
	if at_sea: _mark_sea_result(ashore, port)
	_mark_defence_result(orders)
	if not Engine.has_meta(RESULT_KEY) or Engine.get_meta(RESULT_KEY) == before: worldmap_button.disabled = false

func choose_scenario() -> void:
	_close_lab()
	result_panel.visible = false
	start_panel.visible = true

func _exit_tree() -> void:
	BoardProfile.battle_board = ""
	BoardProfile.battle_fleets = {}
	BoardProfile.battle_defending = false
	BoardProfile.battle_castle = ""
	BoardProfile.battle_ships = ""

func _close_lab() -> void:
	BoardProfile.battle_board = ""
	BoardProfile.battle_fleets = {}
	BoardProfile.battle_defending = false
	BoardProfile.battle_castle = ""
	BoardProfile.battle_ships = ""
	if cutin_hud != null: cutin_hud.reset()
	if battle_talk != null: battle_talk.reset()
	cast_cursor = 0
	toasted_round = 0
	arrival_cursor = 0
	toasted_arrival_rounds.clear()
	ending_started = false
	cutin_log.clear()
	centred_turn = ""
	manual_camera_turn = ""
	if is_instance_valid(camera_tween): camera_tween.kill()
	manual_round = -1
	if Engine.has_meta(SETUP_KEY): Engine.remove_meta(SETUP_KEY) # never left for the next battle
	if lab == null or not is_instance_valid(lab): return
	var grid = lab.queries.grid # the engine's ISO grid projection lives outside the tree
	remove_child(lab)
	lab.free() # the lab restores Engine.time_scale and releases the auto hold in _exit_tree
	lab = null
	if is_instance_valid(grid) and grid.get_parent() == null: grid.free()

func _process(_delta: float) -> void:
	if lab == null or not is_instance_valid(lab) or not lab.ready_for_input or result_panel.visible: return
	if lab.battle_result.is_empty() or lab._enemy_presentation_busy(): return
	if lab.hud_cutin_hold or not lab.hud_held_skill_events.is_empty(): return # block 5: the last cut-in and its effects first
	if battle_talk != null and _battlefield_hud_on() and battle_talk.busy(): return # 658: the winner's line first
	_begin_ending()

func _refresh_top_hud() -> void:
	# Like the 2D HUD: shown during the battle, hidden once the battle has a result.
	var live: bool = lab != null and is_instance_valid(lab) and lab.ready_for_input and lab.battle_result.is_empty() and not lab.momentum_display.is_empty()
	if _battlefield_hud_on():
		_refresh_battlefield_hud(live)
		return
	if battlefield_hud != null: battlefield_hud.visible = false
	top_hud.visible = live
	if live: top_hud.show_values(lab.momentum_display.ally, lab.momentum_display.enemy, lab.current_round)
	if live: top_hud.show_side(lab.hud_turn_side()) # block 4-6
	if live and lab.hud_turn_side() != pulsed_side: # block 6a: the 2D banner pulse on each turn change
		pulsed_side = lab.hud_turn_side()
		(ally_roster if pulsed_side == "아군 턴" else enemy_roster).fold.pulse()
	log_hud.visible = live
	if live: log_hud.show_lines(log_lines())
	enemy_roster.visible = live
	if live: enemy_roster.show_cards(enemy_cards())
	ally_roster.visible = live
	if live: ally_roster.show_cards(ally_cards())
	actor_hud.visible = live
	if live: actor_hud.show_actor(current_actor())
	if lab != null and is_instance_valid(lab) and lab.turn_label != null: _place_lab_top_labels()
	_refresh_top_commands()
	command_panel.visible = live
	if live: command_panel.show_state(command_state())
	_refresh_cutin_toasts()
	_refresh_camera_center()

func _refresh_top_commands() -> void:
	var live: bool = lab != null and is_instance_valid(lab) and lab.ready_for_input
	top_commands.visible = live
	if not live: return
	if commands_lab != lab: _place_lab_commands()
	var wait_tip: String = lab.wait_button.tooltip_text
	top_commands.show_state(lab.engine.get("is_full_auto_battle_enabled"), lab.auto_button.disabled, lab.wait_button.disabled,
		"턴 종료" if not lab.wait_button.disabled else wait_tip, int(lab.SPEED_STEPS[lab.speed_index]))
	top_commands.show_retreat_state(retreat_available()) # M7-4

func _place_lab_commands() -> void:
	# The lab builds these once and never moves them again.
	for button in [lab.auto_button, lab.speed_button]:
		button.position.x = LAB_OFFSCREEN_X
	var box: Control = lab.option_toggle.get_parent()
	box.position = Vector2(top_commands.slot_rect(0).position.x, top_commands.slot_rect(0).end.y + OPTION_BOX_GAP)
	box.visible = false
	(box.get_parent() as CanvasLayer).layer = OPTION_LAYER # block 6a: above the HUD
	lab.option_toggle.visible = false # the option button replaces it
	lab.roster_label.position.x = LAB_OFFSCREEN_X # debug unit list off-screen (kept, still updated)
	for button in [lab.attack_button, lab.wait_button, lab.defend_button, lab.strategy_button, lab.skill_button]:
		button.position.x = LAB_OFFSCREEN_X # the command panel replaces them (kept, still updated)
	lab.facing_ui.position.x = LAB_OFFSCREEN_X # the facing arrows replace it
	_lab_info_box().visible = false # hidden in place, so its rect still places the top labels
	commands_lab = lab

func toggle_option_box() -> void:
	# Presentation only: opens/closes the lab's option box (never an engine command).
	var box: Control = lab.option_toggle.get_parent()
	box.visible = not box.visible
	if box.visible and not lab.option_panel.visible: lab.toggle_option_panel()
	if box.visible: box.position = option_box_position(box.get_combined_minimum_size().max(box.size)) # block 6a (the label wraps: the laid-out size)

func option_box_position(size: Vector2) -> Vector2:
	# Block 6a: the clear place nearest to under the option button: x under the button or just left of a HUD rect, y under
	# the button row or just under a HUD rect, kept on screen; none clear: under the button (still drawn above the HUD).
	var slot: Rect2 = battlefield_hud.settings_rect() if _battlefield_hud_on() else top_commands.slot_rect(0)
	var under := Vector2(slot.position.x, slot.end.y + OPTION_BOX_GAP)
	var view := get_viewport().get_visible_rect()
	var rects := hud_rects()
	var xs := [under.x, slot.end.x - size.x]
	var ys := [under.y]
	for r in rects:
		xs.append(r.position.x - size.x - OPTION_BOX_GAP)
		ys.append(r.end.y + OPTION_BOX_GAP)
	var best := under
	var best_distance := INF
	for x in xs:
		for y in ys:
			var place := Rect2(Vector2(clampf(x, view.position.x, view.end.x - size.x), clampf(y, view.position.y, view.end.y - size.y)), size)
			if rects.any(func(r): return place.intersects(r)): continue
			if place.position.distance_to(under) < best_distance:
				best_distance = place.position.distance_to(under)
				best = place.position
	return best

func log_lines() -> Array:
	# The single source of the log panel's text.
	return lab.read_battle_log_lines()

func enemy_cards() -> Array:
	# Card order = the engine's enemy slot order; shown = the lab's own unit view is shown, or the unit retreated (block 6a).
	var cards := []
	for id in lab.hud_enemy_unit_ids():
		var value: Dictionary = lab.display_values.get(id, {})
		var retreated: bool = not value.is_empty() and int(value.current_troops) <= 0 # block 6a: the card stays, dimmed, "퇴각"
		cards.append({"unit_id":id, "visible":(lab.views.has(id) and lab.views[id].visible) or retreated, "retreated":retreated, "name":lab.hud_display_name(id),
			"troops_text":"" if value.is_empty() else "병력 %d / %d" % [value.current_troops, value.max_troops],
			"portrait":lab.hud_portrait(id), "troop_icon":lab.hud_troop_icon(id), "type_name":lab.hud_unit_type_name(str(value.get("unit_type", ""))),
			"status":lab.hud_status_summary(id), "actor":id == lab.enemy_actor_id})
	return cards

func ally_cards() -> Array:
	# Card order = the engine's ally slot order; shown = the lab's own unit view is shown, or the unit retreated (block 6a).
	var cards := []
	var actor: String = lab.hud_ally_actor_id()
	for id in lab.hud_ally_unit_ids():
		var value: Dictionary = lab.display_values.get(id, {})
		var retreated: bool = not value.is_empty() and int(value.current_troops) <= 0 # block 6a: the card stays, dimmed, "퇴각"
		cards.append({"unit_id":id, "visible":(lab.views.has(id) and lab.views[id].visible) or retreated, "retreated":retreated, "name":lab.hud_display_name(id),
			"troops_text":"" if value.is_empty() else "병력 %d / %d" % [value.current_troops, value.max_troops],
			"portrait":lab.hud_portrait(id), "troop_icon":lab.hud_troop_icon(id), "type_name":lab.hud_unit_type_name(str(value.get("unit_type", ""))),
			"status":lab.hud_status_summary(id), "ready":lab.hud_skill_ready(id), "actor":id == actor})
	return cards

func current_actor() -> Dictionary:
	# The 2D current-actor values (battle_current_actor_hud_controller.gd _sync_current_actor_info)
	# for the engine's active unit; {} = none. The registry comes first, as in the 2D.
	var id: String = lab.hud_active_unit_id()
	if id.is_empty(): return {}
	var value: Dictionary = lab.display_values.get(id, {})
	var hero_id := HeroData.resolve_hero_id(lab.hud_hero_id(id), id)
	var stats: Dictionary = HeroData.base_stats(hero_id).get("stats", {})
	var unit_type := str(HeroData.battle_profile(hero_id).get("unit_type", value.get("unit_type", "")))
	var skill: Dictionary = lab.FaceCutin.shown_skill(hero_id, HeroData.unique_skill_for_hero(hero_id), lab.hud_at_sea(id))
	if skill.is_empty(): skill = lab.hud_unique_skill(id)
	var portrait: Texture2D = HeroData.current_actor_portrait(hero_id)
	if portrait == null: portrait = lab.hud_portrait(id)
	var country := HeroData.portrait_country(hero_id)
	var troop_icon: Texture2D = null if country.is_empty() else lab.hud_troop_icon_for_key("%s_%s" % [country, unit_type])
	if troop_icon == null: troop_icon = lab.hud_troop_icon(id)
	var rows := []
	for entry in lab.hud_status_entries(id):
		var summary := str(entry.get("summary", entry.get("label", "")))
		if summary.contains("부상"): continue # hidden in the 2D panel
		if rows.size() < 5: rows.append({"summary":str(entry.get("summary", entry.get("label", "상태"))), "tooltip":str(entry.get("tooltip", entry.get("description", summary)))})
	return {"unit_id":id, "name":lab.hud_display_name(id), "type_name":lab.hud_unit_type_name(unit_type),
		"troops_text":"" if value.is_empty() else "병력 %d / %d" % [value.current_troops, value.max_troops],
		"stats":[_stat(stats, "leadership"), _stat(stats, "martial"), _stat(stats, "intelligence")],
		"skill_name":str(skill.get("display_name", skill.get("name", "고유특기"))), "skill_description":str(skill.get("description", skill.get("concept", ""))),
		"portrait":portrait, "troop_icon":troop_icon, "ready":lab.hud_skill_ready(id), "status_rows":rows}

static func _stat(stats: Dictionary, key: String) -> Variant:
	# A registry stat as the 2D int; "-" when the registry has none (the unit-field fallback, N10, is not approved).
	if stats.has(key): return int(stats[key])
	return "-" # block 4-3: no int/String ternary (the "not mutually compatible" warning)

func command_state() -> Dictionary:
	# The command panel's state in one place (see the block 4-2 comment above).
	var state := {"open":false, "facing_open":false}
	var id: String = lab.hud_active_unit_id()
	if id.is_empty() or not lab.views.has(id): return state
	var screen := get_viewport().get_visible_rect()
	if lab.hud_command_panel_open():
		var anchor: Vector2 = lab.camera.unproject_position(lab.views[id].position + Vector3(0, PANEL_ANCHOR_HEIGHT, 0))
		if screen.has_point(anchor): # a unit off screen hides the panel
			var skill: Dictionary = lab.hud_unique_skill(id)
			var skill_text := "고유특기" if skill.is_empty() else "%s · 기세 %d" % [str(skill.get("name", "고유특기")), lab.hud_skill_cost(id)]
			var buttons := []
			for pair in [["기본공격", lab.attack_button], [skill_text, lab.skill_button], ["책략", lab.strategy_button], ["방어", lab.defend_button], ["대기", lab.wait_button]]:
				buttons.append({"text":pair[0], "disabled":pair[1].disabled, "tooltip":pair[1].tooltip_text})
			var range_rects := []
			for world in lab.hud_range_cell_positions(): range_rects.append(cell_screen_rect(world))
			range_rects.append(cell_screen_rect(lab.board.world(lab.display_values.get(id, {}).get("grid_cell", Vector2i.ZERO)))) # block 4-3: never over the unit's own cell
			var avoid_rects: Array = lab.unit_markers.rects_of(id) # block 4-6b: the selected unit's marker parts
			state.merge({"open":true, "anchor":anchor, "buttons":buttons, "range_rects":range_rects, "avoid_rects":avoid_rects, "hud_rects":hud_rects(), "turn_key":"%d:%s" % [lab.current_round, id],
				"reach_rect":lab.unit_markers.reach_rect(id)}, true) # block 4-6c: hud_rects; block 4-6d: reach_rect
	if lab.facing_ui.visible:
		var cell: Vector2i = lab.display_values.get(id, {}).get("grid_cell", Vector2i(-1, -1))
		var arrows := {}
		for direction in FACING_OFFSETS:
			var target: Vector2i = cell + FACING_OFFSETS[direction]
			var valid: bool = lab.board.valid(target)
			var rect := cell_screen_rect(lab.board.world(target)) if valid else Rect2()
			arrows[direction] = {"valid":valid, "text":FACING_TEXT[direction], "center":rect.get_center(), "size":rect.size * FACING_ARROW_SCALE}
			if valid: # block 4-3: the projected diamond (x0.96 about its centre) and the screen direction unit cell -> neighbour
				var corners := cell_screen_corners(target)
				var middle := (corners[0] + corners[1] + corners[2] + corners[3]) * 0.25
				var shrunk := PackedVector2Array()
				for corner in corners: shrunk.append(middle + (corner - middle) * FACING_ARROW_SCALE)
				arrows[direction].merge({"corners":shrunk, "center":middle, "direction":(lab.camera.unproject_position(lab.board.world(target)) - lab.camera.unproject_position(lab.board.world(cell))).normalized()}, true)
		state.merge({"facing_open":true, "arrows":arrows}, true)
	return state

func cell_screen_corners(cell: Vector2i) -> PackedVector2Array:
	# The four ground corners of a cell as the lab camera sees them (in order around the cell).
	var c: float = lab.board.CELL
	var out := PackedVector2Array()
	for corner in [Vector2(cell.x, cell.y), Vector2(cell.x + 1, cell.y), Vector2(cell.x + 1, cell.y + 1), Vector2(cell.x, cell.y + 1)]:
		var x: float = corner.x * c
		var z: float = corner.y * c
		out.append(lab.camera.unproject_position(Vector3(x, lab.board.height(x, z), z)))
	return out

func cell_screen_rect(world: Vector3) -> Rect2:
	# The screen box of one grid cell around a world point: the four edge midpoints projected by the lab camera.
	var half: float = lab.board.CELL * 0.5
	var rect := Rect2(lab.camera.unproject_position(world), Vector2.ZERO)
	for offset in [Vector3(half, 0, 0), Vector3(-half, 0, 0), Vector3(0, 0, half), Vector3(0, 0, -half)]:
		rect = rect.expand(lab.camera.unproject_position(world + offset))
	return rect

func _lab_info_box() -> Control:
	var info_panel: Control = lab.info
	while not info_panel.get_parent() is CanvasLayer: info_panel = info_panel.get_parent()
	return info_panel

func _refresh_cutin_toasts() -> void:
	# Toasts from the lab's rounds and arrivals; one cut-in at a time for the lab's recorded casts.
	if lab == null or not is_instance_valid(lab) or not lab.ready_for_input: return
	if not lab.battle_result.is_empty(): cutin_hud.result_finalized = true
	if lab.current_round != toasted_round:
		toasted_round = lab.current_round
		cutin_hud.toast_round(toasted_round)
	while arrival_cursor < lab.arrival_presentations.size():
		var arrival: Dictionary = lab.arrival_presentations[arrival_cursor]
		arrival_cursor += 1
		if not toasted_arrival_rounds.has(arrival.round): # one toast per arriving round, as the 2D deploys a pair at once
			toasted_arrival_rounds[arrival.round] = true
			cutin_hud.toast_reinforcement()
	if cutin_hud.cutin_playing:
		var next_event_arrived: bool = not lab.hud_held_skill_events.is_empty()
		cutin_hud.face_cutin.battle_ready = next_event_arrived
		if cutin_hud.cutin_schedule_done() and (next_event_arrived or cutin_hud.cutin_seconds() > CUTIN_EVENT_WAIT_SEC):
			cutin_hud.end_cutin()
			lab.hud_release_cutin_hold()
		return
	if cast_cursor < lab.hud_skill_casts.size():
		var cast: Dictionary = lab.hud_skill_casts[cast_cursor]
		cast_cursor += 1
		_start_cutin(cast)

func _start_cutin(cast: Dictionary) -> void:
	# Caster and skill owner must be the same hero. 김작 (12-28): the face cut-in for everyone; a video only when its registry
	# entry says "featured" (his new ones, once they are connected). Neither: the still toast, released at once.
	var skill: Dictionary = lab.hud_unique_skill(cast.caster_id)
	var caster_hero: String = CutinReader.canonical_hero(lab.hud_hero_id(cast.caster_id))
	var skill_owner: String = CutinReader.canonical_hero(str(skill.get("hero_id", lab.hud_hero_id(cast.caster_id))))
	var entry: Dictionary = CutinReader.entry_for(skill_owner, cast.skill_id) if skill_owner == caster_hero else {}
	var route := "still"
	if bool(entry.get("featured", false)) and cutin_hud.play_cutin(entry, 1.0 / Engine.time_scale): route = "video"
	elif skill_owner == caster_hero and cutin_hud.play_face_cutin(skill_owner, cast.skill_id, lab.hud_display_name(cast.caster_id), str(skill.get("name", "고유특기")), cast.get("side", "") == "enemy", lab.hud_at_sea(cast.caster_id)): route = "face"
	cutin_log.append({"caster":cast.caster_id, "skill_id":cast.skill_id, "route":route, "owner":skill_owner, "caster_hero":caster_hero})
	if route != "still": return
	GameAudio.play_sfx("skill_strike", true)
	var image := CutinReader.fallback_image(skill_owner, cast.skill_id)
	cutin_hud.show_still_toast(load(image) if image != "" else null, str(skill.get("toast_text", "%s!" % str(skill.get("name", "고유특기")))), cast.get("side", "") == "enemy")
	lab.hud_release_cutin_hold()

func _begin_ending() -> void:
	# The 2D order: the ending video, then the result toast; here also the shell's result panel.
	if ending_started: return
	ending_started = true
	cutin_hud.result_finalized = true
	if not cutin_hud.play_ending(lab.battle_result): _on_ending_done(lab.battle_result)

func _on_ending_done(state: String) -> void:
	if lab == null or not is_instance_valid(lab) or result_panel.visible: return
	_show_result()
	if state in ["victory", "defeat"]: cutin_hud.toast_end(state == "victory")

func camera_turn_key() -> String:
	var id: String = lab.hud_ally_actor_id()
	return "" if id.is_empty() else "%d:%s" % [lab.current_round, id]

func hud_rects() -> Array:
	# The HUD's live rectangles: the rosters, the current-actor panel, the log, the top HUD frame and the top command row.
	# Block 4-6c: shared by the camera centring and the command panel's placement.
	if _battlefield_hud_on(): return battlefield_hud.rects()
	var rects := [ally_roster.roster_rect(), enemy_roster.roster_rect(), actor_hud.panel_rect(),
		log_hud.get_node("ProductionHudRoot/BattleLogHud").get_global_rect(), top_hud.frame_rect()]
	for i in range(5): rects.append(top_commands.slot_rect(i))
	return rects

func camera_free_rect() -> Rect2:
	# The screen area the HUD leaves free: the view minus the HUD's rectangles (live, so a resolution change follows).
	return CameraCenter.free_rect(get_viewport().get_visible_rect(), battlefield_hud.rects(true) if _battlefield_hud_on() else hud_rects())

func _refresh_camera_center() -> void:
	if lab == null or not is_instance_valid(lab) or not lab.ready_for_input or not lab.battle_result.is_empty(): return
	if lab.engine.get("is_full_auto_battle_enabled") or lab.hud_cutin_hold or lab._enemy_presentation_busy(): return
	var key := camera_turn_key()
	if key.is_empty() or key == centred_turn or key == manual_camera_turn: return
	centred_turn = key
	var id: String = lab.hud_ally_actor_id()
	var target := camera_free_rect().get_center()
	var board_size := Vector2(lab.board.PLAY_SIZE.x * lab.board.CELL, lab.board.PLAY_SIZE.y * lab.board.CELL) # block 7: the play area's focus limits
	camera_target = CameraCenter.focus_for(lab.camera, lab.focus, lab.views[id].position, target, board_size)
	if is_instance_valid(camera_tween): camera_tween.kill()
	camera_tween = create_tween()
	camera_tween.tween_property(lab, "focus", camera_target, CAMERA_CENTER_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func _follow_action() -> void:
	# On the large battlefields the fight walks out of the view on auto and in the enemy turn. When a move or an attack
	# leaves the area the HUD keeps free, the camera goes there; the player's own camera input stops this for the round.
	if lab == null or not is_instance_valid(lab) or not lab.ready_for_input or lab.hud_cutin_hold or manual_round == lab.current_round: return
	if is_instance_valid(camera_tween) and camera_tween.is_running(): return
	var points: Array = lab.action_points()
	if points.is_empty(): return
	var free := camera_free_rect()
	var safe := free.grow_individual(-free.size.x * 0.08, -free.size.y * 0.16, -free.size.x * 0.08, -free.size.y * 0.08) # the plates stand above the units
	if points.all(func(point): return safe.has_point(lab.camera.unproject_position(point))): return
	var middle := Vector3.ZERO
	for point in points: middle += point / points.size()
	var goal := CameraCenter.focus_for(lab.camera, lab.focus, middle, free.get_center(), Vector2(lab.board.PLAY_SIZE.x * lab.board.CELL, lab.board.PLAY_SIZE.y * lab.board.CELL))
	if goal.distance_to(lab.focus) < 0.5: return # already as near as the board's edge allows
	if is_instance_valid(camera_tween): camera_tween.kill()
	camera_tween = create_tween()
	camera_tween.tween_property(lab, "focus", goal, CAMERA_CENTER_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func _input(event: InputEvent) -> void:
	# The player's own camera input stops the centring for the current ally turn (the lab still handles the event).
	if lab == null or not is_instance_valid(lab) or not lab.ready_for_input: return
	var manual: bool = (event is InputEventKey and event.pressed and event.keycode in CAMERA_KEYS) \
		or (event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_MIDDLE])
	if not manual: return
	manual_camera_turn = camera_turn_key()
	if manual_camera_turn.is_empty() or lab.engine.get("is_full_auto_battle_enabled"): manual_round = lab.current_round
	if is_instance_valid(camera_tween): camera_tween.kill()

func _on_edge_scrolled() -> void:
	# Block 4-4: the edge scroll is the player's own camera input too (stops this turn's centring, like WASD).
	manual_camera_turn = camera_turn_key()
	if manual_camera_turn.is_empty() or lab.engine.get("is_full_auto_battle_enabled"): manual_round = lab.current_round
	if is_instance_valid(camera_tween): camera_tween.kill()

func _place_lab_top_labels() -> void:
	# Runs after the lab's _process (HUD process_priority), so this frame's text is set.
	var frame: Rect2 = top_hud.frame_rect()
	var info_panel: Control = lab.info
	while not info_panel.get_parent() is CanvasLayer: info_panel = info_panel.get_parent()
	var left_limit: float = info_panel.get_global_rect().end.x + LAB_LABEL_GAP
	var y := frame.end.y + LAB_LABEL_GAP
	for label in [lab.turn_label, lab.momentum_label]:
		label.custom_minimum_size.x = 0.0 # the lab gave both a fixed 520 width
		var text_size: Vector2 = label.get_minimum_size()
		label.size = text_size
		label.position = Vector2(maxf(frame.get_center().x - text_size.x * 0.5, left_limit), y)
		y += text_size.y + 2.0

func _show_result() -> void:
	# Engine values only: the result from the battle_ended event, the round from the engine events, alive allied units.
	var allies := 0
	for unit in lab.queries.alive_units:
		var value: Dictionary = Adapter.to_view(unit)
		if value.side == "ally" and value.current_troops > 0 and lab.engine.call("_is_unit_state_available_for_battle_slot", unit): allies += 1
	result_text = "%s · 라운드 %d · 생존 아군 %d부대" % [lab.RESULT_TEXT.get(lab.battle_result, lab.battle_result), lab.current_round, allies]
	result_label.text = result_text
	result_panel.visible = true
