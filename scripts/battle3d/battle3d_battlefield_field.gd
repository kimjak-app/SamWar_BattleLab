extends Node3D
## A battlefield drawn from its own folder (assets/battle3d/battlefields/<id>/): ground, water, trees and grass, bridge,
## light. It stands in for terrain_board_builder.gd on a board whose profile names a folder and keeps the parts the lab
## uses of it: "Terrain" / "Ford" meshes for clicks, trees_hiding / set_occluding_trees for what hides a unit.
const ORIGIN := -51.0      # the drawn land is 162 m, the 60 m board is in its middle
const SPAN := 162.0
const GRID := 361
const SHARED := "res://assets/battle3d/battlefields/bf05_river/ground/"   # thatch and wall of the farm houses
## The colours of 강과 여울. A battlefield's own look.json replaces what differs; without one it looks like this.
const LOOK := {
	"haze": [0.665, 0.671, 0.615], "haze_k": 0.35,
	"sat": 0.86, "tint": [1.02, 1.0, 0.92], "dry": [1.24, 1.04, 0.70], "mk": 0.6, "dn": 1.3, "nk": 1.35, "ck": 0.38, "cdark": [0.55, 0.60, 0.72], "hbk": 1.15, "paddy": 0.0, "wetmud": 0.0, "beach": 0.0,
	"leaf": [0.98, 1.0752, 0.6084], "rock": [0.9, 0.92, 0.86], "grass": [[1.05, 1.02, 0.44], [0.8, 0.76, 0.46]], "card_sat": 0.82, "card_shade": 0.68,
	"water": {},
	"sun": [1.0, 0.7998, 0.512], "sun_energy": 1.3176, "fill_energy": 0.16, "ambient": [0.5456, 0.684, 0.9632], "ambient_energy": 0.4725,
	"exposure": 1.04, "contrast": 1.22, "saturation": 1.02, "sky": true,
}
const OCCLUDED_ALPHA := 0.35
const BUCKET := 3.0

var board
var folder := ""
var water_y := 0.0
var look := {}
var _noise: Texture2D
var _trees: Array[Dictionary] = []   # base, radius, height, multimesh, instance, colour
var _buckets := {}
var _faded := PackedInt32Array()


func setup(p_board, p_folder: String, p_water_y: float) -> void:
	board = p_board
	folder = p_folder
	water_y = p_water_y


func _ready() -> void:
	look = LOOK.duplicate(true)
	if FileAccess.file_exists(folder + "/look.json"): look.merge(JSON.parse_string(FileAccess.get_file_as_string(folder + "/look.json")), true)
	_noise = _make_noise()
	var heights := Image.create_from_data(GRID, GRID, false, Image.FORMAT_RF, FileAccess.get_file_as_bytes(folder + "/height_361_f32.bin"))
	_build_ground(heights)
	if look.water is Dictionary: _build_water(heights)
	_build_props()
	_build_bridge()
	_build_houses()
	_build_ships()
	_build_click_surface()
	_build_light()


func _colour(value: Array) -> Color:
	return Color(value[0], value[1], value[2])


func _vector(value: Array) -> Vector3:
	return Vector3(value[0], value[1], value[2])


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
		colours.append(look.ground[index][0] if look.has("ground") else folder + "/ground/grass_%d_d.jpg" % index)
		normals.append(look.ground[index][1] if look.has("ground") else folder + "/ground/grass_%d_n.jpg" % index)
	var set_to := {"alb": _array(colours, 1024), "nrm": _array(normals, 1024), "c0": _texture(_image(folder + "/map_c0.png")),
		"c1": _texture(_image(folder + "/map_c1.png")), "nzt": _noise, "haze": _colour(look.haze),
		"tint": _vector(look.tint), "dry": _vector(look.dry), "cdark": _vector(look.cdark)}
	for key in ["haze_k", "sat", "mk", "dn", "nk", "ck", "hbk", "paddy", "wetmud", "beach"]: set_to[key] = look[key]
	if float(look.paddy) > 0.0: set_to["c2"] = _texture(_image(folder + "/map_c2.png"))
	for key in set_to: material.set_shader_parameter(key, set_to[key])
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
	for key in look.water:
		var value: Variant = look.water[key]
		if key == "iced": value = _texture(_image(value))
		elif value is Array: value = _colour(value)
		material.set_shader_parameter(key, value)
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
	for kind in ["leaf", "pine", "fir", "bush", "rock"]:
		var names: Array = cards.kinds.get(kind, [])
		var list := []
		for tree in props.trees:
			if tree[0] != kind: continue
			random.seed = int(tree[4]) * 7 + 3
			var shade := random.randf_range(0.82, 1.16)
			var colour := Color(shade * random.randf_range(0.94, 1.1), shade, shade * random.randf_range(0.9, 1.05))
			colour *= _colour(look.rock if kind == "rock" else look.leaf)
			if kind == "pine": colour *= Color(0.95, 1.12, 0.85)
			colour.a = 1.0
			list.append([Vector3(tree[1], tree[5] - 0.03, tree[2]), float(tree[3]) * (0.8 if kind == "rock" else 0.86), random.randi() % names.size(), colour])
		_add_cards(kind, list, names, cards, 512, 0.8 if kind == "rock" else 1.02, 0.35, true)
	var blades: Array = cards.kinds.grass
	var grass := []
	for tuft in props.grass:
		random.seed = int(tuft[3]) * 11 + int(tuft[0] * 100)
		var shade := random.randf_range(0.8, 1.25)
		var sort := int(tuft[4])   # 0 grass, 1 dry grass, 2 up: rice (seedling, green, ripe)
		var colour := _colour(look.grass[sort]) * shade
		colour.a = 1.0
		grass.append([Vector3(tuft[0], tuft[5] - 0.02, tuft[1]), float(tuft[2]) * [1.5, 2.0, 1.0][mini(sort, 2)], random.randi() % (blades.size() if sort < 2 else 3), colour])
	_add_cards("grass", grass, blades, cards, 256, 1.0, 0.22, false)


## One draw per 27 m square of the land, so what the camera does not see is not drawn.
func _add_cards(kind: String, list: Array, names: Array, cards: Dictionary, size: int, gain: float, cut: float, tall: bool) -> void:
	if list.is_empty(): return
	var material := ShaderMaterial.new()
	material.shader = load("res://scripts/battle3d/battlefield_card.gdshader")
	var paths := []
	for card in names: paths.append(cards.get("paths", {}).get(card, folder + "/cards/%s.png" % card))
	var meta: Dictionary = cards.meta
	material.set_shader_parameter("t", _array(paths, size))
	material.set_shader_parameter("haze", _colour(look.haze))
	material.set_shader_parameter("haze_k", look.haze_k)
	material.set_shader_parameter("gain", gain)
	material.set_shader_parameter("cut", cut)
	material.set_shader_parameter("nz", _noise)
	material.set_shader_parameter("sat", look.card_sat)
	material.set_shader_parameter("ck", look.ck)
	material.set_shader_parameter("cdark", _vector(look.cdark))
	material.set_shader_parameter("sh", look.card_shade)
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


func _painted(colour: Color, path: String, scale_by: float) -> StandardMaterial3D:
	var material := _wood(colour)
	material.albedo_texture = _texture(_image(path))
	material.uv1_triplanar = true
	material.uv1_scale = Vector3.ONE * scale_by
	return material


## Farm houses (props.json "houses": x, z, turn). Their cells are closed to units ("house" in terrain_types.json).
func _build_houses() -> void:
	var houses: Array = JSON.parse_string(FileAccess.get_file_as_string(folder + "/props.json")).get("houses", [])
	if houses.is_empty(): return
	var wall := _painted(Color(1.15, 1.05, 0.9), SHARED + "wall_d.jpg", 0.6)
	var thatch := _painted(Color(1.0, 0.88, 0.66), SHARED + "roof_d.jpg", 0.55)
	thatch.cull_mode = BaseMaterial3D.CULL_DISABLED
	var dark := _wood(Color(0.2, 0.15, 0.1))
	var ridge := _wood(Color(0.5, 0.4, 0.26))
	var roof := _roof_mesh()
	for index in houses.size():
		var root := Node3D.new()
		root.name = "House_%d" % index
		root.position = Vector3(houses[index][0], 0.04, houses[index][1])
		root.rotation.y = houses[index][2]
		add_child(root)
		_bar(root, Vector3(2.05, 0.85, 1.3), Vector3(0, 0.42, 0), 0.0, wall)
		_bar(root, Vector3(0.36, 0.6, 0.04), Vector3(-0.3, 0.32, 0.66), 0.0, dark)
		_bar(root, Vector3(0.3, 0.26, 0.04), Vector3(0.45, 0.48, 0.66), 0.0, dark)
		for x in [-1.02, -0.02, 1.02]: _bar(root, Vector3(0.07, 0.85, 0.07), Vector3(x, 0.42, 0.65), 0.0, dark)
		_bar(root, Vector3(1.3, 0.09, 0.12), Vector3(0, 1.37, 0), 0.0, ridge)
		var top := MeshInstance3D.new()
		top.mesh = roof
		top.material_override = thatch
		root.add_child(top)


const SHIPS := "res://assets/battle3d/naval/"
## Big and small ship of each nation, what tones the painted hull down to wood, and the sail.
const FLEETS := {
	"kr": [["panokseon_game_v2", "panokseon_game_v2"], Color(0.72, 0.76, 0.76), Color("#1D3F63")],
	"jp": [["jp_atakebune_game_v1", "jp_sekibune_game_v1"], Color(0.84, 0.85, 0.82), Color("#6E2618")],
	"cn": [["cn_mengchong_game_v1", "cn_doujian_game_v1"], Color(0.60, 0.80, 0.86), Color("#B8903F")],
}


## The ships the attacker came in (props.json "ships": x, z in metres, turn in degrees, length, 0 big / 1 small). Scenery only.
func _build_ships() -> void:
	var ships: Array = JSON.parse_string(FileAccess.get_file_as_string(folder + "/props.json")).get("ships", [])
	var nation := preload("res://scripts/battle3d/battle3d_board_profile.gd").battle_ships
	var fleet: Array = FLEETS.get(nation, FLEETS.jp)
	for index in ships.size():
		var place: Array = ships[index]
		var ship: Node3D = (load(SHIPS + fleet[0][int(place[4])] + ".glb") as PackedScene).instantiate()
		ship.name = "LandingShip_%d" % index
		add_child(ship)
		var size := float(place[3])
		var line := ship.find_child("WaterLine", true, false) as Node3D
		ship.scale = Vector3.ONE * size
		ship.position = Vector3(place[0], water_y + 0.02 - (line.position.y if line != null else 0.07) * size, place[1])
		ship.rotation.y = deg_to_rad(place[2])
		for furled in ship.find_children("Sail_Furled*", "Node3D", true, false): furled.visible = false
		for part in ship.find_children("*", "MeshInstance3D", true, false):
			for surface in part.mesh.get_surface_count():
				var made: Material = part.mesh.surface_get_material(surface)
				if not made is BaseMaterial3D: continue
				var painted := made.duplicate() as BaseMaterial3D
				painted.metallic = 0.0
				painted.roughness = 0.85
				if made.resource_name == "Sail_Mat": painted.albedo_color = fleet[2]
				else: painted.albedo_color *= fleet[1]
				part.set_surface_override_material(surface, painted)


func _roof_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(0)
	for i in 20:
		for j in 14:
			for step in [[0, 0], [1, 0], [0, 1], [1, 0], [1, 1], [0, 1]]:
				var u: float = -1.0 + 2.0 * (i + step[0]) / 20.0
				var v: float = -1.0 + 2.0 * (j + step[1]) / 14.0
				var edge: float = pow(absf(u), 3.2) + pow(absf(v), 2.4)
				var spread: float = 1.0 if edge < 1.0 else 1.0 / pow(edge, 0.34)
				surface.set_uv(Vector2((i + step[0]) / 10.0, (j + step[1]) / 14.0 * 1.5))
				surface.add_vertex(Vector3(u * 1.36 * spread, 0.72 + 0.66 * pow(1.0 - minf(1.0, edge), 0.62) - (0.1 if edge >= 1.0 else 0.0), v * 1.02 * spread))
	surface.index()
	surface.generate_normals()
	return surface.commit()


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
	sun.light_color = _colour(look.sun)
	sun.light_energy = look.sun_energy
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
	fill.light_energy = look.fill_energy
	add_child(fill)
	fill.look_at_from_position(Vector3(30, 25, -25), Vector3.ZERO)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = _colour(look.haze).darkened(0.35)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = _colour(look.ambient)
	environment.ambient_light_energy = look.ambient_energy
	if look.get("sky", false):   # standing water and wet mud mirror a pale sky
		var above := ProceduralSkyMaterial.new()
		above.sky_top_color = Color(0.42, 0.55, 0.72)
		above.sky_horizon_color = Color(0.8, 0.84, 0.84)
		environment.sky = Sky.new()
		environment.sky.sky_material = above
		environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_white = 1.6
	environment.tonemap_exposure = look.exposure
	environment.ssao_enabled = true
	environment.ssao_radius = 1.6
	environment.ssao_intensity = 2.2
	environment.adjustment_enabled = true
	environment.adjustment_contrast = look.contrast
	environment.adjustment_saturation = look.saturation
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
