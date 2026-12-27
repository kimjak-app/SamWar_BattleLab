extends SubViewport
signal initialized
const BoardProfile = preload("res://scripts/battle3d/battle3d_board_profile.gd")
const NavalSetup = preload("res://scripts/battle/services/battle_setup_naval_service.gd")
const BattlefieldRouter = preload("res://scripts/battle3d/battle3d_battlefield_router.gd")
var battle: Node

func _ready() -> void:
	size = Vector2i(1280,720)
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	battle = create_battle()
	_apply_board_grid()
	add_child(battle)
	_apply_fleets()
	_apply_board_start_cells()
	_skip_intro.call_deferred()

func create_battle() -> Node:
	# Test hosts may attach a transparent observer before the scene enters the tree.
	return load("res://scenes/battle/Battle_Main.tscn").instantiate()

## Queue 49: on a board other than the default one, the engine's battle grid gets the profile's play area before the
## engine starts (the engine reads its grid node once, in its _ready). The default board changes nothing.
func _apply_board_grid() -> void:
	if BoardProfile.is_default() or battle == null: return
	var grid := battle.get_node_or_null("BattleGridController")
	if grid == null: return
	grid.set("grid_width", BoardProfile.play_cells().x)
	grid.set("grid_height", BoardProfile.play_cells().y)

## Queue 49: the engine takes its start cells from the 2D scene's marker pixels, laid out for 18x10. A board that
## lists start cells places the units on them (ally and enemy lists, in the engine's slot order), the way the test
## harnesses place units: the cell, then the engine's own marker sync.
func _apply_board_start_cells() -> void:
	if BoardProfile.is_default() or battle == null: return
	var terrain: Variant = JSON.parse_string(FileAccess.get_file_as_string(BoardProfile.terrain_path()))
	if not terrain is Dictionary or not (terrain as Dictionary).get("start_cells") is Dictionary: return
	var next := {"ally": 0, "enemy": 0}
	for unit in battle.call("_get_all_unit_states_in_slot_order"):
		if unit == null or not next.has(unit.side): continue
		var place: String = unit.side if not BoardProfile.battle_defending else ("enemy" if unit.side == "ally" else "ally")
		var cells: Array = terrain.start_cells.get(place, [])
		var index: int = next[unit.side]
		next[unit.side] = index + 1
		if index >= cells.size(): continue
		unit.set_grid_cell(Vector2i(int(cells[index][0]), int(cells[index][1])))
		if BoardProfile.battle_defending or not BoardProfile.battle_fleets.is_empty(): unit.facing = _towards(terrain.start_cells, place)
		battle.call("_sync_resumed_unit_markers_to_grid", unit)

## A worldmap battle at sea: the commanders and soldiers are the worldmap's, each on a ship of his port's country.
func _apply_fleets() -> void:
	if BoardProfile.battle_fleets.is_empty() or battle == null: return
	var next := {"ally": 0, "enemy": 0}
	for unit in battle.call("_get_all_unit_states_in_slot_order"):
		if unit == null or not next.has(unit.side): continue
		var hero := String(battle.call("_get_hero_id_for_unit_state", unit))
		NavalSetup._apply_unit_type(unit, BattlefieldRouter.ship_type(str(BoardProfile.battle_fleets[unit.side]), hero, next[unit.side]))
		next[unit.side] += 1
	battle.set_meta(NavalSetup.META_BATTLE_TYPE, "naval")

## The way from one side's start cells to the other's.
static func _towards(start_cells: Dictionary, place: String) -> String:
	var other := "enemy" if place == "ally" else "ally"
	var way := Vector2.ZERO
	for cell in start_cells[other]: way += Vector2(cell[0], cell[1]) / start_cells[other].size()
	for cell in start_cells[place]: way -= Vector2(cell[0], cell[1]) / start_cells[place].size()
	if absf(way.x) > absf(way.y): return "right" if way.x > 0 else "left"
	return "down" if way.y > 0 else "up"

func _skip_intro() -> void:
	await get_tree().process_frame
	if is_instance_valid(battle): battle.call("_skip_battle_intro_camera_zoom")
	while is_instance_valid(battle) and battle.get("current_phase") != "ally_turn":
		await get_tree().process_frame
	initialized.emit()

func _exit_tree() -> void:
	# Approved for this independent Lab only; not a WorldMap audio policy.
	var audio = get_tree().root.get_node_or_null("GameAudio")
	if audio == null: return
	for voice in audio.get_children():
		if voice.name == &"ResultMusic":
			audio.fade_result_music() # the result tune goes out softly, on the next scene
		elif voice is AudioStreamPlayer:
			voice.stop()
			voice.stream = null
