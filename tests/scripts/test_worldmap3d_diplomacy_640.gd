extends SceneTree
## 640 native diplomacy: actual F5, existing request/validation/ledger, real UI.
const SERVICE=preload("res://scripts/worldmap/actions/diplomacy_action_service.gd")
const REQUESTS=preload("res://scripts/worldmap/actions/strategy_request_service.gd")
var w:Node
var hud:Control
var panel:Control
var router:Control
var controller:RefCounted
var checks:=0
var failures:Array[String]=[]
func _initialize()->void:call_deferred("_run")
func _check(ok:bool,tag:String)->void:
	checks+=1
	if not ok:failures.append(tag);printerr("[DIP640] FAIL ",tag)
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
	await _click(hud.menus[3].get_global_rect().get_center());await _frames(5)
func _capture(tag:String)->void:
	var dest:=OS.get_environment("EASTWAR_DIP640_CAPTURE_DIR")
	if dest.is_empty():return
	await _frames(3);await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image();print("[CAPTURE_DIP640] ",tag," ",img.get_size()," ",img.save_png(dest+"/"+tag+".png"))
func _selected()->String:return str(w.get("selected_city_id"))
func _owner(cid:String)->String:return str(w.call("_get_city_owner_faction_id_for_trade_display",cid))
func _view(tag:String)->void:
	_check(panel.visible and hud.legacy_mode=="diplomacy" and router.open_menu==&"diplomacy",tag+" native diplomacy")
	_check(router.get_center_windows().is_empty() and not hud.nation_window.visible and not hud.military_window.visible and not hud.personnel_window.visible,tag+" no duplicate windows")
	_check(panel.get_global_rect().size.is_equal_approx(Vector2(root.size)),tag+" full viewport")
	for ctl in [panel.close_button,panel.legacy,panel.send_button,panel.faction_rows.get_parent(),panel.officer_rows.get_parent()]:
		_check(Rect2(Vector2.ZERO,Vector2(root.size)).encloses(ctl.get_global_rect()),tag+" visible native controls inside viewport "+str(ctl.name))
	var player:=str(w.call("_get_current_player_faction_id"))
	_check(panel.player_label.text==str(w.call("_format_faction_label",player)) and panel.player_label.text!="PLAYER",tag+" dynamic nation name")
	var ids:Dictionary={}
	for cid in w.get("_city_markers_by_id").keys():
		var owner:=_owner(str(cid))
		if not owner.is_empty() and owner!=player:ids[owner]=true
	_check(panel.faction_buttons.size()==ids.size(),tag+" all actual living foreign factions once")
	for id in ids:
		_check(panel.faction_buttons.has(id) and str(panel.faction_scores[id].text)==str(controller.call("_get_faction_relation_score",player,id)),tag+" actual relation score "+str(id))
	var candidates:=WorldMapEnvoyMission.candidates(w)
	_check(panel.officer_buttons.size()==candidates.size(),tag+" real free envoys only")
	for row in candidates:
		_check(panel.officer_buttons.has(str(row.hero_id)) and panel.officer_values[str(row.hero_id)].text=="정치 %d"%WorldMapOfficerDispatch.stat(row.hero,"politics"),tag+" actual politics "+str(row.hero_id))
	_check(not w.get_node("WorldMapUI/TurnEndCompass").visible,tag+" turn hidden")
	_check(not panel.selected_faction.is_empty() and panel.city_id==_selected() and panel.selected_faction==_owner(_selected()),tag+" real target")
	# Ruler and governor are public and always the present ones (김작 12-26); only numbers need spying.
	var lord:=WorldMapFactionNames.ruler_label(panel.selected_faction);var governor:Dictionary=hud.known_governor(panel.city_id)
	_check(not lord.is_empty() and panel.center_name.text==lord and panel.center_portrait.visible and not panel.center_crest.visible,tag+" present ruler name and portrait without spying")
	_check(not governor.is_empty() and panel.center_city.text.ends_with(" 태수 "+str(governor.name)) and panel.governor_face.visible,tag+" present governor name and portrait without spying")
## An old report names the first governor; the city then gets another one, then none.
func _governor_changes()->void:
	var city:Dictionary=w.call("_get_city_hud_entry",panel.city_id);var before:=str(city.governor_id);var other:=""
	for id in (w.get("_hero_runtime_states") as Dictionary):
		if str(id)!=before:other=str(id);break
	city.governor_id=other;panel.call("_refresh_center")
	var name_now:=str(w.call("_get_hero_entry",other).get("name",""))
	_check(not name_now.is_empty() and panel.center_city.text.ends_with(" 태수 "+name_now) and panel.governor_face.visible,"new governor shown at once "+panel.center_city.text)
	city.governor_id="";panel.call("_refresh_center")
	_check(panel.center_city.text.ends_with(" 태수 없음") and not panel.governor_face.visible,"dismissed governor is gone "+panel.center_city.text)
	city.governor_id=before;panel.call("_refresh_center")
func _actual_validation(id:String)->Dictionary:
	var old:=WorldMapEnvoyMission.requested_officer_id
	WorldMapEnvoyMission.requested_officer_id=panel.selected_officer_id
	var result:Dictionary=w.call("_validate_diplomacy_action",id,panel.city_id)
	WorldMapEnvoyMission.requested_officer_id=old;return result
func _run()->void:
	root.size=Vector2i(1920,1080)
	WorldMap3DSettings.path="user://diplomacy640.cfg";WorldMap3DSettings.set_wants_3d(true)
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")));await _frames(5)
	_check(current_scene.get_node("TitleMenu/NewGame").is_visible_in_tree(),"actual title new-game route visible")
	await _click(current_scene.get_node("TitleMenu/NewGame").get_global_rect().get_center());await _frames(4)
	_check(current_scene.get_node("Panel").visible and not current_scene.get_node("TitleMenu").visible,"actual title enters existing faction selection")
	await _click(current_scene.get_node("Panel/Margin/VBox/HanseongButton").get_global_rect().get_center());await _frames(20)
	w=current_scene;hud=w.get_node("TopNavCanvas/TopNav/Hud623");router=hud.nav.menu_router;panel=hud.diplomacy_window;controller=w.call("_ensure_diplomacy_controller")
	var player:=str(w.call("_get_current_player_faction_id"))
	var camera:Camera3D=hud.host.adapter.get_camera();var original_target:Vector2=camera.target;var original_zoom:float=camera.zoom
	var before:Dictionary=w.call("_get_player_national_resource_stock_mvp");var pending_before:=REQUESTS.get_pending_requests(controller).size()
	await _open();_view("1920")
	_check(hud._temporary_menu==&"diplomacy" and hud._temporary_origin=="hanseong","original city saved for automatic target only")
	var initial:=_selected()
	for id in panel.ACTIONS:
		var def:=SERVICE.get_action_definition(id)
		_check(panel.action_cooldown[id].text=="%d턴"%int(def.cooldown),"actual cooldown "+id)
		for res in def.cost:
			_check(panel.action_cost[id][res].text==panel._count(int(def.cost[res])),"actual cost "+id+":"+res)
		await _click(panel.action_buttons[id].get_global_rect().get_center())
		var actual:=_actual_validation(id)
		_check(panel.selected_action==id and bool(panel.validations[id].ok)==bool(actual.ok),"actual action validation "+id)
		_check(panel.send_button.disabled==not bool(actual.ok),"submit guard matches existing validator "+id)
	_check(w.call("_get_player_national_resource_stock_mvp")==before and REQUESTS.get_pending_requests(controller).size()==pending_before,"preview never pays or queues")
	# Real political envoy selection adjusts the existing alliance score.
	await _click(panel.action_buttons["alliance_proposal"].get_global_rect().get_center())
	var candidates:=WorldMapEnvoyMission.candidates(w)
	var first:=str(panel.selected_officer_id)
	var second:=str(candidates[1].hero_id)
	await _click(panel.officer_buttons[second].get_global_rect().get_center())
	_check(panel.selected_officer_id==second and panel.officer_values[second].text=="정치 %d"%WorldMapEnvoyMission.politics_of(w,second),"actual chosen envoy politics")
	var ctx:Dictionary=panel.contexts["alliance_proposal"]
	var breakdown:Dictionary=panel.judgement_breakdown
	_check(int(breakdown.relation)+int(breakdown.package_bonus)-int(breakdown.duration_penalty)+int(breakdown.technology_modifier)+int(breakdown.envoy_modifier)==int(ctx.acceptance_score),"actual calculation decomposition sums precisely")
	_check(panel.judgement_cost.text=="%+d"%int(breakdown.package_bonus) and panel.judgement_envoy.text=="%+d"%int(breakdown.envoy_modifier),"display package and actual rounded/clamped envoy modifiers")
	_check(panel.judgement_explanation.text.begins_with("받아들인다" if int(ctx.acceptance_score)>=70 else "거절 가능"),"acceptance decision independent from payment guard")
	_check(panel.judgement_result.get_theme_color("font_color")== (panel.GREEN if int(ctx.acceptance_score)>=70 else panel.WARN),"acceptance colour independent from resource sufficiency")
	_check(panel.notice.text.contains("턴이 끝나면 답을 듣는다") and panel.notice.text.contains("금과 비단은 돌아오지 않는다"),"persistent rules notice in blocked and available state")
	_check(panel.trade_threshold==45 and panel.trade_threshold_hint.text.contains(str(panel.trade_threshold)) and is_equal_approx(panel.trade_threshold_marker.position.x,61+500.0*panel.trade_threshold/100-1),"actual 45 trade marker")
	_check(panel.action_desc["envoy"].text.contains("관계가") and panel.action_desc["trade_agreement"].text.contains("교역이 유리해지고"),"actual rule wording")

	_check(panel.judgement_cost.get_theme_font_size("font_size")==panel.judgement_envoy.get_theme_font_size("font_size") and panel.judgement_tech.get_theme_font_size("font_size")==panel.judgement_envoy.get_theme_font_size("font_size"),"691 modifier font sizes equal")
	var selected_btn:Button=panel.action_buttons["alliance_proposal"]
	_check(selected_btn.get_node("SelectionGlow").visible and selected_btn.get_node("SelectionEdge").visible and selected_btn.get_theme_stylebox("pressed").get_border_width(SIDE_LEFT)==1,"selection glow + left line")
	var sc:ScrollContainer=panel.officer_rows.get_parent()
	_check(is_equal_approx(sc.size.y,288.0) and is_equal_approx(sc.get_v_scroll_bar().step,72.0),"whole officer rows and discrete scrollbar steps")
	_check(panel.judgement_result.text==str(ctx.get("acceptance_score")) and panel.judgement_explanation.text.contains(str(SERVICE.ALLIANCE_ACCEPTANCE_THRESHOLD)),"authoritative alliance acceptance score and threshold")
	_check(not first.is_empty() and first!=second,"actual second officer selected")
	await _capture("DIP640_alliance_1920")
	_governor_changes()
	root.size=Vector2i(1280,720);await _frames(6);_view("1280")
	_check(panel.selected_action=="alliance_proposal" and panel.selected_officer_id==second,"resize preserves action and envoy")
	# Exercise actual scrolling: full four-row viewport, no half-row after one wheel step.
	var row_scroll:ScrollContainer=panel.officer_rows.get_parent()
	var wheel:=InputEventMouseButton.new();wheel.button_index=MOUSE_BUTTON_WHEEL_DOWN;wheel.pressed=true;wheel.position=row_scroll.get_global_rect().get_center();root.push_input(wheel)
	await _frames(4)
	wheel.pressed=false;root.push_input(wheel);await _frames(3)
	_check(row_scroll.scroll_vertical>0 and row_scroll.scroll_vertical%72==0,"actual wheel scroll keeps whole row")
	row_scroll.scroll_vertical=0;await _frames(2)
	await _capture("DIP640_alliance_1280")
	await _click(panel.close_button.get_global_rect().get_center());await _frames(5)
	_check(_selected()=="hanseong" and not panel.visible and router.open_menu==&"","× restores automatically chosen target city=%s visible=%s router=%s"%[_selected(),panel.visible,router.open_menu])
	_check(camera.target.is_equal_approx(original_target) and is_equal_approx(camera.zoom,original_zoom),"view unchanged")
	await _open();await _key(KEY_ESCAPE);await _frames(5)
	_check(_selected()=="hanseong" and not panel.visible,"Escape restores original")
	await _open();router.close_all();await _frames(5)
	_check(_selected()=="hanseong" and not panel.visible,"router external close restores original")
	await _open();hud.call("_menu","trade");await _frames(5)
	_check(_selected()=="hanseong" and not panel.visible and router.open_menu==&"trade" and hud.trade_window.visible,"direct transition restores native trade source")
	await _click(hud.trade_window.legacy.get_global_rect().get_center());await _frames(4)
	_check(w.get("_manual_trade_order_panel").visible,"restored source legacy trade reachable")
	router.close_all();await _frames(3)
	await _open();await _click(panel.faction_buttons[panel.selected_faction].get_global_rect().get_center())
	_check(hud._temporary_menu==&"","explicit click on same faction adopts city")
	await _click(panel.close_button.get_global_rect().get_center());await _frames(5)
	_check(_selected()==initial,"same explicit foreign target persists")
	hud.call("_select_city","hanseong");await _frames(3);await _open()
	# Choose another actual country from the visible first few rows.
	var destination:=""
	for id in panel.faction_buttons:
		if str(id)!=panel.selected_faction:destination=str(id);break
	_check(not destination.is_empty(),"other actual country exists")
	await _click(panel.faction_buttons[destination].get_global_rect().get_center())
	var chosen_city:=_selected()
	_check(panel.selected_faction==destination and _owner(chosen_city)==destination and hud._temporary_menu==&"","actual left country click changes target")
	await _click(panel.close_button.get_global_rect().get_center());await _frames(4)
	_check(_selected()==chosen_city,"explicit different country remains")
	await _open();await _click(panel.legacy.get_global_rect().get_center());await _frames(4)
	_check(not panel.visible and router.get_city_detail_panel().visible and router.open_menu==&"diplomacy","legacy route actual side/map detail")
	router.close_all();await _frames(4)
	hud.call("_select_city","hanseong");await _frames(4);await _open()
	# Send an actual envoy using the game ledger. Payment is reserved now, relation is unchanged until turn end.
	await _click(panel.action_buttons["envoy"].get_global_rect().get_center())
	var target_id:=str(panel.selected_faction);var relation_before:=int(controller.call("_get_faction_relation_score",player,target_id))
	var chosen:=str(panel.selected_officer_id);var cost:=int(SERVICE.get_action_definition("envoy").cost.gold)
	var actual_gold:=int((w.call("_get_player_national_resource_stock_mvp") as Dictionary).gold)
	_check(not panel.send_button.disabled,"real envoy action available")
	await _click(panel.send_button.get_global_rect().get_center());await _frames(7)
	var pending:=REQUESTS.get_pending_requests(controller).filter(func(row):return str(row.source_faction_id)==player and str(row.target_faction_id)==target_id)
	_check(pending.size()==1 and str(pending[0].get("envoy_id",""))==chosen and str(pending[0].action_id)=="envoy","actual pending ledger records selected envoy/action")
	_check(int((w.call("_get_player_national_resource_stock_mvp") as Dictionary).gold)==actual_gold-cost and WorldMapOfficerDispatch.is_busy(w,chosen),"actual reserved gold and busy envoy")
	_check(int(controller.call("_get_faction_relation_score",player,target_id))==relation_before,"not applied until turn-end")
	_check(panel.send_button.disabled and not panel.officer_buttons.has(chosen) and panel.status.text.contains("요청"),"pending prevents duplicate and busy removed")
	await _capture("DIP640_sent_1280")
	var after_gold:=int((w.call("_get_player_national_resource_stock_mvp") as Dictionary).gold)
	await _click(panel.send_button.get_global_rect().get_center())
	_check(int((w.call("_get_player_national_resource_stock_mvp") as Dictionary).gold)==after_gold,"disabled duplicate cannot spend")
	# Existing resolution path, same live ledger, no forced success values.
	var turn:=WorldMapOfficerDispatch.current_turn(w)
	controller.call("resolve_strategy_requests",turn,"dip640_test")
	_check(REQUESTS.get_pending_requests(controller).filter(func(row):return str(row.target_faction_id)==target_id and str(row.source_faction_id)==player).is_empty(),"existing turn resolution consumes pending")
	_check(int(controller.call("_get_faction_relation_score",player,target_id))>relation_before,"existing envoy resolution applies positive actual relation")
	_check(int((w.call("_get_player_national_resource_stock_mvp") as Dictionary).gold)==after_gold,"no duplicate payment on resolution")
	panel.call("_refresh")
	_check(panel.send_button.disabled,"existing cooldown prevents action immediately after resolution")
	await _click(panel.close_button.get_global_rect().get_center());await _frames(5)
	_check(_selected()=="hanseong","submission does not adopt automatic city")
	print("[DIP640] checks=",checks," failures=",failures);quit(0 if failures.is_empty() else 1)
