extends RefCounted
## Queue 50: the move marks of the 3D battle, built from the board's own heights.
##   cell_outline  a reachable cell: a thin border and a faint fill in the cell's shape, following the ground
##   path_line     the engine's route to the hovered cell: a ribbon through the cell centres, following the ground
##   destination   the mark on the route's last cell
## The meshes hold local vertices around their node's position (the cell centre on the ground), so a mark's position is
## still its cell's world point. Colours: the lab's move-range teal (no new picture file).

const RANGE_COLOR := Color("397c8c")
const FILL_ALPHA := 0.16
const BORDER_ALPHA := 0.92
const INSET := 0.09          # m from the cell's edge to the border's outer side
const BORDER_WIDTH := 0.11   # m
const CELL_STEPS := 6        # ground samples along a cell's side
const LIFT := 0.12           # m above the ground (the old disc's height)
const PATH_WIDTH := 0.24
const PATH_LIFT := 0.22
const PATH_STEP := 0.5       # m between ground samples along the route
const DESTINATION_RADIUS := 0.62
const TOP_PRIORITY := 20     # drawn after the scenery (trees, rocks), with depth ignored


static func material(on_top: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if on_top:
		m.no_depth_test = true
		m.render_priority = TOP_PRIORITY
	return m


static func ground(board, x: float, z: float, origin: Vector3, lift: float) -> Vector3:
	return Vector3(x - origin.x, float(board.height(x, z)) - origin.y + lift, z - origin.z)


static func quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	tool.set_color(color)
	for v in [a, b, c, a, c, d]: tool.add_vertex(v)


## A reachable cell. The node stands on the cell's ground point (board.world(cell)); LIFT is in the vertices.
static func cell_outline(board, cell: Vector2i, color: Color = RANGE_COLOR) -> MeshInstance3D:
	var origin: Vector3 = board.world(cell)
	var size: float = board.CELL
	var x0 := cell.x * size + INSET
	var z0 := cell.y * size + INSET
	var span := size - INSET * 2.0
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fill := Color(color.r, color.g, color.b, FILL_ALPHA)
	var edge := Color(color.r, color.g, color.b, BORDER_ALPHA)
	for iz in CELL_STEPS:
		for ix in CELL_STEPS:
			var xa := x0 + span * ix / CELL_STEPS
			var xb := x0 + span * (ix + 1) / CELL_STEPS
			var za := z0 + span * iz / CELL_STEPS
			var zb := z0 + span * (iz + 1) / CELL_STEPS
			quad(tool, ground(board, xa, za, origin, LIFT), ground(board, xb, za, origin, LIFT), ground(board, xb, zb, origin, LIFT), ground(board, xa, zb, origin, LIFT), fill)
	for i in CELL_STEPS:
		var a := span * i / CELL_STEPS
		var b := span * (i + 1) / CELL_STEPS
		var lift := LIFT + 0.01
		# north and south sides (along x), west and east sides (along z)
		for z_side in [[z0, z0 + BORDER_WIDTH], [z0 + span - BORDER_WIDTH, z0 + span]]:
			quad(tool, ground(board, x0 + a, z_side[0], origin, lift), ground(board, x0 + b, z_side[0], origin, lift), ground(board, x0 + b, z_side[1], origin, lift), ground(board, x0 + a, z_side[1], origin, lift), edge)
		for x_side in [[x0, x0 + BORDER_WIDTH], [x0 + span - BORDER_WIDTH, x0 + span]]:
			quad(tool, ground(board, x_side[0], z0 + a, origin, lift), ground(board, x_side[1], z0 + a, origin, lift), ground(board, x_side[1], z0 + b, origin, lift), ground(board, x_side[0], z0 + b, origin, lift), edge)
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = material(false)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = origin
	node.set_meta("cell", cell)
	return node


## The points of the route's line: every cell centre of the path, with ground samples between them (world space,
## PATH_LIFT above the ground).
static func path_points(board, cells: Array) -> PackedVector3Array:
	var points := PackedVector3Array()
	for i in cells.size():
		var here: Vector3 = board.world(cells[i])
		if i == 0:
			points.append(here + Vector3(0, PATH_LIFT, 0))
			continue
		var before: Vector3 = board.world(cells[i - 1])
		var steps := maxi(int(ceil(Vector2(here.x - before.x, here.z - before.z).length() / PATH_STEP)), 1)
		for s in range(1, steps + 1):
			var x := lerpf(before.x, here.x, float(s) / steps)
			var z := lerpf(before.z, here.z, float(s) / steps)
			points.append(Vector3(x, float(board.height(x, z)) + PATH_LIFT, z))
	return points


## The route as a flat ribbon (world-space vertices; the node stays at the origin).
static func path_line(board, cells: Array, color: Color = RANGE_COLOR.lightened(0.55)) -> MeshInstance3D:
	var points := path_points(board, cells)
	var node := MeshInstance3D.new()
	node.set_meta("cells", cells.duplicate())
	node.material_override = material(true)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if points.size() < 2: return node
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tint := Color(color.r, color.g, color.b, 0.95)
	for i in range(points.size() - 1):
		var a := points[i]
		var b := points[i + 1]
		var along := Vector3(b.x - a.x, 0, b.z - a.z)
		if along.length() < 0.0001: continue
		var side := Vector3(-along.z, 0, along.x).normalized() * PATH_WIDTH * 0.5
		quad(tool, a - side, a + side, b + side, b - side, tint)
	node.mesh = tool.commit()
	return node


## The mark on the destination cell: a ring on the ground at the cell centre.
static func destination(board, cell: Vector2i, color: Color = RANGE_COLOR.lightened(0.55)) -> MeshInstance3D:
	var origin: Vector3 = board.world(cell)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tint := Color(color.r, color.g, color.b, 0.98)
	var segments := 40
	for i in segments:
		var a0 := TAU * i / segments
		var a1 := TAU * (i + 1) / segments
		var ring := []
		for angle in [a0, a1]:
			for radius in [DESTINATION_RADIUS - 0.13, DESTINATION_RADIUS]:
				ring.append(ground(board, origin.x + cos(angle) * radius, origin.z + sin(angle) * radius, origin, PATH_LIFT))
		quad(tool, ring[0], ring[1], ring[3], ring[2], tint)
		for radius_pair in [[0.0, 0.16]]:
			quad(tool, ground(board, origin.x, origin.z, origin, PATH_LIFT), ground(board, origin.x + cos(a0) * radius_pair[1], origin.z + sin(a0) * radius_pair[1], origin, PATH_LIFT),
				ground(board, origin.x + cos(a1) * radius_pair[1], origin.z + sin(a1) * radius_pair[1], origin, PATH_LIFT), ground(board, origin.x, origin.z, origin, PATH_LIFT), tint)
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = material(true)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = origin
	node.set_meta("cell", cell)
	return node
