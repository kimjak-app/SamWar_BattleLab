extends Node3D
## A battlefield drawn from its own folder (assets/battle3d/battlefields/<id>/): ground, water, trees and grass, bridge,
## light. It stands in for terrain_board_builder.gd on a board whose profile names a folder and keeps the parts the lab
## uses of it: "Terrain" / "Ford" meshes for clicks, trees_hiding / set_occluding_trees for what hides a unit.
const ORIGIN := -51.0      # the drawn land is 162 m, the 60 m board is in its middle
const SPAN := 162.0
const GRID := 361
const HAZE := Color(0.665, 0.671, 0.615)
const CLOUD := 0.38
const CLOUD_DARK := Color(0.55, 0.60, 0.72)
const LEAF := Color(0.98, 1.0752, 0.6084)
const GRASS := Color(1.05, 1.02, 0.44)
const OCCLUDED_ALPHA := 0.35
const BUCKET := 3.0

var board
var folder := ""
var water_y := 0.0
var _noise: Texture2D
var _trees: Array[Dictionary] = []   # base, radius, height, multimesh, instance, colour
var _buckets := {}
var _faded := PackedInt32Array()


func setup(p_board, p_folder: String, p_water_y: float) -> void:
	board = p_board
	folder = p_folder
	water_y = p_water_y


func _ready() -> void:
	_noise = _make_noise()
	var heights := Image.create_from_data(GRID, GRID, false, Image.FORMAT_RF, FileAccess.get_file_as_bytes(folder + "/height_361_f32.bin"))
	_build_ground(heights)
	_build_water(heights)
	_build_props()
	_build_bridge()
	_build_click_surface()
	_build_light()


func _image(path: String) -> Image:
	var image: Image = (load(path) as Texture2D).get_image()
	if image.is_compressed(): image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	return image


func _array(paths: Array, size: int) -> Texture2DArray:
	var layers: Array[Image] = []
	for path in paths:
		var image := _image(path)
		if image.get_width() != size or image.get_height() != size: image.resize(size, size, Image.INTERPOLATE_LANCZOS)
		image.generate_mipmaps()
		layers.append(image)
	var texture := Texture2DArray.new()
	texture.create_from_images(layers)
	return texture


func _texture(image: Image) -> ImageTexture:
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _make_noise() -> Texture2D:
	var bytes := PackedByteArray()
	bytes.resize(512 * 512 * 3)
	var channel := 0
	for setting in [[11, 0.010], [23, 0.016], [37, 0.022]]:
		var noise := FastNoiseLite.new()
		noise.seed = setting[0]
		noise.frequency = setting[1]
		noise.fractal_octaves = 5
		var image: Image = noise.get_seamless_image(512, 512)
		image.convert(Image.FORMAT_L8)
		var data := image.get_data()
		for index in 512 * 512: bytes[index * 3 + channel] = data[index]
		channel += 1
	return _texture(Image.create_from_data(512, 512, false, Image.FORMAT_RGB8, bytes))


func _grid_mesh(count: int, step: float, origin: float, height: Callable) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	vertices.resize(count * count)
	normals.resize(count * count)
	indices.resize((count - 1) * (count - 1) * 6)
	var at := 0
	for j in count:
		for i in count:
			vertices[j * count + i] = Vector3(origin + i * step, height.call(i, j), origin + j * step)
			normals[j * count + i] = Vector3(height.call(maxi(0, i - 1), j) - height.call(mini(count - 1, i + 1), j), 2.0 * step, height.call(i, maxi(0, j - 1)) - height.call(i, mini(count - 1, j + 1))).normalized()
			if i < count - 1 and j < count - 1:
				var k := j * count + i
				for value in [k, k + 1, k + count, k + 1, k + count + 1, k + count]:
					indices[at] = value
					at += 1
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _build_ground(heights: Image) -> void:
	var values := heights.get_data().to_float32_array()
	var material := ShaderMaterial.new()
	material.shader = load("res://scripts/battle3d/battlefield_ground.gdshader")
	var colours := []
	var normals := []
	for index in 8:
		colours.append(folder + "/ground/grass_%d_d.jpg" % index)
		normals.append(folder + "/ground/grass_%d_n.jpg" % index)
	var set_to := {"alb": _array(colours, 1024), "nrm": _array(normals, 1024), "c0": _texture(_image(folder + "/map_c0.png")),
		"c1": _texture(_image(folder + "/map_c1.png")), "nzt": _noise, "haze": HAZE, "haze_k": 0.35, "sat": 0.86,
		"tint": Color(1.02, 1.0, 0.92), "dry": Color(1.24, 1.04, 0.70), "mk": 0.6, "dn": 1.3, "nk": 1.35, "ck": CLOUD,
		"cdark": CLOUD_DARK, "hbk": 1.15}
	for key in set_to:
		var value: Variant = set_to[key]
		material.set_shader_parameter(key, Vector3(value.r, value.g, value.b) if value is Color and key != "haze" else value)
	var ground := MeshInstance3D.new()
	ground.name = "BattlefieldGround"
	ground.mesh = _grid_mesh(GRID, SPAN / float(GRID - 1), ORIGIN, func(i: int, j: int) -> float: return values[j * GRID + i])
	ground.material_override = material
	add_child(ground)


func _build_water(heights: Image) -> void:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.012
	noise.fractal_octaves = 4
	var bumps := noise.get_seamless_image(512, 512)
	bumps.bump_map_to_normal_map(7.0)
	var material := ShaderMaterial.new()
	material.shader = load("res://scripts/battle3d/battlefield_water.gdshader")
	material.set_shader_parameter("wnm", _texture(bumps))
	material.set_shader_parameter("hm", ImageTexture.create_from_image(heights))
	material.set_shader_parameter("lv", water_y)
	material.set_shader_parameter("fx", 1.0)
	var plane := PlaneMesh.new()
	plane.size = Vector2(SPAN, SPAN)
	var water := MeshInstance3D.new()
	water.name = "BattlefieldWater"
	water.mesh = plane
	water.material_override = material
	water.position = Vector3(30, water_y, 30)
	add_child(water)


func _build_props() -> void:
	var props: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder + "/props.json"))
	var cards: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder + "/cards/cards_meta.json"))
	var random := RandomNumberGenerator.new()
	for kind in ["leaf", "pine", "bush", "rock"]:
		var names: Array = cards.kinds.get(kind, [])
		var list := []
		for tree in props.trees:
			if tree[0] != kind: continue
			random.seed = int(tree[4]) * 7 + 3
			var shade := random.randf_range(0.82, 1.16)
			var colour := Color(shade * random.randf_range(0.94, 1.1), shade, shade * random.randf_range(0.9, 1.05))
			colour *= Color(0.9, 0.92, 0.86) if kind == "rock" else LEAF
			if kind == "pine": colour *= Color(0.95, 1.12, 0.85)
			colour.a = 1.0
			list.append([Vector3(tree[1], tree[5] - 0.03, tree[2]), float(tree[3]) * (0.8 if kind == "rock" else 0.86), random.randi() % names.size(), colour])
		_add_cards(kind, list, names, cards.meta, 512, 0.8 if kind == "rock" else 1.02, 0.35, true)
	var blades: Array = cards.kinds.grass
	var grass := []
	for tuft in props.grass:
		random.seed = int(tuft[3]) * 11 + int(tuft[0] * 100)
		var shade := random.randf_range(0.8, 1.25)
		var colour := GRASS * shade
		if int(tuft[4]) == 1: colour = Color(0.8, 0.76, 0.46) * shade
		colour.a = 1.0
		grass.append([Vector3(tuft[0], tuft[5] - 0.02, tuft[1]), float(tuft[2]) * (2.0 if int(tuft[4]) == 1 else 1.5), random.randi() % blades.size(), colour])
	_add_cards("grass", grass, blades, cards.meta, 256, 1.0, 0.22, false)


## One draw per 27 m square of the land, so what the camera does not see is not drawn.
func _add_cards(kind: String, list: Array, names: Array, meta: Dictionary, size: int, gain: float, cut: float, tall: bool) -> void:
	if list.is_empty(): return
	var material := ShaderMaterial.new()
	material.shader = load("res://scripts/battle3d/battlefield_card.gdshader")
	var paths := []
	for card in names: paths.append(folder + "/cards/%s.png" % card)
	material.set_shader_parameter("t", _array(paths, size))
	material.set_shader_parameter("haze", HAZE)
	material.set_shader_parameter("haze_k", 0.35)
	material.set_shader_parameter("gain", gain)
	material.set_shader_parameter("cut", cut)
	material.set_shader_parameter("nz", _noise)
	material.set_shader_parameter("sat", 0.82)
	material.set_shader_parameter("ck", CLOUD)
	material.set_shader_parameter("cdark", Vector3(CLOUD_DARK.r, CLOUD_DARK.g, CLOUD_DARK.b))
	material.set_shader_parameter("sh", 0.68)
	var squares := {}
	for item in list:
		var square := Vector2i(floori((item[0].x - ORIGIN) / 27.0), floori((item[0].z - ORIGIN) / 27.0))
		if not squares.has(square): squares[square] = []
		squares[square].append(item)
	for square in squares:
		var items: Array = squares[square]
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_colors = true
		multimesh.use_custom_data = true
		multimesh.mesh = QuadMesh.new()
		multimesh.instance_count = items.size()
		for index in items.size():
			var item: Array = items[index]
			var shape: Array = meta[names[item[2]]]
			multimesh.set_instance_transform(index, Transform3D(Basis().scaled(Vector3.ONE * item[1]), item[0]))
			multimesh.set_instance_custom_data(index, Color(shape[0], shape[1], shape[2], item[2]))
			multimesh.set_instance_color(index, item[3])
			var base: Vector3 = item[0]
			if tall and base.x > -9.0 and base.x < 69.0 and base.z > -9.0 and base.z < 69.0:
				var width := float(shape[0]) * float(item[1])
				var key := Vector2i(floori(base.x / BUCKET), floori(base.z / BUCKET))
				if not _buckets.has(key): _buckets[key] = PackedInt32Array()
				var bucket: PackedInt32Array = _buckets[key]
				bucket.append(_trees.size())
				_buckets[key] = bucket
				_trees.append({"base": base, "radius": width * 0.38, "height": width * 0.9, "multimesh": multimesh, "index": index, "colour": item[3]})
		var instance := MultiMeshInstance3D.new()
		instance.name = "Cards_%s_%d_%d" % [kind, square.x, square.y]
		instance.multimesh = multimesh
		instance.material_override = material
		instance.custom_aabb = AABB(Vector3(ORIGIN + square.x * 27.0 - 6.0, -3.0, ORIGIN + square.y * 27.0 - 6.0), Vector3(39.0, 18.0, 39.0))
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if tall else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(instance)


func _wood(colour: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 0.9
	return material


func _bar(parent: Node3D, size: Vector3, at: Vector3, tilt: float, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var bar := MeshInstance3D.new()
	bar.mesh = mesh
	bar.material_override = material
	bar.position = at
	bar.rotation.x = tilt
	parent.add_child(bar)


## The deck is drawn from the same numbers the units stand on (terrain_types.json "bridge_deck", lab_heightfield.gd).
func _build_bridge() -> void:
	var deck: Variant = board.terrain_data.get("bridge_deck")
	if not deck is Dictionary: return
	var half := float(deck.half_length)
	var width := float(deck.half_width) * 2.0
	var rise := float(deck.rise)
	var root := Node3D.new()
	root.name = "Bridge"
	root.position = Vector3(float(deck.x), float(deck.base) - 0.035, float(deck.z))
	add_child(root)
	var woods := [_wood(Color(0.42, 0.31, 0.2)), _wood(Color(0.36, 0.26, 0.17)), _wood(Color(0.48, 0.36, 0.24))]
	var planks := int(half * 2.0 / 0.24)
	for index in planks:
		var t := (index + 0.5) / planks * 2.0 - 1.0
		_bar(root, Vector3(width - 0.2, 0.07, 0.22), Vector3(0, rise * (1.0 - t * t), t * half), atan(2.0 * rise * t / half), woods[index % 3])
	for side in [-1.0, 1.0]:
		var x: float = side * (width * 0.5 - 0.12)
		for index in 9:
			var t := index / 8.0 * 2.0 - 1.0
			_bar(root, Vector3(0.11, 0.62, 0.11), Vector3(x, rise * (1.0 - t * t) + 0.3, t * half * 0.96), 0.0, woods[1])
			if absf(t) < 0.8: _bar(root, Vector3(0.18, 1.6, 0.18), Vector3(x * 0.92, -0.75, t * half * 0.96), 0.0, woods[1])
		for index in 8:
			var t := (index + 0.5) / 8.0 * 2.0 - 1.0
			_bar(root, Vector3(0.06, 0.07, half / 4.0), Vector3(x, rise * (1.0 - t * t) + 0.58, t * half * 0.96), atan(2.0 * rise * t / half), woods[0])


## What a click hits: the board's own heights (the deck included), the same ones the units stand on.
func _build_click_surface() -> void:
	var surface := MeshInstance3D.new()
	surface.name = "Terrain"
	surface.mesh = _grid_mesh(121, 0.5, 0.0, func(i: int, j: int) -> float: return board.height(i * 0.5, j * 0.5))
	surface.visible = false
	add_child(surface)


func _build_light() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = Color(1.0, 0.7998, 0.512)
	sun.light_energy = 1.3176
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 150.0
	sun.shadow_bias = 0.05
	sun.shadow_normal_bias = 1.0
	sun.shadow_blur = 2.2
	sun.shadow_opacity = 0.74
	add_child(sun)
	sun.look_at_from_position(Vector3(-0.82, 0.52, 0.30).normalized() * 50.0, Vector3.ZERO)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.62, 0.74, 1.0)
	fill.light_energy = 0.16
	add_child(fill)
	fill.look_at_from_position(Vector3(30, 25, -25), Vector3.ZERO)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = HAZE.darkened(0.35)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.5456, 0.684, 0.9632)
	environment.ambient_light_energy = 0.4725
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_white = 1.6
	environment.tonemap_exposure = 1.04
	environment.ssao_enabled = true
	environment.ssao_radius = 1.6
	environment.ssao_intensity = 2.2
	environment.adjustment_enabled = true
	environment.adjustment_contrast = 1.22
	environment.adjustment_saturation = 1.02
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)


## The trees whose card stands between one of `points` and the camera.
func trees_hiding(points: Array, to_camera: Vector3) -> PackedInt32Array:
	var found := {}
	var ray := to_camera.normalized()
	var flat := Vector2(ray.x, ray.z)
	if flat.length() < 0.001: return PackedInt32Array()
	var along := flat.normalized()
	for point in points:
		for step in 5:
			var near := Vector2(point.x, point.z) + along * step * BUCKET
			var key := Vector2i(floori(near.x / BUCKET), floori(near.y / BUCKET))
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					for index in _buckets.get(key + Vector2i(dx, dy), PackedInt32Array()):
						if found.has(index): continue
						var tree: Dictionary = _trees[index]
						var offset := Vector2(tree.base.x - point.x, tree.base.z - point.z)
						var ahead := offset.dot(along)
						if ahead < 0.15 or absf(offset.cross(along)) > float(tree.radius): continue
						if point.y + ahead * ray.y / flat.length() < tree.base.y + float(tree.height): found[index] = true
	var result := PackedInt32Array(found.keys())
	result.sort()
	return result


func set_occluding_trees(indices: PackedInt32Array) -> void:
	if indices == _faded: return
	for index in _faded:
		if not indices.has(index): _set_alpha(index, 1.0)
	for index in indices:
		if not _faded.has(index): _set_alpha(index, OCCLUDED_ALPHA)
	_faded = indices.duplicate()


func occluding_trees() -> Array:
	return Array(_faded)


func _set_alpha(index: int, alpha: float) -> void:
	var tree: Dictionary = _trees[index]
	var colour: Color = tree.colour
	colour.a = alpha
	tree.multimesh.set_instance_color(tree.index, colour)
