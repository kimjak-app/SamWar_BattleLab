extends SceneTree
## 640 military actual game UI; no synthetic resources/hero numbers except explicit invalid-state fixtures.
var w:Node
var hud:Control
var panel:Control
var checks:=0
var failures:Array[String]=[]
func _initialize()->void:call_deferred("_run")
func _check(ok:bool,tag:String)->void:
	checks+=1
	if not ok:failures.append(tag);printerr("[MIL640] FAIL ",tag)
func _frames(n:=4)->void:
	for i in n:await process_frame
func _click(p:Vector2)->void:
	var m:=InputEventMouseMotion.new();m.position=p;root.push_input(m);await _frames(3)
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0;e.pressed=down;root.push_input(e);await _frames(2)
func _key(code:Key)->void:
	for down in [true,false]:
		var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=down;root.push_input(e);await _frames(2)
func _open()->void:
	await _click(hud.menus[1].get_global_rect().get_center());await _frames(5)
func _capture(tag:String)->void:
	var dest:=OS.get_environment("EASTWAR_651_CAPTURE_DIR")
	if dest.is_empty():return
	await _frames(3);await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image();print("[CAPTURE651] ",tag," ",img.get_size()," ",img.save_png(dest+"/"+tag+".png"))
func _plan(id:String,n:int)->Dictionary:
	var controller:Object=w.call("_ensure_military_controller");var old:=str(controller.get("requested_officer_id"))
	controller.set("requested_officer_id",id)
	var p:Dictionary=controller.call("get_recruit_plan",panel.city_id,n)
	controller.set("requested_officer_id",old);return p
func _count(n:int)->String:
	return preload("res://scripts/worldmap/ui/worldmap_nation_window_640.gd").format_count(n)
func _test_view(tag:String)->void:
	_check(panel.visible and hud.legacy_mode=="military",tag+" native military shown")
	_check(not hud.nation_window.visible and not hud.nav.menu_router.get_popup().visible and hud.nav.menu_router.open_menu==&"",tag+" old popup and nation not duplicated")
	_check(panel.get_global_rect().size==Vector2(root.size),tag+" full logical viewport fits")
	for child in [panel.close_button,panel.slider,panel.minus_button,panel.plus_button,panel.recruit_button,panel.get_node("RightColumn/OfficerScroll"),panel.status]:
		_check(Rect2(Vector2.ZERO,Vector2(root.size)).encloses(child.get_global_rect()),tag+" control within viewport "+str(child.name))
	_check(panel.city_id=="hanseong" and panel.city_label.text=="한성",tag+" live selected city")
	_check(panel.slider.step==100 and panel.slider.max_value==float(w.call("_get_recruitment_limit_by_loyalty","hanseong")),tag+" actual 100 steps, current loyalty cap")
	var candidates:=WorldMapOfficerDispatch.candidates(w,"hanseong","conscript")
	_check(panel.row_buttons.size()==candidates.size() and not candidates.is_empty(),tag+" actual eligible roster count")
	_check(panel.center_portrait.texture!=null and not panel.selected_hero_id.is_empty(),tag+" actual selected portrait")
	_check(is_equal_approx(panel.center_portrait.position.y,55.0) and panel.center_portrait.get_global_rect().position.y>0.0,tag+" approved inset portrait stays at y55")
	var p:=_plan(panel.selected_hero_id,panel.amount);var costs:Dictionary=w.call("_calculate_recruitment_cost",panel.amount)
	var current:=int(w.call("_get_city_troops_for_battle_context","hanseong"))
	var city:Dictionary=w.call("_get_city_hud_entry","hanseong");var pop:=int(city.get("population",0))
	var stock:Dictionary=w.call("_get_player_national_resource_stock_mvp");var food:=int(w.call("_get_total_recruitment_food_stock"))
	_check(panel.troops_before.text==_count(current) and panel.troops_after.text==_count(current+int(p.amount)),tag+" live troop projection")
	_check(panel.population_value.text==_count(pop) and panel.population_arrow.text=="→" and panel.population_after.text==_count(pop-int(p.population_cost)),tag+" live population projection with comma")
	_check(panel.population_value.get_theme_color("font_color")==Color("#fff6df") and panel.population_after.get_theme_color("font_color")==Color("#f1a38c"),tag+" only population after decreases red")
	_check(is_equal_approx(panel.troop_arrow.position.x-(panel.troops_before.position.x+panel.troops_before.size.x),18.0) and is_equal_approx(panel.troops_after.position.x-(panel.troop_arrow.position.x+panel.troop_arrow.size.x),18.0),tag+" natural troop number spacing")
	_check(panel.status.get_parent().name=="Footer" and panel.status.position.y>=950 and panel.status.text.contains("통솔과 무력이 높을수록 많이 모인다.") and panel.status.text.contains("이순신은 한 턴 쉰다."),tag+" reference two-line copy in footer")
	_check(panel.limit_label.text=="충성도가 78이라 한 번에 200까지\n80이 되면 300까지 늘어난다",tag+" current ladder next step actual values")
	_check(panel.gold_cost.text==_count(int(costs.gold)) and panel.food_cost.text==_count(int(costs.food)),tag+" live cost calculation")
	_check(panel.national_gold.text==_count(int(stock.gold))+" → "+_count(int(stock.gold)-int(costs.gold)) and panel.national_food.text==_count(food)+" → "+_count(food-int(costs.food)),tag+" actual national stocks not invented")
	for row in candidates:
		var plan:=_plan(str(row.hero_id),panel.amount)
		_check(panel.row_amounts[str(row.hero_id)].text=="+"+_count(int(plan.amount)),tag+" actual candidate gain "+str(row.hero_id))
		var control:Button=panel.row_buttons[str(row.hero_id)]
		_check(control.get_theme_stylebox("normal").get_content_margin(SIDE_LEFT)==14.0,tag+" selected row padding14")
		var thumb:Control=control.get_parent().get_node("Portrait")
		_check(thumb.size==Vector2(56,56) and control.get_global_rect().encloses(thumb.get_global_rect()),tag+" portrait actually constrained to row "+str(row.hero_id))
	_check(not panel.recruit_button.disabled,tag+" valid recruit action enabled")
	var sky:Control=panel.recruit_button.get_node("Sky")
	_check(sky.size==Vector2(158,158) and panel.recruit_button.get_global_rect().encloses(sky.get_global_rect()),tag+" confirm sky fully contained inside actual button")
func _run()->void:
	root.size=Vector2i(1920,1080)
	WorldMap3DSettings.path="user://military640.cfg";WorldMap3DSettings.set_wants_3d(true)
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")));await _frames(5)
	_check(current_scene.get_node("TitleMenu/NewGame").is_visible_in_tree(),"actual title new-game route visible")
	await _click(current_scene.get_node("TitleMenu/NewGame").get_global_rect().get_center());await _frames(4)
	_check(current_scene.get_node("Panel").visible and not current_scene.get_node("TitleMenu").visible,"actual title enters existing faction selection")
	await _click(current_scene.get_node("Panel/Margin/VBox/HanseongButton").get_global_rect().get_center());await _frames(20)
	w=current_scene;hud=w.get_node("TopNavCanvas/TopNav/Hud623");panel=hud.military_window
	var camera:Camera3D=hud.host.adapter.get_camera()
	var initial_target:Vector2=camera.target;var initial_zoom:float=camera.zoom
	var initial_troops:=int(w.call("_get_city_troops_for_battle_context","hanseong"))
	var initial_pop:=int((w.call("_get_city_hud_entry","hanseong") as Dictionary).get("population",0))
	var stock_before:Dictionary=w.call("_get_player_national_resource_stock_mvp")
	await _open();_test_view("1920 initial")
	_check(initial_troops==int(w.call("_get_city_troops_for_battle_context","hanseong")) and initial_pop==int((w.call("_get_city_hud_entry","hanseong") as Dictionary).population) and stock_before==w.call("_get_player_national_resource_stock_mvp"),"open/preview does not spend")
	_check(WorldMapHeroPortraitHelper.get_hero_large_portrait_path(w.call("_get_hero_entry","yi_sun_sin")).ends_with("governor_yi_sun_sin.webp"),"approved eight portrait wins over supplied cutout")
	_check(WorldMapHeroPortraitHelper.get_hero_large_portrait_path(w.call("_get_hero_entry","kim_deok_ryeong")).ends_with("rev625/governor_kim_deok_ryeong.webp"),"actual Kim Deok Ryeong supplied cutout")
	var lu_bu:=WorldMapHeroPortraitHelper.load_hero_large_portrait_texture(w.call("_get_hero_entry","lu_bu"))
	_check(lu_bu!=null and WorldMapHeroPortraitHelper.large_portrait_top_y(lu_bu,55.0)==0.0,"a picture cut at its top row sits on the viewport top")
	_check(WorldMapUiText.with_topic("이순신")=="이순신은" and WorldMapUiText.with_topic("곽재우")=="곽재우는" and WorldMapUiText.with_topic("김덕령")=="김덕령은","shared Hangul topic particle")
	_check(WorldMapMilitaryController.get_recruitment_limit_for_loyalty(39)==0 and WorldMapMilitaryController.get_recruitment_limit_for_loyalty(40)==100 and WorldMapMilitaryController.get_recruitment_limit_for_loyalty(59)==100 and WorldMapMilitaryController.get_recruitment_limit_for_loyalty(60)==200 and WorldMapMilitaryController.get_recruitment_limit_for_loyalty(79)==200 and WorldMapMilitaryController.get_recruitment_limit_for_loyalty(80)==300 and WorldMapMilitaryController.get_recruitment_limit_for_loyalty(89)==300 and WorldMapMilitaryController.get_recruitment_limit_for_loyalty(90)==500,"original ladder boundaries preserved")
	_check(not str(panel.call("_loyalty_description",90,500)).contains("\n"),"highest loyalty step has no next line")
	for digit in range(10):
		var loyalty_value:=80+digit
		var expected_particle:="라" if digit in [2,4,5,9] else "이라"
		_check(str(panel.call("_loyalty_description",loyalty_value,300)).begins_with("충성도가 %d%s"%[loyalty_value,expected_particle]),"659 numeric particle "+str(loyalty_value))
	_check(WorldMapUiText.number_particle(-92,"이라","라")=="라" and WorldMapUiText.number_particle(100,"이라","라")=="이라","integer particle handles negative and place endings")

	panel.troops_before.text="12,000";panel.troops_after.text="16,987";panel.call("_layout_troop_numbers")
	_check(is_equal_approx(panel.troop_arrow.position.x-(panel.troops_before.position.x+panel.troops_before.size.x),18.0) and is_equal_approx(panel.troops_after.position.x-(panel.troop_arrow.position.x+panel.troop_arrow.size.x),18.0),"five-digit values retain identical natural gaps")
	panel.call("_refresh")
	await _capture("653_military_yi_1920")
	root.size=Vector2i(1280,720);await _frames(6);_test_view("1280 initial")
	await _capture("653_military_yi_1280")
	var first:=str(panel.selected_hero_id)
	if panel.slider.max_value>100:
		await _click(panel.plus_button.get_global_rect().get_center());_check(panel.amount==200,"actual plus increases one valid step")
		await _click(panel.minus_button.get_global_rect().get_center());_check(panel.amount==100,"actual minus decreases one valid step")
		await _click(Vector2(panel.slider.get_global_rect().end.x-8,panel.slider.get_global_rect().get_center().y));_check(panel.amount==int(panel.slider.max_value),"actual slider selects cap")
	var rows:Array=panel.row_buttons.keys()
	_check(rows.size()>1,"actual second officer exists")
	if rows.size()>1:
		var second:=str(rows[1]);await _click(panel.row_buttons[second].get_global_rect().get_center())
		_check(panel.selected_hero_id==second and not panel.row_buttons[first].button_pressed and panel.row_buttons[second].button_pressed,"actual row selection updates hero")
		_check(panel.hero_name.text==str((w.call("_get_hero_entry",second) as Dictionary).get("display_name",(w.call("_get_hero_entry",second) as Dictionary).get("name",""))),"selected hero identity from data")
	_check(panel.center_portrait.texture.resource_path.ends_with("rev625/governor_kim_deok_ryeong.webp"),"Kim actual transparent texture loaded")
	_check(not bool(panel.center_portrait.material.get_shader_parameter("opaque_fallback")),"no fake edge blur for supplied transparent Kim")
	_check(panel.center_portrait.position.y==55.0,"Kim whole spear clear of the picture top at 1280: normal place")
	await _capture("653_military_kim_1280")
	root.size=Vector2i(1920,1080);await _frames(6)
	_check(panel.center_portrait.position.y==55.0,"Kim whole spear clear of the picture top at 1920: normal place")
	await _capture("653_military_kim_1920")
	root.size=Vector2i(1280,720);await _frames(6)
	# Confirm costs and busy dispatch using exact controller, not fixture expectations.
	var chosen:=str(panel.selected_hero_id);var base:=int(panel.amount);var expected:=_plan(chosen,base);var cost:Dictionary=w.call("_calculate_recruitment_cost",base)
	var food_before:=int(w.call("_get_total_recruitment_food_stock"))
	await _click(panel.recruit_button.get_global_rect().get_center());await _frames(5)
	var city:Dictionary=w.call("_get_city_hud_entry","hanseong")
	var after_stock:Dictionary=w.call("_get_player_national_resource_stock_mvp")
	var actual:Dictionary=(w.get("_player_state") as Dictionary).get("last_recruitment_result",{})
	_check(bool(actual.get("ok",false)) and str(actual.get("officer_id",""))==chosen and int(actual.get("base_amount",0))==base,"actual successful recruitment records existing state")
	_check(int(w.call("_get_city_troops_for_battle_context","hanseong"))-initial_troops==int(expected.amount),"actual troop gain equals plan")
	_check(initial_pop-int(city.population)==int(expected.population_cost),"actual population decrease equals plan")
	_check(int(stock_before.gold)-int(after_stock.gold)==int(cost.gold) and food_before-int(w.call("_get_total_recruitment_food_stock"))==int(cost.food),"actual exact national resource payment")
	_check(WorldMapOfficerDispatch.is_busy(w,chosen) and not panel.row_buttons.has(chosen),"actual dispatched hero removed from available list")
	_check(panel.status.text.contains("모병 +") and not panel.status.text.contains("통솔과 무력이"),"actual result replaces footer description")
	_check(panel.selected_hero_id==first and panel.center_portrait.position.y==55.0,"new padded portrait restores inset after top-pinned selection")
	# A resource shortage is an explicit isolated fixture, not an altered rule or persisted save.
	var mutable:Dictionary=w.call("_get_mutable_city_runtime_state","hanseong")
	var saved_stock:Dictionary=(mutable.get("resource_stock",{}) as Dictionary).duplicate(true)
	var saved_gold:=int(saved_stock.get("gold",0))
	mutable["resource_stock"]["gold"]=0;(w.get("_city_runtime_states") as Dictionary)["hanseong"]=mutable
	panel.call("_refresh");await _frames(3)
	_check(panel.recruit_button.disabled and str(panel.validation.get("reason",""))=="resources","gold shortage properly disables confirm")
	_check(panel.status.text.contains("자원 부족"),"real shortage reason visible even after previous success")
	var unchanged:=int(w.call("_get_city_troops_for_battle_context","hanseong"));await _click(panel.recruit_button.get_global_rect().get_center())
	_check(int(w.call("_get_city_troops_for_battle_context","hanseong"))==unchanged,"invalid shortage click cannot recruit")
	mutable["resource_stock"]["gold"]=saved_gold;(w.get("_city_runtime_states") as Dictionary)["hanseong"]=mutable;panel.call("_refresh")
	_check(not panel.recruit_button.disabled,"restored gold enables eligible action")
	await _key(KEY_ESCAPE);await _frames(5)
	_check(not panel.visible and hud.legacy_mode=="" and hud.menus[1].visible,"Esc closes and HUD restores")
	_check(camera.target.is_equal_approx(initial_target) and is_equal_approx(camera.zoom,initial_zoom),"camera view unchanged")
	await _open();await _click(panel.close_button.get_global_rect().get_center());await _frames(5)
	_check(not panel.visible and hud.legacy_mode=="","x closes")
	await _click(hud.menus[0].get_global_rect().get_center());await _frames(5)
	_check(hud.nation_window.visible and not panel.visible,"previous approved national window still opens")
	await _click(hud.nation_window.close_right.get_global_rect().get_center());await _frames(5)
	# 653: foreign selection opens the real own capital temporarily, and the
	# original selected city returns after either close path or menu transition.
	hud.call("_select_city","cheorwon");await _frames(8);await _open()
	_check(panel.city_id=="hanseong" and str(w.get("selected_city_id"))=="hanseong" and panel.row_buttons.size()>0 and not panel.recruit_button.disabled,"foreign selection temporarily chooses own capital")
	await _click(panel.close_button.get_global_rect().get_center());await _frames(5)
	_check(str(w.get("selected_city_id"))=="cheorwon" and not panel.visible,"x restores original enemy")
	await _open();_check(panel.city_id=="hanseong","Esc case temp capital")
	await _key(KEY_ESCAPE);await _frames(5)
	_check(str(w.get("selected_city_id"))=="cheorwon" and not panel.visible,"Esc restores original enemy")
	await _open();hud.call("_menu","diplomacy");await _frames(5)
	_check(str(w.get("selected_city_id"))=="cheorwon" and hud.nav.menu_router.open_menu==&"diplomacy" and not panel.visible,"transition restores original before foreign menu")
	hud.nav.menu_router.close_all();await _frames(5)
	_check(str(w.get("selected_city_id"))=="cheorwon","foreign original retained after diplomacy close")
	await _open();hud.legacy_mode="";await _frames(5)
	_check(str(w.get("selected_city_id"))=="cheorwon" and not panel.visible,"external mode reset restores temporary capital")
	await _open();hud.call("_select_city","sabi");await _frames(5)
	_check(panel.city_id=="sabi" and panel.recruit_button.disabled and panel.row_buttons.is_empty(),"explicit other foreign target never recruits")
	await _click(panel.close_button.get_global_rect().get_center());await _frames(5)
	_check(str(w.get("selected_city_id"))=="sabi","explicit different target retained on close")
	await _open();hud.call("_select_city","hanseong");await _frames(5)
	await _click(panel.close_button.get_global_rect().get_center());await _frames(5)
	_check(str(w.get("selected_city_id"))=="hanseong","explicit same auto city selection clears restore token")
	await _open();_check(panel.city_id=="hanseong" and hud._temporary_menu==&"","already owned city stays selected without restore token")
	await _click(panel.close_button.get_global_rect().get_center());await _frames(5)
	_check(str(w.get("selected_city_id"))=="hanseong","own city retained after close")
	await _click(hud.menus[3].get_global_rect().get_center());await _frames(5)
	_check(hud._temporary_menu==&"diplomacy","existing diplomacy temporarily selects foreign city")
	hud.call("_menu","military");await _frames(5)
	_check(panel.city_id=="hanseong" and hud._temporary_menu==&"","diplomacy to military restores original before opening")
	await _click(panel.close_button.get_global_rect().get_center());await _frames(5)
	# Test a real non-capital city from the game with only ownership varied.
	var own_fixture:Dictionary=w.call("_get_mutable_city_runtime_state","sangju")
	var saved_owner:=own_fixture.duplicate(true)
	for field in ["owner","owner_faction_id","faction","nation"]:own_fixture[field]="player"
	(w.get("_city_runtime_states") as Dictionary)["sangju"]=own_fixture
	w.call("_refresh_city_marker_owner_states_from_runtime")
	hud.call("_select_city","sangju");await _frames(5);await _open()
	_check(panel.city_id=="sangju" and hud._temporary_menu==&"","own noncapital remains selected rather than capital")
	await _click(panel.close_button.get_global_rect().get_center());await _frames(5)
	_check(str(w.get("selected_city_id"))=="sangju","own noncapital retained after close")
	(w.get("_city_runtime_states") as Dictionary)["sangju"]=saved_owner
	w.call("_refresh_city_marker_owner_states_from_runtime")
	hud.call("_select_city","hanseong");await _frames(5);await _open()
	# Explicit temporary low loyalty and no eligible-officer fixtures.
	var state:Dictionary=w.call("_get_mutable_city_runtime_state","hanseong");var old_loyalty:=int(state.get("loyalty",0));var old_city_loyalty:=int(state.get("cityLoyalty",old_loyalty))
	state["loyalty"]=39;state["cityLoyalty"]=39;(w.get("_city_runtime_states") as Dictionary)["hanseong"]=state;panel.call("_refresh")
	_check(panel.recruit_button.disabled and not panel.slider.editable and panel.limit_label.text.contains("0"),"actual loyalty rule disables")
	state["loyalty"]=old_loyalty;state["cityLoyalty"]=old_city_loyalty;(w.get("_city_runtime_states") as Dictionary)["hanseong"]=state
	for row in WorldMapOfficerDispatch.candidates(w,"hanseong","conscript"):WorldMapOfficerDispatch.dispatch(w,str(row.hero_id),"conscript")
	panel.call("_refresh")
	_check(panel.row_buttons.is_empty() and panel.recruit_button.disabled and panel.empty_label.visible,"no eligible officer disables")
	await _click(panel.close_button.get_global_rect().get_center());await _frames(5)
	await _click(hud.menus[3].get_global_rect().get_center());await _frames(5)
	_check(hud.nav.menu_router.open_menu==&"diplomacy" and not panel.visible,"other menu opens without duplicate")
	print("[MIL640] checks=",checks," failures=",failures);quit(0 if failures.is_empty() else 1)
