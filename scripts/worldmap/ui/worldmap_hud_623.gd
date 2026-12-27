extends Control
## Presentation-only adapter for approved 623. Existing game commands/state remain authoritative.
const ART := "res://assets/ui/worldmap/confirmed623/"
const SERIF = preload("res://assets/font/noto_serif_kr/NotoSerifKR-Bold.otf")
const REV := ART + "rev625/"
const CRAFT := "res://assets/ui/worldmap/crafted/"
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
var _crests: Dictionary = {}
var _crest_textures: Dictionary = {}
var _medal_ground: StyleBoxTexture
var portrait: TextureRect
var nation_crest: TextureRect
var nation_badge: Panel
var portrait_ring: TextureRect
var nation_disc: Panel
var monarch: TextureRect
var portrait_frame: Panel
var total_value: Label
var resource_deltas := []
var _scheme_mode := false
var portrait_fade: ShaderMaterial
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
var invasion_window: Control
var sea_marks: Node3D # whose sea it is (map3d/worldmap_sea_marks.gd)
var sea_labels := {} # sea key -> Control
var port_labels := {} # city id -> Button on its harbour
var _sea_slot := 1.0
var active := false
var ticker := 0.0
var portrait_key := ""
var hit_city := ""
var sortie_origin := ""
var sortie_hint: Label
var _selected_screen: Variant = null
var _modal_open := false
var _input_shield: Control
var _side_menu := false
var _target_hint := ""
# UI-session only: never add temporary menu target metadata to game saves.
var _temporary_origin := ""
var _temporary_target := ""
var _temporary_menu: StringName = &""
var _temporary_selection_emitting := false
var military_window: Control
var diplomacy_window: Control
var trade_window: Control
var tech_window: Control
var intel_window: Control
var personnel_window: Control
var nation_window: Control
var _nation_was_open := false
var nation_map_overlay: Control
var nation_map_labels := {}
var _nation_terrain_mat: ShaderMaterial
var _nation_border_slot := 0.0
var _nation_hidden_nodes: Dictionary = {}
var _nation_map_layout_key := []
var _nation_screen_owners: Dictionary = {}
var _logical_size := Vector2(1920,1080)
var _layout_scale := 1.0
var _anchor_right: Dictionary = {}
var _anchor_bottom: Dictionary = {}
var _original_ui_layer := 1
var _icon_cache: Dictionary = {}
const FAR_ZOOM := 0.45
func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(PRESET_TOP_LEFT)
	size=Vector2(1920,1080)
	process_priority = 3000
	_crests = JSON.parse_string(FileAccess.get_file_as_string(ART+"crests.json"))
	_build()
	if nav.menu_router != null:
		nav.menu_router.menu_closing.connect(_on_menu_closing)
		nav.menu_router.city_selection_observed.connect(_on_city_selection_observed)
	nation_window=preload("res://scripts/worldmap/ui/worldmap_nation_window_640.gd").new()
	nation_window.hud=self; nation_window.world_map=world_map
	add_child(nation_window)
	nation_map_overlay=Control.new();nation_map_overlay.name="NationMapOverlay";nation_map_overlay.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(nation_map_overlay);move_child(nation_map_overlay,nation_window.get_index());nation_map_overlay.hide()
	military_window=preload("res://scripts/worldmap/ui/worldmap_military_window_640.gd").new()
	military_window.hud=self;military_window.world_map=world_map;add_child(military_window)
	personnel_window=preload("res://scripts/worldmap/ui/worldmap_personnel_window_640.gd").new()
	personnel_window.hud=self;personnel_window.world_map=world_map;add_child(personnel_window)
	diplomacy_window=preload("res://scripts/worldmap/ui/worldmap_diplomacy_window_640.gd").new()
	diplomacy_window.hud=self;diplomacy_window.world_map=world_map;add_child(diplomacy_window)
	trade_window=preload("res://scripts/worldmap/ui/worldmap_trade_window_640.gd").new()
	trade_window.hud=self;trade_window.world_map=world_map;add_child(trade_window)
	tech_window=preload("res://scripts/worldmap/ui/worldmap_tech_window_640.gd").new()
	tech_window.hud=self;tech_window.world_map=world_map;add_child(tech_window)
	intel_window=preload("res://scripts/worldmap/ui/worldmap_spy_window_640.gd").new()
	intel_window.hud=self;intel_window.world_map=world_map;add_child(intel_window)
	invasion_window=preload("res://scripts/worldmap/ui/worldmap_invasion_window_640.gd").new()
	invasion_window.hud=self;invasion_window.world_map=world_map;add_child(invasion_window)
	_input_shield=MarkerShield.new()
	_input_shield.hud = self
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
	# The HUD is laid out for 1080p and enlarged as a whole. Letters must be drawn at the real size, not enlarged pictures of 1080p ones.
	get_viewport().oversampling_override=maxf(_layout_scale,1.0)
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
	if not legacy_mode.is_empty() or invasion_window.visible: return true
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

## The crafted medallion of a faction: colour, engraved ground and raised crest in one picture. null = no picture yet.
func crest_medal(faction: String) -> Texture2D:
	var path := CRAFT+"crest_"+faction+".png"
	return _cached_art(path) if not faction.is_empty() and ResourceLoader.exists(path) else null

## Puts a faction's medallion on a round panel. Without a medallion the panel keeps its own colour and the flat crest.
func dress_crest(disc: Panel, crest: TextureRect, faction: String, diameter: float) -> void:
	var medal := crest_medal(faction)
	crest.texture = medal if medal != null else _crest(faction)
	crest.size = Vector2.ONE*diameter*(1.04 if medal != null else .80)
	crest.position = Vector2.ONE*diameter*(-.02 if medal != null else .10)
	if medal != null:
		if _medal_ground == null:
			_medal_ground = StyleBoxTexture.new()
			_medal_ground.texture = _cached_art(CRAFT+"disc_shadow.png")
		var ground := disc.get_theme_stylebox("panel") as StyleBoxTexture
		if ground == null: ground = _medal_ground.duplicate()
		ground.set_expand_margin_all(diameter*.5)
		disc.add_theme_stylebox_override("panel",ground)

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
	s.corner_detail=clampi(6+radius/4,8,32)   # a round frame needs many short edges or its curve looks broken on a large monitor
	return s
class MarkerShield extends Control:
	var hud: Control
	func _has_point(point: Vector2) -> bool:
		if hud != null and hud._side_menu:
			var screen_point := get_global_transform() * point
			for marker in hud.city_labels.values():
				if marker.visible and marker.get_global_rect().has_point(screen_point):
					return false
		return Rect2(Vector2.ZERO,size).has_point(point)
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
	var shadow := _art_rect(self,CRAFT+"disc_shadow.png",Vector2.ZERO,Vector2.ONE*diameter*2)
	shadow.z_index=-1
	b.set_meta("shadow",shadow)
	var layer := Control.new()
	layer.mouse_filter=MOUSE_FILTER_IGNORE
	layer.size=b.size
	b.add_child(layer)
	var face := _art_rect(layer,CRAFT+"btn_"+icon+("_red" if red else "")+".png",Vector2.ZERO,Vector2.ONE*diameter)
	var l := _label(layer,label,Vector2(-diameter*.25,diameter+1),Vector2(diameter*1.5,23),17 if diameter>60 else 16,true)
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	b.set_meta("face",face)
	b.set_meta("label",l)
	b.set_meta("layer",layer)
	var disabled_shader := Shader.new()
	disabled_shader.code="shader_type canvas_item; uniform bool gray=false; void fragment(){vec4 c=COLOR; if(gray) c.rgb=vec3(dot(c.rgb,vec3(.299,.587,.114))); COLOR=c;}"
	var disabled_mat := ShaderMaterial.new()
	disabled_mat.shader=disabled_shader
	face.material=disabled_mat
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
	if legacy_mode=="nation":
		draw_rect(Rect2(0,0,820,195),Color(.018,.044,.057,.93))
		draw_polygon(PackedVector2Array([Vector2(820,0),Vector2(1115,0),Vector2(1115,195),Vector2(820,195)]),PackedColorArray([Color(.018,.044,.057,.93),Color(.018,.044,.057,0),Color(.018,.044,.057,0),Color(.018,.044,.057,.93)]))
	# Soft upper bar transition; menu and lower text backing only.
	for i in range(80):
		var a := float(i)/79.0
		draw_rect(Rect2(400+i*2,0,2,52),Color(.025,.075,.095,.82*a))
		draw_line(Vector2(400+i*2,51),Vector2(402+i*2,51),Color(.73,.60,.34,.8*a),1.5,true)
	draw_rect(Rect2(560,0,_logical_size.x-560,52),Color(.025,.075,.095,.82))
	draw_line(Vector2(560,51),Vector2(_logical_size.x,51),Color(.73,.60,.34,.8),1.5,true)
	draw_polygon(PackedVector2Array([Vector2(1190,52),Vector2(_logical_size.x,52),Vector2(_logical_size.x,205),Vector2(1190,205)]),PackedColorArray([Color(0,0,0,0),Color(.02,.045,.055,.55),Color(0,0,0,0),Color(0,0,0,0)]))
	draw_polygon(PackedVector2Array([Vector2(0,_logical_size.y-200),Vector2(1300,_logical_size.y-200),Vector2(1300,_logical_size.y),Vector2(0,_logical_size.y)]),PackedColorArray([Color(0,0,0,0),Color(0,0,0,0),Color(0,0,0,0),Color(.012,.035,.045,.64)]))
	if not hit_city.is_empty() and legacy_mode!="nation" and not invasion_window.visible:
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
	ruler_frame.set_border_width_all(0)
	nation_disc.add_theme_stylebox_override("panel",ruler_frame)
	add_child(nation_disc)
	monarch = _art_rect(nation_disc,REV+"monarch_yi_seong_gye.webp",Vector2(5,5),Vector2(162,162))
	var ruler_image := monarch.texture.get_image()
	ruler_image.clear_mipmaps()
	var ruler_crop := ruler_image.get_region(Rect2i(0,0,701,701))
	ruler_crop.generate_mipmaps()
	_ruler_art=ImageTexture.create_from_image(ruler_crop)
	var round_shader := Shader.new()
	round_shader.code="shader_type canvas_item; void fragment(){ vec4 c=COLOR; float d=distance(UV,vec2(.5)); float w=max(fwidth(d),.0005); c.a*=1.0-smoothstep(.494-w,.494+w,d); COLOR=c; }"
	var round_mask := ShaderMaterial.new()
	round_mask.shader=round_shader
	monarch.material=round_mask
	_art_rect(nation_disc,CRAFT+"ring.png",Vector2(-2,-2),Vector2(176,176))
	nation_badge = Panel.new()
	nation_badge.position = Vector2(148,132)
	nation_badge.size = Vector2(60,60)
	nation_badge.mouse_filter = MOUSE_FILTER_IGNORE
	nation_badge.add_theme_stylebox_override("panel",_box(Color("#24436a"),30))
	add_child(nation_badge)
	nation_crest = TextureRect.new()
	nation_crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	nation_crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	nation_crest.mouse_filter = MOUSE_FILTER_IGNORE
	nation_badge.add_child(nation_crest)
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
		b.set_meta("sfx_id",_open_sound)
		b.button_down.connect(func():_heard_mode=legacy_mode)
		menus.append(b)
	portrait = TextureRect.new()
	portrait.position = Vector2(-40,603)
	portrait.size = Vector2(470,627)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = "shader_type canvas_item; uniform bool round_portrait=false; void fragment(){ vec4 c=COLOR; float d=distance(UV,vec2(.5)); float w=max(fwidth(d),.0005); c.a *= round_portrait ? 1.0-smoothstep(.494-w,.494+w,d) : (1.0-smoothstep(0.78,1.0,UV.x)) * (1.0-smoothstep(0.88,1.0,UV.y)); COLOR=c; }"
	var fade := ShaderMaterial.new()
	fade.shader=shader
	portrait.material=fade
	portrait_fade=fade
	portrait_frame=Panel.new()
	portrait_frame.position=Vector2(107,747)
	portrait_frame.size=Vector2(266,266)
	portrait_frame.mouse_filter=MOUSE_FILTER_IGNORE
	portrait_frame.add_theme_stylebox_override("panel",_box(Color("#263f49"),150))
	add_child(portrait_frame)
	add_child(portrait)
	portrait_ring=_art_rect(portrait,CRAFT+"ring.png",Vector2.ZERO,Vector2.ONE)
	portrait_ring.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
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
		commands[i].set_meta("sfx_id",_open_sound)
		commands[i].button_down.connect(func():_heard_mode=legacy_mode)
func _resource_icon(id: String, at: Vector2, diameter: float) -> void:
	var t := TextureRect.new()
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE   # before the size, or the picture's own size wins
	t.texture = load(CRAFT+"res_"+id+".png")
	t.position = at
	t.size = Vector2.ONE*diameter
	t.mouse_filter = MOUSE_FILTER_IGNORE
	t.tooltip_text = RES_KO[RES.find(id)] if RES.has(id) else "총병력"
	add_child(t)
## The sound of the window this press has just opened ("" = none opened: the common click). Asked after the press.
var _heard_mode := ""   # the window that was open when the button went down
func _open_sound() -> String:
	var opened := legacy_mode if legacy_mode!=_heard_mode else ""
	return str({"diplomacy":"open_diplomacy","intel_native":"open_spy","trade_native":"open_trade","tech_native":"open_domestic","personnel":"open_personnel"}.get(opened,""))
func _menu(id: String,city_scope:=false) -> void:
	if legacy_mode=="tech_native" and id!="techtree":_close_tech_window()
	_scheme_mode = false
	_target_hint = ""
	# Restore an auto target BEFORE opening another menu, not one frame later.
	if legacy_mode=="military" and id!="military":_close_military_window()
	if legacy_mode in ["personnel","city"] and id!="personnel":_close_personnel_window()
	# A press on the same menu is a close; the router handles that synchronously.
	if nav.menu_router.open_menu in [&"diplomacy",&"intel",&"trade"] and nav.menu_router.open_menu != StringName(id):
		nav.menu_router.close_all()
	if id in ["diplomacy","intel"] and nav.menu_router.open_menu != StringName(id):
		var selected := str(world_map.get("selected_city_id"))
		var entry: Dictionary = world_map.call("_get_city_hud_entry", selected)
		if _owner(entry).is_empty() or bool(world_map.call("_is_city_owned_by_player_mvp",selected)):
			var candidates: Array = []
			var sources: Array = world_map.get("_city_markers_by_id").keys()
			if sources.has(selected):
				sources.erase(selected)
				sources.push_front(selected)
			for source in sources:
				if not bool(world_map.call("_is_city_owned_by_player_mvp",str(source))): continue
				for target in world_map.call("_get_city_neighbors_mvp",str(source)):
					var target_entry: Dictionary = world_map.call("_get_city_hud_entry",str(target))
					if not _owner(target_entry).is_empty() and not bool(world_map.call("_is_city_owned_by_player_mvp",str(target))) and not candidates.has(target):
						candidates.append(target)
			if candidates.is_empty() or selected.is_empty() or not world_map.get("_city_markers_by_id").has(selected):
				_target_hint = "외국 성을 지도에서 선택하세요."
			else:
				_temporary_origin=selected
				_temporary_target=str(candidates[0])
				_temporary_menu=StringName(id)
				_emit_temporary_selection(_temporary_target)
	if id=="military":
		if legacy_mode=="military":
			_close_military_window()
		else:
			if nav.menu_router!=null:nav.menu_router.close_all()
			_select_temporary_military_city()
			legacy_mode="military"
			military_window.call("begin",_logical_size)
	elif id == "diplomacy":
		if nav.menu_router.open_menu==&"diplomacy":
			nav.menu_router.close_all()
		else:
			legacy_mode="diplomacy"
			nav.call("_on_menu_pressed",&"diplomacy")
			# The router retains its established close/target signals. Only its
			# old side panel is hidden while the native window is visible.
			detail.hide()
			diplomacy_window.call("begin",_logical_size)
	elif id == "intel":
		if nav.menu_router.open_menu==&"intel":nav.menu_router.close_all()
		else:
			legacy_mode="intel_native"
			nav.call("_on_menu_pressed",&"intel")
			detail.hide()
			intel_window.call("begin",_logical_size)
	elif id == "trade":
		if nav.menu_router.open_menu==&"trade":nav.menu_router.close_all()
		else:
			_select_temporary_military_city(&"trade")
			legacy_mode="trade_native"
			nav.call("_on_menu_pressed",&"trade")
			world_map.call("_close_manual_trade_order_panel");world_map.call("_close_internal_trade_transfer_panel");detail.hide()
			trade_window.call("begin",_logical_size)
	elif id == "techtree":
		if legacy_mode=="tech_native":_close_tech_window()
		else:
			if nav.menu_router!=null:nav.menu_router.close_all()
			legacy_mode="tech_native";tech_window.call("begin",_logical_size,city_scope)
	elif id == "nation":
		_close_military_window()
		legacy_mode = "" if legacy_mode in ["nation","nation_legacy"] else "nation"
		if nav.menu_router != null: nav.menu_router.close_all()
	elif id == "personnel":
		_close_military_window()
		if legacy_mode in ["personnel","city"]:
			_close_personnel_window()
		else:
			if nav.menu_router != null: nav.menu_router.close_all()
			_select_temporary_military_city(&"personnel")
			legacy_mode="personnel"
			personnel_window.call("begin",_logical_size)
	else:
		_close_military_window()
		legacy_mode = ""
		nav.call("_on_menu_pressed",StringName(id))
func _clear_temporary_selection() -> void:
	_temporary_origin="";_temporary_target="";_temporary_menu=&""
func _emit_temporary_selection(cid: String) -> void:
	var marker = world_map.get("_city_markers_by_id").get(cid)
	if marker==null:return
	# No sortie click interpretation: this is a presentation-only menu target.
	_temporary_selection_emitting=true
	GameAudio.quietly(marker.city_selected.emit.bind(marker))
	_temporary_selection_emitting=false
func _on_city_selection_observed(_marker: Node) -> void:
	if not _temporary_selection_emitting:
		# In particular clicking the SAME auto-selected emblem explicitly adopts it.
		_clear_temporary_selection()
		_target_hint=""
func _on_menu_closing(id: StringName) -> void:
	if id==&"trade" and legacy_mode=="trade_native":
		trade_window.call("finish");legacy_mode="";portrait_key=""
	if id==&"intel" and legacy_mode=="intel_native":
		intel_window.call("finish");legacy_mode="";portrait_key=""
	if id==&"diplomacy" and legacy_mode=="diplomacy":
		diplomacy_window.call("finish");legacy_mode="";portrait_key=""
	if id!=_temporary_menu or _temporary_origin.is_empty():return
	var origin:=_temporary_origin
	var selected:=str(world_map.get("selected_city_id"))
	var target:=_temporary_target
	_clear_temporary_selection()
	if selected==target: _emit_temporary_selection(origin)

func _select_temporary_military_city(menu: StringName = &"military") -> void:
	var selected:=str(world_map.get("selected_city_id"))
	if not selected.is_empty() and bool(world_map.call("_is_city_owned_by_player_mvp",selected)):return
	var capital:=str(world_map.get("_player_state").get("capital_city_id",""))
	if capital.is_empty() or not bool(world_map.call("_is_city_owned_by_player_mvp",capital)):
		var owned:Array=world_map.call("_get_player_city_ids_for_national_stock_mvp")
		capital=str(owned[0]) if not owned.is_empty() else ""
	if capital.is_empty() or not world_map.get("_city_markers_by_id").has(capital):return
	if not selected.is_empty() and world_map.get("_city_markers_by_id").has(selected):
		_temporary_origin=selected;_temporary_target=capital;_temporary_menu=menu
	_emit_temporary_selection(capital)

func _close_diplomacy_window() -> void:
	if legacy_mode=="diplomacy":
		if nav.menu_router.open_menu==&"diplomacy":nav.menu_router.close_all()
		else:
			_on_menu_closing(&"diplomacy")
			diplomacy_window.call("finish");legacy_mode="";portrait_key=""
func _open_legacy_diplomacy() -> void:
	if legacy_mode=="diplomacy" and nav.menu_router.open_menu==&"diplomacy":
		diplomacy_window.call("finish")
		legacy_mode=""
		nav.menu_router.call("_show_city_detail_panel")
func _close_intel_window() -> void:
	if legacy_mode=="intel_native":
		if nav.menu_router.open_menu==&"intel":nav.menu_router.close_all()
		else:
			_on_menu_closing(&"intel")
			intel_window.call("finish");legacy_mode="";portrait_key=""
func _open_legacy_intel() -> void:
	if legacy_mode=="intel_native" and nav.menu_router.open_menu==&"intel":
		intel_window.call("finish")
		legacy_mode=""
		nav.menu_router.call("_show_city_detail_panel")
func _close_tech_window() -> void:
	if legacy_mode=="tech_native":
		tech_window.call("finish");legacy_mode="";portrait_key=""
func _open_legacy_tech() -> void:
	if legacy_mode=="tech_native":
		var tid:=str(tech_window.selected_tech);var cid:=str(tech_window._context_city())
		_close_tech_window();nav.call("_on_menu_pressed",&"techtree")
		world_map.call("_ensure_domestic_tech_tree_presentation_controller").call("_set_selected_domestic_tech_for_inspector_mvp",tid,cid)
func _close_trade_window() -> void:
	if legacy_mode=="trade_native":
		if nav.menu_router.open_menu==&"trade":nav.menu_router.close_all()
		else:_on_menu_closing(&"trade")
func _open_legacy_trade() -> void:
	if legacy_mode=="trade_native" and nav.menu_router.open_menu==&"trade":
		trade_window.call("finish");legacy_mode=""
		world_map.set("_selected_city_detail_tab","internal-trade" if trade_window.internal else "external-trade")
		nav.menu_router.call("_show_city_detail_panel")
		if trade_window.internal:world_map.call("_open_internal_trade_transfer_panel",trade_window.city_id)
		else:world_map.call("_open_manual_trade_order_panel")
func _close_military_window() -> void:
	if legacy_mode=="military":
		_on_menu_closing(&"military")
		legacy_mode=""
		military_window.call("finish")
		portrait_key=""
func _close_personnel_window() -> void:
	if legacy_mode in ["personnel","city"]:
		_on_menu_closing(&"personnel")
		legacy_mode=""
		personnel_window.call("finish")
		portrait_key=""
func _open_legacy_personnel() -> void:
	if legacy_mode=="personnel":
		personnel_window.call("finish")
		legacy_mode="city"
func _close_nation_window() -> void:
	if legacy_mode in ["nation","nation_legacy"]: legacy_mode=""
func _open_legacy_nation() -> void:
	legacy_mode="nation_legacy"
func _input(event: InputEvent) -> void:
	if active and legacy_mode=="nation_legacy" and event.is_action_pressed("ui_cancel"):
		_close_nation_window();get_viewport().set_input_as_handled()
	if active and legacy_mode=="city" and event.is_action_pressed("ui_cancel"):
		var interior:=world_map.get_node_or_null("WorldMapCityInteriorController")
		if not is_instance_valid(interior) or not bool(interior.call("is_open")):
			_close_personnel_window();get_viewport().set_input_as_handled()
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
		_menu("techtree",true)
	elif own and i==2:
		_menu("personnel")
	elif (own and i==3) or (not own and i==2):
		if own: return
		if nav.menu_router.open_menu == &"intel": nav.menu_router.close_all()
		_menu("intel")
		_open_legacy_intel()
		_scheme_mode=true
	elif i==3:
		_menu("diplomacy")
	else:
		if nav.menu_router.open_menu == &"intel" and _scheme_mode: nav.menu_router.close_all()
		_menu("intel")
		_open_legacy_intel()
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
	if active:
		var loaded = host.get("adapter").root3d if host.get("adapter") != null else null
		active = loaded != null and "region_labels" in loaded
	visible = active
	if not active:
		if _was_active:
			nation_window.hide();invasion_window.finish();nation_map_overlay.hide();_clear_nation_border();_restore_nation_map_nodes();_close_military_window();_close_personnel_window();_close_diplomacy_window();_close_intel_window();_close_trade_window();_close_tech_window();legacy_mode="";_nation_was_open=false
			var original_compass := world_map.get_node_or_null("WorldMapUI/TurnEndCompass") as Control
			if original_compass != null: original_compass.call("_layout_compass"); original_compass.scale=Vector2.ONE; original_compass.visible=true
			world_map.get_node("WorldMapUI").layer=_original_ui_layer
			var spy_button = world_map.get("_spy_gather_info_button")
			if is_instance_valid(spy_button): spy_button.visible=true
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
	left.visible = legacy_mode=="nation_legacy"
	var show_personnel := legacy_mode=="city"
	if show_personnel and not right.visible:
		var scroller := right.get_node_or_null("MarginContainer") as ScrollContainer
		if scroller != null:
			var roster := scroller.get_node_or_null("Content/GarrisonCard") as Control
			if roster != null: scroller.call_deferred("ensure_control_visible",roster)
	right.visible = show_personnel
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
		if legacy_mode not in ["nation","nation_legacy","military","personnel","diplomacy","intel_native","trade_native","tech_native"]: legacy_mode = ""
		if nav.menu_router != null and nav.menu_router.open_menu == &"": nav.menu_router.close_all()
	_update_layout()
	# An invasion is answered before anything else: it closes the other windows and holds the turn button anyway.
	var invasion_open:bool=invasion_window.wanted()
	if invasion_open:
		if not legacy_mode.is_empty(): legacy_mode=""
		if nav.menu_router.open_menu!=&"":nav.menu_router.close_all()
		invasion_window.synchronize(_logical_size)
	elif invasion_window.visible:invasion_window.finish()
	_modal_open=_has_open_window()
	_side_menu = nav.menu_router != null and nav.menu_router.open_menu in [&"diplomacy",&"intel",&"trade"] and not world_map.call("_is_domestic_tech_tree_overlay_open_mvp") and legacy_mode not in ["diplomacy","intel_native","trade_native"]
	if legacy_mode=="nation_legacy":
		left.position.x = minf(410.0*_layout_scale, get_viewport_rect().size.x-left.size.x-12.0)
		left.position.y = 165.0*_layout_scale
	if legacy_mode=="city":
		# The compact legacy panel normally begins at y=59; the approved top
		# menu sits there at 720p. Keep the personnel panel below those buttons.
		var top := 160.0*_layout_scale
		var available := get_viewport_rect().size.y-top-12.0
		var body := right.get_node_or_null("MarginContainer") as ScrollContainer
		if body != null:
			var frame := right.get_theme_stylebox(&"panel").get_minimum_size().y
			body.custom_minimum_size.y = minf(body.custom_minimum_size.y,maxf(96.0,available-frame))
			right.size.y = minf(right.size.y,available)
		right.position.y = top
	if nav.menu_router.open_menu==&"diplomacy":
		var hint: Label=world_map.get("city_detail_hint_label")
		if hint != null:
			hint.text=hint.text.replace("PLAYER",str(world_map.call("_format_faction_label",str(world_map.call("_get_current_player_faction_id")))))
	if not _target_hint.is_empty() and nav.menu_router.open_menu in [&"diplomacy",&"intel"]:
		var hint: Label=world_map.get("city_detail_hint_label")
		if hint != null: hint.text=_target_hint
	world_map.get_node("WorldMapUI").layer=41 if _modal_open else _original_ui_layer
	_input_shield.visible=_modal_open
	var nation_open:=legacy_mode=="nation"
	var military_open:=legacy_mode=="military"
	var personnel_open:=legacy_mode=="personnel"
	var diplomacy_open:bool=legacy_mode=="diplomacy" and nav.menu_router.open_menu==&"diplomacy"
	var intel_open:bool=legacy_mode=="intel_native" and nav.menu_router.open_menu==&"intel"
	var tech_open:=legacy_mode=="tech_native"
	if tech_open:tech_window.call("synchronize",_logical_size)
	elif tech_window.visible:tech_window.call("finish")
	var trade_open:bool=legacy_mode=="trade_native" and nav.menu_router.open_menu==&"trade"
	if trade_open:
		detail.hide();trade_window.call("synchronize",_logical_size)
	elif trade_window.visible:
		_on_menu_closing(&"trade");trade_window.call("finish")
	if intel_open:
		detail.hide()
		intel_window.call("synchronize",_logical_size)
	elif intel_window.visible:
		_on_menu_closing(&"intel");intel_window.call("finish")
		if nav.menu_router.open_menu==&"intel":nav.menu_router.close_all()
		portrait_key=""
	if diplomacy_open:
		detail.hide()
		diplomacy_window.call("synchronize",_logical_size)
	elif diplomacy_window.visible:
		_on_menu_closing(&"diplomacy")
		diplomacy_window.call("finish")
		if nav.menu_router.open_menu==&"diplomacy":nav.menu_router.close_all()
		portrait_key=""

	if personnel_open:
		personnel_window.call("synchronize",_logical_size)
		if nav.menu_router.open_menu!=&"":nav.menu_router.close_all()
	elif personnel_window.visible:
		_on_menu_closing(&"personnel")
		personnel_window.call("finish")
		portrait_key=""
	elif legacy_mode!="city" and _temporary_menu==&"personnel":
		_on_menu_closing(&"personnel")
	if military_open:
		military_window.call("synchronize",_logical_size)
		if nav.menu_router.open_menu!=&"":nav.menu_router.close_all()
	elif military_window.visible:
		_on_menu_closing(&"military")
		# Keep native modal visibility authoritative even when another existing
		# controller/reset directly changes the HUD mode.
		military_window.call("finish")
		portrait_key=""
	nation_window.visible=nation_open
	nation_map_overlay.visible=nation_open
	_apply_nation_border(root3d,nation_open)
	_apply_nation_map_nodes(root3d,nation_open)
	if nation_open and not _nation_was_open:
		nation_window.call("synchronize",_logical_size)
	if not nation_open and _nation_was_open:
		portrait_key=""; _refresh(cid)
	_nation_was_open=nation_open
	for b in menus: b.visible=not invasion_open and not nation_open and not military_open and not personnel_open and not diplomacy_open and not intel_open and not tech_open
	portrait.visible=not invasion_open and not nation_open and not military_open and not personnel_open and not diplomacy_open and not intel_open and not tech_open
	title.visible=not invasion_open and not nation_open and not military_open and not personnel_open and not diplomacy_open and not intel_open and not tech_open;subtitle.visible=not invasion_open and not nation_open and not military_open and not personnel_open and not diplomacy_open and not intel_open and not tech_open
	if invasion_open or nation_open or military_open or personnel_open or diplomacy_open or intel_open or tech_open:
		portrait_frame.hide()
		for label in stat_values+stat_headers:label.hide()
	if nation_open:
		for b in city_labels.values():b.hide()
		for b in root3d.banners.values():b.hide()
		_layout_nation_map_labels()
	elif intel_open:
		for b in city_labels.values():b.hide()
		for b in root3d.banners.values():b.hide()
	else:
		_layout_markers(cid)
	_layout_sea_marks(root3d,delta,nation_open or intel_open)
	_layout_commands(cid,delta)
	for b in menus+commands: _button_visual(b)
	var gather = world_map.get("_spy_gather_info_button")
	if is_instance_valid(gather): gather.visible = not _scheme_mode
	if nav.menu_router.open_menu != &"intel": _scheme_mode=false
	var compass := world_map.get_node_or_null("WorldMapUI/TurnEndCompass") as Control
	if compass != null:
		compass.scale=Vector2.ONE*_layout_scale
		# Control scales around the original artwork's centre pivot, not its top-left.
		compass.position=get_viewport_rect().size-(compass.size+Vector2(18,14))*_layout_scale-compass.pivot_offset*(1.0-_layout_scale)
		compass.visible=not _modal_open
		turn.visible=not _modal_open
		turn.position=Vector2(_logical_size.x-18-compass.size.x*.5-turn.size.x*.5,_logical_size.y-14-compass.size.y-32)
	ticker += delta
	if ticker < 0.2: return
	ticker = 0.0
	_refresh(cid)
	if nation_open:
		nation_window.call("synchronize",_logical_size)
	if invasion_open or nation_open or military_open or personnel_open or diplomacy_open or intel_open or tech_open:
		portrait_frame.hide()
		for label in stat_values+stat_headers:label.hide()
func _restore_nation_map_nodes() -> void:
	for n in _nation_hidden_nodes:
		if is_instance_valid(n):n.visible=_nation_hidden_nodes[n]
	_nation_hidden_nodes.clear()
	_nation_map_layout_key.clear()

func _apply_nation_map_nodes(root3d,opened:bool) -> void:
	if not opened:
		if not _nation_hidden_nodes.is_empty():_restore_nation_map_nodes()
		return
	var nodes:Array=root3d.markers.values()+root3d.glows.values()+[root3d.road_node,root3d.sea_route_node]
	for n in nodes:
		if not is_instance_valid(n):continue
		if not _nation_hidden_nodes.has(n):_nation_hidden_nodes[n]=n.visible
		n.hide()

func _clear_nation_border() -> void:
	if is_instance_valid(_nation_terrain_mat):_nation_terrain_mat.set_shader_parameter("nation_highlight_slot",0.0)
	_nation_terrain_mat=null;_nation_border_slot=0.0
func _apply_nation_border(root3d,opened:bool) -> void:
	if not opened:
		if _nation_terrain_mat!=null:_clear_nation_border()
		return
	var ground:ShaderMaterial=root3d.terrain_mat
	if ground==null:return
	var faction:=str(world_map.call("_get_current_player_faction_id"))
	# EastAsia uses per-owner border slots; never brighten another faction's realm.
	var slot:=float(root3d.regions.faction_slot.get(faction,0)) if root3d.regions.border_group=="owner" else 0.0
	if ground!=_nation_terrain_mat or slot!=_nation_border_slot:
		_clear_nation_border();_nation_terrain_mat=ground;_nation_border_slot=slot
		ground.set_shader_parameter("nation_highlight_slot",slot)

func _nation_map_item(key:String,kind:String,caption:String,faction:String,diameter:float,color:Color)->Control:
	var item:Control=nation_map_labels.get(key)
	if item==null:
		item=Control.new();item.mouse_filter=MOUSE_FILTER_IGNORE;item.set_meta("kind",kind);item.set_meta("faction",faction)
		nation_map_overlay.add_child(item);nation_map_labels[key]=item
		if kind=="faction":
			var disc:=Panel.new();disc.name="Disc";disc.mouse_filter=MOUSE_FILTER_IGNORE;item.add_child(disc)
			var crest:=TextureRect.new();crest.name="Crest";crest.mouse_filter=MOUSE_FILTER_IGNORE;crest.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;crest.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;disc.add_child(crest)
		var text_label:=_label(item,"",Vector2.ZERO,Vector2(90,25),19,true);text_label.name="Caption";text_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		text_label.add_theme_color_override("font_shadow_color",Color("#061219"));text_label.add_theme_constant_override("shadow_offset_x",1);text_label.add_theme_constant_override("shadow_offset_y",2)
	var caption_label:Label=item.get_node("Caption")
	caption_label.text=caption;caption_label.add_theme_font_size_override("font_size",22 if kind=="faction" and diameter>=44.0 else (18 if kind=="faction" else 17))
	var width:=maxf(diameter,caption_label.get_minimum_size().x+12.0)
	if kind=="faction":
		var disc:Panel=item.get_node("Disc");disc.size=Vector2.ONE*diameter;disc.position=Vector2((width-diameter)*0.5,0)
		var st:=_box(color.darkened(.25),64);st.border_color=IVORY if diameter>=44.0 else GOLD;st.set_border_width_all(2);disc.add_theme_stylebox_override("panel",st)
		var crest:TextureRect=disc.get_node("Crest");dress_crest(disc,crest,faction,diameter)
	var caption_y:=diameter+3.0 if kind=="faction" else 0.0
	caption_label.position=Vector2(0,caption_y);caption_label.size=Vector2(width,28)
	item.size=Vector2(width,caption_y+28.0);caption_label.show()
	return item
func _place_nation_item(item:Control,at:Vector2,area:Rect2,occupied:Array[Rect2]) -> bool:
	item.position=at
	var bounds:=Rect2(at,item.size)
	if not area.encloses(bounds) or occupied.any(func(r):return r.grow(1.5).intersects(bounds)):
		item.hide();return false
	item.show();occupied.append(bounds);return true
func _place_nation_emblem(item:Control,at:Vector2,area:Rect2,occupied:Array[Rect2]) -> bool:
	item.position=at
	var disc:Control=item.get_node("Disc")
	var bounds:=Rect2(at+disc.position,disc.size)
	if not area.encloses(bounds) or occupied.any(func(r):return r.grow(1.5).intersects(bounds)):
		item.hide();return false
	item.show();item.get_node("Caption").hide();occupied.append(bounds);return true
func _place_nation_caption(item:Control,area:Rect2,occupied:Array[Rect2]) -> void:
	var caption:Control=item.get_node("Caption")
	var disc:Control=item.get_node("Disc")
	# Prefer the familiar below-emblem caption. If that clashes, test the
	# other immediately adjacent positions before hiding the text alone.
	var center:=disc.position+disc.size*.5
	var candidates:Array[Vector2]=[
		Vector2(center.x-caption.size.x*.5,disc.position.y+disc.size.y+3.0),
		Vector2(center.x-caption.size.x*.5,disc.position.y-caption.size.y-3.0),
		Vector2(disc.position.x+disc.size.x+3.0,center.y-caption.size.y*.5),
		Vector2(disc.position.x-caption.size.x-3.0,center.y-caption.size.y*.5)]
	for pos in candidates:
		var bounds:=Rect2(item.position+pos,caption.size)
		if area.encloses(bounds) and not occupied.any(func(r):return r.grow(1.5).intersects(bounds)):
			caption.position=pos;caption.show();occupied.append(bounds);return
	caption.hide()
func _nation_owner_at(root3d,logical_point:Vector2)->String:
	if not _nation_screen_owners.has(logical_point):
		var region:int=root3d.region_at(root3d.screen_to_ground(logical_point*_layout_scale))
		_nation_screen_owners[logical_point]=str(root3d.regions.region_owner.get(region,""))
	return _nation_screen_owners[logical_point]

func _nation_representative_before(a:String,b:String,entries:Dictionary,capital:String)->bool:
	if a==capital or b==capital:return a==capital
	var ae:Dictionary=entries[a];var be:Dictionary=entries[b]
	if bool(ae.get("capital",false))!=bool(be.get("capital",false)):return bool(ae.get("capital",false))
	var ap:=int(ae.get("population",0));var bp:=int(be.get("population",0))
	return ap>bp if ap!=bp else a<b

func _nation_center_candidates(root3d,anchor:Vector2,nation:String,area:Rect2)->Array[Vector2]:
	# Nearest projected ground first; use actual live region ownership, not an ID order.
	var points:Array[Vector2]=[]
	var grid_anchor:=anchor.round()
	for radius in range(0,181,6):
		var count:=1 if radius==0 else maxi(8,ceili(TAU*radius/6.0))
		for step in count:
			var p:=grid_anchor+(Vector2.from_angle(TAU*step/float(count))*radius).round()
			if area.has_point(p) and _nation_owner_at(root3d,p)==nation:
				points.append(p)
		# A large region rarely needs more than this many nearby alternatives.
		if points.size()>=160:break
	return points

func _layout_nation_map_labels() -> void:
	var faction:=str(world_map.call("_get_current_player_faction_id"))
	var capital:=str(world_map.get("_player_state").get("capital_city_id",""))
	var root3d=host.get("adapter").root3d
	var area:=Rect2(920.0,56.0,_logical_size.x-934.0,_logical_size.y-68.0)
	# A city right of the left panel, even under the top resource strip, counts.
	var city_area:=Rect2(900,0,_logical_size.x-900,_logical_size.y)
	var owners:Dictionary={};var entries:Dictionary={};var positions:Dictionary={};var own_cities:Array[String]=[]
	var key:Array=[_logical_size,_layout_scale,faction,capital,root3d.get_instance_id(),root3d.camera.global_transform,root3d.camera.fov]
	for cid in world_map.get("_city_markers_by_id"):
		var entry:Dictionary=world_map.call("_get_city_hud_entry",cid)
		var nation:=_owner(entry);var pos=_screen_pos(str(cid))
		if nation.is_empty() or pos==null:continue
		key.append([cid,nation,pos,int(entry.get("population",0)),bool(entry.get("capital",false))])
		if not city_area.has_point(pos):continue
		if not owners.has(nation):owners[nation]=[]
		owners[nation].append(str(cid));entries[cid]=entry;positions[cid]=pos
		if nation==faction:own_cities.append(str(cid))
	if key==_nation_map_layout_key:return
	_nation_map_layout_key=key
	_nation_screen_owners.clear()
	for item in nation_map_labels.values():item.hide()
	nation_map_overlay.size=_logical_size
	var occupied:Array[Rect2]=[Rect2(_logical_size.x-95,60,90,80)]
	var ordered:Array=owners.keys();ordered.sort()
	var options:Dictionary={};var reps:Dictionary={}
	for nation in ordered:
		var cities:Array=owners[nation]
		var cap:=capital if nation==faction else ""
		cities.sort_custom(func(a,b):return _nation_representative_before(a,b,entries,cap))
		reps[nation]=cities[0]
		var points:=_nation_center_candidates(root3d,positions[cities[0]],nation,area)
		# Try other owned visible cities only after attempting the representative's vicinity.
		for i in range(1,cities.size()):
			if points.size()>=160:break
			points.append_array(_nation_center_candidates(root3d,positions[cities[i]],nation,area))
		options[nation]=points
	# The narrowest visible territories get their emblems before broad territories.
	ordered.sort_custom(func(a,b):return options[a].size()<options[b].size() if options[a].size()!=options[b].size() else str(a)<str(b))
	var placed:Dictionary={}
	for nation in ordered:
		var caption:=str(world_map.call("_format_faction_label",str(nation)))
		var c:Color=root3d.regions.faction_color.get(nation,TEAL)
		var diameters:Array=[48.0,42.0,34.0,26.0,22.0,18.0] if nation==faction else [34.0,26.0,22.0,18.0]
		var item:Control
		for diameter in diameters:
			item=_nation_map_item("f_"+str(nation),"faction",caption,str(nation),diameter,c)
			item.set_meta("representative_city",reps[nation])
			for center in options[nation]:
				var at:Vector2=center-Vector2(item.size.x*.5,diameter*.5)
				if _place_nation_emblem(item,at,area,occupied):placed[nation]=item;break
			if placed.has(nation):break
	# Prioritize the player's country caption and own city names; these can never hide an emblem.
	if placed.has(faction):_place_nation_caption(placed[faction],area,occupied)
	for own_cid in own_cities:
		var city_item:=_nation_map_item("c_"+own_cid,"city",str(entries[own_cid].get("name",own_cid)),faction,0.0,GOLD)
		var p:Vector2=positions[own_cid]
		var located:=false
		# Keep the own city name legible even in a dense peninsula; do not hide a neighboring emblem.
		for radius in range(24,145,8):
			for step in 16:
				var offset:=Vector2.from_angle(PI*.5+TAU*step/16.0)*radius
				if _place_nation_item(city_item,p+offset-city_item.size*.5,area,occupied):
					located=true;break
			if located:break
	for nation in ordered:
		if nation!=faction and placed.has(nation):_place_nation_caption(placed[nation],area,occupied)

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
			b.set_meta("sfx_silent",true)   # choosing a city has its own sound
			b.focus_mode = FOCUS_NONE
			b.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
			b.add_theme_stylebox_override("hover",StyleBoxEmpty.new())
			var new_plate := Panel.new()
			new_plate.mouse_filter = MOUSE_FILTER_IGNORE
			new_plate.add_theme_stylebox_override("panel",_box(Color("#13252f"),5))
			b.add_child(new_plate)
			var new_disc := Panel.new()
			new_disc.mouse_filter = MOUSE_FILTER_IGNORE
			b.add_child(new_disc)
			var new_crest := TextureRect.new()
			new_crest.mouse_filter = MOUSE_FILTER_IGNORE
			new_crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			new_crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			new_disc.add_child(new_crest)
			var empty := _label(new_disc,"빈 성",Vector2.ZERO,Vector2(48,48),13,true)
			empty.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			empty.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			var new_stripe := ColorRect.new()
			new_stripe.mouse_filter=MOUSE_FILTER_IGNORE
			new_plate.add_child(new_stripe)
			_label(new_plate,"",Vector2.ZERO,Vector2(120,30),18,true)
			b.pressed.connect(_select_city.bind(cid))
			add_child(b)
			move_child(b,0)
			city_labels[cid] = b
		b.visible = (not _modal_open or _side_menu or legacy_mode=="nation") and pos != null and Rect2(Vector2(0,52),Vector2(_logical_size.x,_logical_size.y-52)).has_point(pos)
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
		var c := Color("#656d6b")
		if old != null and old._body != null: c = old._body.modulate
		var disc_style := _box(c.darkened(0.25),64)
		disc_style.set_border_width_all(2)
		disc_style.shadow_color=Color("#102027")
		disc_style.shadow_size=2
		if crest_medal(_owner(e)) == null: disc.add_theme_stylebox_override("panel",disc_style)
		dress_crest(disc,crest,_owner(e),diameter)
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
		b.position = pos-Vector2(diameter*.5 if far else b.size.x*.5,diameter+((35 if far else 84) if cid==selected else (24 if far else 55)))
		var stripe: ColorRect=plate.get_child(0)
		stripe.color=c
		stripe.position=Vector2(diameter*.2,28)
		stripe.size=Vector2(w,2)
		var bounds := Rect2(b.position,b.size)
		var avoid_rects: Array[Rect2] = [Rect2(0,0,390,196),Rect2(400,0,_logical_size.x-400,55),Rect2(_logical_size.x-650,60,650,95),Rect2(0,_logical_size.y-190,1200,190),Rect2(_logical_size.x-280,_logical_size.y-260,280,260)]
		if legacy_mode=="nation": avoid_rects.append(Rect2(0,190,1115,_logical_size.y-190))
		var side_rects:Array[Rect2]=[]
		if _side_menu:
			for window in nav.menu_router.get_center_windows():
				var r: Rect2=window.get_global_rect()
				side_rects.append(Rect2(r.position/_layout_scale,r.size/_layout_scale))
		# In the far view an expanding label must never erase an otherwise valid
		# emblem at an edge of the permanent HUD or a side window.
		if far and show_plate and (avoid_rects+side_rects).any(func(r): return bounds.intersects(r)):
			plate.hide()
			b.size=Vector2.ONE*diameter
			bounds=Rect2(b.position,b.size)
		for avoid in avoid_rects:
			if bounds.intersects(avoid): b.visible=false
		# Only the selected emblem may peek out from a side window's edge.
		# Never allow this exception to bypass a covered emblem center or the fixed HUD.
		for avoid in side_rects:
			if (avoid.has_point(b.position+disc.position+disc.size*.5) if cid==selected else bounds.intersects(avoid)):
				b.hide()
		if far and b.visible:
			for prev in occupied:
				if bounds.intersects(prev): b.hide(); break
			if b.visible: occupied.append(bounds)

## The marks on the sea routes and, for a sea somebody holds, his emblem and "백제의 바다" under it.
func _layout_sea_marks(root3d,delta:float,covered:bool) -> void:
	if not is_instance_valid(sea_marks) or sea_marks.root3d!=root3d:
		if not ("roads" in root3d) or root3d.roads==null: return
		sea_marks=preload("res://scripts/worldmap/map3d/worldmap_sea_marks.gd").new()
		root3d.add_child(sea_marks);sea_marks.build(root3d)
	_sea_slot+=delta
	if _sea_slot>=0.5:
		_sea_slot=0.0
		var living:={}
		for id in root3d.cities:
			if world_map.get("_city_markers_by_id").has(id): living[str(world_map.call("_get_city_owner_id_for_battle_context",id))]=id
		sea_marks.synchronize(world_map.get("_player_state"),func(id): return world_map.call("_get_city_owner_id_for_battle_context",id),living)
	var far:=_far_view()
	sea_marks.visible=not covered
	_layout_ports(root3d,covered,far)
	for key in sea_marks.marks:
		var mark:Dictionary=sea_marks.marks[key]
		mark.node.visible=mark.owner!="" or not (far or mark.beside)
		var label:Control=sea_labels.get(key)
		if mark.owner=="" or mark.owner=="?":
			if label!=null: label.hide()
			continue
		if label==null:
			label=Control.new();label.mouse_filter=MOUSE_FILTER_IGNORE;add_child(label);move_child(label,0);sea_labels[key]=label
			var plate:=Panel.new();plate.mouse_filter=MOUSE_FILTER_IGNORE;plate.add_theme_stylebox_override("panel",_box(Color("#13252f"),5));label.add_child(plate)
			var disc:=Panel.new();disc.mouse_filter=MOUSE_FILTER_IGNORE;label.add_child(disc)
			var crest:=TextureRect.new();crest.mouse_filter=MOUSE_FILTER_IGNORE;crest.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;disc.add_child(crest)
			_label(plate,"",Vector2(26,0),Vector2(200,30),18,true)
		var at:Vector3=mark.node.global_position
		var cam=root3d.camera
		label.visible=not covered and not _modal_open and not far and not cam.is_position_behind(at)
		if not label.visible: continue
		if label.get_meta("owner","")!=mark.owner:
			label.set_meta("owner",mark.owner)
			dress_crest(label.get_child(1),label.get_child(1).get_child(0),mark.owner,40.0)
			label.get_child(1).size=Vector2(40,40)
			var words:Label=label.get_child(0).get_child(0)
			words.text="%s의 바다"%world_map.call("_format_faction_label",mark.owner)
			label.get_child(0).position=Vector2(20,5);label.get_child(0).size=Vector2(words.get_minimum_size().x+36,30)
		var foot:Vector2=cam.unproject_position(at+Vector3(0,0,mark.node.scale.x*1.1))/_layout_scale
		label.position=foot-Vector2((label.get_child(0).size.x+20)*.5,-4)
		label.visible=Rect2(400,170,_logical_size.x-440,_logical_size.y-380).has_point(foot)

func _port_name(root3d,id:String) -> String:
	var own:Dictionary=root3d.rules.get("ports",{}).get(id,{})
	var place:=str(own.get("name_ko",str(world_map.call("_format_city_name_by_id",id,"")).get_slice(" ",0)))
	return place if place.ends_with("포") else place+" 포구"

## The harbours: a ship's medal on the shore, its city's name and colour. It is part of the castle, so a press selects the castle.
func _layout_ports(root3d,covered:bool,far:bool) -> void:
	for id in sea_marks.ports:
		var port:Button=port_labels.get(id)
		if port==null:
			port=Button.new();port.set_meta("sfx_silent",true);port.focus_mode=FOCUS_NONE
			for state in ["normal","hover","pressed"]: port.add_theme_stylebox_override(state,StyleBoxEmpty.new())
			port.pressed.connect(_select_city.bind(id))
			add_child(port);move_child(port,0);port_labels[id]=port
			var plate:=Panel.new();plate.mouse_filter=MOUSE_FILTER_IGNORE;plate.add_theme_stylebox_override("panel",_box(Color("#13252f"),5));port.add_child(plate)
			var stripe:=ColorRect.new();stripe.name="Stripe";stripe.mouse_filter=MOUSE_FILTER_IGNORE;plate.add_child(stripe)
			_label(plate,_port_name(root3d,id),Vector2(20,0),Vector2(200,26),16,true)
			_art_rect(port,CRAFT+"btn_trade.png",Vector2.ZERO,Vector2(40,40))
			var ring:=Panel.new();ring.mouse_filter=MOUSE_FILTER_IGNORE;port.add_child(ring)
		var at:Vector3=sea_marks.ports[id]
		port.visible=not covered and not _modal_open and not root3d.camera.is_position_behind(at)
		if not port.visible: continue
		var foot:Vector2=root3d.camera.unproject_position(at)/_layout_scale
		var held:bool=str(root3d.cities[id].owner)!=""
		var side:=26.0 if far else 40.0
		var castle:Variant=_screen_pos(id)
		if castle!=null: # from afar the shore and the castle are one spot: the harbour stands beside it, on the sea's side
			var away:Vector2=foot-castle
			var apart:=28.0
			if far and away.length()<apart: foot=castle+(away.normalized() if away.length()>1.0 else Vector2(-.8,.6))*apart
		if not far: foot=_beside_castle_name(root3d,id,foot,side)
		var plate:Panel=port.get_child(0)
		var words:Label=plate.get_child(1)
		var medal:TextureRect=port.get_child(1)
		medal.size=Vector2.ONE*side
		medal.modulate=Color(1.35,1.35,1.3) if held else Color(.85,.87,.88)
		var ring:Panel=port.get_child(2)
		ring.size=Vector2.ONE*side
		var hue:Color=root3d.faction_color.get(root3d.cities[id].owner,Color("#8b9391"))
		if ring.get_meta("hue",Color.TRANSPARENT)!=hue:
			ring.set_meta("hue",hue)
			var edge:=_box(Color(0,0,0,0),40);edge.set_border_width_all(3);edge.border_color=hue.lightened(.35);edge.shadow_size=0
			ring.add_theme_stylebox_override("panel",edge)
		plate.visible=not far or port.is_hovered()
		var wide:=words.get_minimum_size().x+30
		var seaward:bool=castle!=null and foot.x<castle.x-12.0 # the name runs out over the sea, not over the land
		plate.position=Vector2(side*.5-(wide if seaward else 0.0),side*.5-13);plate.size=Vector2(wide,26)
		words.position.x=6.0 if seaward else 24.0
		var stripe:ColorRect=plate.get_child(0)
		stripe.color=root3d.faction_color.get(root3d.cities[id].owner,Color("#656d6b"));stripe.position=Vector2(0.0 if seaward else side*.3,24);stripe.size=Vector2(plate.size.x-side*.3,2)
		port.size=Vector2(side*.5+plate.size.x if plate.visible else side,side)
		port.position=foot-Vector2.ONE*side*.5
		port.visible=Rect2(20,170,_logical_size.x-60,_logical_size.y-210).has_point(foot) and not Rect2(0,_logical_size.y-230,1060,230).has_point(foot) and not Rect2(_logical_size.x-280,_logical_size.y-260,280,260).has_point(foot)

## A harbour under a castle's name moves out from it, the shortest way that is still water.
func _beside_castle_name(root3d,id: String,foot: Vector2,side: float) -> Vector2:
	var castle:Button=city_labels.get(id)
	if castle==null or not castle.visible: return foot
	var cover:=Rect2(castle.position,castle.size).grow(side*.5+3.0)
	if not cover.has_point(foot): return foot
	var ways:=[Vector2(cover.position.x,foot.y),Vector2(cover.end.x,foot.y),Vector2(foot.x,cover.position.y),Vector2(foot.x,cover.end.y)]
	ways.sort_custom(func(a,b): return foot.distance_squared_to(a)<foot.distance_squared_to(b))
	for way in ways:
		var spot:Variant=Plane(Vector3.UP,0.9).intersects_ray(root3d.camera.project_ray_origin(way*_layout_scale),root3d.camera.project_ray_normal(way*_layout_scale))
		if spot!=null and root3d.geo.height_at(Vector2(spot.x,spot.z))<=0.0: return way
	return foot

func _marker_priority(id: String,selected: String,faction: String,capital: String,e: Dictionary) -> int:
	var hovered: Button = city_labels.get(id)
	if hovered != null and hovered.visible and hovered.is_hovered(): return 5
	return 4 if id==selected else (3 if _owner(e)==faction else (2 if id==capital or bool(e.get("capital",false)) else 1))

func _select_city(cid: String) -> void:
	_target_hint = ""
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
			b.get_meta("face").texture = _cached_art(CRAFT+"btn_"+icons[i]+("_red" if i==0 else "")+".png")
			b.disabled = (own and i==3) or (i==0 and not own and not bool(world_map.call("_can_player_attack_city",cid)))
			if own and i==3: b.tooltip_text="계략: 우리 성에 적용할 첩보 공작 없음"
## The upper square of a ruler's cutout (head and shoulders), kept per ruler.
func _ruler_face(hero: Dictionary) -> Texture2D:
	if hero.is_empty(): return null
	var path := WorldMapHeroPortraitHelper.get_hero_large_portrait_path(hero)
	if not path.contains("/governor_"): return WorldMapHeroPortraitHelper.load_hero_portrait_texture(hero)
	var key := "face:"+path
	if not _icon_cache.has(key):
		var image: Image = (load(path) as Texture2D).get_image()
		if image.is_compressed(): image.decompress()
		image.clear_mipmaps()
		var side := int(image.get_width()*.80)
		var face := image.get_region(Rect2i(int((image.get_width()-side)*.5),0,side,side))
		face.generate_mipmaps()
		_icon_cache[key]=ImageTexture.create_from_image(face)
	return _icon_cache[key]

## Who rules a country and who governs a city is known without spying (김작 12-26); only strength needs it.
func known_governor(cid: String) -> Dictionary:
	var id := str(world_map.call("_get_city_hud_entry",cid).get("governor_id",""))
	return {} if id.is_empty() or id=="<null>" else world_map.call("_get_hero_entry",id)

func known_governor_name(cid: String) -> String:
	return str(known_governor(cid).get("name",""))

func _city_ruler_text(e: Dictionary, own: bool) -> String:
	var ruler_name := "" if own or _owner(e).is_empty() else WorldMapFactionNames.ruler_label(_owner(e))
	return "" if ruler_name.is_empty() else "군주 "+ruler_name+" · "

func _refresh(cid: String) -> void:
	var faction := str(world_map.call("_get_current_player_faction_id"))
	nation_name.text = str(world_map.call("_format_faction_label",faction))
	dress_crest(nation_badge,nation_crest,faction,60.0)
	var ruler_hero: Dictionary = world_map.call("_get_hero_entry",WorldMapFactionNames.ruler_hero_id(faction)) if faction!="player" else {}
	var ruler_face := _ruler_face(ruler_hero)
	monarch.texture=_ruler_art if faction=="player" else (ruler_face if ruler_face!=null else (crest_medal(faction) if crest_medal(faction)!=null else _crest(faction)))
	var ruler_name:=WorldMapFactionNames.ruler_label(faction)
	ruler.text="군주 "+ruler_name if not ruler_name.is_empty() else ""
	var ruler_style := _box(Color("#732b29") if faction=="player" else Color("#243236"),100)
	ruler_style.set_border_width_all(0)
	ruler_style.shadow_color=Color(0,0,0,.45)
	ruler_style.shadow_size=7
	ruler_style.shadow_offset=Vector2(0,3)
	nation_disc.add_theme_stylebox_override("panel",ruler_style)
	var stock: Dictionary = world_map.call("_get_player_national_resource_stock_mvp")
	var pstate: Dictionary = world_map.get("_player_state")
	var d: Dictionary = pstate.get("last_domestic_apply_result",{}).get("resource_delta",{})
	var total := 0
	for id in world_map.get("_city_markers_by_id"):
		var entry: Dictionary = world_map.call("_get_city_hud_entry",id)
		if _owner(entry)==faction: total += int(entry.get("troops",0))
	total_value.text = nation_window.format_count(total) if legacy_mode=="nation" else str(total)
	for i in range(RES.size()):
		resource_labels[i].text = nation_window.format_count(int(stock.get(RES[i],0))) if legacy_mode=="nation" else str(int(stock.get(RES[i],0)))
		resource_labels[i].position.y=1 if d.has(RES[i]) else 10
		resource_deltas[i].text=("%+d" % int(d[RES[i]])) if d.has(RES[i]) else ""
	var n := int(pstate.get("turn_number",1))
	var calendar: Dictionary = world_map.call("_ensure_world_calendar_service").get_calendar(n)
	turn.text = "%s · %d턴" % [calendar.get("season_label",""),n]
	
	if cid.is_empty():
		title.text=""; subtitle.text=""; stats.text=""; portrait.texture=null; portrait_frame.visible=false; portrait_key=""
		for label in stat_values+stat_headers: label.visible=false
		return
	var e: Dictionary = world_map.call("_get_city_hud_entry",cid)
	var own := _owner(e)==faction
	var g = e.get("governor_id")   # who rules a city is common knowledge; only its strength needs spying
	var troop = e.get("troops") if own else intel_value(right,cid,"troops")
	var food: Variant = null
	if own: food = int(world_map.call("_get_city_supply_resource_amount",cid,"rice")) + int(world_map.call("_get_city_supply_resource_amount",cid,"barley")) + int(world_map.call("_get_city_supply_resource_amount",cid,"seafood"))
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
	subtitle.text=("" if own else str(world_map.call("_format_faction_label",_owner(e)))+" · ")+_city_ruler_text(e,own)+"태수 "+str(hero.get("name","미설정"))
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
		var medal := crest_medal(_owner(e)) if hero.is_empty() else null
		portrait_frame.visible=not full and medal==null
		portrait_ring.visible=not full and medal==null
		if portrait_frame.visible:
			var ground := _box(_selected_color.darkened(.65),150)
			ground.set_border_width_all(0)
			ground.shadow_color=Color(0,0,0,.5);ground.shadow_size=10
			portrait_frame.add_theme_stylebox_override("panel",ground)
		portrait.position=Vector2(-40,603) if full else Vector2(105,745)
		portrait.size=Vector2(470,627) if full else Vector2(270,270)
		portrait.texture=load(path) if full else (WorldMapHeroPortraitHelper.load_hero_portrait_texture(hero) if not hero.is_empty() else (medal if medal!=null else _crest(_owner(e))))
		if full:
			portrait_frame.visible=false
		portrait.modulate.a=1.0 if full or own else .75
