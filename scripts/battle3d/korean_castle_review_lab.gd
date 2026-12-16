extends "res://scripts/battle3d/battle3d_engine_play.gd"

const CastleModel = preload("res://assets/battle3d/korean_castle_review_v02.glb")
const GATE_CELL := Vector2i(4,14)
const GATE_WORLD := Vector2(13.5,43.5)
var _castle_visual: Node3D
var _left: Node3D
var _right: Node3D
var door_progress := 0.0
var door_should_open := false

func _ready() -> void:
	# Parent sets up the same input, soldiers, tactical engine, camera controls and HUD as PC20.
	await super._ready()
	queries.grid.side_restricted_cells[GATE_CELL] = "ally"
	if castle_marker != null:
		castle_marker.hide()
	_castle_visual = CastleModel.instantiate()
	add_child(_castle_visual)
	_castle_visual.position = Vector3(13.5, board.height(13.5,34.5)+.012,34.5)
	_add_gate_leaves()
	zoom = 33.0
	focus = Vector3(13.5,0,37.5)
	yaw = .32
	_update_camera()
	status.text = "한반도 성 검수 · 파란 부대를 선택해 성문 안쪽으로 이동하거나 [공격] 후 붉은 부대를 선택하세요."
	DisplayServer.window_set_title("EASTWAR | 한반도 성 전투 검수")

func _spawn_gate_box(parent: Node3D, p: Vector3, dimensions: Vector3, mat: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = mat
	piece.position = p
	parent.add_child(piece)

func _add_gate_leaves() -> void:
	var woods: Array[StandardMaterial3D] = []
	for color in ["4a3022","513628","583a2a","493125"]:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(color)
		mat.roughness = .95
		woods.append(mat)
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color("292520")
	iron.roughness = .78
	_left = Node3D.new()
	_right = Node3D.new()
	for s: int in [-1,1]:
		var hinge: Node3D = _left if s == -1 else _right
		_castle_visual.add_child(hinge)
		hinge.position = Vector3(s*.775,.022,8.42)
		for i in range(6):
			var lx := (i+.5)*.127
			var arc := .80-.127*i
			var height := .817 + sqrt(maxf(0.0,.80*.80-arc*arc))
			_spawn_gate_box(hinge,Vector3(-s*lx,height/2,0),Vector3(.124,height,.105),woods[(i+(s+1))%4])
		for h in [.34,.72]:
			_spawn_gate_box(hinge,Vector3(-s*.38,h,.064),Vector3(.743,.074,.030),iron)
		_spawn_gate_box(hinge,Vector3(-s*.66,.63,.093),Vector3(.071,.074,.043),iron)

func _process(delta: float) -> void:
	super._process(delta)
	if _left == null:
		return
	door_should_open = false
	for unit in queries.alive_units:
		if unit.side != "ally" or not views.has(unit.unit_id) or not views[unit.unit_id].visible:
			continue
		var unit_root: Node3D = views[unit.unit_id]
		var along := absf(unit_root.position.z-GATE_WORLD.y)
		var across := absf(unit_root.position.x-GATE_WORLD.x)
		var motion: Dictionary = playback.get(unit.unit_id,{})
		if not motion.is_empty():
			var idx: int = motion.index
			var path: Array = motion.path
			var approaching: bool = path[idx] == GATE_CELL or path[idx-1] == GATE_CELL
			if approaching and along <= 3.05 and across < .42:
				door_should_open = true
		elif unit.grid_cell == GATE_CELL:
			# A formation stopped in the threshold keeps the doors open until it clears.
			door_should_open = true
	door_progress = move_toward(door_progress,1.0 if door_should_open else 0.0,delta*5.0)
	_left.rotation.y = deg_to_rad(100.0)*door_progress
	_right.rotation.y = -_left.rotation.y
	# Only the foreground gate and its two neighboring wall segments fade; keep the rest solid.
	var obstructing: bool = castle_marker != null and castle_marker.faded
	for name in ["Gate_Hongyemun_3m","Wall_Front_02","Wall_Front_04"]:
		var part := _castle_visual.get_node_or_null(name) as MeshInstance3D
		if part != null:
			part.transparency = .6 if obstructing else 0.0
