extends SceneTree
## Actual F5 personnel controls, live rules, no save changes/new rules.
var w:Node
var hud:Control
var panel:Control
var checks:=0
var failures:Array[String]=[]
func _initialize()->void:call_deferred("_run")
func _check(ok:bool,tag:String)->void:
	checks+=1
	if not ok:failures.append(tag);printerr("[PERSONNEL640] FAIL ",tag)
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
	await _click(hud.menus[2].get_global_rect().get_center());await _frames(5)
func _capture(tag:String)->void:
	var dest:=OS.get_environment("EASTWAR_660_CAPTURE_DIR")
	if dest.is_empty():return
	await _frames(3);await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image();print("[CAPTURE660] ",tag," ",img.get_size()," ",img.save_png(dest+"/"+tag+".png"))
func _count(n:int)->String:
	return preload("res://scripts/worldmap/ui/worldmap_nation_window_640.gd").format_count(n)
func _option_index(b:OptionButton,id:String)->int:
	for i in b.item_count:
		if str(b.get_item_metadata(i))==id:return i
	return -1
func _choose_option(b:OptionButton,i:int)->void:
	_check(i>=0 and i<b.item_count and not b.is_item_disabled(i) and not b.disabled,"actual enabled option "+str(b.name))
	if i<0 or i>=b.item_count:return
	b.select(i);b.item_selected.emit(i);await _frames(4)
func _check_view(tag:String)->void:
	_check(panel.visible and hud.legacy_mode=="personnel",tag+" native personnel visible")
	_check(not hud.nation_window.visible and not hud.military_window.visible and not hud.right.visible and hud.nav.menu_router.open_menu==&"",tag+" no duplicate legacy or other menus")
	_check(panel.get_global_rect().size.is_equal_approx(Vector2(root.size)),tag+" full viewport")
	for ctl in [panel.close_button,panel.legacy,panel.tabs[0],panel.tabs[1],panel.tabs[2]]:
		_check(Rect2(Vector2.ZERO,Vector2(root.size)).encloses(ctl.get_global_rect()),tag+" visible controls inside viewport "+str(ctl.name))
	_check(not w.get_node("WorldMapUI/TurnEndCompass").visible,tag+" turn end hidden")
func _check_recruit(tag:String)->void:
	_check_view(tag)
	var r:=WorldMapRonin.city_rows(w,"hanseong")
	var officers:=WorldMapOfficerDispatch.candidates(w,"hanseong","recruit")
	_check(panel.city_id=="hanseong" and panel.left_count.text=="%d명"%r.size() and panel.left_buttons.size()==r.size(),tag+" actual city ronin count")
	for row in r:
		var id:=str(row.hero_id)
		_check(panel.left_buttons.has(id),tag+" live ronin "+id)
		var parent:Control=panel.left_buttons[id].get_parent()
		var label:Label=parent.get_node("Skill")
		var icon:TextureRect=parent.get_node("UnitTypeIcon")
		var unit:=HeroDesignDataRegistry.get_unit_type_display_name(str(row.hero.get("unit_type","")))
		var skill:=str(HeroDesignDataRegistry.get_unique_skill_for_hero(id).get("display_name",""))
		_check(label.text==unit+(" · "+skill if not skill.is_empty() else ""),tag+" live row approved skill "+id)
		_check(icon.visible and icon.texture!=null and parent.get_global_rect().encloses(icon.get_global_rect()) and icon.get_global_rect().end.x<=label.get_global_rect().position.x,tag+" live icon fits before text "+id)
	var stationed:Array=w.call("_get_city_stationed_hero_ids_for_battle_context","hanseong")
	_check(panel.right_buttons.size()==stationed.size(),tag+" actual stationed count, unavailable included but disabled")
	for row in officers:
		var id:=str(row.hero_id)
		_check(panel.right_buttons.has(id) and not panel.right_buttons[id].disabled,tag+" eligible officer "+id)
		_check(panel.right_values[id].text=="%d%%"%roundi(WorldMapRecruit.chance_for(row.hero)*100.0),tag+" actual rule chance "+id)
		_check(panel.right_buttons[id].get_theme_stylebox("normal").content_margin_left==14.0,tag+" row padding "+id)
	_check(panel.gold_value.text==_count(WorldMapRecruit.gold_cost()),tag+" live cost not mockup cost")
	_check(panel.status.text.contains(WorldMapUiText.turn_words(WorldMapRecruit.fail_cooldown_turns())),tag+" actual retry cooldown")
	_check(panel.recruit_button.visible and not panel.recruit_button.disabled,tag+" recruit enabled")
	_check(Rect2(Vector2.ZERO,Vector2(root.size)).encloses(panel.recruit_button.get_global_rect()),tag+" confirm within viewport")
func _run()->void:
	root.size=Vector2i(1920,1080)
	WorldMap3DSettings.path="user://personnel640.cfg";WorldMap3DSettings.set_wants_3d(true)
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")));await _frames(5)
	_check(current_scene.get_node("TitleMenu/NewGame").is_visible_in_tree(),"actual title new-game route visible")
	await _click(current_scene.get_node("TitleMenu/NewGame").get_global_rect().get_center());await _frames(4)
	_check(current_scene.get_node("Panel").visible and not current_scene.get_node("TitleMenu").visible,"actual title enters existing faction selection")
	await _click(current_scene.get_node("Panel/Margin/VBox/HanseongButton").get_global_rect().get_center());await _frames(20)
	w=current_scene;hud=w.get_node("TopNavCanvas/TopNav/Hud623");panel=hud.personnel_window
	var camera:Camera3D=hud.host.adapter.get_camera();var initial_target:Vector2=camera.target;var initial_zoom:float=camera.zoom
	var gold:=WorldMapRecruit.player_gold(w);var pending_before:=WorldMapRecruit.pending(w).size()
	await _open();_check_recruit("1920 recruit")
	_check(panel.left_buttons.has("ryu_seong_ryong"),"actual Ryu Seong Ryeong candidate")
	await _click(panel.left_buttons["ryu_seong_ryong"].get_global_rect().get_center())
	_check(panel.selected_hero_id=="ryu_seong_ryong" and panel.hero_name.text=="류성룡","actual left hero selection")
	var h:Dictionary=HeroDefinitionRegistry.get_hero("ryu_seong_ryong")
	for i in range(4):
		_check(panel.stat_values[i].text==str(WorldMapOfficerDispatch.stat(h,panel.FIELDS[i])),"actual four target stats "+str(i))
	_check(panel.center_portrait.texture.resource_path==WorldMapHeroPortraitHelper.get_hero_large_portrait_path(h),"actual shared large portrait path")
	_check(panel.center_portrait.position.y==WorldMapHeroPortraitHelper.large_portrait_top_y(panel.center_portrait.texture,95.0),"657 shared portrait top rule")
	_check(panel.hero_special.text=="궁병 · 징비록" and panel.hero_unit_icon.visible and panel.hero_unit_icon.texture==panel.call("_unit_icon",h),"Ryu actual central approved skill and matching icon")
	_check(panel.hero_unit_icon.get_global_rect().end.x<panel.hero_special.get_global_rect().position.x,"central icon precedes label")
	_check(panel.hero_special.get_theme_constant("outline_size")>=2 and panel.stat_values[0].get_theme_constant("shadow_offset_y")>0,"contrast protection on actual text")
	_check(panel.recruit_button.get_node("Sky").material is ShaderMaterial and panel._confirm_caption.get_theme_constant("shadow_offset_y")>0,"button uses lower gradient and readable shadow")
	_check(WorldMapRecruit.player_gold(w)==gold and WorldMapRecruit.pending(w).size()==pending_before,"preview does not pay or send")
	await _capture("660_personnel_recruit_1920")
	root.size=Vector2i(1280,720);await _frames(6);_check_recruit("1280 recruit")
	_check(panel.selected_hero_id=="ryu_seong_ryong","resize retains target")
	await _capture("660_personnel_recruit_1280")
	await _click(panel.tabs[1].get_global_rect().get_center());await _frames(3);_check_view("governor")
	_check(panel.tab==1 and panel._admin.visible and not panel.recruit_button.visible and not panel._chancellor.visible,"governor tab controls only")
	_check(panel.left_buttons.size()==(w.call("_get_city_stationed_hero_ids_for_battle_context","hanseong") as Array).size(),"actual garrison list")
	var skill_names:Dictionary={"yi_sun_sin":"학익진","jeong_do_jeon":"개혁령","gwak_jae_u":"홍의장군","kwon_yul":"행주대첩"}
	for id in skill_names:
		var row:Control=panel.left_buttons[id].get_parent()
		_check(str(row.get_node("Skill").text).ends_with(" · "+str(skill_names[id])) and row.get_node("UnitTypeIcon").visible,"live stationed corrected row "+id)
	await _click(panel.left_buttons["kwon_yul"].get_global_rect().get_center())
	_check(panel.hero_special.text=="보병 · 행주대첩" and panel.hero_unit_icon.visible,"actual Kwon center corrected name")
	await _click(panel.left_buttons["yi_sun_sin"].get_global_rect().get_center())
	_check(panel.hero_special.text=="궁병 · 학익진","actual Yi center missing skill restored")
	_check(panel.governor_option.item_count==panel.left_buttons.size()+1,"existing stationed governor candidates and unassigned")
	var gov_index:=_option_index(panel.governor_option,"yi_sun_sin")
	await _choose_option(panel.governor_option,gov_index)
	_check(str((w.call("_get_city_hud_entry","hanseong") as Dictionary).get("governor_id"))=="yi_sun_sin","actual governor assignment")
	_check(panel.transfer_option.disabled and panel.move_button.disabled,"initial single city: no invented destinations")
	if panel.governor_policy.item_count>1:
		var prior_policy:=str(panel._option_value(panel.governor_policy))
		var policy_index:=1 if panel.governor_policy.selected==0 else 0
		var chosen_policy:=str(panel.governor_policy.get_item_metadata(policy_index))
		await _choose_option(panel.governor_policy,policy_index)
		_check(str((w.get("_city_policy_state") as Dictionary).get("hanseong",""))==chosen_policy,"actual governor policy changed")
		await _choose_option(panel.governor_policy,_option_index(panel.governor_policy,prior_policy))

	await _capture("660_personnel_governor_1280")
	root.size=Vector2i(1920,1080);await _frames(6);await _capture("660_personnel_governor_1920")
	await _choose_option(panel.governor_option,0)
	_check(str((w.call("_get_city_hud_entry","hanseong") as Dictionary).get("governor_id"))=="","actual governor dismissal")
	await _click(panel.tabs[2].get_global_rect().get_center());await _frames(3);_check_view("chancellor")
	_check(panel.tab==2 and panel._chancellor.visible and not panel._admin.visible and not panel.recruit_button.visible,"chancellor controls only")
	var old_option:OptionButton=w.get("chancellor_assignment_option")
	_check(panel.chancellor_assignment.item_count==old_option.item_count,"existing chancellor candidates")
	var ch_index:=_option_index(panel.chancellor_assignment,"jeong_do_jeon")
	await _choose_option(panel.chancellor_assignment,ch_index)
	_check(WorldMapChancellor.chancellor_id(w)=="jeong_do_jeon" and panel.chancellor_summary.text.contains("정도전"),"actual chancellor assigned")
	_check(panel.hero_special.text=="궁병 · 개혁령" and panel.hero_unit_icon.visible,"actual chancellor selected skill and icon")
	var policy_before:=str((w.get("_player_state") as Dictionary).get("chancellor_policy_id"))
	if panel.chancellor_policy.item_count>1:
		var other:=1 if panel.chancellor_policy.selected==0 else 0
		var policy_id:=str(panel.chancellor_policy.get_item_metadata(other))
		await _choose_option(panel.chancellor_policy,other)
		_check(str((w.get("_player_state") as Dictionary).get("chancellor_policy_id"))==policy_id and policy_id!=policy_before,"actual chancellor policy changed")
		await _choose_option(panel.chancellor_policy,_option_index(panel.chancellor_policy,policy_before))
	await _capture("660_personnel_chancellor_1920")
	root.size=Vector2i(1280,720);await _frames(6);await _capture("660_personnel_chancellor_1280")
	await _click(panel.tabs[0].get_global_rect().get_center());await _frames(4)
	_check(panel.right_buttons.has("jeong_do_jeon") and panel.right_buttons["jeong_do_jeon"].disabled and panel.right_values["jeong_do_jeon"].text.is_empty(),"actual chancellor cannot be dispatched")
	await _click(panel.left_buttons["ryu_seong_ryong"].get_global_rect().get_center())
	var sent_id:=str(panel.selected_officer_id);var actual_cost:=WorldMapRecruit.gold_cost()
	var expected_chance:=WorldMapRecruit.chance_for(w.call("_get_hero_entry",sent_id))
	await _click(panel.recruit_button.get_global_rect().get_center());await _frames(5)
	var sent:=WorldMapRecruit.pending_for(w,"ryu_seong_ryong")
	_check(str(sent.get("officer_id",""))==sent_id and is_equal_approx(float(sent.get("chance",0)),expected_chance),"actual click dispatch request and chance")
	_check(WorldMapRecruit.player_gold(w)==gold-actual_cost and WorldMapOfficerDispatch.is_busy(w,sent_id),"actual gold paid and officer busy")
	_check(panel.recruit_button.disabled and panel.right_buttons[sent_id].disabled and panel.status.text.contains("턴이 끝나면"),"pending duplicate and busy blocked and result shown")
	await _capture("660_personnel_sent_1280")
	var after_gold:=WorldMapRecruit.player_gold(w)
	await _click(panel.recruit_button.get_global_rect().get_center())
	_check(WorldMapRecruit.player_gold(w)==after_gold,"disabled repeated click no additional spend")
	# Isolated actual gold-shortage and cooldown fixture. No changes to rule or persistence.
	var mutable:Dictionary=w.call("_get_mutable_city_runtime_state","hanseong")
	var saved:Dictionary=mutable.duplicate(true);mutable["resource_stock"]["gold"]=0;(w.get("_city_runtime_states") as Dictionary)["hanseong"]=mutable
	await _click(panel.left_buttons["sejong"].get_global_rect().get_center())
	_check(panel.recruit_button.disabled and panel.status.text.contains("금이 모자랍니다"),"actual shortage blocks send")
	(w.get("_city_runtime_states") as Dictionary)["hanseong"]=saved;panel.call("_refresh")
	_check(not panel.recruit_button.disabled,"restored resources allow send")
	var player:Dictionary=w.get("_player_state");var old_cd:Dictionary=player.get(WorldMapRecruit.COOLDOWN_KEY,{}).duplicate(true)
	player[WorldMapRecruit.COOLDOWN_KEY]={"sejong":WorldMapOfficerDispatch.current_turn(w)+3};panel.call("_refresh")
	_check(panel.recruit_button.disabled and panel.status.text.contains("거절당해"),"actual cooldown blocks send")
	player[WorldMapRecruit.COOLDOWN_KEY]=old_cd;panel.call("_refresh")
	await _key(KEY_ESCAPE);await _frames(5)
	_check(not panel.visible and hud.legacy_mode=="" and hud.menus[2].visible,"Esc closes and returns HUD")
	_check(camera.target.is_equal_approx(initial_target) and is_equal_approx(camera.zoom,initial_zoom),"camera preserved")
	await _open();await _click(panel.legacy.get_global_rect().get_center());await _frames(5)
	_check(hud.legacy_mode=="city" and hud.right.visible and not panel.visible,"city details legacy access preserved")
	var ctl:=w.get_node("WorldMapCityInteriorController");var view_button:Button=ctl.call("get_view_button")
	_check(view_button.is_visible_in_tree() and not view_button.disabled,"actual old interior action accessible")
	await _click(view_button.get_global_rect().get_center());_check(bool(ctl.call("is_open")),"actual interior still opens");ctl.call("close")
	await _open();await _frames(5)
	hud.call("_select_city","cheorwon");await _frames(5);await _open()
	_check(panel.city_id=="hanseong" and hud._temporary_menu==&"personnel","foreign selection uses own capital only temporarily")
	await _click(panel.close_button.get_global_rect().get_center());await _frames(5)
	_check(str(w.get("selected_city_id"))=="cheorwon" and not panel.visible,"× restores foreign city")
	await _open();hud.call("_select_city","hanseong");await _frames(5)
	_check(hud._temporary_menu==&"","explicit same auto-target selection adopts it")
	await _key(KEY_ESCAPE);await _frames(5)
	_check(str(w.get("selected_city_id"))=="hanseong","explicit selection retained after Esc")
	hud.call("_select_city","cheorwon");await _frames(5);await _open()
	hud.call("_select_city","pyeongyang");await _frames(5);panel.call("_refresh")
	_check(panel.city_id=="pyeongyang" and panel.recruit_button.disabled and hud._temporary_menu==&"","explicit different foreign city does not permit recruitment")
	await _click(panel.close_button.get_global_rect().get_center());await _frames(5)
	_check(str(w.get("selected_city_id"))=="pyeongyang","explicit different selection retained after ×")
	hud.call("_select_city","cheorwon");await _frames(5)

	await _open();hud.call("_menu","diplomacy");await _frames(5)
	_check(not panel.visible and str(w.get("selected_city_id"))=="cheorwon","other menu restores foreign selection before opening")
	hud.nav.menu_router.close_all()
	# Real own adjacent city fixture for movement, no fabricated hero/values.
	hud.call("_select_city","hanseong");await _frames(5)
	var neighbors:Array=w.call("_get_city_neighbors_mvp","hanseong")
	var destination:=str(neighbors[0]);var own:Dictionary=w.call("_get_mutable_city_runtime_state",destination)
	var prior:=own.duplicate(true)
	for field in ["owner","owner_faction_id","faction","nation"]:own[field]="player"
	(w.get("_city_runtime_states") as Dictionary)[destination]=own;w.call("_refresh_city_marker_owner_states_from_runtime")
	await _open();await _click(panel.tabs[1].get_global_rect().get_center());await _frames(3)
	var hero_to_move:="kwon_yul"
	await _click(panel.left_buttons[hero_to_move].get_global_rect().get_center())
	await _choose_option(panel.transfer_option,_option_index(panel.transfer_option,destination))
	_check(not panel.move_button.disabled,"actual adjacent owned city allows movement")
	await _click(panel.move_button.get_global_rect().get_center());await _frames(4)
	_check((w.call("_get_city_stationed_hero_ids_for_battle_context",destination) as Array).has(hero_to_move) and not (w.call("_get_city_stationed_hero_ids_for_battle_context","hanseong") as Array).has(hero_to_move),"existing real transfer updates both garrisons")
	(w.get("_city_runtime_states") as Dictionary)[destination]=prior;w.call("_refresh_city_marker_owner_states_from_runtime")
	print("[PERSONNEL640] checks=",checks," failures=",failures);quit(0 if failures.is_empty() else 1)
