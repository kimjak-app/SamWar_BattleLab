extends "res://scripts/worldmap/ui/worldmap_diplomacy_window_640.gd"
## Native 640 presentation. Existing service is sole research validator/executor.
const CATS={"national":["nation_admin","nation_economy","nation_military","nation_diplomacy"],"city":["agri","fish","commerce","military"]}
const TITLES={"national":["행정","경제","군사","외교"],"city":["농업","어업","상업","군사"]}
var scope:="national"
var category_index:=0
var selected_tech:=""
var nodes:Dictionary={}
var positions:Dictionary={}
var links:Array[Dictionary]=[]
var cost_values:Dictionary={}
var cost_row:HBoxContainer
var textures:Dictionary={}
var paid:Dictionary={}
var graph:Control
var graph_scroll:ScrollContainer
var city_picker:Panel
var officer_picker:Panel
var city_rows:VBoxContainer
var officer_choices:VBoxContainer
var city_button:Button
var officer_button:Button
var national_button:Button
var city_tab:Button
var category_buttons:Array[Button]=[]
var category_lines:Array[ColorRect]=[]
var scope_label:Label
var leader_name:Label
var leader_stats:Label
var leader_speed:Label
var tech_name:Label
var tech_effect:Label
var tech_cost:Label
var cost_caption:Label
var duration_label:Label
var duration_caption:Label
var detail_icon:TextureRect
var progress:ColorRect
var validation:Dictionary={}
var _sig:=""
var _rendered_state:=""
var _show_message:=""
var graph_canvas:Control

func _ready()->void:
	super._ready()
	name="TechnologyWindow640"

func _build()->void:
	_background=ColorRect.new();_background.color=Color("#0a1317");_background.mouse_filter=MOUSE_FILTER_IGNORE;add_child(_background)
	_left=_group("ResearchLeader",Vector2.ZERO,Vector2(492,1080))
	_text(_left,"Title","기술",Vector2(40,25),Vector2(360,60),41,IVORY,true)
	scope_label=_text(_left,"Faction","",Vector2(40,84),Vector2(420,30),21,MUTED)
	national_button=_button(_left,"NationalScope","국가 기술",Vector2(38,116),Vector2(182,48),Callable(self,"_switch_scope").bind("national"));national_button.toggle_mode=true
	city_tab=_button(_left,"CityScope","성 기술",Vector2(235,116),Vector2(182,48),Callable(self,"_switch_scope").bind("city"));city_tab.toggle_mode=true
	city_button=_button(_left,"CityPicker","",Vector2(38,170),Vector2(380,46),Callable(self,"_toggle_city_picker"))
	city_button.alignment=HORIZONTAL_ALIGNMENT_LEFT
	center_portrait=_art(_left,"ChancellorPortrait",null,Vector2(0,226),Vector2(492,590));center_portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;center_portrait.material=_portrait_material
	_text(_left,"LeaderCaption","연구를 이끄는 재상",Vector2(40,804),Vector2(420,40),22,GOLD,true)
	leader_name=_text(_left,"Chancellor","",Vector2(40,844),Vector2(430,65),48,IVORY,true)
	leader_stats=_text(_left,"ChancellorStats","",Vector2(40,909),Vector2(430,34),23,MUTED)
	leader_speed=_text(_left,"ChancellorSpeed","",Vector2(40,949),Vector2(445,39),20,GREEN)
	officer_button=_button(_left,"ChancellorPicker","",Vector2(40,1000),Vector2(390,48),Callable(self,"_toggle_officer_picker"))
	officer_button.alignment=HORIZONTAL_ALIGNMENT_LEFT
	_center=_group("TechnologyGraph",Vector2(492,0),Vector2(1390,822))
	for i in range(4):
		var b:=_button(_center,"Category%d"%i,"",Vector2(i*130,34),Vector2(115,56),Callable(self,"_choose_category").bind(i))
		b.toggle_mode=true;category_buttons.append(b)
		for st in ["normal","hover","pressed","hover_pressed"]:
			b.add_theme_stylebox_override(st,_box(Color.TRANSPARENT,Color.TRANSPARENT,0))
		b.add_theme_font_size_override("font_size",29);b.add_theme_font_override("font",SERIF)
		var underline:=ColorRect.new();underline.color=GOLD;underline.position=Vector2(i*130,88);underline.size=Vector2(115,3);underline.mouse_filter=MOUSE_FILTER_IGNORE;_center.add_child(underline);category_lines.append(underline)
	graph_scroll=ScrollContainer.new();graph_scroll.name="GraphScroll";graph_scroll.position=Vector2(0,102);graph_scroll.size=Vector2(1390,710);graph_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;_center.add_child(graph_scroll)
	graph=Control.new();graph.name="Graph";graph.custom_minimum_size=Vector2(1380,710);graph_scroll.add_child(graph)
	_footer=_group("ResearchDetail",Vector2(492,822),Vector2(1390,258))
	_line(_footer,Vector2.ZERO,1390)
	detail_icon=_art(_footer,"SelectedTechnologyIcon",null,Vector2(0,23),Vector2(198,198))
	tech_name=_text(_footer,"TechnologyName","",Vector2(233,22),Vector2(930,63),39,IVORY,true)
	tech_effect=_text(_footer,"Effect","",Vector2(233,84),Vector2(930,45),22,MUTED)
	tech_effect.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	cost_caption=_text(_footer,"CostCaption","필요 비용",Vector2(233,132),Vector2(310,30),20,MUTED)
	tech_cost=_text(_footer,"Cost","",Vector2(233,168),Vector2(310,53),28,IVORY)
	cost_row=HBoxContainer.new();cost_row.name="ActualResourceCosts";cost_row.position=Vector2(233,168);cost_row.size=Vector2(310,53);cost_row.add_theme_constant_override("separation",12);cost_row.mouse_filter=MOUSE_FILTER_IGNORE;_footer.add_child(cost_row)
	for key in ["gold","food_group"]:
		var item:=HBoxContainer.new();item.name=key;item.add_theme_constant_override("separation",7);item.mouse_filter=MOUSE_FILTER_IGNORE;cost_row.add_child(item)
		var icon:=TextureRect.new();icon.name="Icon";icon.texture=load(ART+("res_gold.png" if key=="gold" else "res_rice.png"));icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;icon.custom_minimum_size=Vector2(42,42);icon.mouse_filter=MOUSE_FILTER_IGNORE;item.add_child(icon)
		var amount:=Label.new();amount.name="Amount";amount.add_theme_font_override("font",BODY);amount.add_theme_font_size_override("font_size",28);amount.add_theme_color_override("font_color",IVORY);amount.mouse_filter=MOUSE_FILTER_IGNORE;item.add_child(amount)
		cost_values[key]={"row":item,"icon":icon,"label":amount}
	cost_row.hide()
	duration_caption=_text(_footer,"DurationCaption","연구 기간",Vector2(550,132),Vector2(220,32),20,MUTED)
	duration_label=_text(_footer,"Duration","",Vector2(550,168),Vector2(220,50),31,GOLD)
	_text(_footer,"ProgressCaption","진행",Vector2(780,132),Vector2(270,32),20,MUTED)
	var rail:=ColorRect.new();rail.position=Vector2(780,173);rail.size=Vector2(270,9);rail.color=Color("#303c40");rail.mouse_filter=MOUSE_FILTER_IGNORE;_footer.add_child(rail)
	progress=ColorRect.new();progress.position=rail.position;progress.size=Vector2(0,9);progress.color=GOLD;progress.mouse_filter=MOUSE_FILTER_IGNORE;_footer.add_child(progress)
	status=_text(_footer,"Readiness","",Vector2(1074,53),Vector2(140,158),19,GOLD);status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	send_button=_button(_footer,"Research","",Vector2(1216,70),Vector2(174,174),Callable(self,"_start_research"),87)
	var sky:=_art(send_button,"Sky",load("res://assets/ui/turn_button/sky_1_day.png"),Vector2(8,8),Vector2(158,158),true)
	var sky_shader:=Shader.new();sky_shader.code="shader_type canvas_item;void fragment(){vec4 c=COLOR;float lower=smoothstep(.42,.96,UV.y);c.rgb=mix(c.rgb,vec3(.015,.030,.038),lower*.88);c.a*=1.0-smoothstep(.48,.50,distance(UV,vec2(.5)));COLOR=c;}"
	var sky_material:=ShaderMaterial.new();sky_material.shader=sky_shader;sky.material=sky_material
	var ring:=Panel.new();ring.position=Vector2(8,8);ring.size=Vector2(158,158);ring.mouse_filter=MOUSE_FILTER_IGNORE;var rim:=_box(Color.TRANSPARENT,GOLD,79);rim.set_border_width_all(3);rim.corner_detail=32;ring.add_theme_stylebox_override("panel",rim);send_button.add_child(ring)
	var cap:=_text(send_button,"Caption","연구한다",Vector2(6,94),Vector2(162,60),28,IVORY,true);cap.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;_shadow(cap,3)
	legacy=_button(self,"LegacyDetail","조건·상세",Vector2(1642,13),Vector2(165,45),Callable(hud,"_open_legacy_tech"))
	close_button=_button(self,"Close","×",Vector2(1840,13),Vector2(56,45),Callable(hud,"_close_tech_window"));close_button.add_theme_font_size_override("font_size",30)
	city_picker=Panel.new();city_picker.name="CityChoices";city_picker.position=Vector2(38,222);city_picker.size=Vector2(380,300);city_picker.add_theme_stylebox_override("panel",_box(Color("#13262c")));add_child(city_picker)
	city_rows=_scroll(city_picker,"Cities",Vector2(8,8),Vector2(364,284))
	officer_picker=Panel.new();officer_picker.name="ChancellorChoices";officer_picker.position=Vector2(422,384);officer_picker.size=Vector2(390,424);officer_picker.add_theme_stylebox_override("panel",_box(Color("#13262c")));add_child(officer_picker)
	officer_choices=_scroll(officer_picker,"Officers",Vector2(8,8),Vector2(374,408))
	city_picker.hide();officer_picker.hide()

func begin(logical_size:Vector2,city_scope:=false)->void:
	_opened=true;scope="city" if city_scope else "national";category_index=0;selected_tech="";city_id=str(world_map.get("selected_city_id"));_portrait_key="!";_sig="";_show_message=""
	var cities:Array=world_map.call("_get_player_city_ids_for_domestic_tech_research_mvp")
	if not cities.has(city_id):city_id=str(cities[0]) if not cities.is_empty() else ""
	city_picker.hide();officer_picker.hide();show();synchronize(logical_size);_rebuild_graph();_refresh()

func finish()->void:
	_opened=false;city_picker.hide();officer_picker.hide();hide()

func synchronize(logical_size:Vector2)->void:
	size=logical_size;_background.size=size
	close_button.position.x=logical_size.x-80;legacy.position.x=logical_size.x-278
	_footer.position.y=logical_size.y-258
	_left.position.y=logical_size.y-1080
	officer_picker.position.y=_footer.position.y-officer_picker.size.y-14 # opens upward; selected detail stays entirely unobscured
	graph_scroll.size.y=_footer.position.y-112

func _process(delta:float)->void:
	if not _opened or not visible:return
	_elapsed+=delta
	if _elapsed>=.35:_elapsed=0.0;_refresh()

func _input(event:InputEvent)->void:
	if _opened and visible and event.is_action_pressed("ui_cancel"):
		hud.call("_close_tech_window");get_viewport().set_input_as_handled()

func _pick_row(parent:VBoxContainer,key:String,caption:String,cb:Callable)->void:
	var b:=_button(parent,key,caption,Vector2.ZERO,Vector2(360,54),cb);b.custom_minimum_size.y=54;b.alignment=HORIZONTAL_ALIGNMENT_LEFT;b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS

func _toggle_city_picker()->void:
	officer_picker.hide()
	if city_picker.visible:city_picker.hide();return
	for c in city_rows.get_children():city_rows.remove_child(c);c.queue_free()
	for cid in world_map.call("_get_player_city_ids_for_domestic_tech_research_mvp"):
		_pick_row(city_rows,str(cid),_city_name(str(cid)),Callable(self,"_choose_city").bind(str(cid)))
	city_picker.show()

func _toggle_officer_picker()->void:
	city_picker.hide()
	if officer_picker.visible:officer_picker.hide();return
	for c in officer_choices.get_children():officer_choices.remove_child(c);c.queue_free()
	_pick_row(officer_choices,"Empty","재상 미임명",Callable(self,"_appoint").bind(""))
	for row in WorldMapChancellor.candidates(world_map):
		var id:=str(row.get("hero_id",""))
		var hero:Dictionary=world_map.call("_get_hero_entry",id)
		_pick_row(officer_choices,id,"%s · 지력 %d"%[str(hero.get("name",id)),WorldMapOfficerDispatch.stat(hero,"intelligence")],Callable(self,"_appoint").bind(id))
	officer_picker.show()

func _appoint(id:String)->void:
	WorldMapChancellor.appoint(world_map,id);officer_picker.hide();_portrait_key="!";_refresh()

func _city_name(cid:String)->String:
	return str(world_map.call("_format_city_name_by_id",cid,cid))

func _choose_city(cid:String)->void:
	if cid not in world_map.call("_get_player_city_ids_for_domestic_tech_research_mvp"):return
	city_id=cid;city_picker.hide();selected_tech="";_rebuild_graph();_refresh()

func _switch_scope(value:String)->void:
	if scope==value:return
	scope=value;category_index=0;selected_tech="";city_picker.hide();_rebuild_graph();_refresh()

func _choose_category(i:int)->void:
	category_index=i;selected_tech="";_rebuild_graph();_refresh()

func _category()->String:return str(CATS[scope][category_index])
func _context_city()->String:return city_id if scope=="city" else ""
func _active()->Dictionary:
	return world_map.call("_get_national_domestic_tech_active_research_mvp") if scope=="national" else world_map.call("_get_city_domestic_tech_active_research_mvp",city_id)
func _defs()->Array[Dictionary]:return world_map.call("_get_sorted_domestic_tech_definitions_for_category_mvp",_category(),scope)

func _texture(d:Dictionary)->Texture2D:
	var id:=str(d.get("id",""))
	if textures.has(id):return textures[id]
	var path:=str(d.get("icon_path",""))
	if path.is_empty() or not ResourceLoader.exists(path):path=str(world_map.call("_get_domestic_tech_resolved_icon_path_mvp",id,path))
	if path.is_empty() or not ResourceLoader.exists(path):return null
	var tex:=load(path) as Texture2D
	if tex==null:return null
	var im:=tex.get_image()
	if im!=null and not im.is_empty() and maxf(im.get_width(),im.get_height())>256:
		im.resize(256,256,Image.INTERPOLATE_LANCZOS);im.generate_mipmaps();tex=ImageTexture.create_from_image(im)
	textures[id]=tex;return tex

func _rebuild_graph()->void:
	for c in graph.get_children():graph.remove_child(c);c.queue_free()
	nodes.clear();positions.clear();links.clear();graph_scroll.scroll_vertical=0
	var defs:=_defs()
	var active_id:=str(_active().get("tech_id",""))
	if selected_tech.is_empty():
		for d in defs:
			if str(d.get("id",""))==active_id:selected_tech=active_id;break
		if selected_tech.is_empty() and not defs.is_empty():selected_tech=str(defs[0].get("id",""))
	# Each branch owns enough separate rows for its largest same-tier fork.
	# Never let a neighbouring branch occupy that fork's row (agriculture reservoir vs horse branch).
	var tiers:Dictionary={};var branches:Dictionary={}
	for d in defs:
		var tier:=int(d.get("tier",1));var branch:=str(d.get("branch",""))
		if not branches.has(branch):branches[branch]={}
		branches[branch][tier]=int(branches[branch].get(tier,0))+1
		if not tiers.has(tier):tiers[tier]=[]
		tiers[tier].append(d)
	var branch_start:Dictionary={};var next_row:=0
	for branch in branches:
		branch_start[branch]=next_row
		var slots:=1
		for count in branches[branch].values():slots=maxi(slots,int(count))
		next_row+=slots
	var cols:=maxi(5,tiers.size());var step_x:=minf(270,1360.0/cols)
	var step_y:=213.0
	for tier in tiers:
		var used:Dictionary={}
		for d in tiers[tier]:
			var id:=str(d.get("id",""));var branch:=str(d.get("branch",""))
			var row:=int(branch_start[branch])+int(used.get(branch,0))
			used[branch]=int(used.get(branch,0))+1;positions[id]=Vector2(10+(int(tier)-1)*step_x,22+row*step_y)
	var bottom:=710.0
	for id in positions:bottom=maxf(bottom,positions[id].y+200)
	graph.custom_minimum_size=Vector2(1380,bottom)
	for d in defs:
		var id:=str(d.get("id",""))
		for pre in d.get("prerequisites",[]):
			if positions.has(str(pre)):_connect_nodes(str(pre),id)
	for d in defs:
		var id:=str(d.get("id",""))
		var b:=_button(graph,id,"",positions[id],Vector2(202,190),Callable(self,"_choose_tech").bind(id))
		b.toggle_mode=true
		var icon:=_art(b,"Icon",_texture(d),Vector2(39,12),Vector2(124,124))
		if icon.texture==null:
			var mark:=_text(b,"Fallback","?",Vector2(39,12),Vector2(124,124),56,GOLD);mark.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var cap:=_text(b,"Name",str(d.get("name",id)),Vector2(0,132),Vector2(202,34),24,IVORY,true);cap.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var state:=_text(b,"State","",Vector2(0,164),Vector2(202,22),17,MUTED);state.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		nodes[id]={"button":b,"icon":icon,"label":cap,"state":state}
	_sig=""

func _connect_nodes(a:String,b:String)->void:
	var start:Vector2=positions[a]+Vector2(202,80);var finish:Vector2=positions[b]+Vector2(0,80)
	var l:=Line2D.new();l.width=2;l.default_color=Color("#526164");var mid:=(start.x+finish.x)*.5;l.points=PackedVector2Array([start,Vector2(mid,start.y),Vector2(mid,finish.y),finish]);graph.add_child(l);links.append({"from":a,"to":b,"line":l})

func _choose_tech(id:String)->void:selected_tech=id;_show_message="";_refresh()

func _refresh()->void:
	national_button.set_pressed_no_signal(scope=="national");city_tab.set_pressed_no_signal(scope=="city");city_button.visible=scope=="city"
	center_portrait.position.y=226 if scope=="city" else 176
	center_portrait.size.y=590 if scope=="city" else 640
	scope_label.text=_label_faction(str(world_map.call("_get_current_player_faction_id"))) + (" · "+_city_name(city_id) if scope=="city" and not city_id.is_empty() else "")
	city_button.text=_city_name(city_id)+"  ▼" if not city_id.is_empty() else "보유 성 없음"
	for i in range(4):
		category_buttons[i].text=TITLES[scope][i];category_buttons[i].set_pressed_no_signal(i==category_index)
		category_lines[i].visible=i==category_index
		for k in ["font_color","font_pressed_color","font_hover_color","font_hover_pressed_color"]:category_buttons[i].add_theme_color_override(k,GOLD if i==category_index else MUTED)
	for id in nodes:
		var row:Dictionary=nodes[id]
		var view:Dictionary=world_map.call("_get_domestic_tech_view_state_mvp",id,_context_city())
		var state:=str(view.get("state","locked"))
		var caption:=str({"completed":"마쳤다","researching":"연구 중","available":"연구할 수 있다","locked":"앞 기술 필요","special_locked":"특수 조건 필요"}.get(state,state))
		row["view_state"]=state;row.state.text=caption;row.state.add_theme_color_override("font_color",GREEN if state=="completed" else GOLD if state in ["available","researching"] else MUTED)
		row.icon.modulate=Color(.42,.42,.42) if state in ["locked","special_locked"] else Color.WHITE
		row.label.add_theme_color_override("font_color",MUTED if state in ["locked","special_locked"] else IVORY)
		var b:Button=row.button;var chosen:bool=id==selected_tech;b.set_pressed_no_signal(chosen)
		for style in ["normal","pressed","hover_pressed"]:b.add_theme_stylebox_override(style,_box(Color(.17,.18,.15,.8) if chosen else Color.TRANSPARENT,GOLD if chosen else Color.TRANSPARENT,12))
	for link in links:
		var target_state:=str(nodes[link.to].get("view_state","locked"))
		link.line.default_color=GOLD if target_state in ["available","researching","completed"] else Color("#526164")
	_refresh_leader()
	_refresh_detail()

func _refresh_leader()->void:
	var id:=WorldMapChancellor.chancellor_id(world_map);var hero:Dictionary=world_map.call("_get_hero_entry",id) if not id.is_empty() else {}
	if id!=_portrait_key:
		_portrait_key=id;center_portrait.texture=WorldMapHeroPortraitHelper.load_hero_large_portrait_texture(hero) if not hero.is_empty() else null;center_portrait.visible=center_portrait.texture!=null
		var path:=WorldMapHeroPortraitHelper.get_hero_large_portrait_path(hero)
		_portrait_material.set_shader_parameter("opaque_fallback",not(path.begins_with(REV+"governor_") or path.begins_with("res://assets/heroes/portraits_cutout/")))
	leader_name.text=str(hero.get("name","재상 미임명"));leader_stats.text="지력 %d · 정치 %d"%[WorldMapOfficerDispatch.stat(hero,"intelligence"),WorldMapOfficerDispatch.stat(hero,"politics")] if not hero.is_empty() else "기본 연구 속도"
	officer_button.text=leader_name.text+"  ▼"
	var turn:=WorldMapOfficerDispatch.current_turn(world_map)
	var office:Dictionary=world_map.get("_player_state").get(WorldMapChancellor.OFFICE_KEY,{})
	var pending:=not id.is_empty() and str(office.get("hero_id",id))==id and int(office.get("since_turn",0))>=turn
	var speed:=1.0 if pending else WorldMapChancellor.multiplier(hero,WorldMapChancellor.field_of_category(_category()))
	leader_speed.text=("연구가 %d%% 빨라진다"%roundi((speed-1.0)*100.0)) if speed>1.0 else "연구 속도 보통"
	if pending:leader_speed.text+=" · 다음 턴부터 재상 적용"

func _cost_text(cost:Dictionary)->String:
	var out:PackedStringArray=[]
	for key in ["gold","food_group"]:
		if int(cost.get(key,0))>0:out.append(("%s %s"%["금" if key=="gold" else "군량",_count(int(cost[key]))]))
	return " · ".join(out) if not out.is_empty() else "없음"

func _show_cost(cost:Dictionary,notice_text:="")->void:
	var shown:=false
	for key in cost_values:
		var row:Dictionary=cost_values[key]
		var amount:=int(cost.get(key,0));row.row.visible=amount>0
		row.label.text=("%s %s"%["금" if key=="gold" else "군량",_count(amount)]) if amount>0 else ""
		shown=shown or amount>0
	cost_row.visible=shown and notice_text.is_empty()
	tech_cost.visible=not cost_row.visible;tech_cost.text=notice_text if not notice_text.is_empty() else "없음"

func _refresh_detail()->void:
	var d:Dictionary=world_map.call("_get_domestic_tech_definition_mvp",selected_tech)
	if d.is_empty():
		tech_name.text="기술 없음";tech_effect.text="";_show_cost({},"");duration_label.text="";status.text="";send_button.disabled=true;detail_icon.texture=null;progress.size.x=0;return
	var state:Dictionary=world_map.call("_get_domestic_tech_view_state_mvp",selected_tech,_context_city())
	validation=world_map.call("_can_start_domestic_tech_research_mvp",selected_tech,_context_city())
	var plan:Dictionary=world_map.call("_ensure_domestic_tech_research_service").build_actual_charge_plan(selected_tech,scope,_context_city())
	var active:=_active();var running:=str(active.get("tech_id",""))==selected_tech;var done:=str(state.get("state",""))=="completed"
	tech_name.text=str(d.get("name",selected_tech));detail_icon.texture=_texture(d)
	var effects:Array=world_map.call("_get_domestic_tech_completion_direct_effect_lines_mvp",selected_tech,d,scope,_city_name(city_id) if scope=="city" else "")
	tech_effect.text="효과: "+" · ".join(effects) if not effects.is_empty() else "설계 효과: "+str(d.get("effect_stub",{}).get("description",""))
	var key:=scope+":"+_context_city()+":"+selected_tech
	cost_caption.text="이미 쓴 비용" if running else "필요 비용"
	if running and not paid.has(key):_show_cost({},"지급 완료")
	elif done:_show_cost({},"—")
	else:_show_cost(paid[key] if running else plan.get("implemented_costs",{}))
	var duration:=int(world_map.call("_get_domestic_tech_research_duration_turns_mvp",d))
	var remaining:=int(active.get("remaining_turns",duration))
	duration_caption.text="남은 시간" if running else "연구 기간"
	duration_label.text="%d턴"%remaining if running else "완료" if done else "%d턴"%duration
	progress.size.x=270 if done else 270.0*clampf(1.0-float(remaining)/maxi(1,int(active.get("duration_turns",duration))),0,1) if running else 0
	send_button.disabled=not bool(validation.get("ok",false));send_button.get_node("Caption").text="연구 중" if running else "마쳤다" if done else "연구한다"
	send_button.get_node("Sky").modulate=Color(.45,.45,.45) if send_button.disabled else Color.WHITE
	status.text=_show_message if not _show_message.is_empty() else "연구 진행 중" if running else "연구 완료" if done else str(validation.get("message",""))

func _start_research()->void:
	if not bool(world_map.call("_can_start_domestic_tech_research_mvp",selected_tech,_context_city()).get("ok",false)):return
	var plan:Dictionary=world_map.call("_ensure_domestic_tech_research_service").build_actual_charge_plan(selected_tech,scope,_context_city())
	if bool(world_map.call("_start_domestic_tech_research_mvp",selected_tech,_context_city())):
		paid[scope+":"+_context_city()+":"+selected_tech]=plan.get("implemented_costs",{}).duplicate(true)
	_refresh()
