extends Node3D

## Queue 49 (stage 1): where the castle stands on a board whose terrain data has a "castle" entry (pc20). No castle
## picture yet (Drive 123: being drawn), so a grey box covers the 3x3 cells and a yellow plate marks the gate's side.
## Presentation only: which cells block movement is decided from the terrain types, not from this node.
## Occlusion rule (order 49 section 8, 채비서 129): the box is opaque; while the selected unit, a shown reachable cell or
## a moving unit's path touches one of the cells the castle can hide (just north of it), it fades to occlusion_alpha.
## A later castle picture takes this node's place: anchor_m (the middle of the 3x3's south edge) and size_m are kept
## as metadata for the billboard path of queue 44b.

const BOX_COLOR := Color(0.55, 0.55, 0.57)
const GATE_COLOR := Color(1.0, 0.82, 0.1)
const CELL_M := 3.0

var occlusion_cells: Array[Vector2i] = []
const OCCLUSION_ALPHA := 0.35 # the one alpha of "this hides what the player must see": the castle, and (queue 50b) the trees and props
var occlusion_alpha := OCCLUSION_ALPHA
var faded := false
var box: MeshInstance3D
var gate_plate: MeshInstance3D
var _materials: Array[StandardMaterial3D] = []


## The marker for a board (its heightfield), or null when the board's terrain data names no castle.
static func build(board) -> Node3D:
	var castle: Variant = (board.terrain_data as Dictionary).get("castle")
	if not castle is Dictionary:
		return null
	var script := "battle3d_battlefield_castle.gd" if (castle as Dictionary).has("model") else "battle3d_castle_marker.gd"
	var marker: Node3D = load("res://scripts/battle3d/" + script).new()
	marker.name = "CastleMarker"
	marker.call("_setup", castle, board)
	return marker


func _setup(castle: Dictionary, board) -> void:
	var columns: Array = castle.columns
	var rows: Array = castle.rows
	var size_x := float(int(columns[1]) - int(columns[0]) + 1) * CELL_M
	var size_z := float(int(rows[1]) - int(rows[0]) + 1) * CELL_M
	var centre := Vector2(float(int(columns[0])) * CELL_M + size_x * 0.5, float(int(rows[0])) * CELL_M + size_z * 0.5)
	var height := float(castle.get("marker_height_m", 3.0))
	var ground := float(board.height(centre.x, centre.y))
	box = _box("Box", Vector3(size_x, height, size_z), BOX_COLOR)
	box.position = Vector3(centre.x, ground + height * 0.5, centre.y)
	var gate: Array = castle.gate
	gate_plate = _box("GatePlate", Vector3(0.3, height * 0.7, CELL_M * 0.7), GATE_COLOR)
	var gate_z := (float(int(gate[1])) + 0.5) * CELL_M
	var east := str(castle.get("gate_side", "east")) == "east"
	gate_plate.position = Vector3(centre.x + (size_x * 0.5 + 0.2) * (1.0 if east else -1.0), ground + height * 0.35, gate_z)
	for cell in castle.get("occlusion_cells", []):
		occlusion_cells.append(Vector2i(int(cell[0]), int(cell[1])))
	occlusion_alpha = float(castle.get("occlusion_alpha", OCCLUSION_ALPHA))
	set_meta("anchor_m", castle.get("anchor_m", []))
	set_meta("size_m", float(castle.get("size_m", size_x)))
	set_meta("gate_cell", Vector2i(int(gate[0]), int(gate[1])))


func _box(node_name: String, size: Vector3, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA   # always: the alpha changes with the occlusion rule
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_materials.append(material)
	add_child(instance)
	return instance


## The alpha the marker is drawn with now (1.0 opaque, occlusion_alpha when faded).
func alpha() -> float:
	return occlusion_alpha if faded else 1.0


## Fades when any of `cells` (the selected unit's cell, shown reachable cells, a moving path) is a hidden cell.
func update_for(cells: Array) -> void:
	var touch := false
	for cell in cells:
		if occlusion_cells.has(cell):
			touch = true
			break
	if touch == faded:
		return
	faded = touch
	for material in _materials:
		material.albedo_color.a = alpha()
