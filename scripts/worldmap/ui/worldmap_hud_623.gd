extends Control
## Presentation-only adapter for approved 623. Existing game commands/state remain authoritative.
const ART := "res://assets/ui/worldmap/confirmed623/"
const SERIF = preload("res://assets/font/noto_serif_kr/NotoSerifKR-Bold.otf")
const REV := ART + "rev625/"
const BODY = preload("res://assets/ui/worldmap/confirmed623/rev625/Pretendard-Bold.otf")
const GOLD := Color("#bb9b5a")
const IVORY := Color("#fff6df")
const TEAL := Color("#122b36")
const RES := ["gold","rice","barley","seafood","wood","iron","horses","silk","salt"]
const RES_KO := ["금","쌀","보리","수산물","목재","철","말","비단","소금"]
var world_map: Node
var nav: Control
var host: Node
var left: Control
var right: Control
var detail: Control
var city_labels := {}
var menus := []
var commands := []
var resource_labels := []
var _was_active := false
var _crest_colors := {}
var _crests: Dictionary = {}
var _crest_textures: Dictionary = {}
var portrait: TextureRect
var nation_crest: TextureRect
var nation_disc: Panel
var monarch: TextureRect
var portrait_frame: Panel
var total_value: Label
var resource_deltas := []
var _scheme_mode := false
var portrait_fade: ShaderMaterial
var _portrait_full := false
var _ruler_art: Texture2D
var _selected_color := GOLD
var nation_name: Label
var ruler: Label
var title: Label
var subtitle: Label
var stats: Label
var turn: Label
var stats_title: Label
var stat_values := []
var stat_headers := []
var legacy_mode := ""
var active := false
var ticker := 0.0
var portrait_key := ""
var hit_city := ""
var sortie_origin := ""
var sortie_hint: Label
var _selected_screen: Variant = null
var _modal_open := false
var _input_shield: Control
var _logical_size := Vector2(1920,1080)
var _layout_scale := 1.0
var _anchor_right: Dictionary = {}
var _anchor_bottom: Dictionary = {}
var _original_ui_layer := 1
var _icon_cache: Dictionary = {}
const FAR_ZOOM := 0.45
func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_TOP_LEFT)
	size=Vector2(1920,1080)
	process_priority = 3000
	_crests = JSON.parse_string(FileAccess.get_file_as_string(ART+"crests.json"))
	_build()
	_input_shield=Control.new()
	_input_shield.mouse_filter=MOUSE_FILTER_STOP
	_input_shield.mouse_force_pass_scroll_events=false
	_input_shield.visible=false
	add_child(_input_shield)
	move_child(_input_shield,0)
	_original_ui_layer=world_map.get_node("WorldMapUI").layer
	for c in get_children():
		if c is Control and c.position.x>=700 and c.position.y<145: _anchor_right[c]=c.position
	for c in [portrait,portrait_frame,title,subtitle,stats]+stat_headers+stat_values:
		_anchor_bottom[c]=c.position

func _update_layout() -> void:
	var viewport_size := get_viewport_rect().size
	_layout_scale=minf(viewport_size.x/1920.0,viewport_size.y/1080.0)
	_logical_size=viewport_size/_layout_scale
	scale=Vector2.ONE*_layout_scale
	size=_logical_size
	var dx := _logical_size.x-1920.0
	var dy := _logical_size.y-1080.0
	for c in _anchor_right:
		c.position.x=_anchor_right[c].x+dx
	for c in _anchor_bottom:
		c.position.y=_anchor_bottom[c].y+dy
	# Actual portrait positions depend on the current texture.
	portrait.position.y=(603 if portrait_frame.visible==false else 745)+dy
	_input_shield.size=_logical_size
	queue_redraw()

# One predicate for all existing menu windows and visible modal controls.
func _has_open_window() -> bool:
	if not legacy_mode.is_empty(): return true
	if nav.menu_router != null and (nav.menu_router.open_menu != &"" or not nav.menu_router.get_center_windows().is_empty()): return true
	if world_map.call("_is_domestic_tech_tree_overlay_open_mvp") or world_map.call("_is_domestic_tech_completion_card_visible"): return true
	for c in world_map.get_node("WorldMapUI").get_children():
		if c is Control and c.is_visible_in_tree() and (c is PanelContainer or c is Panel or c.name in ["PlayerAttackDeploymentPanel","T03BattlePresentation","T05OutcomePresentation"]):
			if c.name not in ["WorldTitlePanel","RightHudDragbar"]: return true
	return false

func _screen_pos(id: String) -> Variant:
	var pos = host.get("adapter").call("city_screen_position",id)
	return pos/_layout_scale if pos != null else null

func _far_view() -> bool:
	var cam = host.get("adapter").get_camera()
	return cam != null and float(cam.zoom)<FAR_ZOOM

func _cached_art(path: String) -> Texture2D:
	if not _icon_cache.has(path): _icon_cache[path]=load(path)
	return _icon_cache[path]

func _crest(faction: String) -> Texture2D:
	if not _crest_textures.has(faction):
		var path := str(_crests.get(faction,""))
		_crest_textures[faction] = load(path) if not path.is_empty() and ResourceLoader.exists(path) else WorldMapCrestCatalog.texture_for_faction(faction)
	return _crest_textures[faction]
func _label(parent: Node, text: String, pos: Vector2, dims: Vector2, sz: int, serif := false) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.size = dims
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", IVORY)
	l.add_theme_color_override("font_shadow_color", Color("#061219"))
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_font_override("font", SERIF if serif else BODY)
	parent.add_child(l)
	return l
func _box(bg: Color, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = GOLD
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	return s
class CircleButton extends Button:
	func _has_point(point: Vector2) -> bool:
		return point.distance_to(size*0.5) <= size.x*0.5
func _art_rect(parent: Node,path: String,at: Vector2,dim: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(path)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.position=at
	t.size=dim
	t.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t
func _icon_button(icon: String, label: String, diameter: float, callback: Callable, red := false) -> Button:
	var b := CircleButton.new()
	b.custom_minimum_size=Vector2.ONE*diameter
	b.size=b.custom_minimum_size
	b.focus_mode=FOCUS_NONE
	b.tooltip_text=label
	for state in ["normal","hover","pressed","disabled","focus"]:
		b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	b.pressed.connect(callback)
	# Independent sibling shadows are painted underneath all discs.
	var shadow := _art_rect(self,REV+"btn_shadow.png",Vector2.ZERO,Vector2.ONE*diameter*2)
	shadow.z_index=-1
	b.set_meta("shadow",shadow)
	var layer := Control.new()
	layer.mouse_filter=MOUSE_FILTER_IGNORE
	layer.size=b.size
	b.add_child(layer)
	_art_rect(layer,REV+("btn_disc_red.png" if red else "btn_disc_teal.png"),Vector2.ONE*-diameter*.5,Vector2.ONE*diameter*2)
	var pattern := _art_rect(layer,ART+"pt_"+icon+".png",Vector2(3,3),Vector2.ONE*(diameter-6))
	pattern.modulate.a=0.24
	var mask_shader := Shader.new()
	mask_shader.code="shader_type canvas_item; void fragment(){ vec4 c=COLOR; c.a*=1.0-smoothstep(0.48,0.5,distance(UV,vec2(0.5))); COLOR=c; }"
	var clip_mask := ShaderMaterial.new()
	clip_mask.shader=mask_shader
	pattern.material=clip_mask
	_art_rect(layer,REV+"btn_rim.png",Vector2.ONE*-diameter*.5,Vector2.ONE*diameter*2)
	var icon_size := 38.0 if diameter>60 else 34.0
	var icon_at := Vector2((diameter-icon_size)*.5,9 if diameter>60 else 10)
	var small_shadow := _art_rect(layer,ART+"ic_"+icon+".png",icon_at+Vector2(0,2),Vector2.ONE*icon_size)
	small_shadow.modulate=Color(0,0,0,.65)
	var blur := Shader.new()
	blur.code="shader_type canvas_item; void fragment(){vec2 p=vec2(0.04);float a=texture(TEXTURE,UV).a*0.4; a+=0.15*(texture(TEXTURE,UV+vec2(p.x,0)).a+texture(TEXTURE,UV-vec2(p.x,0)).a+texture(TEXTURE,UV+vec2(0,p.y)).a+texture(TEXTURE,UV-vec2(0,p.y)).a); COLOR=vec4(0,0,0,a*0.65);}"
	var blur_mat := ShaderMaterial.new()
	blur_mat.shader=blur
	small_shadow.material=blur_mat
	var t := _art_rect(layer,ART+"ic_"+icon+".png",icon_at,Vector2.ONE*icon_size)
	var l := _label(layer,label,Vector2(0,49 if diameter>60 else diameter+1),Vector2(diameter,23),16,true)
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	b.set_meta("pattern",pattern)
	b.set_meta("icon",t)
	b.set_meta("icon_shadow",small_shadow)
	b.set_meta("label",l)
	b.set_meta("layer",layer)
	var disc: TextureRect=layer.get_child(0)
	var disabled_shader := Shader.new()
	disabled_shader.code="shader_type canvas_item; uniform bool gray=false; void fragment(){vec4 c=COLOR; if(gray) c.rgb=vec3(dot(c.rgb,vec3(.299,.587,.114))); COLOR=c;}"
	var disabled_mat := ShaderMaterial.new()
	disabled_mat.shader=disabled_shader
	disc.material=disabled_mat
	b.set_meta("disc_mat",disabled_mat)
	add_child(b)
	return b
func _button_visual(b: Button) -> void:
	var layer: Control=b.get_meta("layer")
	var shadow: TextureRect=b.get_meta("shadow")
	var down := b.button_pressed and not b.disabled
	var still := false # no saved reduce-motion field exists
	if ProjectSettings.has_setting("accessibility/reduce_motion"): still=bool(ProjectSettings.get_setting("accessibility/reduce_motion"))
	layer.position.y=2 if down and not still else 0
	b.get_meta("disc_mat").set_shader_parameter("gray",b.disabled)
	layer.modulate=Color(.52,.52,.52,1) if b.disabled else (Color(1.12,1.12,1.12,1) if b.is_hovered() else Color.WHITE)
	shadow.visible=b.visible
	shadow.size=b.size*(1.84 if down and not still else 2.0)
	shadow.position=b.position+(b.size-shadow.size)*.5
	shadow.modulate.a=.5 if b.disabled else (.8 if down else 1.0)
func _draw() -> void:
	# Soft upper bar transition; menu and lower text backing only.
	for i in range(80):
		var a := float(i)/79.0
		draw_rect(Rect2(400+i*2,0,2,52),Color(.025,.075,.095,.82*a))
		draw_line(Vector2(400+i*2,51),Vector2(402+i*2,51),Color(.73,.60,.34,.8*a),1.5,true)
	draw_rect(Rect2(560,0,_logical_size.x-560,52),Color(.025,.075,.095,.82))
	draw_line(Vector2(560,51),Vector2(_logical_size.x,51),Color(.73,.60,.34,.8),1.5,true)
	draw_polygon(PackedVector2Array([Vector2(1190,52),Vector2(_logical_size.x,52),Vector2(_logical_size.x,205),Vector2(1190,205)]),PackedColorArray([Color(0,0,0,0),Color(.02,.045,.055,.55),Color(0,0,0,0),Color(0,0,0,0)]))
	draw_polygon(PackedVector2Array([Vector2(0,_logical_size.y-200),Vector2(1300,_logical_size.y-200),Vector2(1300,_logical_size.y),Vector2(0,_logical_size.y)]),PackedColorArray([Color(0,0,0,0),Color(0,0,0,0),Color(0,0,0,0),Color(.012,.035,.045,.64)]))
	if not hit_city.is_empty():
		draw_line(Vector2(425,_logical_size.y-101),Vector2(1040,_logical_size.y-101),GOLD,1.5,true)
	if _selected_screen != null:
		var points := PackedVector2Array()
		for i in range(33):
			var a := float(i)*PI/32.0
			points.append(Vector2(_selected_screen)+Vector2(cos(a)*98,sin(a)*36))
		draw_polyline(points,_selected_color,2.0,true)
func _build() -> void:
	nation_disc = Panel.new()
	nation_disc.position = Vector2(22,18)
	nation_disc.size = Vector2(172,172)
	nation_disc.mouse_filter = MOUSE_FILTER_IGNORE
	var ruler_frame := _box(Color("#243236"),100)
	ruler_frame.set_border_width_all(3)
	nation_disc.add_theme_stylebox_override("panel",ruler_frame)
	add_child(nation_disc)
	monarch = _art_rect(nation_disc,REV+"monarch_yi_seong_gye.webp",Vector2(5,5),Vector2(162,162))
	var ruler_crop := monarch.texture.get_image().get_region(Rect2i(0,0,701,701))
	_ruler_art=ImageTexture.create_from_image(ruler_crop)
	var round_shader := Shader.new()
	round_shader.code="shader_type canvas_item; void fragment(){ vec4 c=COLOR; c.a*=1.0-smoothstep(.48,.5,distance(UV,vec2(.5))); COLOR=c; }"
	var round_mask := ShaderMaterial.new()
	round_mask.shader=round_shader
	monarch.material=round_mask
	var badge := Panel.new()
	badge.position = Vector2(150,134)
	badge.size = Vector2(56,56)
	badge.mouse_filter = MOUSE_FILTER_IGNORE
	badge.add_theme_stylebox_override("panel",_box(Color("#24436a"),30))
	add_child(badge)
	nation_crest = TextureRect.new()
	nation_crest.position = Vector2(158,142)
	nation_crest.size = Vector2(40,40)
	nation_crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	nation_crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	nation_crest.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(nation_crest)
	nation_name = _label(self,"",Vector2(222,55),Vector2(300,65),48,true)
	ruler = _label(self,"군주 미설정",Vector2(222,124),Vector2(300,32),21,true)
	_resource_icon("troops",Vector2(724,5),40)
	stats_title = _label(self,"총병력",Vector2(780,1),Vector2(100,17),14)
	total_value = _label(self,"",Vector2(780,18),Vector2(112,30),24)
	for i in range(RES.size()):
		_resource_icon(RES[i],Vector2(900+i*109,7),36)
		resource_labels.append(_label(self,"",Vector2(940+i*109,10),Vector2(72,30),20))
		resource_deltas.append(_label(self,"",Vector2(940+i*109,31),Vector2(72,17),14))
	var ms := [["state","국가","nation"],["mil","군사","military"],["people","인사","personnel"],["envoy","외교","diplomacy"],["trade","교역","trade"],["spy","첩보","intel"],["tech","기술","techtree"],["opt","설정","system"]]
	for i in range(ms.size()):
		var row: Array = ms[i]
		var b := _icon_button(row[0],row[1],54,_menu.bind(row[2]))
		b.position = Vector2(1307+i*76,68)
		menus.append(b)
	portrait = TextureRect.new()
	portrait.position = Vector2(-40,603)
	portrait.size = Vector2(470,627)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = "shader_type canvas_item; uniform bool round_portrait=false; void fragment(){ vec4 c=COLOR; c.a *= round_portrait ? 1.0-smoothstep(.47,.5,distance(UV,vec2(.5))) : (1.0-smoothstep(0.78,1.0,UV.x)) * (1.0-smoothstep(0.88,1.0,UV.y)); COLOR=c; }"
	var fade := ShaderMaterial.new()
	fade.shader=shader
	portrait.material=fade
	portrait_fade=fade
	portrait_frame=Panel.new()
	portrait_frame.position=Vector2(75,730)
	portrait_frame.size=Vector2(300,300)
	portrait_frame.mouse_filter=MOUSE_FILTER_IGNORE
	portrait_frame.add_theme_stylebox_override("panel",_box(Color("#263f49"),150))
	add_child(portrait_frame)
	add_child(portrait)
	title = _label(self,"",Vector2(425,891),Vector2(420,85),54,true)
	subtitle = _label(self,"",Vector2(574,905),Vector2(560,55),21,true)
	stats = _label(self,"",Vector2(425,990),Vector2(950,90),28)
	stats.visible = false
	for i in range(5):
		stat_headers.append(_label(self,["병력","식량","금 보유","민심","장수"][i],Vector2(425+i*124,991),Vector2(120,25),16))
		stat_values.append(_label(self,"",Vector2(425+i*124,1017),Vector2(120,46),28))
	turn = _label(self,"",Vector2(1660,802),Vector2(240,40),24,true)
	turn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sortie_hint = _label(self,"",Vector2(550,150),Vector2(700,40),23,true)
	sortie_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for i in range(4):
		commands.append(_icon_button(["sortie","domestic","people","scheme"][i],["출진","내정","인사","계략"][i],80,_command.bind(i),i==0))
func _resource_icon(id: String, at: Vector2, diameter: float) -> void:
	var t := TextureRect.new()
	t.texture = load(ART+"res_"+id+".png")
	t.position = at
	t.size = Vector2.ONE*diameter
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.mouse_filter = MOUSE_FILTER_IGNORE
	t.tooltip_text = RES_KO[RES.find(id)] if RES.has(id) else "총병력"
	add_child(t)
func _menu(id: String) -> void:
	_scheme_mode = false
	if id == "nation":
		legacy_mode = "" if legacy_mode=="nation" else "nation"
		if nav.menu_router != null: nav.menu_router.close_all()
	elif id == "personnel":
		legacy_mode = "" if legacy_mode=="city" else "city"
		if nav.menu_router != null: nav.menu_router.close_all()
	else:
		legacy_mode = ""
		nav.call("_on_menu_pressed",StringName(id))
func _command(i: int) -> void:
	var marker = world_map.get("selected_city_marker")
	if marker == null: return
	var cid := str(marker.city_id)
	var own := bool(world_map.call("_is_city_owned_by_player_mvp",cid))
	if i==0:
		if own:
			sortie_origin = cid if sortie_origin!=cid else ""
			sortie_hint.text = "출진할 적 성의 이름표를 선택하세요 (출진 재클릭 취소)" if not sortie_origin.is_empty() else ""
		else:
			world_map.call("_on_city_info_attack_requested",cid)
	elif own and i==1:
		_menu("personnel")
	elif own and i==2:
		_menu("personnel")
	elif (own and i==3) or (not own and i==2):
		if own: return
		if nav.menu_router.open_menu == &"intel": nav.menu_router.close_all()
		_menu("intel")
		_scheme_mode=true
	elif i==3:
		_menu("diplomacy")
	else:
		if nav.menu_router.open_menu == &"intel" and _scheme_mode: nav.menu_router.close_all()
		_menu("intel")
func _owner(entry: Dictionary) -> String:
	return str(entry.get("owner_faction_id",entry.get("owner","")))
static func intel_value(panel: Node,cid: String,key: String) -> Variant:
	var intel: Dictionary = panel.call("_get_enemy_city_intel",cid)
	var fields: Array[String] = panel.call("_get_enemy_city_intel_fields",intel)
	var payload: Dictionary = panel.call("_get_enemy_city_intel_payload",intel)
	if panel.call("_has_enemy_intel_payload_for_field",fields,payload,key):
		return payload[key]
	return null
func _count(v: Variant) -> String:
	return "?" if v == null else str(v)
func _process(delta: float) -> void:
	if not is_instance_valid(world_map): return
	host = world_map.get_node_or_null("WorldMap3DHost")
	active = host != null and bool(host.get("active"))
	visible = active
	if not active:
		if _was_active:
			var original_compass := world_map.get_node_or_null("WorldMapUI/TurnEndCompass") as Control
			if original_compass != null: original_compass.call("_layout_compass"); original_compass.scale=Vector2.ONE; original_compass.visible=true
			world_map.get_node("WorldMapUI").layer=_original_ui_layer
			var gather = world_map.get("_spy_gather_info_button")
			if is_instance_valid(gather): gather.visible=true
			_scheme_mode=false
			nav.get_node("TopMenuBar").visible = true
			left.visible = true
			right.visible = true
			var old_canvas := world_map.get_node_or_null("WorldMapCityActionController/CityActionCanvas")
			if old_canvas != null: old_canvas.visible = true
			_was_active = false
		return
	_was_active = true
	# Legacy controls stay available on request; only presentation hidden.
	nav.get_node("TopMenuBar").visible = false
	left.visible = legacy_mode=="nation"
	right.visible = legacy_mode=="city"
	if nav.menu_router != null and nav.menu_router.open_menu == &"":
		detail.visible = false
	var root3d = host.get("adapter").root3d
	if root3d != null and root3d.region_labels != null:
		root3d.region_labels.visible = false
	var old_actions := world_map.get_node_or_null("WorldMapCityActionController/CityActionCanvas")
	if old_actions != null: old_actions.visible = false
	var marker = world_map.get("selected_city_marker")
	var cid := str(marker.city_id) if marker != null else ""
	if cid != hit_city:
		_scheme_mode=false
		hit_city = cid
		legacy_mode = ""
		if nav.menu_router != null and nav.menu_router.open_menu == &"": nav.menu_router.close_all()
	_update_layout()
	_modal_open=_has_open_window()
	world_map.get_node("WorldMapUI").layer=41 if _modal_open else _original_ui_layer
	_input_shield.visible=_modal_open
	_layout_markers(cid)
	_layout_commands(cid,delta)
	for b in menus+commands: _button_visual(b)
	var gather = world_map.get("_spy_gather_info_button")
	if is_instance_valid(gather): gather.visible = not _scheme_mode
	if nav.menu_router.open_menu != &"intel": _scheme_mode=false
	var compass := world_map.get_node_or_null("WorldMapUI/TurnEndCompass") as Control
	if compass != null:
		compass.scale=Vector2.ONE*_layout_scale
		compass.position=get_viewport_rect().size-(compass.size+Vector2(18,14))*_layout_scale
		compass.visible=not _modal_open
		turn.visible=not _modal_open
		turn.position=Vector2(_logical_size.x-18-compass.size.x*.5-turn.size.x*.5,_logical_size.y-14-compass.size.y-32)
	ticker += delta
	if ticker < 0.2: return
	ticker = 0.0
	_refresh(cid)
func _layout_markers(selected: String) -> void:
	var adapter = host.get("adapter")
	if adapter == null: return
	var markers: Dictionary = world_map.get("_city_markers_by_id")
	var faction := str(world_map.call("_get_current_player_faction_id"))
	var far := _far_view()
	var capital := str(world_map.get("_player_state").get("capital_city_id",""))
	var entries := {}
	var ids := markers.keys()
	for id in ids: entries[id]=world_map.call("_get_city_hud_entry",id)
	ids.sort_custom(func(a,b): return _marker_priority(a,selected,faction,capital,entries[a]) > _marker_priority(b,selected,faction,capital,entries[b]))
	var occupied: Array[Rect2]=[]
	for cid in ids:
		# Old flags no longer drawn/clickable; map city selection and new nameplates use same city marker signal.
		var old = adapter.root3d.banners.get(cid)
		if old != null: old.visible = false
		var pos = _screen_pos(cid)
		var b: Button = city_labels.get(cid)
		if b == null:
			b = Button.new()
			b.focus_mode = FOCUS_NONE
			b.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
			b.add_theme_stylebox_override("hover",StyleBoxEmpty.new())
			var plate := Panel.new()
			plate.mouse_filter = MOUSE_FILTER_IGNORE
			plate.add_theme_stylebox_override("panel",_box(Color("#13252f"),5))
			b.add_child(plate)
			var disc := Panel.new()
			disc.mouse_filter = MOUSE_FILTER_IGNORE
			b.add_child(disc)
			var crest := TextureRect.new()
			crest.mouse_filter = MOUSE_FILTER_IGNORE
			crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			disc.add_child(crest)
			var empty := _label(disc,"빈 성",Vector2.ZERO,Vector2(48,48),13,true)
			empty.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			empty.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			var stripe := ColorRect.new()
			stripe.mouse_filter=MOUSE_FILTER_IGNORE
			plate.add_child(stripe)
			_label(plate,"",Vector2.ZERO,Vector2(120,30),18,true)
			b.pressed.connect(_select_city.bind(cid))
			add_child(b)
			move_child(b,0)
			city_labels[cid] = b
		b.visible = not _modal_open and pos != null and Rect2(Vector2(0,52),Vector2(_logical_size.x,_logical_size.y-52)).has_point(pos)
		if not b.visible: continue
		var e: Dictionary = entries[cid]
		if far and _owner(e).is_empty():
			b.hide(); continue
		var plate: Panel = b.get_child(0)
		var disc: Panel = b.get_child(1)
		var crest: TextureRect = disc.get_child(0)
		var l: Label = plate.get_child(1)
		var diameter := (40.0 if cid==selected else 30.0) if far else (66.0 if cid==selected else 48.0)
		disc.size = Vector2.ONE*diameter
		crest.size = Vector2.ONE*(diameter*.80)
		crest.position = Vector2.ONE*(diameter*.10)
		crest.texture = _crest(_owner(e))
		var c := Color("#656d6b")
		if old != null and old._body != null: c = old._body.modulate
		var disc_style := _box(c.darkened(0.25),64)
		disc_style.set_border_width_all(2)
		disc_style.shadow_color=Color("#102027")
		disc_style.shadow_size=2
		disc.add_theme_stylebox_override("panel",disc_style)
		var plate_style := _box(Color("#13252f"),5)
		plate_style.set_border_width_all(0)
		plate.add_theme_stylebox_override("panel",plate_style)
		crest.visible=not _owner(e).is_empty()
		var blank: Label=disc.get_child(1)
		blank.visible=not crest.visible
		blank.size=disc.size
		if cid==selected: _selected_color=GOLD if _owner(e)==faction else c.lightened(.35)
		var troops = e.get("troops") if _owner(e)==faction else intel_value(right,cid,"troops")
		l.text = str(e.get("name",cid)) + (" "+_count(troops) if not _owner(e).is_empty() else "")
		l.add_theme_font_size_override("font_size",23 if cid==selected else 18)
		var w := maxf(86.0,l.get_minimum_size().x+10.0)
		plate.position = Vector2(diameter*.8,(diameter-30)/2)
		plate.size = Vector2(w+diameter*.2,30)
		l.position = Vector2(diameter*.2+4,0)
		l.size = Vector2(w,30)
		var show_plate: bool = not far or cid==selected or _owner(e)==faction or b.is_hovered()
		plate.visible=show_plate
		b.size = Vector2(diameter+w,diameter) if show_plate else Vector2.ONE*diameter
		b.position = pos-Vector2(b.size.x*.5,diameter+((35 if far else 84) if cid==selected else (24 if far else 55)))
		var stripe: ColorRect=plate.get_child(0)
		stripe.color=c
		stripe.position=Vector2(diameter*.2,28)
		stripe.size=Vector2(w,2)
		var bounds := Rect2(b.position,b.size)
		for avoid in [Rect2(0,0,390,196),Rect2(400,0,_logical_size.x-400,55),Rect2(_logical_size.x-650,60,650,95),Rect2(0,_logical_size.y-190,1200,190),Rect2(_logical_size.x-280,_logical_size.y-260,280,260)]:
			if bounds.intersects(avoid): b.visible=false
		if far and b.visible:
			for prev in occupied:
				if bounds.intersects(prev): b.hide(); break
			if b.visible: occupied.append(bounds)

func _marker_priority(id: String,selected: String,faction: String,capital: String,e: Dictionary) -> int:
	return 4 if id==selected else (3 if _owner(e)==faction else (2 if id==capital or bool(e.get("capital",false)) else 1))

func _select_city(cid: String) -> void:
	var m = world_map.get("_city_markers_by_id").get(cid)
	if m == null: return
	if not sortie_origin.is_empty():
		var origin := sortie_origin
		sortie_origin = ""
		sortie_hint.text = ""
		if bool(world_map.call("_is_city_owned_by_player_mvp",cid)) or str(world_map.call("_find_player_attack_source_city",cid)) != origin:
			sortie_hint.text = "선택한 출진성에서 공격할 수 없는 성입니다."
			return
		m.city_selected.emit(m)
		if bool(world_map.call("_can_player_attack_city",cid)):
			world_map.call("_on_city_info_attack_requested",cid)
		else:
			sortie_hint.text = str(world_map.call("_get_player_attack_block_reason",cid))
		return
	m.city_selected.emit(m)
func _layout_commands(cid: String,_delta: float) -> void:
	var pos = _screen_pos(cid) if not cid.is_empty() and not _modal_open and not _far_view() else null
	_selected_screen = pos
	queue_redraw()
	var own := not cid.is_empty() and bool(world_map.call("_is_city_owned_by_player_mvp",cid))
	for i in range(commands.size()):
		var b: Button = commands[i]
		b.disabled = (own and i==3) or (i==0 and not own and (cid.is_empty() or not bool(world_map.call("_can_player_attack_city",cid))))
		b.visible = pos != null and Rect2(200,145,_logical_size.x-420,_logical_size.y-420).has_point(pos) and legacy_mode.is_empty()
		if b.visible:
			b.position = pos + Vector2([-185,-84,36,137][i],[42,97,97,42][i])
			var labels := ["출진","내정","인사","계략"] if own else ["공격","정탐","계략","외교"]
			var icons := ["sortie","domestic","people","scheme"] if own else ["sortie","spy","scheme","envoy"]
			b.tooltip_text = labels[i]
			b.get_meta("label").text = labels[i]
			b.get_meta("pattern").texture = _cached_art(ART+"pt_"+icons[i]+".png")
			b.get_meta("icon").texture = _cached_art(ART+"ic_"+icons[i]+".png")
			b.get_meta("icon_shadow").texture = b.get_meta("icon").texture
			b.disabled = (own and i==3) or (i==0 and not own and not bool(world_map.call("_can_player_attack_city",cid)))
			if own and i==3: b.tooltip_text="계략: 우리 성에 적용할 첩보 공작 없음"
func _refresh(cid: String) -> void:
	var faction := str(world_map.call("_get_current_player_faction_id"))
	nation_name.text = str(world_map.call("_format_faction_label",faction))
	nation_crest.texture = _crest(faction)
	monarch.texture=_ruler_art if faction=="player" else _crest(faction)
	ruler.text="군주 이성계" if faction=="player" else ""
	var ruler_style := _box(Color("#732b29") if faction=="player" else Color("#243236"),100)
	ruler_style.set_border_width_all(3)
	ruler_style.shadow_color=GOLD.darkened(.35)
	ruler_style.shadow_size=3
	nation_disc.add_theme_stylebox_override("panel",ruler_style)
	var stock: Dictionary = world_map.call("_get_player_national_resource_stock_mvp")
	var pstate: Dictionary = world_map.get("_player_state")
	var d: Dictionary = pstate.get("last_domestic_apply_result",{}).get("resource_delta",{})
	var total := 0
	for id in world_map.get("_city_markers_by_id"):
		var e: Dictionary = world_map.call("_get_city_hud_entry",id)
		if _owner(e)==faction: total += int(e.get("troops",0))
	total_value.text = str(total)
	for i in range(RES.size()):
		resource_labels[i].text = str(int(stock.get(RES[i],0)))
		resource_labels[i].position.y=1 if d.has(RES[i]) else 10
		resource_deltas[i].text=("%+d" % int(d[RES[i]])) if d.has(RES[i]) else ""
	var n := int(pstate.get("turn_number",1))
	var calendar: Dictionary = world_map.call("_ensure_world_calendar_service").get_calendar(n)
	turn.text = "%s · %d턴" % [calendar.get("season_label",""),n]
	var compass := world_map.get_node_or_null("WorldMapUI/TurnEndCompass") as Control
	
	if cid.is_empty():
		title.text=""; subtitle.text=""; stats.text=""; portrait.texture=null; portrait_frame.visible=false; portrait_key=""
		for label in stat_values+stat_headers: label.visible=false
		return
	var e: Dictionary = world_map.call("_get_city_hud_entry",cid)
	var own := _owner(e)==faction
	var g = e.get("governor_id") if own else intel_value(right,cid,"governor")
	var troop = e.get("troops") if own else intel_value(right,cid,"troops")
	var food = int(world_map.call("_get_city_supply_resource_amount",cid,"rice")) + int(world_map.call("_get_city_supply_resource_amount",cid,"barley")) + int(world_map.call("_get_city_supply_resource_amount",cid,"seafood")) if own else null
	var gold = world_map.call("_get_city_supply_resource_amount",cid,"gold") if own else null
	if not own:
		var intel: Dictionary = right.call("_get_enemy_city_intel",cid)
		var payload: Dictionary = right.call("_get_enemy_city_intel_payload",intel)
		var res = intel_value(right,cid,"resources")
		var unknown: Array = payload.get("unknown_fields",[])
		if res is Dictionary and payload.has("observed_turn"):
			if res.has("rice") and res.has("barley") and res.has("seafood") and not unknown.has("resources.rice") and not unknown.has("resources.barley") and not unknown.has("resources.seafood"):
				food = int(res["rice"])+int(res["barley"])+int(res["seafood"])
			if res.has("gold") and not unknown.has("resources.gold"):
				gold = int(res["gold"])
	var support = e.get("publicSupport",e.get("domestic_seed",{}).get("publicSupport")) if own else intel_value(right,cid,"publicSupport")
	var heroes = e.get("stationed_hero_ids",[]) if own else intel_value(right,cid,"heroes")
	title.text=str(e.get("name",cid))
	subtitle.position.x = 425+title.get_minimum_size().x+20
	var hero: Dictionary = world_map.call("_get_hero_entry",str(g)) if g != null and not str(g).is_empty() else {}
	subtitle.text=("" if own else str(world_map.call("_format_faction_label",_owner(e)))+" · ")+"태수 "+str(hero.get("name", "미설정" if own else "?"))
	if own: subtitle.text += "\n"+("수도 · 직할" if cid==str(pstate.get("capital_city_id","")) else "소유 도시")
	if not own:
		var record: Dictionary = right.call("_get_enemy_city_intel",cid)
		subtitle.text += " · 정탐 필요" if record.is_empty() else " · %d턴 관측" % int(record.get("turn",0))
		var origin := str(world_map.call("_find_player_attack_source_city",cid))
		if not origin.is_empty():
			var source: Dictionary = world_map.call("_get_city_hud_entry",origin)
			subtitle.text += "\n출진 가능: %s · 병력 %s" % [source.get("name",origin),str(source.get("troops","?"))]
	var values := [_count(troop),_count(food),_count(gold),_count(support),str(heroes.size()) if heroes is Array else "?"]
	stats.text="병력 %s     식량 %s     금 보유 %s     민심 %s     장수 %s" % values
	for i in range(5):
		stat_headers[i].visible=true
		stat_values[i].visible=true
		stat_values[i].text=values[i]+("명" if i==4 and values[i]!="?" else "")
	var key := str(g)+":"+_owner(e)
	if key!=portrait_key:
		portrait_key=key
		var path := REV+"governor_"+str(g)+".webp"
		var full := ResourceLoader.exists(path)
		portrait_fade.set_shader_parameter("round_portrait",not full)
		portrait_frame.visible=not full
		if not full:
			var crest_bg := _selected_color.darkened(.65)
			crest_bg.a=.7
			portrait_frame.add_theme_stylebox_override("panel",_box(crest_bg,150))
		portrait.position=Vector2(-40,603) if full else Vector2(90,745)
		portrait.size=Vector2(470,627) if full else (Vector2(250,250) if hero.is_empty() else Vector2(270,270))
		portrait.texture=load(path) if full else (WorldMapHeroPortraitHelper.load_hero_portrait_texture(hero) if not hero.is_empty() else _crest(_owner(e)))
		if full:
			portrait_frame.visible=false
		portrait.modulate.a=1.0 if full or own else .75
