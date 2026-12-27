extends Node3D
## Whose sea it is, on the 3D world map (김작 2026-12-26 19:48, 12-27 07:41): on every sea route one mark on the open water.
## Held: ships of the holder's country in a ring of his colour. Nobody's: a compass rose. Reads the player state's "held_seas"
## through sea_battle_service.gd and changes nothing. `root3d` is untyped like in worldmap_3d_adapter.gd.
const Sea := preload("res://scripts/worldmap/naval_siege/sea_battle_service.gd")
const Router := preload("res://scripts/battle3d/battle3d_battlefield_router.gd")
const Field := preload("res://scripts/battle3d/battle3d_battlefield_field.gd")
const ROSE := "res://assets/worldmap/ui/sea_rose.png"
const LEVEL := 0.9 # the drawn sea, map km
const RING := "shader_type spatial;render_mode unshaded,cull_disabled,depth_draw_never;uniform vec4 col:source_color;uniform float seed=0.0;float h(vec2 p){return fract(sin(dot(p,vec2(12.98,78.23)))*43758.5);}float n(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+1.),f.x),f.y);}void fragment(){vec2 p=UV*2.-1.;float r=length(p);vec2 q=p/max(r,.001);float w=n(q*5.+seed+TIME*.12)*.5+n(q*13.+seed)*.3;float e=.86+.025*w;float rim=smoothstep(.034,.0,abs(r-e));float glow=smoothstep(.24,.0,abs(r-e))*.42;float inner=smoothstep(1.,.2,r)*.22;float al=max(max(rim,glow),inner)*step(r,1.);ALBEDO=mix(col.rgb,vec3(1.),rim*.5);ALPHA=al;}"
const FOAM := "shader_type spatial;render_mode unshaded,cull_disabled,depth_draw_never;uniform float seed=0.0;float h(vec2 p){return fract(sin(dot(p,vec2(12.98,78.23)))*43758.5);}float n(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+1.),f.x),f.y);}void fragment(){vec2 p=UV*2.-1.;float t=(p.y+1.)*.5;float wide=mix(.10,.62,pow(t,1.1));float edge=smoothstep(.11,.0,abs(abs(p.x)-wide));float trail=smoothstep(.30,.0,abs(p.x))*smoothstep(.2,.5,t)*.75;vec2 flow=vec2(0.,-TIME*.35);float f=n(UV*vec2(26.,34.)+seed+flow)*.6+n(UV*vec2(60.,70.)+seed+flow*2.)*.4;float a=max(edge*.9*smoothstep(.02,.2,t),trail)*smoothstep(.30,.62,f+.18)*(1.-smoothstep(.62,1.,t));ALBEDO=vec3(.95,.985,1.);ALPHA=a*.9;}"
## Where the ships lie in the ring (its radius = 1), length, and the big or the small one.
const BERTHS := [[Vector2(-0.30, -0.16), 0.95, 0], [Vector2(0.34, 0.22), 0.80, 1]]
const HEADING := 2.2
const SHARE := 0.082 # the ring's radius of the camera's distance: the same size on the screen at any zoom
const NEAREST := 14.0
const FARTHEST := 84.0

var root3d = null
var marks := {} # "a|b" -> {"at": Vector2 map km, "node": Node3D, "owner": String, "cities": [a, b]}
var ports := {} # city id -> Vector3, where its harbour meets the water
var _materials := {}


func build(root) -> void:
	root3d = root
	name = "SeaMarks"
	var placed: Array[Vector2] = []
	for index in root3d.roads.sea_paths.size():
		var link: Array = root3d.roads.sea_links[index]
		var path: PackedVector2Array = root3d.roads.sea_paths[index]
		var back := path.duplicate()
		back.reverse()
		if not ports.has(str(link[0])): ports[str(link[0])] = _shore(path)
		if not ports.has(str(link[1])): ports[str(link[1])] = _shore(back)
		var spot := _spot(path, placed)
		placed.append(spot)
		var holder := Node3D.new()
		holder.position = Vector3(spot.x, LEVEL, spot.y)
		add_child(holder)
		marks[Sea.sea_key(str(link[0]), str(link[1]))] = {"at": spot, "node": holder, "owner": "?", "cities": [str(link[0]), str(link[1])]}


## The harbour belongs to its castle (김작 2026-12-26 19:50): the shore where the city's first sea route begins.
func _shore(path: PackedVector2Array) -> Vector3:
	var shore := path[1]
	for step in 24: # from the first water back towards the city, as far as it stays water
		var at := path[1].lerp(path[0], step / 24.0)
		if root3d.geo.height_at(at) > 0.0: break
		shore = at
	return Vector3(shore.x, LEVEL, shore.y)


## The middle part of the route, on the most open water, away from the other marks.
func _spot(path: PackedVector2Array, placed: Array[Vector2]) -> Vector2:
	var length := 0.0
	for i in path.size() - 1: length += path[i].distance_to(path[i + 1])
	var best := path[path.size() / 2]
	var best_score := -INF
	var walked := 0.0
	var next := 0.05
	for i in path.size() - 1:
		walked += path[i].distance_to(path[i + 1])
		if walked < length * next or next > 0.95: continue
		next += 0.025
		var at := path[i + 1]
		var open := 0
		for reach in [18.0, 36.0, 60.0]:
			for step in 8: open += int(root3d.geo.height_at(at + Vector2.from_angle(step * TAU / 8.0) * reach) <= 0.0)
		var apart := 160.0
		for other in placed: apart = minf(apart, at.distance_to(other))
		var score := open * 9.0 + apart - maxf(0.0, absf(walked / length - 0.5) - 0.25) * 600.0 - absf(walked / length - 0.5) * 40.0
		if root3d.geo.height_at(at) > 0.0: score -= 1000.0
		if score > best_score:
			best_score = score
			best = at
	return best


## `state`: the player's; `owner_of`: city id -> faction id now. A nation without a city anywhere holds no sea.
func synchronize(state: Dictionary, owner_of: Callable, living: Dictionary) -> void:
	for key in marks:
		var mark: Dictionary = marks[key]
		var owner := Sea.holder(state, mark.cities[0], mark.cities[1])
		if owner != "" and not living.has(owner): owner = ""
		if owner == mark.owner: continue
		mark.owner = owner
		for child in mark.node.get_children(): child.queue_free()
		if owner == "":
			_rose(mark.node)
			continue
		var home: String = living[owner]
		for city in mark.cities:
			if str(owner_of.call(city)) == owner: home = city
		_fleet(mark.node, home)


func _process(_delta: float) -> void:
	if root3d == null or root3d.camera == null: return
	var time := Time.get_ticks_msec() * 0.001
	for key in marks:
		var node: Node3D = marks[key].node
		var size := clampf(root3d.camera.global_position.distance_to(node.global_position) * SHARE, NEAREST, FARTHEST)
		if marks[key].owner == "": size *= 0.55
		node.scale = Vector3.ONE * size
		for child in node.get_children():
			if child.has_meta("ship"): child.rotation = Vector3(0.025 * sin(time * 1.1 + child.position.x * 9.0), HEADING, 0.035 * sin(time * 0.9 + child.position.z * 7.0))


func _quad(parent: Node3D, dims: Vector2, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = dims
	node.mesh = plane
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


func _shaded(code: String, params: Dictionary, priority: int) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	if not _materials.has(code):
		_materials[code] = Shader.new()
		_materials[code].code = code
	material.shader = _materials[code]
	for key in params: material.set_shader_parameter(key, params[key])
	material.render_priority = priority
	return material


func _rose(parent: Node3D) -> void:
	if not _materials.has("rose"):
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		paint.albedo_color = Color(1, 1, 1, 0.82)
		paint.albedo_texture = load(ROSE)
		paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		paint.render_priority = 3
		_materials["rose"] = paint
	_quad(parent, Vector2(2, 2), _materials["rose"])


func _fleet(parent: Node3D, home: String) -> void:
	var color: Color = root3d.faction_color.get(root3d.cities[home].owner, Color.GRAY)
	_quad(parent, Vector2(2.3, 2.3), _shaded(RING, {"col": color.lightened(0.25), "seed": parent.position.x}, 3))
	var fleet: Array = Field.FLEETS.get(Router._style_of(home), Field.FLEETS.cn)
	for berth in BERTHS:
		var ship: Node3D = (load(Field.SHIPS + fleet[0][int(berth[2])] + ".glb") as PackedScene).instantiate()
		ship.set_meta("ship", true)
		var length := float(berth[1])
		parent.add_child(ship)
		ship.scale = Vector3.ONE * length
		ship.position = Vector3(berth[0].x, -0.07 * length, berth[0].y)
		ship.rotation.y = HEADING
		_paint(ship, fleet)
		var foam := _quad(parent, Vector2(length * 1.05, length * 2.0), _shaded(FOAM, {"seed": berth[0].x}, 4))
		foam.position = Vector3(berth[0].x, 0.004, berth[0].y) + Vector3(sin(HEADING), 0, cos(HEADING)) * length * 0.30
		foam.rotation.y = HEADING


## Wood and dyed sails as approved on 12-26; the painted pictures alone look white on the map.
func _paint(ship: Node3D, fleet: Array) -> void:
	for part in ship.find_children("Sail_Furled*", "Node3D", true, false): part.visible = false
	for part in ship.find_children("Sail_Open*", "Node3D", true, false): part.visible = true
	for part in ship.find_children("MastSocket*", "Node3D", true, false): part.rotation.y = 0.75
	for part in ship.find_children("*", "MeshInstance3D", true, false):
		for surface in part.mesh.get_surface_count():
			var made: Material = part.mesh.surface_get_material(surface)
			if not made is BaseMaterial3D: continue
			if not _materials.has([made, fleet[2]]):
				var paint := made.duplicate() as BaseMaterial3D
				paint.metallic = 0.0
				paint.roughness = 0.85
				paint.metallic_specular = 0.2
				paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				if made.resource_name == "Sail_Mat":
					paint.albedo_texture = null
					paint.albedo_color = fleet[2]
					paint.cull_mode = BaseMaterial3D.CULL_DISABLED
					paint.emission_enabled = true
					paint.emission = (fleet[2] as Color) * 0.10
				else: paint.albedo_color = Color(0.78, 0.61, 0.46) if paint.albedo_texture != null else (Color(0.10, 0.10, 0.11) if "Cannon" in made.resource_name else Color(0.30, 0.18, 0.10))
				_materials[[made, fleet[2]]] = paint
			part.set_surface_override_material(surface, _materials[[made, fleet[2]]])
