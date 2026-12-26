extends Control
## Native national overview. Read authoritative game state; mirror existing controls.
## Delegation, reserve and new persistence remain explicitly unavailable.
const BODY = preload("res://assets/ui/worldmap/confirmed623/rev625/Pretendard-Bold.otf")
const SERIF = preload("res://assets/font/noto_serif_kr/NotoSerifKR-Bold.otf")
const REV = "res://assets/ui/worldmap/confirmed623/rev625/"
const GOLD = Color("#c0a56a")
const IVORY = Color("#fff6df")
const MUTED = Color("#a8b8b9")
const WARN = Color("#f1a38c")
var hud: Control
var world_map: Node
var rows: VBoxContainer
var summary: Label
var chancellor_portrait: TextureRect
var chancellor_name: Label
var chancellor_stats: Label
var policy_description: Label
var assignment: OptionButton
var policy: OptionButton
var tax: HSlider
var tax_label: Label
var close_right: Button
var legacy: Button
var _signature := ""
var _portrait_id := "!"
var _round_material: ShaderMaterial
var _row_buttons := {}
var _city_data := {}
var _chosen_city := ""

func _ready() -> void:
	name = "NationWindow640"
	mouse_filter = MOUSE_FILTER_IGNORE
	var shader:=Shader.new()
	shader.code="shader_type canvas_item;uniform vec2 atlas_origin=vec2(0.0);uniform vec2 atlas_scale=vec2(1.0);void fragment(){vec4 c=COLOR;vec2 local_uv=(UV-atlas_origin)/atlas_scale;c.a*=1.0-smoothstep(.48,.5,distance(local_uv,vec2(.5)));COLOR=c;}"
	_round_material=ShaderMaterial.new();_round_material.shader=shader
	_build()
	hide()

func _draw() -> void:
	var h:=size.y
	# A single left-to-right translucent ink wash. The live map remains on the right.
	draw_rect(Rect2(0,195,820,h-195),Color(.018,.044,.057,.93))
	draw_polygon(PackedVector2Array([Vector2(820,195),Vector2(1115,195),Vector2(1115,h),Vector2(820,h)]),PackedColorArray([Color(.018,.044,.057,.93),Color(.018,.044,.057,0),Color(.018,.044,.057,0),Color(.018,.044,.057,.93)]))

func _label(parent: Node, key: String, t: String, at: Vector2, dim: Vector2, font_size: int, color:=IVORY, title_font:=false) -> Label:
	var l:=Label.new();l.name=key;l.text=t;l.position=at;l.size=dim
	l.add_theme_font_override("font",SERIF if title_font else BODY)
	l.add_theme_font_size_override("font_size",font_size)
	l.add_theme_color_override("font_color",color)
	l.mouse_filter=MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func _headshot(hero:Dictionary)->Texture2D:
	var source:=WorldMapHeroPortraitHelper.load_hero_face_texture(hero)
	if source==null:return null
	var dim:=source.get_size();var side:=minf(dim.x,dim.y)/1.8
	var atlas:=AtlasTexture.new();atlas.atlas=source;atlas.region=Rect2((dim.x-side)*.5,maxf(0.0,(dim.y-side)*.12),side,side)
	return atlas

func _style(c:Color,border:Color=GOLD,r:=8) -> StyleBoxFlat:
	var s:=StyleBoxFlat.new();s.bg_color=c;s.border_color=border;s.set_border_width_all(1);s.set_corner_radius_all(r);s.corner_detail=clampi(6+r/4,8,32)
	return s

func _button(parent:Node,key:String,t:String,at:Vector2,dim:Vector2,callback:Callable) -> Button:
	var b:=Button.new();b.name=key;b.text=t;b.position=at;b.size=dim;b.focus_mode=Control.FOCUS_NONE
	b.add_theme_font_override("font",BODY);b.add_theme_font_size_override("font_size",20)
	b.add_theme_color_override("font_color",IVORY)
	b.add_theme_color_override("font_disabled_color",MUTED.darkened(.2))
	b.add_theme_stylebox_override("normal",_style(Color(.06,.12,.15,.92)))
	b.add_theme_stylebox_override("hover",_style(Color(.14,.25,.27,.98)))
	b.add_theme_stylebox_override("pressed",_style(Color(.32,.25,.13,.98)))
	b.add_theme_stylebox_override("disabled",_style(Color(.025,.045,.05,.4),Color(.29,.36,.36,.45)))
	if callback.is_valid():b.pressed.connect(callback)
	parent.add_child(b)
	return b

func _line(parent:Node,at:Vector2,w:float,c:=Color(.52,.55,.51,.4)) -> void:
	var l:=ColorRect.new();l.color=c;l.position=at;l.size=Vector2(w,1.0);l.mouse_filter=MOUSE_FILTER_IGNORE;parent.add_child(l)

func _texture(parent:Node,key:String,at:Vector2,dim:Vector2,circle:=false) -> TextureRect:
	var t:=TextureRect.new();t.name=key;t.position=at;t.size=dim;t.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;t.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;t.mouse_filter=MOUSE_FILTER_IGNORE
	if circle:t.material=_round_material
	parent.add_child(t)
	return t

static func format_count(value:int)->String:
	var digits:=str(absi(value))
	var result:=""
	for i in digits.length():
		if i>0 and (digits.length()-i)%3==0: result+=","
		result+=digits[i]
	return ("-" if value<0 else "")+result

class VacancyRing extends Control:
	func _draw()->void:
		var radius:=minf(size.x,size.y)*0.46
		for i in 12:
			var a:float=TAU*float(i)/12.0
			draw_arc(size*.5,radius,a,a+TAU/17.0,8,Color("#f1a38c"),2.0,true)

func _option_style(c:Color)->StyleBoxFlat:
	var style:=_style(c);style.content_margin_left=14.0;style.content_margin_right=14.0
	return style
func _option(parent:Node,key:String,at:Vector2,dim:Vector2,callback:Callable)->OptionButton:
	var o:=OptionButton.new();o.name=key;o.position=at;o.size=dim;o.fit_to_longest_item=false
	o.add_theme_font_override("font",BODY);o.add_theme_font_size_override("font_size",20);o.add_theme_stylebox_override("normal",_option_style(Color(.06,.12,.15,.95)))
	o.add_theme_stylebox_override("hover",_option_style(Color(.14,.25,.27,.95)))
	o.add_theme_stylebox_override("pressed",_option_style(Color(.19,.24,.23,.98)))
	o.add_theme_stylebox_override("focus",_option_style(Color(.14,.25,.27,.95)))
	var popup:=o.get_popup()
	popup.add_theme_font_override("font",BODY);popup.add_theme_font_size_override("font_size",20)
	popup.add_theme_color_override("font_color",IVORY);popup.add_theme_color_override("font_hover_color",IVORY)
	popup.add_theme_stylebox_override("panel",_option_style(Color(.035,.085,.10,.99)))
	popup.add_theme_stylebox_override("hover",_style(Color(.18,.24,.22,.98),GOLD,2))
	o.item_selected.connect(callback);parent.add_child(o)
	return o

func _build()->void:
	close_right=_button(self,"Close","×",Vector2(1840,70),Vector2(56,56),Callable(hud,"_close_nation_window"));close_right.add_theme_font_size_override("font_size",34)
	summary=_label(self,"NationSummary","",Vector2(442,124),Vector2(600,30),18,MUTED)
	# The proposed national delegation controls are not a rule implemented in the game.
	var modes:=["전부 직접","직할만 직접","전부 재상에게"]
	var hints:=["모든 성을 내가 다스린다","나머지는 재상에게 맡긴다","모든 성을 재상이 돌본다"]
	for i in 3:
		var x:=32.0+i*290.0
		var b:=_button(self,"Delegation%d"%i,modes[i],Vector2(x,264),Vector2(278,55),Callable());b.disabled=true;b.add_theme_stylebox_override("disabled",StyleBoxEmpty.new());b.add_theme_font_override("font",SERIF);b.add_theme_font_size_override("font_size",25);b.tooltip_text="";b.hide()
		var sub:=_label(self,"ModeHint%d"%i,hints[i],Vector2(x,319),Vector2(278,24),16,MUTED);sub.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;sub.hide()
	_line(self,Vector2(32,215),870,GOLD)
	for key in [["성",49],["태수",250],["병력",460],["식량",588],["관리",744]]:
		var heading:=_label(self,"Column"+str(key[1]),key[0],Vector2(key[1],228),Vector2(130,30),17,MUTED)
		if key[0]=="관리": heading.hide()
	var scroll:=ScrollContainer.new();scroll.name="Cities";scroll.position=Vector2(32,266);scroll.size=Vector2(870,426);scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll);rows=VBoxContainer.new();rows.name="CityRows";rows.size_flags_horizontal=Control.SIZE_EXPAND_FILL;rows.add_theme_constant_override("separation",0);scroll.add_child(rows)
	_line(self,Vector2(32,735),870,GOLD)
	chancellor_portrait=_texture(self,"ChancellorPortrait",Vector2(4,754),Vector2(290,326))
	_label(self,"ChancellorTitle","재상",Vector2(315,753),Vector2(90,30),19,MUTED,true)
	chancellor_name=_label(self,"ChancellorName","",Vector2(315,783),Vector2(220,47),32,IVORY,true)
	chancellor_stats=_label(self,"ChancellorStats","",Vector2(315,832),Vector2(585,28),17,MUTED)
	_label(self,"AssignmentTitle","재상 임명",Vector2(585,753),Vector2(330,25),16,MUTED)
	assignment=_option(self,"ChancellorAssignment",Vector2(585,779),Vector2(315,44),_assign)
	_label(self,"PolicyTitle","방침",Vector2(315,875),Vector2(280,23),16,MUTED)
	policy=_option(self,"ChancellorPolicy",Vector2(315,901),Vector2(252,44),_policy)
	policy_description=_label(self,"PolicyDescription","",Vector2(315,954),Vector2(585,47),15,MUTED);policy_description.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	tax_label=_label(self,"TaxLabel","",Vector2(585,875),Vector2(315,25),17,IVORY)
	tax=HSlider.new();tax.name="TaxSlider";tax.position=Vector2(585,901);tax.size=Vector2(310,34);tax.value_changed.connect(_tax);tax.add_theme_stylebox_override("slider",_style(Color(.08,.11,.12,.95),Color(.28,.32,.32),6));tax.add_theme_stylebox_override("grabber_area",_style(Color(.53,.42,.23,.95),GOLD,6));tax.add_theme_stylebox_override("grabber_area_highlight",_style(Color(.67,.55,.31,.95),GOLD,6));add_child(tax)
	# Future reserve UI is preserved but not shown until its rule is approved.
	_label(self,"ReserveApproval","남겨 둘 금",Vector2(315,1040),Vector2(360,24),15,MUTED).hide()
	legacy=_button(self,"LegacyAccess","자세히",Vector2(746,1026),Vector2(158,38),Callable(hud,"_open_legacy_nation"))

func synchronize(logical_size:Vector2)->void:
	size=logical_size;close_right.position.x=logical_size.x-82
	queue_redraw()
	var ch_state:Dictionary=world_map.get("_player_state")
	var ids:Array=world_map.call("_get_player_city_ids_for_national_stock_mvp")
	var selected:=str(world_map.get("selected_city_id"))
	var heroes:Dictionary={}
	var records:Array=[]
	for cid in ids:
		var d:Dictionary=world_map.call("_get_city_hud_entry",cid)
		for hero in world_map.call("_get_stationed_hero_ids_for_city",d):heroes[str(hero)]=true
		var gov:=str(d.get("governor_id",""))
		var food:=int(world_map.call("_get_t03_city_food_total",str(cid)))
		records.append([str(cid),str(d.get("name",cid)),gov,int(d.get("troops",0)),food])
	summary.text="성 %d곳 · 장수 %d명"%[ids.size(),heroes.size()]
	summary.position.x=maxf(360.0,hud.ruler.position.x+hud.ruler.get_minimum_size().x+24.0)
	var sig:=str(records)
	if sig!=_signature:
		_signature=sig;_city_data.clear();_row_buttons.clear()
		for node in rows.get_children():rows.remove_child(node);node.queue_free()
		for entry in records:_make_row(entry)
	_chosen_city=selected
	for cid in _row_buttons:_row_buttons[cid].button_pressed=cid==selected
	var ch:=str(ch_state.get("chancellor_id",""))
	var hero:Dictionary=world_map.call("_get_hero_entry",ch)
	chancellor_name.text=str(hero.get("name","미임명"))
	chancellor_stats.text="" if hero.is_empty() else str(world_map.call("_format_chancellor_type_summary",hero)).replace("\n"," · ")
	if ch!=_portrait_id:
		_portrait_id=ch
		var path:=REV+"governor_"+ch+".webp"
		chancellor_portrait.texture=load(path) if ResourceLoader.exists(path) else WorldMapHeroPortraitHelper.load_hero_portrait_texture(hero)
	var ch_opt:OptionButton=world_map.get("chancellor_assignment_option")
	var pol_opt:OptionButton=world_map.get("chancellor_policy_option")
	_copy_option(ch_opt,assignment);_copy_option(pol_opt,policy)
	var p:Dictionary=world_map.call("_get_chancellor_policy_entry",str(ch_state.get("chancellor_policy_id","balanced")))
	policy_description.text=str(p.get("description",""))
	var old_tax:HSlider=world_map.get("tax_slider")
	if is_instance_valid(old_tax):
		tax.min_value=old_tax.min_value;tax.max_value=old_tax.max_value;tax.step=old_tax.step;tax.set_value_no_signal(old_tax.value)
		tax_label.text="세금 %d · %s"%[int(old_tax.value),str(world_map.call("_get_tax_description",int(old_tax.value)))]

func _make_row(d:Array)->void:
	var cid:=str(d[0]);var gov:=str(d[2]);_city_data[cid]=d[1]
	var root:=Control.new();root.custom_minimum_size=Vector2(870,82);root.mouse_filter=MOUSE_FILTER_IGNORE;rows.add_child(root)
	var b:=_button(root,"City_"+cid,"",Vector2.ZERO,Vector2(850,80),_select_city.bind(cid));b.toggle_mode=true
	b.add_theme_stylebox_override("normal",_style(Color(.22,.065,.035,.4) if gov.is_empty() else Color(.025,.06,.07,.2),Color(0,0,0,0),0))
	b.add_theme_stylebox_override("pressed",_style(Color(.19,.17,.10,.75),GOLD,0))
	_row_buttons[cid]=b
	_label(root,"CityName",str(d[1]),Vector2(17,8),Vector2(190,45),28,IVORY,true)
	if gov.is_empty():_label(root,"Warning","태수가 비어 있다",Vector2(17,50),Vector2(185,23),17,WARN)
	var hero:Dictionary=world_map.call("_get_hero_entry",gov)
	var t:=_texture(root,"GovernorPortrait",Vector2(216,12),Vector2(54,54),true);t.texture=_headshot(hero)
	if t.texture is AtlasTexture:   # the round cut must follow the cropped face, not the whole picture
		var crop:=t.texture as AtlasTexture;var cut:=_round_material.duplicate() as ShaderMaterial
		cut.set_shader_parameter("atlas_origin",crop.region.position/crop.atlas.get_size());cut.set_shader_parameter("atlas_scale",crop.region.size/crop.atlas.get_size())
		t.material=cut
	if not gov.is_empty():
		var back:=Panel.new();back.name="GovernorDisc";back.position=t.position-Vector2(1,1);back.size=t.size+Vector2(2,2);back.mouse_filter=MOUSE_FILTER_IGNORE;back.add_theme_stylebox_override("panel",_style(Color("22333c"),GOLD,28));root.add_child(back);root.move_child(back,t.get_index())
	if gov.is_empty():
		var ring:=VacancyRing.new();ring.name="VacancyRing";ring.position=t.position;ring.size=t.size;ring.mouse_filter=MOUSE_FILTER_IGNORE;root.add_child(ring)
	_label(root,"GovernorName",str(hero.get("name","없음")),Vector2(280,20),Vector2(130,40),22,WARN if gov.is_empty() else IVORY)
	_label(root,"Troops",format_count(int(d[3])),Vector2(430,17),Vector2(120,44),25)
	_label(root,"Food",format_count(int(d[4])),Vector2(554,17),Vector2(120,44),25)
	_label(root,"Management","—",Vector2(735,18),Vector2(100,40),22,MUTED).hide()
	_line(root,Vector2(0,81),850)

func _copy_option(old:OptionButton,new:OptionButton)->void:
	if not is_instance_valid(old):return
	var same:=old.item_count==new.item_count
	if same:
		for i in old.item_count:
			if old.get_item_metadata(i)!=new.get_item_metadata(i) or old.get_item_text(i)!=new.get_item_text(i):same=false;break
	if not same:
		new.clear()
		for i in old.item_count:new.add_item(old.get_item_text(i));new.set_item_metadata(i,old.get_item_metadata(i));new.set_item_disabled(i,old.is_item_disabled(i))
	for i in old.item_count:new.set_item_disabled(i,old.is_item_disabled(i))
	if old.selected>=0 and new.selected!=old.selected:new.select(old.selected)

func _select_city(cid:String)->void:
	hud.call("_select_city",cid)
	synchronize(size)

func _assign(index:int)->void:
	var old:OptionButton=world_map.get("chancellor_assignment_option");old.select(index);old.item_selected.emit(index);synchronize(size)

func _policy(index:int)->void:
	var old:OptionButton=world_map.get("chancellor_policy_option");old.select(index);old.item_selected.emit(index);synchronize(size)

func _tax(v:float)->void:
	var old:HSlider=world_map.get("tax_slider");old.value=v
	synchronize(size)

func _input(event:InputEvent)->void:
	if not visible or not event.is_action_pressed("ui_cancel"):return
	if assignment.get_popup().visible or policy.get_popup().visible:return
	hud.call("_close_nation_window");get_viewport().set_input_as_handled()
