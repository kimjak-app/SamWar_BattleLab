extends TextureRect
## The painted map of the three lands with every country in its colour: the country page and the endings use it.
const DATA := "res://worldmap3d/maps/eastasia/"
const SEA := Color(.022, .050, .082)

var places: Dictionary = {} ## city id -> place on the map, 0 to 1
var _index: Dictionary = {}
var _look := ShaderMaterial.new()
var _palette: Dictionary
var _regions: Array


func _init() -> void:
	name = "Map"
	texture = load("res://assets/ui/new_game/nation_map_relief.webp")
	expand_mode = EXPAND_IGNORE_SIZE
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	material = _look
	var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA + "map_config.json"))
	var markers: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA + "markers.json")).markers
	for city in markers: places[city] = Vector2(float(markers[city].x_km) / float(config.size_km[0]) + .5, float(markers[city].z_km) / float(config.size_km[1]) + .5)
	_palette = config.territory.get("faction_palette", {})
	_regions = JSON.parse_string(FileAccess.get_file_as_string(DATA + "regions.json")).regions
	_look.shader = preload("res://assets/shaders/ui/nation_map.gdshader")
	_look.set_shader_parameter("ids", load("res://assets/ui/new_game/nation_map_ids.png"))
	_look.set_shader_parameter("relief", texture)


## owners: city id -> faction id; a city that is missing or "" is land nobody holds.
func show_owners(owners: Dictionary) -> void:
	var colours := Image.create(256, 2, false, Image.FORMAT_RGBA8)
	for region in _regions:
		var id := str(owners.get(str(region.city_id), ""))
		if id == "": continue
		if not _index.has(id): _index[id] = _index.size() + 1
		colours.set_pixel(int(region.index), 0, Color(str(_palette.get(id, "#6f7d80"))))
		colours.set_pixel(int(region.index), 1, Color8(_index[id], 0, 0, 255))
	_look.set_shader_parameter("colours", ImageTexture.create_from_image(colours))


func choose(id: String) -> void:
	_look.set_shader_parameter("chosen", float(_index.get(id, -1)))


## middle: the place of the map (0 to 1) that lies on the point `at` of the page; span: how much of its height 1080 points show.
func look_at_place(middle: Vector2, span: float, at: Vector2) -> void:
	size = Vector2(1.5, 1.0) * 1080.0 / span
	position = at - middle * size


func point(city: String) -> Vector2:
	return position + places[city] * size
