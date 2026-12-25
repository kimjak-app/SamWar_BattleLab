extends SceneTree
## Actual startup, existing engine costs/requirements and modal turn behavior.
var w:Node
var hud:Control
var panel:Control
var checks:=0
var failures:Array[String]=[]
func _initialize()->void:call_deferred("_run")
func _check(ok:bool,tag:String)->void:
	checks+=1
	if not ok:failures.append(tag);printerr("[TECH699] FAIL ",tag)
func _abort(tag:String)->void:
	_check(false,tag);print("[TECH699] checks=",checks," failures=",failures);quit(1)
func _frames(n:=4)->void:
	for i in n:await process_frame
func _click(p:Vector2)->void:
	var m:=InputEventMouseMotion.new();m.position=p;root.push_input(m);await _frames(3)
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0;e.pressed=down;root.push_input(e);await _frames(2)
func _button(b:Control)->void:
	await _click(b.get_global_rect().get_center());await _frames(3)
func _key(code:Key)->void:
	for down in [true,false]:
		var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=down;root.push_input(e);await _frames(2)
func _capture(tag:String)->void:
	var dest:=OS.get_environment("EASTWAR_TECH699_CAPTURE_DIR")
	if dest.is_empty():return
	await _frames(3);await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image();print("[CAPTURE_TECH699] ",tag," ",img.get_size()," ",img.save_png(dest+"/"+tag+".png"))
func _run()->void:
	root.size=Vector2i(1920,1080)
	WorldMap3DSettings.path="user://tech699.cfg";WorldMap3DSettings.set_wants_3d(true)
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")));await _frames(5)
	_check(current_scene.get_node("TitleMenu/NewGame").is_visible_in_tree(),"actual title new-game route visible")
	await _click(current_scene.get_node("TitleMenu/NewGame").get_global_rect().get_center());await _frames(4)
	_check(current_scene.get_node("Panel").visible and not current_scene.get_node("TitleMenu").visible,"actual title enters existing faction selection")
	await _button(current_scene.get_node("Panel/Margin/VBox/HanseongButton"));await _frames(20)
	w=current_scene;hud=w.get_node("TopNavCanvas/TopNav/Hud623");panel=hud.tech_window
	await _button(hud.menus[6])
	_check(panel.visible and panel.scope=="national","native technology opens")
	_check(not bool(w.call("_is_domestic_tech_tree_overlay_open_mvp")),"no overlapping legacy")
	var turn:=WorldMapOfficerDispatch.current_turn(w)
	await _button(panel.officer_button)
	_check(panel.officer_picker.visible,"native picker opened")
	var officer:Control=panel.officer_choices.get_node_or_null("jeong_do_jeon")
	_check(officer!=null,"actual Jeong Do-jeon candidate")
	if officer!=null:await _button(officer)
	_check(WorldMapChancellor.chancellor_id(w)=="jeong_do_jeon","actual chancellor assigned")
	var portrait:Texture2D=panel.center_portrait.texture
	await _button(panel.officer_button)
	_check(panel.officer_picker.visible and panel.center_portrait.visible and panel.center_portrait.texture==portrait and portrait!=null,"appointed portrait remains while picker open")
	_check(not panel.officer_picker.get_global_rect().intersects(panel.tech_name.get_global_rect()),"picker opens up without covering technology name")
	root.size=Vector2i(1280,720);await _frames(6)
	_check(panel.officer_picker.visible and not panel.officer_picker.get_global_rect().intersects(panel.tech_name.get_global_rect()),"1280 picker clear of tech name")
	_check(panel.center_portrait.visible and panel.center_portrait.texture==portrait,"1280 portrait remains")
	root.size=Vector2i(1920,1080);await _frames(6)
	await _button(panel.officer_button)
	_check(panel.leader_speed.text.contains("연구 속도 보통") and panel.leader_speed.text.contains("다음 턴"),"new appointment current turn base speed")
	for sc in ["national","city"]:
		await _button(panel.national_button if sc=="national" else panel.city_tab)
		for i in range(4):
			await _button(panel.category_buttons[i])
			var defs:Array=panel._defs()
			for link in panel.links:
				var actual_state:String=panel.nodes[link.to].view_state
				_check(link.line.default_color==(panel.GOLD if actual_state in ["available","researching","completed"] else Color("#526164")),link.to+" actual unlocked path color")
			var row_owners:Dictionary={}
			for d in defs:
				var id:=str(d.get("id",""));var row:int=roundi(panel.positions[id].y)
				_check(not row_owners.has(row) or row_owners[row]==str(d.get("branch","")),id+" branch row is distinct")
				row_owners[row]=str(d.get("branch",""))
			_check(defs.size()==panel.nodes.size() and not defs.is_empty(),sc+" category "+str(i)+" actual nodes")
			for d in defs:
				var id:=str(d["id"]);_check(panel.nodes.has(id),id+" present")
				if not panel.nodes.has(id):continue
				var b:Control=panel.nodes[id].button
				_check(b.size.x>0 and b.size.y>0,id+" nonzero")
				_check(panel.positions[id].x>=0 and panel.positions[id].x+b.size.x<=1390,id+" within graph width")
				var view:Dictionary=w.call("_get_domestic_tech_view_state_mvp",id,panel._context_city())
				var expected:=str({"completed":"마쳤다","researching":"연구 중","available":"연구할 수 있다","locked":"앞 기술 필요","special_locked":"특수 조건 필요"}.get(str(view.get("state","locked")),""))
				_check(panel.nodes[id].state.text==expected,id+" actual eligibility")
			_check(panel.validation==w.call("_can_start_domestic_tech_research_mvp",panel.selected_tech,panel._context_city()),sc+" actual validation")
	await _button(panel.national_button);await _button(panel.category_buttons[0])
	await _button(panel.nodes["nation_foundation"].button)
	var national:Dictionary=w.call("_ensure_domestic_tech_research_service").build_actual_charge_plan("nation_foundation","national","")
	_check(national.implemented_costs=={"gold":140},"existing national charge")
	_check(panel.cost_values.gold.label.text=="금 140" and panel.cost_values.gold.row.visible and panel.cost_values.gold.icon.texture!=null and not panel.send_button.disabled,"actual national affordance")
	await _capture("TECH699_1920_national_available")
	var gold_before:=int(w.call("_get_player_national_resource_stock_mvp").get("gold",0))
	await _button(panel.send_button)
	_check(int(w.call("_get_player_national_resource_stock_mvp").get("gold",0))==gold_before-140,"actual national gold charged exactly once")
	var active:Dictionary=w.call("_get_national_domestic_tech_active_research_mvp")
	_check(active.get("tech_id","")=="nation_foundation" and int(active.get("remaining_turns",0))==3,"actual national research")
	_check(panel.send_button.disabled and panel.cost_values.gold.label.text=="금 140" and panel.cost_values.gold.row.visible and panel.cost_values.gold.icon.texture!=null,"paid actual cost and duplicate blocked")
	await _capture("TECH699_1920_national_research")
	await _button(panel.city_tab);await _button(panel.category_buttons[0])
	await _button(panel.city_button);_check(panel.city_picker.visible,"native city picker")
	var city:Control=panel.city_rows.get_node_or_null("hanseong");_check(city!=null,"actual Hanseong choice")
	if city!=null:await _button(city)
	await _button(panel.nodes["agri_tool_upgrade"].button)
	var charge:Dictionary=w.call("_ensure_domestic_tech_research_service").build_actual_charge_plan("agri_tool_upgrade","city","hanseong")
	_check(charge.implemented_costs=={"gold":70,"food_group":15},"existing city charge")
	_check(panel.cost_values.gold.label.text=="금 70" and panel.cost_values.food_group.label.text=="군량 15" and panel.cost_values.food_group.row.visible and panel.cost_values.food_group.icon.texture!=null,"actual city resources")
	_check(not panel.send_button.disabled,"city can start")
	var city_before:Dictionary=w.call("_get_city_storage","hanseong").duplicate(true)
	await _button(panel.send_button)
	var city_after:Dictionary=w.call("_get_city_storage","hanseong")
	_check(int(city_before.get("gold",0))-int(city_after.get("gold",0))==70,"actual city gold charge")
	var food_delta:=0
	for key in ["rice","barley","seafood"]:food_delta+=int(city_before.get(key,0))-int(city_after.get(key,0))
	_check(food_delta==15,"actual city grain charge")
	var ca:Dictionary=w.call("_get_city_domestic_tech_active_research_mvp","hanseong")
	_check(ca.get("tech_id","")=="agri_tool_upgrade" and int(ca.get("remaining_turns",0))==2,"actual city research")
	_check(panel.send_button.disabled,"city duplicate blocked")
	await _capture("TECH699_1920_city_research")
	root.size=Vector2i(1280,720);await _frames(5)
	_check(panel.get_global_rect().size==Vector2(1280,720),"1280 modal fits")
	await _capture("TECH699_1280_city_research")
	await _button(panel.national_button)
	await _capture("TECH699_1280_national_research")
	_check(WorldMapOfficerDispatch.current_turn(w)==turn,"modal actions do not advance turn")
	await _key(KEY_ESCAPE)
	_check(not panel.visible and hud.legacy_mode=="","Esc closes only modal")
	await _button(hud.menus[6]);await _button(panel.legacy)
	_check(not panel.visible and bool(w.call("_is_domestic_tech_tree_overlay_open_mvp")),"legacy tech real detail accessible")
	w.call("_close_domestic_tech_tree_overlay_mvp");await _frames(5)
	_check(WorldMapOfficerDispatch.current_turn(w)==turn,"legacy close no turn advance")
	var compass:Control=w.get_node("WorldMapUI/TurnEndCompass")
	_check(compass.visible,"turn button visible after closing")
	var hit:Control=compass.get_node("TurnEndHitArea")
	_check(hit.is_visible_in_tree(),"actual turn hit area visible")
	await _click(hit.get_global_rect().get_center())
	# Compass preserves its animated pre-roll and invokes the real turn callback asynchronously.
	var deadline:=Time.get_ticks_msec()+45000
	while Time.get_ticks_msec()<deadline and (WorldMapOfficerDispatch.current_turn(w)==turn or bool(compass.get("_serializing_turn_end"))):
		await create_timer(.15).timeout
	_check(WorldMapOfficerDispatch.current_turn(w)==turn+1,"one real turn click increments exactly once")
	# A finished turn opens the turn summary, which consumes the next left click. Close it the way a player does.
	var summary_watch:Node=w.get_node("WorldMapTurnSummaryController")
	while Time.get_ticks_msec()<deadline and bool(summary_watch.get("_watch_active")):
		await create_timer(.05).timeout
	if bool(summary_watch.get("_watch_active")):
		_abort("turn summary watch settled within the turn deadline");return
	var summary:Control=w.get_node_or_null("WorldMapUI/TurnSummaryPopup")
	var natural:=summary!=null and summary.is_visible_in_tree()
	print("[TECH699] turn summary shown by itself=",natural)
	# The watcher gives up after 10 s on a slow machine. Ask the same presenter to show the real finished turn,
	# so the click-consuming path is exercised on every machine and never skipped.
	if not natural:
		summary_watch.call("_show_current_turn_summary");await _frames(5)
		summary=w.get_node_or_null("WorldMapUI/TurnSummaryPopup")
	if summary==null or not summary.is_visible_in_tree():
		_abort("turn summary visible after the finished turn");return
	await _click(summary.get_global_rect().get_center())
	var close_deadline:=Time.get_ticks_msec()+5000
	while Time.get_ticks_msec()<close_deadline and summary.visible:await process_frame
	if summary.visible:
		_abort("turn summary closes on one real click");return
	_check(not panel.visible and hud.legacy_mode=="","closing the summary opens nothing else")
	_check(int(w.call("_get_national_domestic_tech_active_research_mvp").get("remaining_turns",0))==2,"national research advances one turn")
	_check(int(w.call("_get_city_domestic_tech_active_research_mvp","hanseong").get("remaining_turns",0))==1,"city research advances one turn")
	# Existing research service advances the last remaining city tick in the isolated test fixture.
	# No fake unlock, changed rule, or user save: verify the selected prerequisite path really opens.
	var service:RefCounted=w.call("_ensure_domestic_tech_research_service")
	service.advance_city_research()
	_check(service.is_city_completed("hanseong","agri_tool_upgrade"),"existing city research completed")
	await _button(hud.menus[6])
	if not panel.is_visible_in_tree() or hud.legacy_mode!="tech_native" or panel.scope!="national":
		_abort("one click reopens the national tech window after the summary");return
	await _button(panel.city_tab)
	_check(panel.scope=="city" and panel.category_index==0 and panel.city_id=="hanseong","one click shows Hanseong city tech")
	var unlocked:Dictionary=w.call("_get_domestic_tech_view_state_mvp","agri_irrigation","hanseong")
	_check(str(unlocked.get("state",""))=="available","actual next city tech unlocked")
	_check(panel.links.any(func(link):return link.to=="agri_irrigation" and link.line.default_color==panel.GOLD),"actual newly open prerequisite path gold")
	if not panel.nodes.has("agri_irrigation"):
		_abort("city tech graph has the unlocked tech");return
	await _button(panel.nodes["agri_irrigation"].button)
	_check(panel.selected_tech=="agri_irrigation","unlocked tech selected by a real click")
	_check(WorldMapOfficerDispatch.current_turn(w)==turn+1,"tech window actions leave the turn unchanged")
	_check(panel.nodes["agri_irrigation"].state.text=="연구할 수 있다","actual unlocked label")
	print("[TECH699] checks=",checks," failures=",failures);quit(0 if failures.is_empty() else 1)
