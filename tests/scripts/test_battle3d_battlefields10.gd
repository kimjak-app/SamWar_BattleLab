extends SceneTree
# The other land battlefields (nine for the cities, the landing beach for an attack from the sea): each opens as a real battle, its files are all there, its start cells are free and
# joined to each other, units stand on the drawn ground, and the attacked city's own castle stands on it.
const Profile := preload("res://scripts/battle3d/battle3d_board_profile.gd")
const Marker := preload("res://scripts/battle3d/battle3d_castle_marker.gd")
const Router := preload("res://scripts/battle3d/battle3d_battlefield_router.gd")
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("_run")

func _check(ok: bool, tag: String) -> void:
	checks += 1
	if not ok:
		failures.append(tag)
		printerr("[LAND10] FAIL ", tag)

func _files(id: String) -> void:
	_check(Profile.has_board(id) and Profile.files_present(id), id + " files are present")
	var folder: String = Profile.profile(id).folder
	var look: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder + "/look.json"))
	_check(look.ground.size() == 8, id + " has 8 grounds")
	for pair in look.ground:
		for path in pair: _check(ResourceLoader.exists(path), path)
	var cards: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder + "/cards/cards_meta.json"))
	for card in cards.paths: _check(ResourceLoader.exists(cards.paths[card]) and cards.meta.has(card), "%s card %s" % [id, card])
	if look.water is Dictionary and look.water.has("iced"): _check(ResourceLoader.exists(look.water.iced), "ice picture")
	var levels := {"bf06_swamp": -0.36, "bf10_snow": -0.40, "bf16_beach": 0.0}
	_check((look.water is Dictionary) == levels.has(id), id + " has water only where it was drawn")
	if levels.has(id): _check(is_equal_approx(float(Profile.profile(id).water_level_y), levels[id]), id + " water level")

func _open(id: String) -> void:
	Profile.override = id
	var shell: Node = load(Router.SHELL_SCENE).instantiate()
	root.add_child(shell)
	await process_frame
	shell.start_scenario("default")
	for frame in 900:
		await process_frame
		if shell.lab != null and shell.lab.ready_for_input: break
	var lab: Node = shell.lab
	_check(lab != null and lab.ready_for_input, id + " battle is ready")
	var board = lab.board
	var closed := {}
	var count := {}
	for y in 20:
		for x in 20:
			var type: String = board.terrain(Vector2i(x, y))
			count[type] = int(count.get(type, 0)) + 1
			if type in Profile.blocked_types(): closed[Vector2i(x, y)] = true
	_check(int(count.get("castle_wall", 0)) == 14 and count.get("castle_gate") == 1 and count.get("castle_keep") == 1, id + " has one 4x4 castle")
	_check(lab.blocked_cells().size() == closed.size(), id + " closes what its terrain says")
	_check((id in ["bf07_paddy", "bf16_beach"]) == count.has("house"), id + " houses")
	var starts: Dictionary = board.terrain_data.start_cells
	var used := {}
	for side in ["ally", "enemy"]:
		_check(starts[side].size() == 10, "%s %s has 8 + 2 start cells" % [id, side])
		for value in starts[side]:
			var cell := Vector2i(int(value[0]), int(value[1]))
			_check(not used.has(cell) and not closed.has(cell), "%s start cell free %s" % [id, cell])
			used[cell] = true
	var gate: Array = board.terrain_data.castle.gate
	used[Vector2i(int(gate[0]), int(gate[1]) + 1)] = true
	var reached := {}
	var queue: Array[Vector2i] = [Vector2i(int(starts.ally[0][0]), int(starts.ally[0][1]))]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		if reached.has(cell) or not board.valid(cell) or closed.has(cell): continue
		reached[cell] = true
		for step in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]: queue.append(cell + step)
	for cell in used: _check(reached.has(cell), "%s reachable %s" % [id, cell])
	for unit in lab.queries.alive_units:
		_check(not closed.has(unit.grid_cell) and used.has(unit.grid_cell), "%s %s stands on a start cell" % [id, unit.unit_id])
		var at: Vector3 = lab.views[unit.unit_id].position
		_check(absf(at.y - board.height(at.x, at.z)) < 0.01, "%s %s stands on the surface" % [id, unit.unit_id])
	await physics_frame
	await physics_frame
	var wrong := []
	var direction: Vector3 = -lab.camera.global_transform.basis.z
	for y in 20:
		for x in 20:
			var cell := Vector2i(x, y)
			if not closed.has(cell) and lab.projection.world_to_grid_from_ray(board.world(cell) - direction * 60.0, direction) != cell: wrong.append(cell)
	print("[LAND10] ", id, " open cells=", reached.size(), " clicks landing elsewhere=", wrong)
	_check(wrong.size() <= 8, "%s clicks pick their own cell" % id)
	var drawn := String(board.terrain_data.castle.model).get_file().substr(7, 2)
	_check(lab.castle_marker.nation == drawn, "%s castle is %s" % [id, drawn])
	for nation in ["cn", "kr", "jp"]:
		Profile.battle_castle = nation
		var other: Node3D = Marker.build(board)
		var model: Node = other.get_node("CastleModel")
		_check(other.nation == nation and model.scene_file_path == "res://assets/battle3d/castles/castle_%s_4x4.glb" % nation, "%s takes a %s castle" % [id, nation])
		other.free()
	# only the landing beach has ships; they are the attacker's
	var landed: Array = lab.find_children("LandingShip_*", "Node3D", true, false)
	_check(landed.size() == (4 if id == "bf16_beach" else 0), "%s ships %d" % [id, landed.size()])
	Profile.override = ""
	shell.queue_free()
	await process_frame
	await process_frame
	_check(Profile.battle_castle == "", id + " lets the castle go")

## All 65 cities open their own battlefield on a manual attack (the approved table, 2026-12-26), each with its nation's castle.
func _every_city() -> void:
	var cities: Array = JSON.parse_string(FileAccess.get_file_as_string(Router.CITIES)).cities
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Router.TABLE)).cities
	_check(cities.size() == 65 and table.size() == 65, "65 cities, 65 battlefields")
	var count := {}
	Router.allow_headless = true
	for city in cities:
		var context := {"type": "attack", "source": "player_attack", "mode": "manual", "target_city_id": city.id}
		var board := Router.profile_for(context)
		_check(board != "" and board == str(table.get(city.id, "")), "%s opens its battlefield" % city.id)
		_check(Router.scene_for(context, "") == Router.SHELL_SCENE, "%s uses the 3D battle" % city.id)
		_check(Router.castle_for(context) in ["cn", "kr", "jp"], "%s has a castle" % city.id)
		count[board] = int(count.get(board, 0)) + 1
	Router.allow_headless = false
	_check(count == {"bf01_field": 8, "bf02_hills": 11, "bf03_forest": 7, "bf04_gorge": 5, "bf05_river": 11, "bf06_swamp": 4, "bf07_paddy": 6, "bf08_steppe": 5, "bf09_loess": 3, "bf10_snow": 5}, "cities per battlefield %s" % [count])

## Any city attacked over a sea route is fought on the landing beach; the same city attacked by road keeps its own (김작 2026-12-26).
func _from_the_sea() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Router.CITIES))
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Router.TABLE)).cities
	Router.allow_headless = true
	for pairs in [[data.sea_routes, true], [data.roads, false]]:
		for pair in pairs[0]:
			for turn in [[pair[0], pair[1]], [pair[1], pair[0]]]:
				var context := {"type": "attack", "source": "player_attack", "mode": "manual", "source_city_id": turn[0], "attacker_city_id": turn[0], "target_city_id": turn[1]}
				var want: String = "bf16_beach" if pairs[1] else str(table[turn[1]])
				_check(Router.profile_for(context) == want, "%s to %s opens %s" % [turn[0], turn[1], want])
	Router.allow_headless = false
	for city in {"hizen": "jp", "naju": "kr", "yangzhou": "cn", "": ""}: _check(Router.ships_for({"source_city_id": city}) == {"hizen": "jp", "naju": "kr", "yangzhou": "cn", "": ""}[city], "ships of " + city)
	var field := preload("res://scripts/battle3d/battle3d_battlefield_field.gd")
	for nation in field.FLEETS:
		for ship in field.FLEETS[nation][0]: _check(ResourceLoader.exists(field.SHIPS + ship + ".glb"), "ship file " + ship)

func _run() -> void:
	for id in Profile.LAND: _files(id)
	var styles := {"hanseong": "kr", "luoyang": "cn", "kyoto": "jp", "no_such_city": ""}
	for city in styles: _check(Router.castle_for({"target_city_id": city}) == styles[city], "castle of " + city)
	_every_city()
	_from_the_sea()
	for id in Profile.LAND: await _open(id)
	_check(Profile.current_id() == Profile.DEFAULT, "the usual board is back")
	print("[LAND10] checks=", checks, " failures=", failures)
	quit(0 if failures.is_empty() else 1)
