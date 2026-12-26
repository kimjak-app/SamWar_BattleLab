extends "res://scripts/worldmap/ui/worldmap_diplomacy_window_640.gd"
## 640 intelligence UI, existing intel snapshots and real spy coordinator only.
const SPY=preload("res://scripts/worldmap/actions/spy_action_service.gd")
const SPY_ACTIONS=["gather_info","public_support_disrupt","loyalty_disrupt","revolt_instigate","wedge"]
var presenter:RefCounted
var city_buttons:Dictionary={}
var city_states:Dictionary={}
var snapshot_values:Array[Label]=[]
var action_roles:Dictionary={}
var chance_value:Label
var risk_value:Label
var escape_value:Label
var risk_label:Label
var wound_label:Label
var penalty_label:Label
var judge_title:Label
var officer_heading:Label
var report_hint:Label
var city_disc:Panel
var city_crest:TextureRect
var city_title:Label
var nation_title:Label
var ruler_face:TextureRect
var ruler_name:Label
var governor_name:Label
var report_status:Label
var chance_caption:Label
var chance_bar:ColorRect
var wound_caption:Label
var penalty_caption:Label
var _camera_before:Dictionary={}
var _camera_focus_id:=""
const SPY_FOCUS_ZOOM:=1.0
const SPY_FOCUS_PITCH:=-52.0
const SPY_FOCUS_FOV:=25.5
const SPY_FOCUS_UV:=Vector2(.38,.43)
var _city_sig:=""
var _last_snapshot:Dictionary={}
var _last_outcome:=""
var _last_successful:=false

func _ready()->void:
	super._ready()
	name="SpyWindow640"

func _build()->void:
	_background=ColorRect.new();_background.mouse_filter=MOUSE_FILTER_IGNORE
	var sh:=Shader.new()
	sh.code="shader_type canvas_item;uniform sampler2D screen_tex:hint_screen_texture,filter_linear_mipmap;void fragment(){vec3 map=textureLod(screen_tex,SCREEN_UV,0.0).rgb;map=mix(vec3(dot(map,vec3(.299,.587,.114))),map,.62);float mid=smoothstep(.18,.28,UV.x)*(1.0-smoothstep(.48,.59,UV.x))*(1.0-smoothstep(.70,1.0,UV.y))*smoothstep(.045,.18,UV.y);mid*=1.0-smoothstep(.44,.54,UV.x)*smoothstep(.54,.76,UV.y);vec3 ink=vec3(.027,.065,.079);COLOR=vec4(mix(ink,map*.88,mid*.94),1.0);}"
	var mat:=ShaderMaterial.new();mat.shader=sh;_background.material=mat;add_child(_background)
	_left=_group("LeftColumn",Vector2(34,0),Vector2(372,1080))
	_text(_left,"Title","첩보",Vector2(0,30),Vector2(350,50),38,IVORY,true)
	player_label=_text(_left,"PlayerNation","",Vector2(2,85),Vector2(345,30),20,MUTED)
	_heading(_left,"CitiesHeading","어디를 살필까",142,372)
	faction_rows=_scroll(_left,"CityScroll",Vector2(0,190),Vector2(372,742),106)
	_center=_group("CenterColumn",Vector2(408,0),Vector2(626,1080))
	city_disc=Panel.new();city_disc.name="CityDisc";city_disc.position=Vector2(102,720);city_disc.size=Vector2(84,84);city_disc.mouse_filter=MOUSE_FILTER_IGNORE;_center.add_child(city_disc)
	city_crest=_art(city_disc,"Crest",null,Vector2(12,12),Vector2(60,60))
	city_title=_text(_center,"CityName","",Vector2(211,713),Vector2(355,70),58,IVORY,true);_shadow(city_title,4)
	nation_title=_text(_center,"Nation","",Vector2(213,785),Vector2(355,42),25,GOLD,true)
	# Ruler and governor are common knowledge (김작 12-26): always the present ones, spied or not.
	ruler_face=_art(_center,"RulerFace",null,Vector2(102,612),Vector2(84,84),true);ruler_name=_text(_center,"RulerName","",Vector2(196,636),Vector2(140,36),22,IVORY,true);_shadow(ruler_name)
	governor_face=_art(_center,"GovernorFace",null,Vector2(344,612),Vector2(84,84),true);governor_name=_text(_center,"GovernorName","",Vector2(438,636),Vector2(150,36),22,IVORY,true);_shadow(governor_name)
	_line(_center,Vector2(62,853),520)
	for i in range(6):
		var x:=62.0+i*87.0
		_text(_center,"Field"+str(i),["병력","식량","금","충성도","태수","장수"][i],Vector2(x,873),Vector2(83,32),20,MUTED)
		var val:=_text(_center,"Value"+str(i),"?",Vector2(x,908),Vector2(86,44),26,IVORY);val.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;snapshot_values.append(val)
	report_hint=_text(_center,"Hint","",Vector2(62,968),Vector2(520,65),19,MUTED);report_hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	report_status=_text(_center,"Observation","",Vector2(62,670),Vector2(520,36),24,MUTED);report_status.hide()
	_right=_group("RightColumn",Vector2(1040,0),Vector2(836,1080))
	_heading(_right,"ActionHeading","무엇을 할까",58,836)
	_right_text(_right,"CostHeading","드는 것",Vector2(520,65),Vector2(148,32),19,MUTED)
	_right_text(_right,"RoleHeading","맡는 이",Vector2(714,65),Vector2(100,32),19,MUTED)
	var definitions:Dictionary={"gather_info":{},"public_support_disrupt":SPY.SPY_PUBLIC_SUPPORT_DISRUPT_COST,"loyalty_disrupt":SPY.SPY_LOYALTY_DISRUPT_COST,"revolt_instigate":SPY.SPY_REVOLT_INSTIGATION_COST,"wedge":SPY.SPY_WEDGE_COST}
	for i in range(SPY_ACTIONS.size()):
		var id:String=SPY_ACTIONS[i];var block:=Control.new();block.position=Vector2(0,107.0+i*69);block.size=Vector2(836,68);block.mouse_filter=MOUSE_FILTER_IGNORE;_right.add_child(block)
		var btn:=_button(block,"Action_"+id,"",Vector2.ZERO,block.size,_choose_action.bind(id),0);btn.toggle_mode=true
		btn.add_theme_stylebox_override("normal",_box(Color(.02,.055,.065,.12),Color.TRANSPARENT,0));_setup_row_selection(btn);action_buttons[id]=btn
		var title_label:=_text(block,"ActionName",["정탐","민심 교란","충성도 교란","반란 조장","이간질"][i],Vector2(17,13),Vector2(177,40),25,IVORY,true);btn.set_meta("action_name",title_label)
		action_desc[id]=_text(block,"Description","",Vector2(200,5),Vector2(315,58),18,MUTED);action_desc[id].autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		var area:=HBoxContainer.new();area.position=Vector2(524,12);area.size=Vector2(185,44);area.mouse_filter=MOUSE_FILTER_IGNORE;block.add_child(area)
		var costs:Dictionary=definitions[id];var values:Dictionary={}
		for res in costs:
			var icon:=TextureRect.new();icon.texture=load(hud.CRAFT+"res_"+str(res)+".png");icon.custom_minimum_size=Vector2(30,30);icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;icon.mouse_filter=MOUSE_FILTER_IGNORE;area.add_child(icon)
			var value:=Label.new();value.text=_count(int(costs[res]));value.add_theme_font_override("font",BODY);value.add_theme_font_size_override("font_size",22);value.mouse_filter=MOUSE_FILTER_IGNORE;area.add_child(value);values[res]=value
		if costs.is_empty():_text(block,"Free","없음",Vector2(525,13),Vector2(145,40),20,GREEN)
		action_cost[id]=values
		action_roles[id]=_right_text(block,"Role","장수" if i==0 else "재상",Vector2(722,15),Vector2(96,35),22,MUTED)
		_line(block,Vector2(0,67),836)
	officer_heading=_heading(_right,"OfficerHeading","누구를 보낼까",490,430)
	officer_rows=_scroll(_right,"OfficerScroll",Vector2(0,538),Vector2(430,288),72)
	empty_officer=_text(_right,"EmptyOfficer","",Vector2(16,550),Vector2(395,150),23,MUTED);empty_officer.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var j:=Control.new();j.position=Vector2(477,0);j.size=Vector2(359,1080);j.mouse_filter=MOUSE_FILTER_IGNORE;_right.add_child(j)
	judge_title=_heading(j,"Judgement","성공과 위험",490,359)
	chance_caption=_text(j,"SuccessCaption","알아낼 가능성",Vector2(16,552),Vector2(200,50),22,MUTED)
	chance_value=_right_text(j,"Success","—",Vector2(203,545),Vector2(136,64),38,GREEN)
	var chance_track:=ColorRect.new();chance_track.name="SuccessTrack";chance_track.position=Vector2(16,609);chance_track.size=Vector2(323,7);chance_track.color=Color("#34464a");chance_track.mouse_filter=MOUSE_FILTER_IGNORE;j.add_child(chance_track)
	chance_bar=ColorRect.new();chance_bar.name="SuccessBar";chance_bar.position=Vector2.ZERO;chance_bar.size=Vector2(0,7);chance_bar.color=GREEN;chance_bar.mouse_filter=MOUSE_FILTER_IGNORE;chance_track.add_child(chance_bar)
	_text(j,"RiskCaption","발각 위험",Vector2(16,627),Vector2(200,43),22,MUTED)
	risk_value=_right_text(j,"Risk","—",Vector2(211,621),Vector2(128,53),30,WARN)
	risk_label=_text(j,"EscapeCaption","실패 시 탈출",Vector2(16,688),Vector2(200,43),22,MUTED)
	escape_value=_right_text(j,"Escape","—",Vector2(211,682),Vector2(128,53),30,IVORY)
	wound_caption=_text(j,"WoundCaption","붙잡히면",Vector2(16,741),Vector2(200,39),20,MUTED)
	wound_label=_right_text(j,"Wound","",Vector2(211,741),Vector2(128,39),24,WARN)
	penalty_caption=_text(j,"PenaltyCaption","들키면",Vector2(16,784),Vector2(200,39),20,MUTED)
	penalty_label=_right_text(j,"Penalty","",Vector2(211,784),Vector2(128,39),24,WARN)
	_footer=_group("Footer",Vector2(1040,0),Vector2(836,1080))
	status=_text(_footer,"Status","",Vector2(14,878),Vector2(642,104),20,IVORY);status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	notice=_text(_footer,"Notice","정탐 결과는 즉시 확인한다. 보낸 장수는 일정 턴 동안 행동할 수 없다.",Vector2(14,984),Vector2(640,66),18,IVORY);notice.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	send_button=_button(_footer,"Dispatch","",Vector2(681,883),Vector2(174,174),_send,87)
	send_button.set_meta("sfx_id","command_confirm")
	var sky:=_art(send_button,"Sky",load("res://assets/ui/turn_button/sky_1_day.png"),Vector2(8,8),Vector2(158,158),true)
	var sky_shader:=Shader.new()
	sky_shader.code="shader_type canvas_item;void fragment(){vec4 c=COLOR;float lower=smoothstep(.42,.96,UV.y);c.rgb=mix(c.rgb,vec3(.015,.030,.038),lower*.88);c.a*=1.0-smoothstep(.48,.50,distance(UV,vec2(.5)));COLOR=c;}"
	var sky_material:=ShaderMaterial.new();sky_material.shader=sky_shader;sky.material=sky_material
	var ring:=Panel.new();ring.position=Vector2(8,8);ring.size=Vector2(158,158);ring.mouse_filter=MOUSE_FILTER_IGNORE;var rim:=_box(Color.TRANSPARENT,GOLD,79);rim.set_border_width_all(3);rim.corner_detail=32;ring.add_theme_stylebox_override("panel",rim);send_button.add_child(ring)
	var cap:=_text(send_button,"Caption","정탐을\n보낸다",Vector2(6,77),Vector2(162,78),27,IVORY,true);cap.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;_shadow(cap,3)
	legacy=_button(self,"LegacyDetail","지도·상세",Vector2(1655,13),Vector2(155,45),Callable(hud,"_open_legacy_intel"))
	close_button=_button(self,"Close","×",Vector2(1840,13),Vector2(56,45),Callable(hud,"_close_intel_window"))

func begin(logical_size:Vector2)->void:
	_capture_camera_pose()
	controller=world_map.call("_ensure_spy_controller");presenter=world_map.call("_ensure_spy_presenter")
	_opened=true;city_id="";selected_action="gather_info";selected_officer_id="";_city_sig="!";_officer_sig="!";_last_outcome=""
	show();synchronize(logical_size);_refresh()

func _capture_camera_pose()->void:
	_camera_before.clear();_camera_focus_id=""
	if hud.host==null or hud.host.adapter==null:return
	var cam=hud.host.adapter.get_camera()
	if cam==null:return
	# Record the actual opening pose, not an in-flight goal.
	_camera_before={"camera":cam,"target":cam.target,"zoom":cam.zoom,"yaw":cam.yaw,"near_pitch":cam.near_pitch_deg,"near_fov":cam.near_fov}

func finish()->void:
	if not _camera_before.is_empty():
		var cam=_camera_before.camera
		if is_instance_valid(cam):
			cam.near_pitch_deg=float(_camera_before.near_pitch);cam.near_fov=float(_camera_before.near_fov)
			cam.set_view(_camera_before.target,float(_camera_before.zoom),rad_to_deg(float(_camera_before.yaw)),true)
	_camera_before.clear();_camera_focus_id=""
	super.finish()

func _focus_city(id:String)->void:
	if id==_camera_focus_id or _camera_before.is_empty():return
	var cam=_camera_before.camera
	if not is_instance_valid(cam):return
	var focus:Vector2=hud.host.adapter.focus_for_city(id,Vector2.INF)
	if not focus.is_finite():return
	_camera_focus_id=id
	# A temporary steeper and tighter lens keeps mountain-side castles visible.
	# The original configuration is restored on every native close.
	cam.near_pitch_deg=SPY_FOCUS_PITCH;cam.near_fov=SPY_FOCUS_FOV
	# The modal's view occupies the gap between its two columns, not full-screen
	# center. Convert that screen position to the camera's ground-plane offset.
	# All lens/height values are the existing camera settings; zoom remains legal.
	var z:=SPY_FOCUS_ZOOM
	var angle:=float(_camera_before.yaw)
	var curve:=smoothstep(.2,1.0,z)
	var pitch:=deg_to_rad(lerpf(float(cam.far_pitch_deg),float(cam.near_pitch_deg),curve))
	var dist:=float(cam.far_distance)*pow(float(cam.near_distance)/float(cam.far_distance),z)
	var off:Vector3=(Vector3(0,sin(-pitch),cos(pitch))*dist).rotated(Vector3.UP,angle)
	var forward:Vector3=-off.normalized()
	var sideways:=forward.cross(Vector3.UP).normalized()
	var up:=sideways.cross(forward)
	var viewport:=get_viewport_rect().size
	var aspect:=viewport.x/maxf(viewport.y,1.0)
	var th:=tan(deg_to_rad(lerpf(float(cam.far_fov),float(cam.near_fov),curve))*.5)
	var ray:Vector3=(forward+sideways*((SPY_FOCUS_UV.x*2.0-1.0)*th*aspect)+up*((1.0-SPY_FOCUS_UV.y*2.0)*th)).normalized()
	var relative:Vector3=off+ray*(off.y/maxf(-ray.y,.001))
	var aim:=focus-Vector2(relative.x,relative.z)
	cam.set_view(aim,z,rad_to_deg(angle),false)

func _input(event:InputEvent)->void:
	if _opened and is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		hud.call("_close_intel_window");get_viewport().set_input_as_handled()

func _choose_city(id:String)->void:
	var marker=world_map.get("_city_markers_by_id").get(id)
	if marker!=null:GameAudio.quietly(marker.city_selected.emit.bind(marker))
	_last_outcome="";_refresh()

func _collect_cities()->Array[String]:
	var player:=str(world_map.call("_get_current_player_faction_id"));var ids:Array[String]=[];var nearby:Dictionary={};var own_regions:Dictionary={};var same_region:Dictionary={}
	for source in world_map.call("_get_player_city_ids_for_national_stock_mvp"):
		var own_entry:Dictionary=world_map.call("_get_city_hud_entry",source)
		own_regions[str(own_entry.get("region_key",""))]=true
		for target in world_map.call("_get_city_neighbors_mvp",str(source)):nearby[str(target)]=true
	for key in world_map.get("_city_markers_by_id"):
		var id:=str(key);var nation:=_owner(id)
		if not nation.is_empty() and nation!=player and not WorldMapUnclaimedCityRules.is_unclaimed_owner(nation):
			ids.append(id)
			var entry:Dictionary=world_map.call("_get_city_hud_entry",id)
			if own_regions.has(str(entry.get("region_key",""))):same_region[id]=true
	ids.sort_custom(func(a,b):
		if nearby.has(a)!=nearby.has(b):return nearby.has(a)
		if same_region.has(a)!=same_region.has(b):return same_region.has(a)
		return _label_city(a)<_label_city(b))
	return ids

func _rebuild_cities(ids:Array[String])->void:
	var sig:=str(ids)
	if sig==_city_sig:return
	_city_sig=sig;city_buttons.clear();city_states.clear()
	for old in faction_rows.get_children():faction_rows.remove_child(old);old.queue_free()
	for id in ids:
		var row:=Control.new();row.custom_minimum_size=Vector2(350,106);row.mouse_filter=MOUSE_FILTER_IGNORE;faction_rows.add_child(row)
		var b:=_button(row,"City_"+id,"",Vector2.ZERO,Vector2(350,106),_choose_city.bind(id),0);b.toggle_mode=true;b.add_theme_stylebox_override("normal",_box(Color(.02,.055,.065,.12),Color.TRANSPARENT,0));_setup_row_selection(b);city_buttons[id]=b
		var disc:=Panel.new();disc.position=Vector2(14,20);disc.size=Vector2(60,60);disc.mouse_filter=MOUSE_FILTER_IGNORE;disc.add_theme_stylebox_override("panel",_box(_faction_color(_owner(id)).darkened(.2),GOLD,30));row.add_child(disc)
		var crest:=_art(disc,"Crest",null,Vector2(7,7),Vector2(46,46));hud.dress_crest(disc,crest,_owner(id),60.0)
		var title_label:=_text(row,"City",_label_city(id),Vector2(92,10),Vector2(155,42),27,IVORY,true);title_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		var title_width:=title_label.get_theme_font("font").get_string_size(title_label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,title_label.get_theme_font_size("font_size")).x
		var owner_x:=92.0+minf(title_width,155.0)+8.0
		var owner_label:=_text(row,"Owner",_label_faction(_owner(id)),Vector2(owner_x,17),Vector2(maxf(0.0,344.0-owner_x),30),18,MUTED);owner_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		city_states[id]=_text(row,"IntelAge","",Vector2(92,61),Vector2(250,30),17,MUTED);_line(row,Vector2(0,105),350)

func _intel_age(entry:Dictionary)->String:
	if entry.is_empty():return "아직 모른다"
	var current:=WorldMapOfficerDispatch.current_turn(world_map);var turn:=int(entry.get("turn",0));var age:=maxi(0,current-turn)
	return ("%d턴 전 · 오래된 정보"%age) if WorldMapSpyMission.is_stale(turn,current) else ("이번 턴에 보았다" if age==0 else "%d턴 전에 보았다"%age)

func _snapshot(id:String)->void:
	var entry:Dictionary=presenter.call("get_city_intel_entry",id)
	var fields:Array[String]=presenter.call("get_city_intel_fields",entry);var payload:Dictionary=presenter.call("get_city_intel_payload",entry)
	_last_snapshot=entry
	var unknown:Array=payload.get("unknown_fields",[]) if payload.get("unknown_fields",[]) is Array else []
	var vals:Array=["?","?","?","?","?","?"]
	var governor:String=hud.known_governor_name(id);vals[4]="없음" if governor.is_empty() else governor
	if presenter.call("has_enemy_intel_payload",fields,payload,"troops"):vals[0]=_count(int(payload.troops))
	elif presenter.call("has_enemy_intel_payload",fields,payload,"troops_estimated"):vals[0]="약 "+_count(int(payload.troops_estimated))
	if presenter.call("has_enemy_intel_payload",fields,payload,"resources"):
		var res:Variant=payload.get("resources",{})
		if res is Dictionary and payload.has("observed_turn"):
			if res.has("rice") and res.has("barley") and res.has("seafood") and not unknown.has("resources.rice") and not unknown.has("resources.barley") and not unknown.has("resources.seafood"):vals[1]=_count(int(res.rice)+int(res.barley)+int(res.seafood))
			if res.has("gold") and not unknown.has("resources.gold"):vals[2]=_count(int(res.gold))
	if presenter.call("has_enemy_intel_payload",fields,payload,"loyalty"):vals[3]=str(payload.loyalty)
	if presenter.call("has_enemy_intel_payload",fields,payload,"heroes"):vals[5]=str((payload.heroes as Array).size())+"명"
	for i in range(6):
		snapshot_values[i].text=str(vals[i]);snapshot_values[i].tooltip_text=str(vals[i]);snapshot_values[i].add_theme_color_override("font_color",MUTED if vals[i]=="?" else IVORY)
	report_status.hide();report_hint.text="정탐에 성공해야 숫자가 보인다" if entry.is_empty() else "정탐 기록 기준 · 확인되지 않은 항목은 ?로 표시"

func _rebuild_spy_officers()->void:
	var gather:=selected_action=="gather_info";var chancellor:=WorldMapChancellor.chancellor_id(world_map)
	_officers.clear()
	if gather:_officers.append_array(WorldMapSpyMission.candidates(world_map))
	if not gather and not chancellor.is_empty():
		var hero:Dictionary=world_map.call("_get_hero_entry",chancellor)
		if not hero.is_empty():_officers.append({"hero_id":chancellor,"hero":hero,"name":str(hero.get("name",chancellor)),"score":WorldMapOfficerDispatch.stat(hero,"intelligence")})
	if not _officers.any(func(row):return str(row.hero_id)==selected_officer_id):selected_officer_id=str(_officers[0].hero_id) if not _officers.is_empty() else ""
	var sig:=str([gather,_officers.map(func(row):return str(row.hero_id))])
	if sig!=_officer_sig:
		_officer_sig=sig;officer_buttons.clear();officer_values.clear()
		for old in officer_rows.get_children():officer_rows.remove_child(old);old.queue_free()
		for row in _officers:
			var id:=str(row.hero_id);var hero:Dictionary=row.hero;var line:=Control.new();line.custom_minimum_size=Vector2(410,72);line.mouse_filter=MOUSE_FILTER_IGNORE;officer_rows.add_child(line)
			var b:=_button(line,"Officer_"+id,"",Vector2.ZERO,Vector2(410,72),_choose_officer.bind(id),0);b.toggle_mode=true;b.add_theme_stylebox_override("normal",_box(Color(.02,.055,.065,.12),Color.TRANSPARENT,0));_setup_row_selection(b);officer_buttons[id]=b
			_art(line,"Portrait",_headshot(hero),Vector2(16,11),Vector2(50,50),true)
			_text(line,"Name",str(row.name),Vector2(80,15),Vector2(97,40),22,IVORY,true)
			var city_name:=_label_city(_officer_city(id))
			_text(line,"City",city_name,Vector2(175,17),Vector2(90,35),17,MUTED).text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			officer_values[id]=_right_text(line,"Stat","지력 %d  무력 %d"%[WorldMapOfficerDispatch.stat(hero,"intelligence"),WorldMapOfficerDispatch.stat(hero,"martial")] if gather else "재상",Vector2(257,20),Vector2(138,32),18)
			_line(line,Vector2(0,71),410)
	for id in officer_buttons:_set_row_selection(officer_buttons[id],id==selected_officer_id)
	officer_heading.text="누구를 보낼까" if gather else "담당 재상"
	empty_officer.visible=_officers.is_empty();empty_officer.text="보낼 장수가 없습니다." if gather else "국가 창에서 재상을 임명해야 합니다."

func _choose_action(id:String)->void:
	selected_action=id;_last_outcome="";_refresh()

func _refresh()->void:
	if not _opened:return
	player_label.text=_label_faction(str(world_map.call("_get_current_player_faction_id")))
	city_id=str(world_map.get("selected_city_id"));selected_faction=_owner(city_id)
	var ids:=_collect_cities();_rebuild_cities(ids)
	for id in ids:
		_set_row_selection(city_buttons[id],id==city_id);var entry:Dictionary=presenter.call("get_city_intel_entry",id)
		city_states[id].text=_intel_age(entry)
		city_states[id].add_theme_color_override("font_color",WARN if entry.is_empty() else GOLD if WorldMapSpyMission.is_stale(int(entry.get("turn",0)),WorldMapOfficerDispatch.current_turn(world_map)) else GREEN)
	var valid_target:=ids.has(city_id)
	city_title.text=_label_city(city_id) if valid_target else "대상 선택";nation_title.text=_label_faction(selected_faction) if valid_target else ""
	city_disc.visible=valid_target
	city_disc.add_theme_stylebox_override("panel",_box(_faction_color(selected_faction).darkened(.15),GOLD,42))
	var lord:Dictionary=world_map.call("_get_hero_entry",WorldMapFactionNames.ruler_hero_id(selected_faction)) if valid_target else {}
	var governor:Dictionary=hud.known_governor(city_id) if valid_target else {}
	var lord_name:=WorldMapFactionNames.ruler_label(selected_faction) if valid_target else ""
	_set_face(ruler_face,lord);ruler_name.text="군주 "+lord_name if not lord_name.is_empty() else ""
	_set_face(governor_face,governor);governor_name.text=("태수 "+(str(governor.get("name","")) if not governor.is_empty() else "없음")) if valid_target else ""
	if valid_target:hud.dress_crest(city_disc,city_crest,selected_faction,84.0)
	else:city_crest.texture=null
	if valid_target:
		_focus_city(city_id);_snapshot(city_id)
	else:
		for label in snapshot_values:label.text="?"
		report_status.text="";report_hint.text="외국 성을 선택하세요."
	_rebuild_spy_officers()
	var old:=WorldMapSpyMission.requested_officer_id
	if selected_action=="gather_info":WorldMapSpyMission.requested_officer_id=selected_officer_id
	var descs=["병력, 창고, 장수, 충성도를 알아낸다","민심을 떨어뜨린다","성 충성도를 떨어뜨린다","민심 50, 충성도 40 이하에서만 가능","두 세력의 관계를 떨어뜨린다"]
	validations.clear()
	for i in range(SPY_ACTIONS.size()):
		var id:String=SPY_ACTIONS[i];var verdict:Dictionary=controller.call("validate_spy_action",id,city_id) if valid_target else {"ok":false,"message":"외국 성을 선택하세요."}
		validations[id]=verdict;var b:Button=action_buttons[id];_set_row_selection(b,id==selected_action)
		var good:=bool(verdict.get("ok",false));var description:Label=action_desc[id];description.text=descs[i]
		if good and id in ["public_support_disrupt","loyalty_disrupt"] and verdict.has("effect_amount"):description.text=("민심을" if id=="public_support_disrupt" else "성 충성도를")+" %d 떨어뜨린다"%int(verdict.effect_amount)
		if good and id=="wedge":description.text="%s ↔ %s 관계 %d"%[_label_faction(str(verdict.get("target_faction_id",""))),_label_faction(str(verdict.get("counterpart_faction_id",""))),int(verdict.get("relation_delta",0))]
		description.add_theme_color_override("font_color",MUTED if good else MUTED.darkened(.25))
		(b.get_meta("action_name") as Label).add_theme_color_override("font_color",IVORY if good else MUTED.darkened(.25));b.tooltip_text=str(verdict.get("message",""))
	WorldMapSpyMission.requested_officer_id=old
	var check:Dictionary=validations.get(selected_action,{})
	var ok:=bool(check.get("ok",false))
	chance_value.text="%d%%"%int(check.success_chance) if ok and check.has("success_chance") else "—"
	risk_value.text="%d%%"%int(check.detection_chance) if ok and check.has("detection_chance") else "—"
	risk_label.visible=selected_action=="gather_info";escape_value.visible=risk_label.visible
	escape_value.text="%d%%"%int(check.escape_chance) if ok and check.has("escape_chance") else "—"
	var gather:=selected_action=="gather_info"
	var officer_name:=str(_officers.filter(func(row):return str(row.hero_id)==selected_officer_id)[0].name) if not selected_officer_id.is_empty() else ""
	judge_title.text=officer_name+WorldMapUiText.particle(officer_name,"이","가")+" 가면" if gather and not officer_name.is_empty() else "성공과 위험"
	chance_caption.text="알아낼 가능성" if gather else "성공 가능성"
	chance_bar.size.x=323.0*clampf(float(check.get("success_chance",0))/100.0,0.0,1.0) if ok else 0.0
	wound_caption.visible=gather;wound_label.visible=gather;wound_label.text="%d턴 부상"%WorldMapSpyMission.wounded_turns()
	var penalties:Dictionary={"gather_info":SPY.SPY_DETECTED_RELATION_PENALTY_GATHER_INFO,"public_support_disrupt":SPY.SPY_DETECTED_RELATION_PENALTY_PUBLIC_SUPPORT,"loyalty_disrupt":SPY.SPY_DETECTED_RELATION_PENALTY_LOYALTY,"revolt_instigate":SPY.SPY_DETECTED_RELATION_PENALTY_REVOLT,"wedge":SPY.SPY_DETECTED_RELATION_PENALTY_WEDGE}
	penalty_caption.visible=true;penalty_label.visible=true;penalty_label.text="관계 %d"%int(penalties.get(selected_action,0))
	(send_button.get_node("Caption") as Label).text="정탐을\n보낸다" if selected_action=="gather_info" else "공작을\n실행한다"
	send_button.disabled=not ok or selected_officer_id.is_empty()
	send_button.get_node("Sky").modulate=Color(.45,.45,.45,1) if send_button.disabled else Color.WHITE
	status.text=_last_outcome if not _last_outcome.is_empty() else (str(check.get("message","")) if not ok else "실행 가능")
	status.add_theme_color_override("font_color",GREEN if (_last_successful and not _last_outcome.is_empty()) or ok else WARN)
	notice.text="지력이 높으면 잘 알아내고, 무력이 높으면 잘 빠져나온다.\n알아낸 정보는 %d턴이 지나면 오래된 정보가 된다."%WorldMapSpyMission.intel_fresh_turns() if selected_action=="gather_info" else "재상이 담당한다. 실행 조건과 실패·발각 위험은 기존 첩보 규칙을 따른다."

func _send()->void:
	if send_button.disabled:return
	var old:=WorldMapSpyMission.requested_officer_id
	if selected_action=="gather_info":WorldMapSpyMission.requested_officer_id=selected_officer_id
	var result:Dictionary=world_map.call("_apply_spy_action",selected_action,city_id)
	WorldMapSpyMission.requested_officer_id=old
	_last_outcome=str(result.get("message",""));_last_successful=bool(result.get("success",false))
	# Presentation-only correction of the existing mission-result particle.
	var name_text:=str(world_map.call("_format_hero_name_by_id",selected_officer_id,""))
	if not name_text.is_empty():_last_outcome=_last_outcome.replace(name_text+"은(는)",WorldMapUiText.with_topic(name_text))
	world_map.call("_refresh_left_world_status_panel");world_map.call("_refresh_city_hud_data_bindings");world_map.call("_set_save_management_status",_last_outcome)
	_refresh()
