extends Control
## 640 diplomacy: presentation only; the existing coordinator/ledger is the sole executor.
const BODY=preload("res://assets/ui/worldmap/confirmed623/rev625/Pretendard-Bold.otf")
const SERIF=preload("res://assets/font/noto_serif_kr/NotoSerifKR-Bold.otf")
const ART="res://assets/ui/worldmap/confirmed623/"
const REV=ART+"rev625/"
const GOLD=Color("#c0a56a")
const IVORY=Color("#fff6df")
const MUTED=Color("#a8b8b9")
const GREEN=Color("#8fe0a8")
const WARN=Color("#f1a38c")
const ACTIONS=["envoy","tribute","trade_agreement","restore_relations","alliance_proposal"]
const SERVICE=preload("res://scripts/worldmap/actions/diplomacy_action_service.gd")
const REQUESTS=preload("res://scripts/worldmap/actions/strategy_request_service.gd")
const STATUS=preload("res://scripts/worldmap/diplomacy_spy/diplomacy_spy_helpers.gd")
var hud:Control
var world_map:Node
var controller:RefCounted
var city_id:=""
var selected_faction:=""
var selected_action:="envoy"
var selected_officer_id:=""
var faction_buttons:Dictionary={}
var faction_cities:Dictionary={}
var faction_scores:Dictionary={}
var faction_status:Dictionary={}
var faction_bars:Dictionary={}
var action_buttons:Dictionary={}
var action_desc:Dictionary={}
var action_cost:Dictionary={}
var action_cooldown:Dictionary={}
var officer_buttons:Dictionary={}
var officer_values:Dictionary={}
var validations:Dictionary={}
var contexts:Dictionary={}
var faction_rows:VBoxContainer
var officer_rows:VBoxContainer
var close_button:Button
var legacy:Button
var send_button:Button
var player_label:Label
var center_portrait:TextureRect
var governor_face:TextureRect
var center_crest:TextureRect
var center_disc:Panel
var trade_threshold_marker:ColorRect
var trade_threshold_hint:Label
var trade_threshold:=0
var center_faction:Label
var center_name:Label
var center_city:Label
var center_relation:Label
var center_bar:ColorRect
var center_help:Label
var judgement_title:Label
var judgement_score:Label
var judgement_cost:Label
var judgement_cost_caption:Label
var judgement_tech_caption:Label
var judgement_tech:Label
var judgement_breakdown:Dictionary={}
var judgement_envoy:Label
var judgement_result:Label
var judgement_explanation:Label
var status:Label
var notice:Label
var empty_faction:Label
var empty_officer:Label
var _left:Control
var _center:Control
var _right:Control
var _footer:Control
var _background:ColorRect
var _portrait_material:ShaderMaterial
var _round_material:ShaderMaterial
var _faction_sig:=""
var _officer_sig:=""
var _portrait_key:="!"
var _officers:Array[Dictionary]=[]
var _pending:Dictionary={}
var _relation:Dictionary={}
var _last_result:=""
var _last_success:=false
var _opened:=false
var _elapsed:=0.0

func _ready()->void:
	name="DiplomacyWindow640"
	mouse_filter=Control.MOUSE_FILTER_STOP
	var sh:=Shader.new()
	sh.code="shader_type canvas_item;uniform vec2 atlas_origin=vec2(0.0);uniform vec2 atlas_scale=vec2(1.0);void fragment(){vec4 c=COLOR;vec2 local_uv=(UV-atlas_origin)/atlas_scale;c.a*=1.0-smoothstep(.48,.5,distance(local_uv,vec2(.5)));COLOR=c;}"
	_round_material=ShaderMaterial.new();_round_material.shader=sh
	var ps:=Shader.new()
	ps.code="shader_type canvas_item;uniform bool opaque_fallback=false;void fragment(){vec4 c=COLOR;float edge=smoothstep(0.0,.06,UV.x)*(1.0-smoothstep(.94,1.0,UV.x));if(opaque_fallback){edge=smoothstep(0.0,.18,UV.x)*(1.0-smoothstep(.82,1.0,UV.x))*smoothstep(0.0,.13,UV.y);}float lower=smoothstep(.48,.82,UV.y);c.rgb*=mix(1.0,.28,lower);c.a*=edge*(1.0-smoothstep(.54,.91,UV.y));COLOR=c;}"
	_portrait_material=ShaderMaterial.new();_portrait_material.shader=ps
	_build();hide()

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
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter=MOUSE_FILTER_IGNORE;parent.add_child(label);return label

func _line(parent:Node,at:Vector2,w:float)->void:
	var l:=ColorRect.new();l.color=Color(.75,.65,.39,.61);l.position=at;l.size=Vector2(w,1.5);l.mouse_filter=MOUSE_FILTER_IGNORE;parent.add_child(l)

func _button(parent:Node,key:String,t:String,at:Vector2,dim:Vector2,callback:Callable,r:=8)->Button:
	var b:=Button.new();b.name=key;b.text=t;b.position=at;b.size=dim;b.focus_mode=Control.FOCUS_NONE
	b.add_theme_font_override("font",BODY);b.add_theme_font_size_override("font_size",24);b.add_theme_color_override("font_color",IVORY);b.add_theme_color_override("font_disabled_color",MUTED.darkened(.2))
	b.add_theme_stylebox_override("normal",_box(Color("#1a333c"),GOLD,r));b.add_theme_stylebox_override("hover",_box(Color("#294d57"),GOLD,r));b.add_theme_stylebox_override("pressed",_box(Color("#66522f"),GOLD,r));b.add_theme_stylebox_override("disabled",_box(Color(.035,.065,.075,.8),Color(.34,.39,.38,.6),r))
	if callback.is_valid():b.pressed.connect(callback)
	parent.add_child(b);return b

func _setup_row_selection(b:Button)->void:
	b.add_theme_stylebox_override("pressed",_box(Color(0,0,0,0),Color.TRANSPARENT,0))
	b.add_theme_stylebox_override("hover_pressed",_box(Color(0,0,0,0),Color.TRANSPARENT,0))
	var highlight:=ColorRect.new();highlight.name="SelectionGlow";highlight.mouse_filter=MOUSE_FILTER_IGNORE
	highlight.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shader:=Shader.new()
	shader.code="shader_type canvas_item;void fragment(){float alpha=mix(.24,.025,smoothstep(0.0,1.0,UV.x));COLOR=vec4(.77,.64,.30,alpha);}"
	var mat:=ShaderMaterial.new();mat.shader=shader;highlight.material=mat;b.add_child(highlight)
	var edge:=ColorRect.new();edge.name="SelectionEdge";edge.color=GOLD;edge.position=Vector2.ZERO;edge.size=Vector2(4,b.size.y);edge.mouse_filter=MOUSE_FILTER_IGNORE;b.add_child(edge)
	b.set_meta("selection_glow",highlight);b.set_meta("selection_edge",edge);highlight.hide();edge.hide()

func _set_row_selection(b:Button,chosen:bool)->void:
	b.set_pressed_no_signal(chosen)
	(b.get_meta("selection_glow") as ColorRect).visible=chosen
	(b.get_meta("selection_edge") as ColorRect).visible=chosen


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

## A round head in an existing slot; no hero, no picture.
func _set_face(slot:TextureRect,hero:Dictionary)->void:
	var face:AtlasTexture=_headshot(hero) if not hero.is_empty() else null
	slot.texture=face;slot.visible=face!=null
	if face==null:return
	var round_crop:=_round_material.duplicate() as ShaderMaterial
	round_crop.set_shader_parameter("atlas_origin",face.region.position/face.atlas.get_size())
	round_crop.set_shader_parameter("atlas_scale",face.region.size/face.atlas.get_size())
	slot.material=round_crop

func _headshot(hero:Dictionary)->Texture2D:
	var source:=WorldMapHeroPortraitHelper.load_hero_face_texture(hero)
	if source==null:return null
	var dim:=source.get_size()
	# 640 reference: portrait background-size 180%, upper 12% framing.
	var side:=minf(dim.x,dim.y)/1.8
	var atlas:=AtlasTexture.new();atlas.atlas=source;atlas.region=Rect2((dim.x-side)*.5,maxf(0.0,(dim.y-side)*.12),side,side)
	return atlas

func _scroll(parent:Control,key:String,at:Vector2,dim:Vector2,row_step:int=0)->VBoxContainer:
	var sc:=ScrollContainer.new();sc.name=key;sc.position=at;sc.size=dim
	sc.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;parent.add_child(sc)
	var bar:=sc.get_v_scroll_bar()
	var track:=_box(Color(.12,.18,.20,.35),Color.TRANSPARENT,3);track.set_content_margin_all(0);track.content_margin_left=3;track.content_margin_right=3
	var grip:=_box(Color(.55,.60,.57,.78),Color.TRANSPARENT,3);grip.set_content_margin_all(0);grip.content_margin_left=3;grip.content_margin_right=3
	for style in ["scroll","scroll_focus"]:bar.add_theme_stylebox_override(style,track)
	for style in ["grabber","grabber_highlight","grabber_pressed"]:bar.add_theme_stylebox_override(style,grip)
	if row_step>0:
		bar.step=row_step
		sc.scroll_ended.connect(func():sc.scroll_vertical=roundi(float(sc.scroll_vertical)/row_step)*row_step)
	var box:=VBoxContainer.new();box.name="Rows";box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation",0);sc.add_child(box);return box

func _shadow(label:Label,outline:int=2)->void:
	label.add_theme_color_override("font_shadow_color",Color("#02080b"))
	label.add_theme_color_override("font_outline_color",Color(.015,.035,.045,.9))
	label.add_theme_constant_override("shadow_offset_x",2);label.add_theme_constant_override("shadow_offset_y",2)
	label.add_theme_constant_override("outline_size",outline)

func _build()->void:
	_background=ColorRect.new();_background.name="LiveMapBackdrop";_background.mouse_filter=MOUSE_FILTER_IGNORE
	var sh:=Shader.new()
	sh.code="shader_type canvas_item;uniform sampler2D screen_tex:hint_screen_texture,filter_linear_mipmap;void fragment(){vec3 map=textureLod(screen_tex,SCREEN_UV,4.0).rgb;float mid=smoothstep(.17,.36,UV.x)*(1.0-smoothstep(.48,.68,UV.x));vec3 ink=vec3(.027,.065,.079);COLOR=vec4(mix(ink,map*.33,mid*.82),1.0);}"
	var mat:=ShaderMaterial.new();mat.shader=sh;_background.material=mat;add_child(_background)
	_left=_group("LeftColumn",Vector2(34,0),Vector2(372,1080))
	_text(_left,"Title","외교",Vector2(0,30),Vector2(350,50),38,IVORY,true)
	player_label=_text(_left,"PlayerNation","",Vector2(2,85),Vector2(345,30),20,MUTED)
	_heading(_left,"NationHeading","나라",142,372)
	_right_text(_left,"RelationHeading","관계",Vector2(263,149),Vector2(90,32),18,MUTED)
	faction_rows=_scroll(_left,"FactionScroll",Vector2(0,190),Vector2(372,760))
	empty_faction=_text(_left,"Empty","",Vector2(18,220),Vector2(333,90),22,MUTED);empty_faction.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_center=_group("CenterColumn",Vector2(408,0),Vector2(626,1080))
	center_portrait=_art(_center,"RepresentativePortrait",null,Vector2(-17,80),Vector2(660,860));center_portrait.material=_portrait_material
	center_disc=Panel.new();center_disc.name="FactionDisc";center_disc.position=Vector2(110,224);center_disc.size=Vector2(406,406);center_disc.mouse_filter=MOUSE_FILTER_IGNORE;_center.add_child(center_disc)
	center_crest=_art(center_disc,"FactionEmblem",null,Vector2(48,48),Vector2(310,310))
	center_faction=_text(_center,"Faction","",Vector2(61,720),Vector2(548,44),25,Color("#e9cd88"),true);_shadow(center_faction)
	center_name=_text(_center,"Representative","",Vector2(61,764),Vector2(550,72),57,IVORY,true);_shadow(center_name,4)
	center_city=_text(_center,"City","",Vector2(61,837),Vector2(550,40),24,IVORY,true);_shadow(center_city)
	governor_face=_art(_center,"GovernorFace",null,Vector2(63,840),Vector2(42,42),true)
	center_help=_text(_center,"TargetHint","",Vector2(61,884),Vector2(550,56),20,MUTED);center_help.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var rail:=ColorRect.new();rail.name="RelationTrack";rail.position=Vector2(61,962);rail.size=Vector2(500,10);rail.color=Color("#34454a");rail.mouse_filter=MOUSE_FILTER_IGNORE;_center.add_child(rail)
	center_bar=ColorRect.new();center_bar.name="RelationFill";center_bar.position=rail.position;center_bar.size=Vector2(0,10);center_bar.color=GOLD;center_bar.mouse_filter=MOUSE_FILTER_IGNORE;_center.add_child(center_bar)
	center_relation=_right_text(_center,"Relation","",Vector2(300,978),Vector2(260,35),25,Color("#ffe3a3"))
	trade_threshold_marker=ColorRect.new();trade_threshold_marker.name="TradeThreshold";trade_threshold_marker.position=Vector2(61,953);trade_threshold_marker.size=Vector2(3,28);trade_threshold_marker.color=IVORY;trade_threshold_marker.mouse_filter=MOUSE_FILTER_IGNORE;_center.add_child(trade_threshold_marker)
	trade_threshold_hint=_text(_center,"TradeThresholdHint","",Vector2(61,977),Vector2(290,58),17,MUTED)
	trade_threshold_hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_right=_group("RightColumn",Vector2(1040,0),Vector2(836,1080))
	_heading(_right,"ActionHeading","무엇을 할까",58,836)
	_right_text(_right,"CostsHeading","드는 것",Vector2(548,65),Vector2(110,32),18,MUTED)
	_right_text(_right,"CooldownHeading","다음까지",Vector2(720,65),Vector2(98,32),18,MUTED)
	for i in range(ACTIONS.size()):
		var id:String=ACTIONS[i];var y:=107.0+i*69
		var block:=Control.new();block.position=Vector2(0,y);block.size=Vector2(836,68);block.mouse_filter=MOUSE_FILTER_IGNORE;_right.add_child(block)
		var btn:=_button(block,"Action_"+id,"",Vector2.ZERO,block.size,_choose_action.bind(id),0);btn.toggle_mode=true
		btn.add_theme_stylebox_override("normal",_box(Color(.02,.055,.065,.12),Color(0,0,0,0),0))
		btn.add_theme_stylebox_override("hover",_box(Color(.13,.23,.25,.65),GOLD,0))
		_setup_row_selection(btn)
		# Even blocked rows can be inspected for their real reason; confirmation is separately disabled.
		action_buttons[id]=btn;var def:=SERVICE.get_action_definition(id)
		var name_label:=_text(block,"ActionName",str(def.get("label","")),Vector2(17,13),Vector2(171,40),26,IVORY,true)
		action_desc[id]=_text(block,"Description","",Vector2(174,5),Vector2(359,57),18,MUTED)
		action_desc[id].autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		var cost_area:=HBoxContainer.new();cost_area.name="Resources";cost_area.position=Vector2(548,12);cost_area.size=Vector2(210,44);cost_area.mouse_filter=MOUSE_FILTER_IGNORE;cost_area.add_theme_constant_override("separation",5);block.add_child(cost_area)
		var cost:Dictionary=def.get("cost",{});var values:Dictionary={}
		for resource in ["gold","silk"]:
			if not cost.has(resource):continue
			var icon:=TextureRect.new();icon.texture=load(hud.CRAFT+"res_"+resource+".png");icon.custom_minimum_size=Vector2(32,32);icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;icon.mouse_filter=MOUSE_FILTER_IGNORE;cost_area.add_child(icon)
			var value:=Label.new();value.name=resource;value.add_theme_font_override("font",BODY);value.add_theme_font_size_override("font_size",24);value.add_theme_color_override("font_color",IVORY);value.mouse_filter=MOUSE_FILTER_IGNORE;value.text=_count(int(cost[resource]));cost_area.add_child(value);values[resource]=value
		action_cost[id]=values
		action_cooldown[id]=_right_text(block,"Cooldown","",Vector2(760,15),Vector2(57,35),21,MUTED)
		_line(block,Vector2(0,67),836)
		btn.set_meta("action_name",name_label)
	_heading(_right,"OfficerHeading","누구를 보낼까",490,430)
	officer_rows=_scroll(_right,"OfficerScroll",Vector2(0,538),Vector2(430,288),72)
	empty_officer=_text(_right,"EmptyOfficer","",Vector2(17,552),Vector2(395,90),22,MUTED)
	var j:=Control.new();j.name="Judgement";j.position=Vector2(477,0);j.size=Vector2(359,1080);j.mouse_filter=MOUSE_FILTER_IGNORE;_right.add_child(j)
	judgement_title=_heading(j,"Title","",490,359)
	_text(j,"RelationCaption","지금 관계",Vector2(16,552),Vector2(150,40),20,MUTED)
	judgement_score=_right_text(j,"Score","",Vector2(185,552),Vector2(154,40),28)
	judgement_cost_caption=_text(j,"CostCaption","제안 자원",Vector2(16,604),Vector2(150,40),20,MUTED)
	judgement_cost=_right_text(j,"Cost","",Vector2(130,604),Vector2(209,40),26)
	_text(j,"EnvoyCaption","사신 정치",Vector2(16,654),Vector2(150,40),20,MUTED)
	judgement_envoy=_right_text(j,"EnvoyPolitics","",Vector2(185,654),Vector2(154,40),26)
	judgement_tech_caption=_text(j,"TechCaption","기술·기간 보정",Vector2(16,696),Vector2(205,33),17,MUTED)
	judgement_tech=_right_text(j,"TechDuration","",Vector2(215,696),Vector2(124,33),26)
	_line(j,Vector2(0,735),359)
	judgement_result=_text(j,"ResultScore","",Vector2(16,752),Vector2(164,70),53,GREEN)
	judgement_explanation=_right_text(j,"ResultMeaning","",Vector2(132,744),Vector2(207,100),23,GREEN);judgement_explanation.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_footer=_group("Footer",Vector2(1040,0),Vector2(836,1080))
	status=_text(_footer,"Status","",Vector2(14,900),Vector2(642,58),18,IVORY);status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	notice=_text(_footer,"Notice","턴이 끝나면 답을 듣는다. 사신은 그동안 다른 일을 못 한다.\n동맹을 거절당하면 금과 비단은 돌아오지 않는다.",Vector2(14,961),Vector2(642,92),18,IVORY);notice.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	send_button=_button(_footer,"SendEnvoy","",Vector2(681,883),Vector2(174,174),_send,87)
	send_button.set_meta("sfx_id","command_confirm")
	var sky:=_art(send_button,"Sky",load("res://assets/ui/turn_button/sky_1_day.png"),Vector2(8,8),Vector2(158,158),true)
	var sky_shader:=Shader.new()
	sky_shader.code="shader_type canvas_item;void fragment(){vec4 c=COLOR;float lower=smoothstep(.42,.96,UV.y);c.rgb=mix(c.rgb,vec3(.015,.030,.038),lower*.88);c.a*=1.0-smoothstep(.48,.50,distance(UV,vec2(.5)));COLOR=c;}"
	var sky_material:=ShaderMaterial.new();sky_material.shader=sky_shader;sky.material=sky_material
	var ring:=Panel.new();ring.name="InnerGoldRing";ring.position=Vector2(8,8);ring.size=Vector2(158,158);ring.mouse_filter=MOUSE_FILTER_IGNORE
	var rim:=_box(Color(0,0,0,0),Color("#e3ca8b"),79);rim.set_border_width_all(3);ring.add_theme_stylebox_override("panel",rim);send_button.add_child(ring)
	var cap:=_text(send_button,"Caption","사신을\n보낸다",Vector2(6,77),Vector2(162,78),27,IVORY,true);cap.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;cap.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;_shadow(cap,3)
	legacy=_button(self,"LegacyDetail","지도·상세",Vector2(1655,13),Vector2(155,45),Callable(hud,"_open_legacy_diplomacy"))
	close_button=_button(self,"Close","×",Vector2(1840,13),Vector2(56,45),Callable(hud,"_close_diplomacy_window"));close_button.add_theme_font_size_override("font_size",30)

func begin(logical_size:Vector2)->void:
	controller=world_map.call("_ensure_diplomacy_controller")
	_opened=true;city_id="";selected_faction="";selected_action="envoy";selected_officer_id="";_faction_sig="!";_officer_sig="!";_portrait_key="!";_last_result="";_last_success=false
	show();synchronize(logical_size);_refresh()

func finish()->void:
	_opened=false;hide()

func synchronize(logical_size:Vector2)->void:
	size=logical_size;_background.size=size
	var dx:=logical_size.x-1920.0;var dy:=logical_size.y-1080.0
	_center.position.x=408.0+dx*.5;_right.position.x=1040.0+dx;_footer.position=Vector2(1040.0+dx,dy)
	close_button.position.x=logical_size.x-80.0;legacy.position.x=logical_size.x-265.0
	if _opened and city_id!=str(world_map.get("selected_city_id")):_refresh()

func _process(delta:float)->void:
	if not _opened or not visible:return
	_elapsed+=delta
	if _elapsed>=.4:
		_elapsed=0.0;_refresh()

func _input(event:InputEvent)->void:
	if _opened and is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		hud.call("_close_diplomacy_window");get_viewport().set_input_as_handled()

func _count(n:int)->String:
	return preload("res://scripts/worldmap/ui/worldmap_nation_window_640.gd").format_count(n)

func _owner(cid:String)->String:
	if cid.is_empty():return ""
	return str(world_map.call("_get_city_owner_faction_id_for_trade_display",cid))

func _label_faction(id:String)->String:
	return str(world_map.call("_format_faction_label",id))

func _label_city(id:String)->String:
	return str(world_map.call("_format_city_name_by_id",id,id))

func _pending_for(id:String,pending:Array)->Dictionary:
	for row in pending:
		if str(row.get("domain",""))==REQUESTS.DOMAIN_DIPLOMACY and str(row.get("source_faction_id",""))==str(world_map.call("_get_current_player_faction_id")) and str(row.get("target_faction_id",""))==id:return row
	return {}

func _collect_factions()->Array[String]:
	var player:=str(world_map.call("_get_current_player_faction_id"))
	var entries:Dictionary={}
	var groups:Dictionary={}
	var nearby:Dictionary={};var same_region:Dictionary={};var own_regions:Dictionary={}
	for own in world_map.call("_get_player_city_ids_for_national_stock_mvp"):
		var own_entry:Dictionary=world_map.call("_get_city_hud_entry",own)
		own_regions[str(own_entry.get("region_key",""))]=true
		for n in world_map.call("_get_city_neighbors_mvp",own):
			var nation:=_owner(str(n))
			if not nation.is_empty() and nation!=player:nearby[nation]=true
	for id in world_map.get("_city_markers_by_id").keys():
		var cid:=str(id);var nation:=_owner(cid)
		if nation.is_empty() or nation==player:continue
		var e:Dictionary=world_map.call("_get_city_hud_entry",cid)
		entries[cid]=e
		if not groups.has(nation):groups[nation]=[]
		groups[nation].append(cid)
		if own_regions.has(str(e.get("region_key",""))):same_region[nation]=true
	faction_cities.clear()
	var ids:Array[String]=[]
	for nation in groups:
		var candidates:Array=groups[nation]
		candidates.sort_custom(func(a,b):return hud.call("_nation_representative_before",str(a),str(b),entries,""))
		faction_cities[str(nation)]=str(candidates[0]);ids.append(str(nation))
	ids.sort_custom(func(a,b):
		if nearby.has(a)!=nearby.has(b):return nearby.has(a)
		if same_region.has(a)!=same_region.has(b):return same_region.has(a)
		return _label_faction(a)<_label_faction(b) if _label_faction(a)!=_label_faction(b) else a<b)
	return ids

func _faction_color(id:String)->Color:
	var root3d=hud.host.adapter.root3d
	return root3d.regions.faction_color.get(id,Color("#254652")) if root3d!=null else Color("#254652")

func _rebuild_factions(ids:Array[String])->void:
	var sig:=str(ids)
	if sig==_faction_sig:return
	_faction_sig=sig;faction_buttons.clear();faction_scores.clear();faction_status.clear();faction_bars.clear()
	for old in faction_rows.get_children():faction_rows.remove_child(old);old.queue_free()
	for id in ids:
		var row:=Control.new();row.custom_minimum_size=Vector2(350,106);row.mouse_filter=MOUSE_FILTER_IGNORE;faction_rows.add_child(row)
		var b:=_button(row,"Faction_"+id,"",Vector2.ZERO,Vector2(350,106),_choose_faction.bind(id),0);b.toggle_mode=true
		b.add_theme_stylebox_override("normal",_box(Color(.02,.055,.065,.12),Color(0,0,0,0),0))
		b.add_theme_stylebox_override("hover",_box(Color(.13,.23,.25,.65),GOLD,0))
		_setup_row_selection(b);faction_buttons[id]=b
		var disc:=Panel.new();disc.position=Vector2(14,20);disc.size=Vector2(60,60);disc.mouse_filter=MOUSE_FILTER_IGNORE;disc.add_theme_stylebox_override("panel",_box(_faction_color(id).darkened(.25),GOLD,30));row.add_child(disc)
		var crest:=_art(disc,"Crest",null,Vector2(7,7),Vector2(46,46));hud.dress_crest(disc,crest,id,60.0)
		_text(row,"Nation",_label_faction(id),Vector2(91,13),Vector2(175,38),27,IVORY,true)
		faction_scores[id]=_right_text(row,"Score","",Vector2(269,14),Vector2(65,37),27)
		var track:=ColorRect.new();track.position=Vector2(91,58);track.size=Vector2(243,4);track.color=Color("#37494a");track.mouse_filter=MOUSE_FILTER_IGNORE;row.add_child(track)
		var bar:=ColorRect.new();bar.position=track.position;bar.size=Vector2(0,4);bar.color=GOLD;bar.mouse_filter=MOUSE_FILTER_IGNORE;row.add_child(bar);faction_bars[id]=bar
		faction_status[id]=_text(row,"State","",Vector2(91,68),Vector2(246,30),17,MUTED)
		faction_status[id].text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		_line(row,Vector2(0,105),350)

func _choose_faction(id:String)->void:
	if not faction_cities.has(id):return
	# Selecting the same row explicitly adopts the already selected city.
	var target:=city_id if id==selected_faction and _owner(city_id)==id else str(faction_cities[id])
	var marker=world_map.get("_city_markers_by_id").get(target)
	if marker==null:return
	GameAudio.quietly(marker.city_selected.emit.bind(marker))
	_last_result="";_refresh()

func _choose_action(id:String)->void:
	selected_action=id;_last_result="";_refresh()

func _choose_officer(id:String)->void:
	if _officers.any(func(row):return str(row.hero_id)==id):
		selected_officer_id=id;_last_result="";_refresh()

func _officer_city(hero_id:String)->String:
	for cid in world_map.call("_get_player_city_ids_for_national_stock_mvp"):
		if (world_map.call("_get_city_stationed_hero_ids_for_battle_context",cid) as Array).has(hero_id):return str(cid)
	return ""

func _rebuild_officers()->void:
	var sig:=str(_officers.map(func(row):return [row.hero_id,row.name,row.score,_officer_city(str(row.hero_id))]))
	if sig==_officer_sig:return
	_officer_sig=sig;officer_buttons.clear();officer_values.clear()
	for old in officer_rows.get_children():officer_rows.remove_child(old);old.queue_free()
	for row in _officers:
		var id:=str(row.hero_id);var hero:Dictionary=row.hero
		var line:=Control.new();line.custom_minimum_size=Vector2(410,72);line.mouse_filter=MOUSE_FILTER_IGNORE;officer_rows.add_child(line)
		var b:=_button(line,"Officer_"+id,"",Vector2.ZERO,Vector2(410,72),_choose_officer.bind(id),0);b.toggle_mode=true
		b.add_theme_stylebox_override("normal",_box(Color(.02,.055,.065,.12),Color(0,0,0,0),0))
		b.add_theme_stylebox_override("hover",_box(Color(.13,.23,.25,.65),GOLD,0))
		_setup_row_selection(b);officer_buttons[id]=b
		var disc:=Panel.new();disc.position=Vector2(14,9);disc.size=Vector2(54,54);disc.mouse_filter=MOUSE_FILTER_IGNORE;disc.add_theme_stylebox_override("panel",_box(Color("#29383e"),GOLD,27));line.add_child(disc)
		_art(line,"Portrait",_headshot(hero),Vector2(16,11),Vector2(50,50),true)
		_text(line,"Name",str(row.name),Vector2(80,15),Vector2(160,40),25,IVORY,true)
		var city:=_text(line,"City",_label_city(_officer_city(id)),Vector2(230,20),Vector2(83,32),17,MUTED);city.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		officer_values[id]=_right_text(line,"Politics","정치 %d"%WorldMapOfficerDispatch.stat(hero,"politics"),Vector2(305,20),Vector2(90,32),20)
		_line(line,Vector2(0,71),410)

func _refresh()->void:
	if not _opened:return
	var player:=str(world_map.call("_get_current_player_faction_id"))
	player_label.text=_label_faction(player)
	var cid:=str(world_map.get("selected_city_id"))
	if cid!=city_id:
		city_id=cid;_last_result=""
	var nation:=_owner(city_id)
	selected_faction=nation if not nation.is_empty() and nation!=player else ""
	var ids:=_collect_factions();_rebuild_factions(ids)
	empty_faction.visible=ids.is_empty();empty_faction.text="외교할 세력이 없습니다."
	var pending_list:=REQUESTS.get_pending_requests(controller)
	_pending=_pending_for(selected_faction,pending_list)
	_relation=controller.call("_ensure_faction_relation_entry",player,selected_faction) if not selected_faction.is_empty() else {}
	for id in ids:
		var relation:Dictionary=controller.call("_ensure_faction_relation_entry",player,id)
		var score:=int(relation.get("score",0))
		var status_id:=str(relation.get("status",""))
		var color:=GREEN if status_id=="allied" else (WARN if status_id in ["hostile","suspended"] else Color("#e9cd88"))
		var b:Button=faction_buttons[id];_set_row_selection(b,id==selected_faction)
		var score_label:Label=faction_scores[id];score_label.text=str(score);score_label.add_theme_color_override("font_color",color)
		var bar:ColorRect=faction_bars[id];bar.size.x=243.0*clampf(float(score)/100.0,0.0,1.0);bar.color=color
		var parts:Array[String]=[STATUS.format_diplomacy_relation_status_for_ui(status_id)]
		var alliance:=int(controller.call("_get_active_alliance_turns",id));var trade:=int(controller.call("_get_active_trade_agreement_turns",id));var cool:=int(controller.call("_get_diplomacy_action_cooldown",id))
		if alliance>0:parts.append("동맹 %d턴"%alliance)
		if trade>0:parts.append("교역 협정 %d턴"%trade)
		if not _pending_for(id,pending_list).is_empty():parts.append("요청 대기")
		elif cool>0:parts.append("%d턴 뒤 다시 보낸다"%cool)
		var state:Label=faction_status[id];state.text=" · ".join(parts);state.add_theme_color_override("font_color",color)
	_officers=WorldMapEnvoyMission.candidates(world_map)
	if not _officers.any(func(row):return str(row.hero_id)==selected_officer_id):selected_officer_id=str(_officers[0].hero_id) if not _officers.is_empty() else ""
	_rebuild_officers()
	for id in officer_buttons:_set_row_selection(officer_buttons[id],id==selected_officer_id)
	empty_officer.visible=_officers.is_empty();empty_officer.text="보낼 장수가 없습니다."
	_refresh_center()
	_refresh_actions()

func _refresh_center()->void:
	var target:=selected_faction
	center_faction.text=_label_faction(target) if not target.is_empty() else ""
	center_city.text=_label_city(city_id) if not target.is_empty() else ""
	center_relation.text="관계 %d"%int(_relation.get("score",0)) if not target.is_empty() else ""
	center_bar.size.x=500.0*clampf(float(_relation.get("score",0))/100.0,0.0,1.0)
	var st:=str(_relation.get("status",""));center_bar.color=GREEN if st=="allied" else (WARN if st in ["hostile","suspended"] else GOLD)
	# Who rules and who governs is common knowledge and always the present one (김작 12-26); only strength needs spying.
	var lord:Dictionary={};var governor:Dictionary={}
	if not target.is_empty():
		lord=world_map.call("_get_hero_entry",WorldMapFactionNames.ruler_hero_id(target));governor=hud.known_governor(city_id)
		center_help.text=STATUS.format_diplomacy_relation_status_for_ui(st)
	else:center_help.text="왼쪽 목록에서 외교 대상 세력을 선택하세요."
	var hero:=lord
	var lord_name:=WorldMapFactionNames.ruler_label(target) if not target.is_empty() else ""
	center_name.text="외교 대상" if target.is_empty() else (_label_faction(target) if lord_name.is_empty() else lord_name)
	center_faction.visible=not lord_name.is_empty()
	if not target.is_empty():center_city.text=_label_city(city_id)+" 태수 "+(str(governor.get("name","")) if not governor.is_empty() else "없음")
	_set_face(governor_face,governor)
	center_city.position.x=117.0 if governor_face.visible else 61.0
	trade_threshold_marker.visible=not target.is_empty() and trade_threshold>0
	trade_threshold_hint.visible=trade_threshold_marker.visible
	var key:=target+":"+str(hero.get("hero_id",hero.get("id","")))
	if key==_portrait_key:return
	_portrait_key=key
	var path:=WorldMapHeroPortraitHelper.get_hero_large_portrait_path(hero)
	var supplied:=path.begins_with("res://assets/heroes/portraits_cutout/");var approved:=path.begins_with(REV+"governor_")
	center_portrait.texture=WorldMapHeroPortraitHelper.load_hero_large_portrait_texture(hero)
	center_portrait.size=Vector2(660,660) if supplied else Vector2(660,880)
	center_portrait.position.y=WorldMapHeroPortraitHelper.large_portrait_top_y(center_portrait.texture,80.0)
	_portrait_material.set_shader_parameter("opaque_fallback",not (supplied or approved));center_portrait.visible=center_portrait.texture!=null
	center_crest.texture=hud.call("_crest",target) if not target.is_empty() and not center_portrait.visible else null
	center_crest.visible=center_crest.texture!=null
	center_disc.visible=center_crest.visible
	var rim:=_box(_faction_color(target).darkened(.16),GOLD,203);rim.set_border_width_all(5);rim.corner_detail=32
	center_disc.add_theme_stylebox_override("panel",rim)
	if center_crest.visible:hud.dress_crest(center_disc,center_crest,target,406.0)

func _cost_text(cost:Dictionary)->String:
	var parts:Array[String]=[]
	for r in ["gold","silk"]:
		if cost.has(r):parts.append(("금 " if r=="gold" else "비단 ")+_count(int(cost[r])))
	return " · ".join(parts)

func _action_explanation(id:String,definition:Dictionary,context:Dictionary,valid:Dictionary)->String:
	if not bool(valid.get("ok",false)):
		match str(valid.get("reason","")):
			"cooldown":return "사절단 복귀 대기"
			"blocked_relation":return "적대·교역 중단 상태"
			"relation_score":return "관계 %d 이상 필요"%int(valid.get("required_score",0))
			"not_needed":return "적대·교역 중단 때만"
			"already_allied":return "이미 동맹"
			"no_envoy":return "보낼 장수 없음"
			"resources":pass
			"pending_request":return "요청 접수 · 다음 턴"
			_:return str(valid.get("message","대상을 선택하세요."))
	var delta:=int(context.get("relation_delta",definition.get("relation_delta",0)))
	if id=="alliance_proposal":return "받아들이면 %d턴 동안 동맹이 된다"%int(context.get("alliance_turns",definition.get("alliance_turns",0)))
	if id=="trade_agreement":return "%d턴 동안 교역이 유리해지고, 관계가 %d 오른다"%[int(definition.get("agreement_turns",0)),delta]
	return "관계가 %d 오른다"%delta if delta>=0 else "관계가 %d 내린다"%absi(delta)

## Presentation only: reconstruct the existing calculation's individual parts
## using the authoritative context.score/acceptance_score and tech/mission APIs.
## Resource and duration components follow the frozen service's exact formula.
## The actual acceptance score remains the sole displayed final result.
func _acceptance_breakdown_for_ui(context:Dictionary)->Dictionary:
	var relation:=int(context.get("score",0))
	var package:=SERVICE.normalize_resource_package(context.get("cost",{}))
	var package_bonus:=int(floor(float(package.get("gold",0))/20.0))+int(floor(float(package.get("silk",0))/10.0))
	var duration_penalty:=maxi(0,int(context.get("alliance_turns",0))-SERVICE.LEGACY_TRADE_AGREEMENT_TURNS)
	var base_chance:=relation+package_bonus-duration_penalty
	var modified:=int(controller.call("_get_modified_diplomacy_success_chance_mvp",base_chance,SERVICE.ACTION_ALLIANCE_PROPOSAL,selected_faction))
	var actual:=int(context.get("acceptance_score",0))
	# Do not show components if the frozen rule and its live score ever diverge.
	if WorldMapEnvoyMission.adjusted_percent(world_map,modified)!=actual:return {}
	return {"relation":relation,"package_bonus":package_bonus,"duration_penalty":duration_penalty,"technology_modifier":modified-base_chance,"envoy_modifier":actual-modified,"score":actual}

func _update_trade_threshold(context:Dictionary)->void:
	# Ask the real validator at minimum relation, without mutating game state.
	var probe:=context.duplicate(true);probe["status"]=SERVICE.RELATION_STATUS_NEUTRAL
	probe["score"]=SERVICE.RELATION_SCORE_MIN;probe["cooldown"]=0
	var verdict:=SERVICE.validate_action(SERVICE.ACTION_TRADE_AGREEMENT,probe)
	trade_threshold=int(verdict.get("required_score",0)) if str(verdict.get("reason",""))=="relation_score" else 0
	trade_threshold_marker.visible=trade_threshold>0 and not selected_faction.is_empty()
	trade_threshold_hint.visible=trade_threshold_marker.visible
	if trade_threshold>0:
		trade_threshold_marker.position.x=61.0+500.0*trade_threshold/100.0-1.0
		trade_threshold_hint.text="%d부터 교역 협정을 맺을 수 있다"%trade_threshold


func _refresh_actions()->void:
	validations.clear();contexts.clear();judgement_breakdown.clear()
	var previous_envoy:=WorldMapEnvoyMission.requested_officer_id
	WorldMapEnvoyMission.requested_officer_id=selected_officer_id
	for id in ACTIONS:
		var rule:=SERVICE.get_action_definition(id)
		var request:Dictionary=controller.call("_build_diplomacy_action_validation_context",id,city_id) if not selected_faction.is_empty() else {}
		var validation:=SERVICE.validate_action(id,request) if not request.is_empty() else {"ok":false,"message":"외교 대상을 선택하세요."}
		if not _pending.is_empty():
			validation={"ok":false,"reason":"pending_request","message":"이미 요청을 접수했습니다. 다음 턴을 기다리세요."}
		contexts[id]=request;validations[id]=validation
		if id=="alliance_proposal" and request.has("acceptance_score"):
			judgement_breakdown=_acceptance_breakdown_for_ui(request)
		if id=="trade_agreement":_update_trade_threshold(request)
		var b:Button=action_buttons[id];_set_row_selection(b,id==selected_action);b.tooltip_text=str(validation.get("message","")) if not bool(validation.get("ok",false)) else ""
		var available:=bool(validation.get("ok",false))
		var name_label:Label=b.get_meta("action_name");name_label.add_theme_color_override("font_color",IVORY if available else MUTED.darkened(.28))
		var desc:Label=action_desc[id];desc.text=_action_explanation(id,rule,request,validation);desc.add_theme_color_override("font_color",MUTED if available else MUTED.darkened(.25) if str(validation.get("reason",""))=="resources" else WARN.darkened(.1))
		var price:Dictionary=request.get("cost",rule.get("cost",{}))
		for r in action_cost[id]:
			var value:Label=action_cost[id][r];value.text=_count(int(price.get(r,0)));value.add_theme_color_override("font_color",IVORY if available else MUTED.darkened(.28))
		var cool:Label=action_cooldown[id];cool.text="%d턴"%int(rule.get("cooldown",0));cool.add_theme_color_override("font_color",MUTED if available else MUTED.darkened(.28))
	WorldMapEnvoyMission.requested_officer_id=previous_envoy
	var valid:Dictionary=validations.get(selected_action,{})
	var context:Dictionary=contexts.get(selected_action,{})
	var def:=SERVICE.get_action_definition(selected_action);var cost:Dictionary=context.get("cost",def.get("cost",{}))
	var own_score:=int(context.get("score",0))
	judgement_title.text=_label_faction(selected_faction)+"의 마음" if not selected_faction.is_empty() else "외교 판단"
	judgement_score.text=str(own_score) if not context.is_empty() else "—"
	judgement_cost_caption.text="제안 자원";judgement_cost.text=_cost_text(cost)
	judgement_envoy.text=str(WorldMapEnvoyMission.politics_of(world_map,selected_officer_id)) if not selected_officer_id.is_empty() else "—"
	judgement_tech_caption.hide();judgement_tech.hide()
	if selected_action=="alliance_proposal" and context.has("acceptance_score") and not selected_officer_id.is_empty():
		var chance:=int(context.get("acceptance_score",0));var threshold:=int(valid.get("required_score",SERVICE.ALLIANCE_ACCEPTANCE_THRESHOLD))
		if not judgement_breakdown.is_empty():
			judgement_cost_caption.text="금과 비단"
			judgement_cost.text="%+d"%int(judgement_breakdown.get("package_bonus",0))
			judgement_envoy.text="%+d"%int(judgement_breakdown.get("envoy_modifier",0))
			var adjustment:=int(judgement_breakdown.get("technology_modifier",0))-int(judgement_breakdown.get("duration_penalty",0))
			judgement_tech.text="%+d"%adjustment;judgement_tech.visible=adjustment!=0;judgement_tech_caption.visible=adjustment!=0
		judgement_result.text=str(chance)
		judgement_explanation.text=("받아들인다" if chance>=threshold else "거절 가능")+"\n%d부터 수락"%threshold
		judgement_result.add_theme_color_override("font_color",GREEN if chance>=threshold else WARN)
		judgement_explanation.add_theme_color_override("font_color",GREEN if chance>=threshold else WARN)
	elif bool(valid.get("ok",false)):
		var delta:=int(valid.get("relation_delta",0));judgement_result.text=str(clampi(own_score+delta,SERVICE.RELATION_SCORE_MIN,SERVICE.RELATION_SCORE_MAX))
		judgement_explanation.text="예상 관계\n%+d"%delta
		judgement_result.add_theme_color_override("font_color",GREEN);judgement_explanation.add_theme_color_override("font_color",GREEN)
	else:
		judgement_result.text="—";judgement_explanation.text="현재 불가";judgement_result.add_theme_color_override("font_color",MUTED);judgement_explanation.add_theme_color_override("font_color",WARN)
	send_button.disabled=not bool(valid.get("ok",false)) or selected_officer_id.is_empty() or selected_faction.is_empty()
	send_button.get_node("Sky").modulate=Color(.45,.45,.45,1) if send_button.disabled else Color.WHITE
	if not _last_result.is_empty():status.text=_last_result;status.add_theme_color_override("font_color",GREEN if _last_success else WARN)
	elif not bool(valid.get("ok",false)):
		status.text=str(valid.get("message","대상을 선택하세요."));status.add_theme_color_override("font_color",WARN)
	else:
		status.text=""
		status.add_theme_color_override("font_color",IVORY)

func _send()->void:
	if send_button.disabled:return
	var previous:=WorldMapEnvoyMission.requested_officer_id
	WorldMapEnvoyMission.requested_officer_id=selected_officer_id
	var result:Dictionary=world_map.call("_apply_diplomacy_action",selected_action,city_id)
	WorldMapEnvoyMission.requested_officer_id=previous
	_last_result=str(result.get("message",""));_last_success=bool(result.get("success",false))
	world_map.call("_refresh_left_world_status_panel");world_map.call("_refresh_city_hud_data_bindings")
	world_map.call("_set_save_management_status",_last_result)
	_refresh()
