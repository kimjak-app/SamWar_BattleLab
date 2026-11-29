extends RefCounted

## Queue 49: what the default 18x10 battle must still be - the same code captures it on main before the board profile
## (tools/make_battle3d_default_board_baseline.gd, run on 6206562) and in test_battle3d_pc20_board.gd.
## Reads only; it names nothing the old code does not have.

const FOCUS := Vector3(27.0, 0.0, 15.0)
const YAW := 0.32
const ZOOM := 42.0
const STEP := Vector2i(160, 100)


static func capture(lab: Node) -> Dictionary:
	var engine: Node = lab.get("engine")
	var grid = engine.get("battle_grid_controller")
	var board = lab.get("board")
	var field: Node = _find_field(lab)
	var projection = lab.get("projection")
	var blocked: Array = []
	for cell in grid.blocked_cells.keys():
		blocked.append([cell.x, cell.y])
	blocked.sort()
	var units := {}
	for unit in engine.get("all_battle_unit_states"):
		units[str(unit.unit_id)] = [unit.grid_cell.x, unit.grid_cell.y]
	lab.set("focus", FOCUS)
	lab.set("yaw", YAW)
	lab.set("zoom", ZOOM)
	lab.call("_update_camera")
	var camera: Camera3D = lab.get("camera")
	var size: Vector2 = lab.get_viewport().get_visible_rect().size
	var cells: Array = []
	for y in range(0, int(size.y) + 1, STEP.y):
		for x in range(0, int(size.x) + 1, STEP.x):
			var point := Vector2(x, y)
			var cell: Vector2i = projection.world_to_grid_from_ray(camera.project_ray_origin(point), camera.project_ray_normal(point))
			cells.append([cell.x, cell.y])
	return {
		"play_size": [board.PLAY_SIZE.x, board.PLAY_SIZE.y],
		"builder_play_cells": [field.play_cells.x, field.play_cells.y],
		"engine_grid": [grid.grid_width, grid.grid_height],
		"projection_grid": [projection.grid_width, projection.grid_height],
		"blocked_cells": blocked,
		"unit_cells": units,
		"terrain_nodes": _count(field),
		"lab_children": lab.get_child_count(),
		"shader_values": _shader_values(field),
		"viewport": [int(size.x), int(size.y)],
		"projected_cells": cells,
	}


static func _find_field(node: Node) -> Node:
	if node.get("shader_material") is ShaderMaterial and node.has_method("_get_play_rect_world"):
		return node
	for child in node.get_children():
		var found := _find_field(child)
		if found != null:
			return found
	return null


static func _count(node: Node) -> int:
	var total := 1
	for child in node.get_children():
		total += _count(child)
	return total


## Every plain-value uniform of the ground and the water material (textures and other objects are left out).
static func _shader_values(field: Node) -> Dictionary:
	var values := {}
	for entry in [["ground", field.get("shader_material")], ["water", field.get("water_shader_material")]]:
		var material: ShaderMaterial = entry[1]
		for uniform in material.shader.get_shader_uniform_list():
			var value: Variant = material.get_shader_parameter(uniform.name)
			if value == null or value is Object:
				continue
			values["%s.%s" % [entry[0], uniform.name]] = var_to_str(value)
	return values
