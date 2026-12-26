extends "res://scripts/battle3d/battle3d_castle_marker.gd"
## The castle model of a battlefield, in the grey marker's place (same fade rule and API). Which cells it hides is asked
## of the camera, so it holds at any yaw: a cell is hidden when the line from it to the camera crosses the castle.
const HEIGHT_M := 3.6
const BoardProfile = preload("res://scripts/battle3d/battle3d_board_profile.gd")
const MODEL := "res://assets/battle3d/castles/castle_%s_4x4.glb"
const TILE := {"kr": 3.06, "cn": 2.465, "jp": 3.57}   # how much the roof tiles are brightened
var nation := "kr"
var bounds := AABB()


func _setup(castle: Dictionary, _board) -> void:
	var columns: Array = castle.columns
	var rows: Array = castle.rows
	var origin: Array = castle.model_origin_m
	var size := Vector3((int(columns[1]) - int(columns[0]) + 1) * CELL_M, HEIGHT_M, (int(rows[1]) - int(rows[0]) + 1) * CELL_M)
	bounds = AABB(Vector3(int(columns[0]) * CELL_M, float(origin[1]), int(rows[0]) * CELL_M), size)
	var path := MODEL % BoardProfile.battle_castle
	if BoardProfile.battle_castle == "" or not ResourceLoader.exists(path): path = str(castle.model)
	for key in TILE:
		if path == MODEL % key: nation = key
	var model: Node3D = load(path).instantiate()
	model.name = "CastleModel"
	model.position = Vector3(float(origin[0]), float(origin[1]) + 0.05, float(origin[2]))
	add_child(model)
	var done := {}
	for node in model.find_children("*", "MeshInstance3D", true, false):
		for index in node.mesh.get_surface_count():
			var source: Material = node.mesh.surface_get_material(index)
			if not source is BaseMaterial3D: continue
			if not done.has(source): done[source] = _tuned(source)
			node.set_surface_override_material(index, done[source])
	occlusion_alpha = float(castle.get("occlusion_alpha", OCCLUSION_ALPHA))
	set_meta("size_m", float(castle.get("size_m", size.x)))
	set_meta("gate_cell", Vector2i(int(castle.gate[0]), int(castle.gate[1])))


func _tuned(source: BaseMaterial3D) -> BaseMaterial3D:
	var material: BaseMaterial3D = source.duplicate()
	var label := String(source.resource_name)
	material.metallic = 0.0
	if label.contains("Giwa"):
		material.albedo_color *= Color(1.04, 0.93, 0.90) * float(TILE[nation])
		material.roughness = 0.45
		material.metallic_specular = 0.6
	elif label.contains("courtyard") or label.contains("path") or label.contains("earth"):
		material.albedo_color *= Color(1.12, 1.02, 0.86)
		material.roughness = 0.9
		material.metallic_specular = 0.2
	else:
		var gain := 1.7 if label.begins_with("KR05") or label.begins_with("EW_Carp") else 1.18
		material.albedo_color *= Color(gain * 1.02, gain * 0.98, gain * 0.92)
		material.roughness = 0.86
		material.metallic_specular = 0.2
		material.normal_scale = 1.6
	material.albedo_color.a = 1.0
	_materials.append(material as StandardMaterial3D)
	return material


func hides(cell: Vector2i) -> bool:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera == null: return false
	var from := Vector3((cell.x + 0.5) * CELL_M, bounds.position.y + 0.6, (cell.y + 0.5) * CELL_M)
	if bounds.has_point(from): return false
	return bounds.intersects_ray(from, camera.global_transform.basis.z) != null


func update_for(cells: Array) -> void:
	var touch := false
	for cell in cells:
		if hides(cell):
			touch = true
			break
	if touch == faded: return
	faded = touch
	for material in _materials:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if faded else BaseMaterial3D.TRANSPARENCY_DISABLED
		material.albedo_color.a = alpha()
