extends Control
## 640 군사(모병) presentation. All decisions and committed costs are existing runtime rules.
const BODY=preload("res://assets/ui/worldmap/confirmed623/rev625/Pretendard-Bold.otf")
const SERIF=preload("res://assets/font/noto_serif_kr/NotoSerifKR-Bold.otf")
const ART="res://assets/ui/worldmap/confirmed623/"
const REV=ART+"rev625/"
const GOLD=Color("#c0a56a")
const IVORY=Color("#fff6df")
const MUTED=Color("#a8b8b9")
const GREEN=Color("#8fe0a8")
const WARN=Color("#f1a38c")
const COMMAND="conscript"
const STEP=100
var hud:Control
var world_map:Node
var city_id:=""
var selected_hero_id:=""
var amount:=100
var rows:VBoxContainer
var row_buttons:Dictionary={}
var row_amounts:Dictionary={}
var candidates:Array[Dictionary]=[]
var selected_plan:Dictionary={}
var validation:Dictionary={}
var close_button:Button
var recruit_button:Button
var minus_button:Button
var plus_button:Button
var slider:HSlider
var city_label:Label
var section_city:Label
var amount_label:Label
var limit_label:Label
var gold_cost:Label
var food_cost:Label
var population_value:Label
var population_arrow:Label
var population_after:Label
var national_gold:Label
var national_food:Label
var city_troop_title:Label
var troops_before:Label
var troops_after:Label
var troop_arrow:Label
var hero_name:Label
var center_portrait:TextureRect
var status:Label
var empty_label:Label
var background:ColorRect
var _round_material:ShaderMaterial
var _portrait_material:ShaderMaterial
var _row_sig:=""
var _portrait_id:="!"
var _last_result:=""
var _last_result_ok:=false
var _refresh_elapsed:=0.0
var _can_send:=false
var _opened:=false
var _right_group:Control
var _left_group:Control
var _center_group:Control
var _footer_group:Control

func _ready()->void:
	name="MilitaryWindow640"
	mouse_filter=Control.MOUSE_FILTER_STOP
	var sh:=Shader.new()
	sh.code="shader_type canvas_item; uniform vec2 atlas_origin=vec2(0.0); uniform vec2 atlas_scale=vec2(1.0); void fragment(){vec4 c=COLOR;vec2 local_uv=(UV-atlas_origin)/atlas_scale;c.a*=1.0-smoothstep(.48,.5,distance(local_uv,vec2(.5)));COLOR=c;}"
	_round_material=ShaderMaterial.new();_round_material.shader=sh
	var portrait_shader:=Shader.new()
	portrait_shader.code="shader_type canvas_item;uniform bool opaque_fallback=false;void fragment(){vec4 c=COLOR;float edge=smoothstep(0.0,.06,UV.x)*(1.0-smoothstep(.94,1.0,UV.x));if(opaque_fallback){edge=smoothstep(0.0,.18,UV.x)*(1.0-smoothstep(.82,1.0,UV.x))*smoothstep(0.0,.13,UV.y);}c.a*=edge*(1.0-smoothstep(.68,.99,UV.y));COLOR=c;}"
	_portrait_material=ShaderMaterial.new();_portrait_material.shader=portrait_shader
	_build()
	hide()

func _box(c:Color,border:=GOLD,r:=8)->StyleBoxFlat:
	var style:=StyleBoxFlat.new();style.bg_color=c;style.border_color=border;style.set_border_width_all(1);style.set_corner_radius_all(r);style.corner_detail=clampi(6+r/4,8,32)
	style.content_margin_left=14;style.content_margin_right=14
	return style

func _group(key:String,at:Vector2,dim:Vector2)->Control:
	var n:=Control.new();n.name=key;n.position=at;n.size=dim;n.mouse_filter=MOUSE_FILTER_IGNORE;add_child(n);return n

func _text(parent:Node,key:String,t:String,at:Vector2,dim:Vector2,sz:int,col:=IVORY,serif:=false)->Label:
	var label:=Label.new();label.name=key;label.text=t;label.position=at;label.size=dim
	label.add_theme_font_override("font",SERIF if serif else BODY)
	label.add_theme_font_size_override("font_size",sz);label.add_theme_color_override("font_color",col)
	label.mouse_filter=MOUSE_FILTER_IGNORE;parent.add_child(label);return label

func _line(parent:Node,at:Vector2,w:float)->void:
	var l:=ColorRect.new();l.color=Color(.75,.65,.39,.61);l.position=at;l.size=Vector2(w,1.5);l.mouse_filter=MOUSE_FILTER_IGNORE;parent.add_child(l)

func _button(parent:Node,key:String,t:String,at:Vector2,dim:Vector2,callback:Callable,r:=8)->Button:
	var b:=Button.new();b.name=key;b.text=t;b.position=at;b.size=dim;b.focus_mode=Control.FOCUS_NONE
	b.add_theme_font_override("font",BODY);b.add_theme_font_size_override("font_size",24);b.add_theme_color_override("font_color",IVORY);b.add_theme_color_override("font_disabled_color",MUTED.darkened(.2))
	b.add_theme_stylebox_override("normal",_box(Color("#1a333c"),GOLD,r));b.add_theme_stylebox_override("hover",_box(Color("#294d57"),GOLD,r));b.add_theme_stylebox_override("pressed",_box(Color("#66522f"),GOLD,r));b.add_theme_stylebox_override("disabled",_box(Color(.035,.065,.075,.8),Color(.34,.39,.38,.6),r))
	if callback.is_valid():b.pressed.connect(callback)
	parent.add_child(b);return b

func _art(parent:Node,key:String,texture:Texture2D,at:Vector2,dim:Vector2,circle:=false)->TextureRect:
	var t:=TextureRect.new();t.name=key;t.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;t.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;t.mouse_filter=MOUSE_FILTER_IGNORE
	if circle:
		t.material=_round_material;t.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		if texture is AtlasTexture:
			var atlas:=texture as AtlasTexture
			var local_material:=_round_material.duplicate() as ShaderMaterial
			local_material.set_shader_parameter("atlas_origin",atlas.region.position/atlas.atlas.get_size())
			local_material.set_shader_parameter("atlas_scale",atlas.region.size/atlas.atlas.get_size())
			t.material=local_material
	t.texture=texture;t.position=at;t.size=dim;parent.add_child(t);return t

func _right_text(parent:Node,key:String,t:String,at:Vector2,dim:Vector2,sz:int,col:=IVORY)->Label:
	var l:=_text(parent,key,t,at,dim,sz,col);l.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;return l

func _heading(parent:Node,key:String,t:String,y:float,w:float)->Label:
	var l:=_text(parent,key,t,Vector2(18,y),Vector2(w-36,40),27,Color("#ffe3a3"),true);_line(parent,Vector2(0,y+46),w);return l

func _build()->void:
	# Screen-space wash of the live map, using the approved dark teal/gold presentation.
	background=ColorRect.new();background.name="LiveMapBackdrop";background.mouse_filter=MOUSE_FILTER_IGNORE
	var sh:=Shader.new()
	sh.code="shader_type canvas_item;uniform sampler2D screen_tex:hint_screen_texture,filter_linear_mipmap;void fragment(){vec3 map=textureLod(screen_tex,SCREEN_UV,4.0).rgb;float mid=smoothstep(.20,.43,UV.x)*(1.0-smoothstep(.57,.70,UV.x));vec3 ink=vec3(.027,.065,.079);COLOR=vec4(mix(ink,map*.32,mid*.72),1.0);}"
	var mat:=ShaderMaterial.new();mat.shader=sh;background.material=mat;add_child(background)
	_left_group=_group("LeftColumn",Vector2(34,0),Vector2(440,1080))
	_text(_left_group,"Title","모병",Vector2(0,30),Vector2(350,50),38,IVORY,true)
	city_label=_text(_left_group,"CityName","",Vector2(2,85),Vector2(430,30),20,MUTED)
	_heading(_left_group,"ScaleHeading","얼마나 모을까",150,440)
	_text(_left_group,"ScaleLabel","모병 규모",Vector2(18,211),Vector2(200,52),26,IVORY,true)
	amount_label=_right_text(_left_group,"Amount","",Vector2(195,206),Vector2(225,62),44)
	minus_button=_button(_left_group,"Decrease","−",Vector2(18,291),Vector2(44,44),_step.bind(-STEP),22)
	minus_button.set_meta("sfx_silent",true)
	plus_button=_button(_left_group,"Increase","+",Vector2(378,291),Vector2(44,44),_step.bind(STEP),22)
	plus_button.set_meta("sfx_silent",true)
	slider=HSlider.new();slider.name="RecruitScale";slider.position=Vector2(77,296);slider.size=Vector2(286,34);slider.min_value=STEP;slider.max_value=STEP;slider.step=STEP;slider.value_changed.connect(_slider_changed)
	var trough:=_box(Color(.13,.19,.19,.85),Color(.29,.34,.34,.75),6);trough.set_content_margin_all(3)
	var filled:=_box(Color("#bd9c52"),GOLD,6);filled.set_content_margin_all(3)
	var filled_hover:=_box(Color("#e3c46f"),GOLD,6);filled_hover.set_content_margin_all(3)
	slider.add_theme_stylebox_override("slider",trough)
	slider.add_theme_stylebox_override("grabber_area",filled);slider.add_theme_stylebox_override("grabber_area_highlight",filled_hover)
	var grip:=Image.new();grip.load_svg_from_string('<svg width="24" height="24" xmlns="http://www.w3.org/2000/svg"><defs><radialGradient id="g" cx="35%" cy="30%"><stop stop-color="#fff8d8"/><stop offset="1" stop-color="#c3a35e"/></radialGradient></defs><circle cx="12" cy="12" r="10.5" fill="url(#g)" stroke="#dfc17e" stroke-width="1.2"/></svg>')
	var grip_texture:=ImageTexture.create_from_image(grip);slider.add_theme_icon_override("grabber",grip_texture);slider.add_theme_icon_override("grabber_highlight",grip_texture);slider.add_theme_icon_override("grabber_disabled",grip_texture)
	_left_group.add_child(slider)
	limit_label=_text(_left_group,"RecruitLimit","",Vector2(18,344),Vector2(402,70),19,MUTED)
	limit_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_heading(_left_group,"CostHeading","드는 것",442,440)
	_text(_left_group,"GoldCaption","금",Vector2(18,503),Vector2(200,30),20,MUTED)
	_text(_left_group,"FoodCaption","식량",Vector2(220,503),Vector2(200,30),20,MUTED)
	_art(_left_group,"GoldIcon",load(hud.CRAFT+"res_gold.png"),Vector2(18,543),Vector2(46,46))
	_art(_left_group,"FoodIcon",load(hud.CRAFT+"res_rice.png"),Vector2(220,543),Vector2(46,46))
	gold_cost=_text(_left_group,"GoldCost","",Vector2(77,543),Vector2(136,50),32)
	food_cost=_text(_left_group,"FoodCost","",Vector2(279,543),Vector2(141,50),32)
	section_city=_heading(_left_group,"CityHeading","",620,440)
	_text(_left_group,"PopulationCaption","인구",Vector2(18,682),Vector2(100,40),20,MUTED)
	population_value=_text(_left_group,"Population","",Vector2(105,676),Vector2(160,44),25)
	population_arrow=_text(_left_group,"PopulationArrow","→",Vector2(275,676),Vector2(25,44),25)
	population_after=_text(_left_group,"PopulationAfter","",Vector2(306,676),Vector2(114,44),25,WARN)
	_text(_left_group,"NationalGoldCaption","국고 금",Vector2(18,731),Vector2(130,40),20,MUTED)
	national_gold=_right_text(_left_group,"NationalGold","",Vector2(136,725),Vector2(284,44),25)
	_text(_left_group,"NationalFoodCaption","국고 식량",Vector2(18,780),Vector2(130,40),20,MUTED)
	national_food=_right_text(_left_group,"NationalFood","",Vector2(136,774),Vector2(284,44),25)
	_center_group=_group("CenterColumn",Vector2(480,0),Vector2(770,1080))
	center_portrait=_art(_center_group,"CommanderPortrait",null,Vector2(0,55),Vector2(770,920));center_portrait.material=_portrait_material
	city_troop_title=_text(_center_group,"TroopTitle","",Vector2(70,747),Vector2(630,41),23,Color("#e9cd88"),true)
	troops_before=_text(_center_group,"TroopsBefore","",Vector2(65,790),Vector2(250,94),66)
	troop_arrow=_text(_center_group,"TroopArrow","→",Vector2(316,800),Vector2(90,80),53,MUTED);troop_arrow.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	troops_after=_text(_center_group,"TroopsAfter","",Vector2(406,790),Vector2(300,94),66,GREEN)
	hero_name=_text(_center_group,"SelectedCommander","",Vector2(73,890),Vector2(630,45),29,IVORY,true)
	_right_group=_group("RightColumn",Vector2(1300,0),Vector2(572,1080))
	_heading(_right_group,"CommanderHeading","누가 모을까",150,572)
	_right_text(_right_group,"ExpectedCaption","모이는 병사",Vector2(380,157),Vector2(174,32),18,MUTED)
	var scroller:=ScrollContainer.new();scroller.name="OfficerScroll";scroller.position=Vector2(0,198);scroller.size=Vector2(572,414);scroller.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;_right_group.add_child(scroller)
	rows=VBoxContainer.new();rows.name="OfficerRows";rows.size_flags_horizontal=Control.SIZE_EXPAND_FILL;rows.add_theme_constant_override("separation",0);scroller.add_child(rows)
	empty_label=_text(_right_group,"Empty","",Vector2(18,220),Vector2(530,80),23,MUTED);empty_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_footer_group=_group("Footer",Vector2(1300,0),Vector2(572,1080))
	status=_text(_footer_group,"Result","",Vector2(18,956),Vector2(398,98),17,MUTED);status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	recruit_button=_button(_footer_group,"ConfirmRecruit","",Vector2(421,883),Vector2(174,174),_commit,87)
	recruit_button.set_meta("sfx_id","command_confirm")
	_art(recruit_button,"Sky",load("res://assets/ui/turn_button/sky_1_day.png"),Vector2(8,8),Vector2(158,158),true)
	var ring:=Panel.new();ring.name="InnerGoldRing";ring.position=Vector2(8,8);ring.size=Vector2(158,158);ring.mouse_filter=MOUSE_FILTER_IGNORE
	var rim:=_box(Color(0,0,0,0),Color("#e3ca8b"),79);rim.set_border_width_all(3);ring.add_theme_stylebox_override("panel",rim)
	recruit_button.add_child(ring)
	var cap:=_text(recruit_button,"Caption","모은다",Vector2(6,103),Vector2(162,53),32,IVORY,true);cap.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	recruit_button.mouse_entered.connect(_paint_confirm);recruit_button.mouse_exited.connect(_paint_confirm)
	recruit_button.button_down.connect(_paint_confirm);recruit_button.button_up.connect(_paint_confirm)
	close_button=_button(self,"Close","×",Vector2(1840,34),Vector2(56,56),Callable(hud,"_close_military_window"));close_button.add_theme_font_size_override("font_size",34)

func begin(logical_size:Vector2)->void:
	_opened=true;city_id="";selected_hero_id="";amount=STEP;_last_result="";_last_result_ok=false
	_portrait_id="!";_row_sig="!";show();synchronize(logical_size);_refresh()

func finish()->void:
	_opened=false;hide()

func synchronize(logical_size:Vector2)->void:
	size=logical_size;background.size=size
	var dx:float=logical_size.x-1920.0
	var dy:float=logical_size.y-1080.0
	_center_group.position.x=480.0+dx*.5;_right_group.position.x=1300.0+dx;_footer_group.position=Vector2(1300.0+dx,dy)
	close_button.position.x=logical_size.x-80.0
	if _opened and city_id!=str(world_map.get("selected_city_id")):_refresh()

func _process(delta:float)->void:
	if not _opened or not visible:return
	_refresh_elapsed+=delta
	if _refresh_elapsed>=.25:
		_refresh_elapsed=0.0;_refresh()

func _input(event:InputEvent)->void:
	if _opened and is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		hud.call("_close_military_window");get_viewport().set_input_as_handled()

func _count(n:int)->String:
	return preload("res://scripts/worldmap/ui/worldmap_nation_window_640.gd").format_count(n)

func _step(value:int)->void:
	slider.value=clampf(slider.value+value,slider.min_value,slider.max_value)

func _slider_changed(value:float)->void:
	if not _opened:return
	amount=int(value);_last_result="";_refresh()

func _choose(id:String)->void:
	if not candidates.any(func(row):return str(row.hero_id)==id):return
	selected_hero_id=id;_last_result="";_refresh()

func _headshot(hero:Dictionary)->Texture2D:
	var source:=WorldMapHeroPortraitHelper.load_hero_face_texture(hero)
	if source==null:return null
	var dim:=source.get_size()
	# 640 reference: portrait background-size 180%, upper 12% framing.
	var side:=minf(dim.x,dim.y)/1.8
	var atlas:=AtlasTexture.new();atlas.atlas=source;atlas.region=Rect2((dim.x-side)*.5,maxf(0.0,(dim.y-side)*.12),side,side)
	return atlas

func _rebuild_rows()->void:
	var ids:Array=[]
	for row in candidates:ids.append(str(row.hero_id))
	var sig:=str(ids)
	if sig==_row_sig:return
	_row_sig=sig;row_buttons.clear();row_amounts.clear()
	for old in rows.get_children():rows.remove_child(old);old.queue_free()
	for row in candidates:
		var id:=str(row.hero_id);var hero:Dictionary=row.hero
		var r:=Control.new();r.custom_minimum_size=Vector2(550,82);r.mouse_filter=MOUSE_FILTER_IGNORE;rows.add_child(r)
		var b:=_button(r,"Officer_"+id,"",Vector2.ZERO,Vector2(552,82),_choose.bind(id),0)
		b.toggle_mode=true
		b.add_theme_stylebox_override("normal",_box(Color(.02,.055,.065,.16),Color(.52,.48,.35,.22),0))
		b.add_theme_stylebox_override("hover",_box(Color(.13,.23,.25,.8),GOLD,0))
		b.add_theme_stylebox_override("pressed",_box(Color(.22,.19,.12,.85),GOLD,0))
		row_buttons[id]=b
		var circle:=Panel.new();circle.position=Vector2(14,11);circle.size=Vector2(60,60);circle.mouse_filter=MOUSE_FILTER_IGNORE;circle.add_theme_stylebox_override("panel",_box(Color("#29383e"),GOLD,30));r.add_child(circle)
		_art(r,"Portrait",_headshot(hero),Vector2(16,13),Vector2(56,56),true)
		_text(r,"OfficerName",str(row.name),Vector2(89,23),Vector2(172,40),25,IVORY,true)
		_text(r,"Stats","통솔 %d  무력 %d"%[WorldMapOfficerDispatch.stat(hero,"leadership"),WorldMapOfficerDispatch.stat(hero,"martial")],Vector2(263,27),Vector2(176,30),18,MUTED)
		row_amounts[id]=_right_text(r,"Expected","",Vector2(438,23),Vector2(101,40),28)
		_line(r,Vector2(0,81),552)

func _refresh()->void:
	var cid:=str(world_map.get("selected_city_id"))
	var own:=not cid.is_empty() and bool(world_map.call("_is_city_owned_by_player_mvp",cid))
	if cid!=city_id:
		city_id=cid;selected_hero_id="";amount=STEP;_last_result=""
	var entry:Dictionary=world_map.call("_get_city_hud_entry",cid)
	var text_city:=str(world_map.call("_format_city_name_by_id",cid,cid)) if not cid.is_empty() else "성 선택"
	city_label.text=text_city;section_city.text=text_city;city_troop_title.text=text_city+"의 병력"
	var military:Object=world_map.call("_ensure_military_controller")
	var limit:=int(military.call("get_recruitment_limit_by_loyalty",cid)) if own else 0
	var loyalty:=int(world_map.call("_get_city_loyalty_value",entry)) if own else 0
	if own:candidates=WorldMapOfficerDispatch.candidates(world_map,cid,COMMAND)
	else:candidates.clear()
	if not candidates.any(func(r):return str(r.hero_id)==selected_hero_id):
		selected_hero_id=str(candidates[0].hero_id) if not candidates.is_empty() else ""
	_rebuild_rows()
	amount=clampi(amount,STEP,maxi(STEP,limit))
	slider.max_value=maxi(STEP,limit);slider.set_value_no_signal(amount)
	slider.editable=own and limit>=STEP and not candidates.is_empty()
	minus_button.disabled=not slider.editable or amount<=STEP;plus_button.disabled=not slider.editable or amount>=limit
	amount_label.text=_count(amount) if own and limit>=STEP else "—"
	limit_label.text=_loyalty_description(loyalty,limit) if own else "아군 성을 선택하면 모병할 수 있습니다."
	var old_request:=str(military.get("requested_officer_id"))
	selected_plan={};validation={}
	for row in candidates:
		var id:=str(row.hero_id)
		military.set("requested_officer_id",id)
		var plan:Dictionary=military.call("get_recruit_plan",cid,amount)
		var is_selected:=id==selected_hero_id
		if row_buttons.has(id):row_buttons[id].set_pressed_no_signal(is_selected)
		if row_amounts.has(id):
			row_amounts[id].text="+"+_count(int(plan.get("amount",0))) if bool(plan.get("ok",false)) and limit>=STEP else "—"
			row_amounts[id].add_theme_color_override("font_color",GREEN if is_selected else IVORY)
		if is_selected:selected_plan=plan
	if not selected_hero_id.is_empty():
		military.set("requested_officer_id",selected_hero_id)
		validation=military.call("can_recruit_troops",cid,amount)
	military.set("requested_officer_id",old_request)
	_can_send=own and not selected_hero_id.is_empty() and bool(validation.get("ok",false))
	recruit_button.disabled=not _can_send
	_paint_confirm()
	empty_label.visible=candidates.is_empty();empty_label.text="보낼 수 있는 장수가 없습니다." if own else "아군 성에서만 모병할 수 있습니다."
	var cost:Dictionary=military.call("calculate_recruitment_cost",amount) if own and limit>=STEP else {}
	var gold:=int(cost.get("gold",0));var food:=int(cost.get("food",0))
	gold_cost.text=_count(gold) if not cost.is_empty() else "—";food_cost.text=_count(food) if not cost.is_empty() else "—"
	var pop:=int(entry.get("population",0))
	var troops:=int(world_map.call("_get_city_troops_for_battle_context",cid)) if own else 0
	var stock:Dictionary=world_map.call("_get_player_national_resource_stock_mvp")
	var ng:=int(stock.get("gold",0));var nf:=int(world_map.call("_get_total_recruitment_food_stock"))
	population_value.text=_count(pop) if own else "—"
	population_after.text=_count(maxi(0,pop-int(selected_plan.get("population_cost",0)))) if _can_send else ""
	population_arrow.visible=_can_send;population_after.visible=_can_send
	_layout_population_numbers()
	national_gold.text=_count(ng)+" → "+_count(ng-gold) if _can_send else _count(ng)
	national_food.text=_count(nf)+" → "+_count(nf-food) if _can_send else _count(nf)
	troops_before.text=_count(troops) if own else "—"
	troops_after.text=_count(troops+int(selected_plan.get("amount",0))) if _can_send else "—"
	_layout_troop_numbers()
	var h:Dictionary=world_map.call("_get_hero_entry",selected_hero_id)
	hero_name.text=str(h.get("display_name",h.get("name","")))
	if selected_hero_id!=_portrait_id:
		_portrait_id=selected_hero_id
		var path:=WorldMapHeroPortraitHelper.get_hero_large_portrait_path(h)
		var approved_cutout:=path.begins_with(REV+"governor_")
		var supplied_cutout:=path.begins_with("res://assets/heroes/portraits_cutout/")
		center_portrait.texture=WorldMapHeroPortraitHelper.load_hero_large_portrait_texture(h)
		center_portrait.size=Vector2(770,770) if supplied_cutout else Vector2(770,920)
		center_portrait.position.y=WorldMapHeroPortraitHelper.large_portrait_top_y(center_portrait.texture,55.0)
		_portrait_material.set_shader_parameter("opaque_fallback",not (approved_cutout or supplied_cutout))
		center_portrait.visible=center_portrait.texture!=null
	if not _last_result.is_empty():
		status.text=_last_result
		if not _can_send:
			status.text+="
"+str(world_map.call("_format_recruitment_failure_hint",str(validation.get("reason","officer"))))
		status.add_theme_color_override("font_color",GREEN if _last_result_ok and _can_send else WARN)
	elif not own:
		status.text="아군 성을 선택하세요.";status.add_theme_color_override("font_color",WARN)
	elif not _can_send:
		var reason:=str(validation.get("reason","officer"))
		status.text=str(world_map.call("_format_recruitment_failure_hint",reason));status.add_theme_color_override("font_color",WARN)
	else:
		status.text="통솔과 무력이 높을수록 많이 모인다.\n병사는 바로 들어오고, %s %s 쉰다."%[WorldMapUiText.with_topic(hero_name.text),WorldMapUiText.turn_words(WorldMapOfficerDispatch.busy_turns(COMMAND))];status.add_theme_color_override("font_color",MUTED)

## Pure query of the current military controller ladder: no copied threshold table.
func _loyalty_description(loyalty:int,limit:int)->String:
	var text:="충성도가 %d%s 한 번에 %s까지"%[loyalty,WorldMapUiText.number_particle(loyalty,"이라","라"),_count(limit)]
	for next in range(loyalty+1,101):
		var cap:=WorldMapMilitaryController.get_recruitment_limit_for_loyalty(next)
		if cap>limit:
			return text+"\n%d이 되면 %s까지 늘어난다"%[next,_count(cap)]
	return text

func _measure(text:String,font_size:int)->float:
	return ceilf(BODY.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x)

func _layout_population_numbers()->void:
	var right:=420.0;var gap:=8.0
	var first_width:=_measure(population_value.text,25)
	if population_after.visible:
		var after_width:=_measure(population_after.text,25)
		var arrow_width:=_measure(population_arrow.text,25)
		population_after.position.x=right-after_width;population_after.size.x=after_width
		population_arrow.position.x=population_after.position.x-gap-arrow_width;population_arrow.size.x=arrow_width
		right=population_arrow.position.x-gap
	population_value.position.x=right-first_width;population_value.size.x=first_width

func _layout_troop_numbers()->void:
	const GAP:=18.0
	var font_size:=66
	var arrow_size:=53
	var before_width:=_measure(troops_before.text,font_size)
	var after_width:=_measure(troops_after.text,font_size)
	var arrow_width:=_measure(troop_arrow.text,arrow_size)
	while before_width+after_width+arrow_width+GAP*2.0>655.0 and font_size>36:
		font_size-=2;arrow_size=maxi(30,int(font_size*.8))
		before_width=_measure(troops_before.text,font_size);after_width=_measure(troops_after.text,font_size);arrow_width=_measure(troop_arrow.text,arrow_size)
	troops_before.add_theme_font_size_override("font_size",font_size);troops_after.add_theme_font_size_override("font_size",font_size);troop_arrow.add_theme_font_size_override("font_size",arrow_size)
	troops_before.position.x=65.0;troops_before.size.x=before_width
	troop_arrow.position.x=troops_before.position.x+before_width+GAP;troop_arrow.size.x=arrow_width
	troops_after.position.x=troop_arrow.position.x+arrow_width+GAP;troops_after.size.x=after_width

func _paint_confirm()->void:
	if not is_instance_valid(recruit_button):return
	var sky:TextureRect=recruit_button.get_node_or_null("Sky")
	var caption:Label=recruit_button.get_node_or_null("Caption")
	if sky==null or caption==null:return
	sky.modulate=Color(.48,.48,.48,.7) if recruit_button.disabled else (Color(.78,.68,.45,1) if recruit_button.button_pressed else (Color(1.15,1.10,.95,1) if recruit_button.is_hovered() else Color.WHITE))
	caption.modulate=Color(.65,.65,.65,1) if recruit_button.disabled else Color.WHITE

func _commit()->void:
	if not _opened:return
	# Fresh availability at click time prevents stale selection, resource, loyalty and turn state.
	_refresh()
	if not _can_send:return
	var officer:=selected_hero_id;var cid:=city_id;var base:=amount
	var military:Object=world_map.call("_ensure_military_controller")
	var old_request:=str(military.get("requested_officer_id"))
	var before:=int(world_map.call("_get_city_troops_for_battle_context",cid))
	military.set("requested_officer_id",officer)
	world_map.call("_on_city_info_recruitment_requested",cid,base)
	military.set("requested_officer_id",old_request)
	var after:=int(world_map.call("_get_city_troops_for_battle_context",cid))
	_last_result_ok=after>before
	if _last_result_ok:
		_last_result="%s 모병 +%s명\n%s → %s"%[city_label.text,_count(after-before),_count(before),_count(after)]
	else:
		var last:Dictionary=(world_map.get("_player_state") as Dictionary).get("last_recruitment_result",{})
		_last_result=str(world_map.call("_format_recruitment_failure_hint",str(last.get("reason",""))))
	_refresh()
