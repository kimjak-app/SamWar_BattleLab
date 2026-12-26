extends Button
# HUD block 4-3: one facing arrow of the 3D command panel. The tile is the neighbour cell's projected diamond (its
# four ground corners as the lab camera sees them, x0.96) with the crafted arrow picture laid on it; the arrow points along the screen vector from the unit's cell
# to that cell, so it stays true when the camera turns. Clicks count only inside the diamond (_has_point).
const TILE := preload("res://assets/ui/battle/arrows/facing_tile.png") # raised double chevron pointing to the picture's top edge
const TILE_HOT := preload("res://assets/ui/battle/arrows/facing_tile_hot.png")
var corners := PackedVector2Array() # local diamond
var direction := Vector2.RIGHT # screen direction the arrow points (unit length)

func set_tile(screen_corners: PackedVector2Array, screen_direction: Vector2) -> void:
	# Place the button on the diamond's bounding box and keep the corners local to it.
	var box := Rect2(screen_corners[0], Vector2.ZERO)
	for p in screen_corners: box = box.expand(p)
	custom_minimum_size = Vector2.ZERO
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC # seen at a slant
	position = box.position
	size = box.size
	var local := PackedVector2Array()
	for p in screen_corners: local.append(p - box.position)
	corners = local
	direction = screen_direction.normalized()
	queue_redraw()

func _has_point(point: Vector2) -> bool:
	return corners.size() == 4 and Geometry2D.is_point_in_polygon(point, corners)

## The corner whose edge to the next corner lies furthest along the arrow's direction: that edge is the picture's top.
func top_corner() -> int:
	var centre := (corners[0] + corners[1] + corners[2] + corners[3]) * 0.25
	var best := 0
	var most := -INF
	for i in 4:
		var along := ((corners[i] + corners[(i + 1) % 4]) * 0.5 - centre).normalized().dot(direction)
		if along > most:
			most = along
			best = i
	return best

func _draw() -> void:
	if corners.size() != 4: return
	var hot := button_pressed or is_hovered()
	var first := top_corner()
	# A 4 x 4 net keeps the picture straight on the slanted cell (two triangles would bend it).
	var a := corners[first]
	var b := corners[(first + 1) % 4]
	var c := corners[(first + 2) % 4]
	var d := corners[(first + 3) % 4]
	var tint := PackedColorArray([Color.WHITE])
	for y in 4:
		for x in 4:
			var points := PackedVector2Array()
			var uvs := PackedVector2Array()
			for step in [Vector2(x, y), Vector2(x + 1, y), Vector2(x + 1, y + 1), Vector2(x, y + 1)]:
				var uv: Vector2 = step / 4.0
				points.append(a.lerp(b, uv.x).lerp(d.lerp(c, uv.x), uv.y))
				uvs.append(uv)
			draw_polygon(points, tint, uvs, TILE_HOT if hot else TILE)
