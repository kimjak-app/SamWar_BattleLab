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
	if not ok:failures.append(tag);printerr("[SPY640] FAIL ",tag)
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
	await _click(hud.menus[5].get_global_rect().get_center());await _frames(5)
func _capture(tag:String)->void:
	var dest:=OS.get_environment("EASTWAR_SPY640_CAPTURE_DIR")
	if dest.is_empty():return
	await _frames(3);await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image();print("[CAPTURE_SPY640] ",tag," ",img.get_size()," ",img.save_png(dest+"/"+tag+".png"))
func _selected()->String:return str(w.get("selected_city_id"))
func _owner(cid:String)->String:return str(w.call("_get_city_owner_faction_id_for_trade_display",cid))

func _verify(tag:String)->void:
	_check(panel.visible and router.open_menu==&"intel" and router.get_center_windows().is_empty(),tag+" native intel only")
	_check(panel.get_global_rect().size.is_equal_approx(Vector2(root.size)),tag+" actual viewport")
	_check(not hud.diplomacy_window.visible and not w.get_node("WorldMapUI/TurnEndCompass").visible,tag+" other windows hidden")
	var ids:Array=panel._collect_cities()
	_check(panel.city_buttons.size()==ids.size(),tag+" all actual foreign cities")
	for cid in ids:
		_check(panel.city_buttons.has(cid) and not bool(w.call("_is_city_owned_by_player_mvp",cid)),tag+" foreign "+cid)
	_check(panel.selected_action=="gather_info",tag+" gather action")
	_check(panel.officer_buttons.size()==WorldMapSpyMission.candidates(w).size(),tag+" real available officers")
	for label in panel.snapshot_values:_check(label==panel.snapshot_values[4] or label.text=="?",tag+" unknown snapshot remains masked")
	var old:=WorldMapSpyMission.requested_officer_id;WorldMapSpyMission.requested_officer_id=panel.selected_officer_id
	var val:Dictionary=w.call("_validate_spy_action","gather_info",panel.city_id);WorldMapSpyMission.requested_officer_id=old
	_check(bool(val.ok)==not panel.send_button.disabled,tag+" actual validation")
	_check(panel.chance_value.text=="%d%%"%int(val.success_chance),tag+" actual chance")
	_check(panel.risk_value.text=="%d%%"%int(val.detection_chance),tag+" actual detection")
	_check(panel.escape_value.text=="%d%%"%int(val.escape_chance),tag+" actual escape")
func _public_people()->void:
	var city:Dictionary=w.call("_get_city_hud_entry",panel.city_id);var before:=str(city.governor_id)
	var lord:=WorldMapFactionNames.ruler_label(panel.selected_faction)
	_check(not lord.is_empty() and panel.ruler_name.text=="군주 "+lord and panel.ruler_face.visible,"ruler known without spying "+panel.ruler_name.text)
	_check(panel.governor_name.text=="태수 "+hud.known_governor_name(panel.city_id) and panel.governor_face.visible and not hud.known_governor_name(panel.city_id).is_empty(),"governor known without spying "+panel.governor_name.text)
	# An old report must not keep an old governor on screen: this one names the first, the city has another, then none.
	var payload:Dictionary={"governor":before,"troops":200}
	var report:={"turn":1,"fields":["governor","troops"],"payload":payload}
	var state:Dictionary=w.get("_player_state")
	if not state.has("city_intel"):state["city_intel"]={}
	var store:Dictionary=state.city_intel;store[panel.city_id]=report
	for id in (w.get("_hero_runtime_states") as Dictionary):
		if str(id)!=before:city.governor_id=str(id);break
	panel.call("_refresh")
	_check(panel.snapshot_values[0].text=="200","the old report is the one on screen "+panel.snapshot_values[0].text)
	var now:=str(w.call("_get_hero_entry",city.governor_id).get("name",""))
	_check(not now.is_empty() and panel.governor_name.text=="태수 "+now and panel.snapshot_values[4].text==now,"present governor over the old report "+panel.governor_name.text)
	city.governor_id="";panel.call("_refresh")
	_check(panel.governor_name.text=="태수 없음" and panel.snapshot_values[4].text=="없음" and not panel.governor_face.visible,"dismissed governor is gone "+panel.governor_name.text)
	city.governor_id=before
	store.erase(panel.city_id)
	panel.call("_refresh")
func _run()->void:
	root.size=Vector2i(1920,1080)
	WorldMap3DSettings.path="user://spy640.cfg";WorldMap3DSettings.set_wants_3d(true)
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")));await _frames(5)
	_check(current_scene.get_node("TitleMenu/NewGame").is_visible_in_tree(),"actual title new-game route visible")
	await _click(current_scene.get_node("TitleMenu/NewGame").get_global_rect().get_center());await _frames(4)
	_check(current_scene.get_node("Panel").visible and not current_scene.get_node("TitleMenu").visible,"actual title enters existing faction selection")
	await _click(current_scene.get_node("Panel/Margin/VBox/HanseongButton").get_global_rect().get_center());await _frames(20)
	w=current_scene;hud=w.get_node("TopNavCanvas/TopNav/Hud623");router=hud.nav.menu_router;panel=hud.intel_window
	await _open();_verify("1920");await _capture("SPY640_gather_1920");_public_people()
	var first:=_selected()
	for id in panel.SPY_ACTIONS:
		await _click(panel.action_buttons[id].get_global_rect().get_center())
		_check(panel.selected_action==id,"actual action selection "+id)
		var val:Dictionary=w.call("_validate_spy_action",id,panel.city_id)
		_check(bool(panel.validations[id].ok)==bool(val.ok),"actual validator "+id)
	_check(panel.send_button.disabled and panel.officer_buttons.is_empty() and panel.empty_officer.visible,"no chancellor blocks operation and no false officer")
	await _capture("SPY640_chancellor_1920")
	await _click(panel.action_buttons["gather_info"].get_global_rect().get_center())
	root.size=Vector2i(1280,720);await _frames(5);_verify("1280");await _capture("SPY640_gather_1280")
	await _click(panel.close_button.get_global_rect().get_center());await _frames(4)
	_check(_selected()=="hanseong" and not panel.visible,"auto target restored")
	await _open();await _click(panel.city_buttons[panel.city_id].get_global_rect().get_center())
	await _click(panel.close_button.get_global_rect().get_center());await _frames(4)
	_check(_selected()==first and not panel.visible,"explicit city persists")
	hud.call("_select_city","hanseong");await _frames(4);await _open()
	await _click(panel.legacy.get_global_rect().get_center());await _frames(4)
	_check(router.get_city_detail_panel().visible and not panel.visible,"legacy actual card available")
	router.close_all();await _frames(4)
	# Use the existing national assignment control, not a new spy rule.
	hud.call("_menu","nation");await _frames(5)
	var opt:OptionButton=hud.nation_window.assignment
	_check(opt.item_count>1,"existing chancellor candidates")
	opt.select(1);opt.item_selected.emit(1);await _frames(5)
	var chan:=str(WorldMapChancellor.chancellor_id(w));_check(not chan.is_empty(),"real existing chancellor assignment")
	hud.call("_close_nation_window");await _frames(4)
	await _open();await _click(panel.action_buttons["public_support_disrupt"].get_global_rect().get_center())
	_check(panel.officer_buttons.size()==1 and panel.officer_buttons.has(chan),"operation uses only actual assigned chancellor")
	var disruption:Dictionary=w.call("_validate_spy_action","public_support_disrupt",panel.city_id)
	_check(bool(disruption.ok)==not panel.send_button.disabled,"operation actual rule applied")
	await _click(panel.action_buttons["gather_info"].get_global_rect().get_center())
	var selected:=str(panel.selected_officer_id);var target:=str(panel.city_id)
	seed(2);await _click(panel.send_button.get_global_rect().get_center());await _frames(6)
	var result:Dictionary=(w.get("_player_state") as Dictionary).get("last_spy_result",{})
	_check(str(result.get("target_city_id",""))==target,"actual spy result stored")
	var dispatched_name:=str(w.call("_format_hero_name_by_id",selected,""))
	if str(result.get("message","")).contains(dispatched_name+"은(는)"):
		_check(panel.status.text.contains(WorldMapUiText.with_topic(dispatched_name)) and not panel.status.text.contains(dispatched_name+"은(는)"),"693 presentation-only correct topic particle")
		_check(str((w.get("_player_state") as Dictionary).get("last_spy_result",{}).get("message",""))==str(result.get("message","")),"original result record untouched")

	print("[SPY640] result success=",result.get("success")," fields=",result.get("fields",[]))
	if bool(result.get("success",false)):
		var entry:Dictionary=panel.presenter.call("get_city_intel_entry",target)
		_check(not entry.is_empty() and panel._last_snapshot==entry,"actual saved observation rendered")
		var payload:Dictionary=panel.presenter.call("get_city_intel_payload",entry)
		var fields:Array[String]=panel.presenter.call("get_city_intel_fields",entry)
		if panel.presenter.call("has_enemy_intel_payload",fields,payload,"troops"):_check(panel.snapshot_values[0].text==panel._count(int(payload.troops)),"actual observed troop value")
		if panel.presenter.call("has_enemy_intel_payload",fields,payload,"heroes"):_check(panel.snapshot_values[5].text==str((payload.heroes as Array).size())+"명","actual observed hero count")
	else:
		for label in panel.snapshot_values:_check(label==panel.snapshot_values[4] or label.text=="?","failed recon does not reveal secret")
	_check(WorldMapOfficerDispatch.is_busy(w,selected),"actual recon officer occupied")
	_check(not panel.officer_buttons.has(selected),"busy recon officer not offered")
	await _capture("SPY640_result_1280")
	await _key(KEY_ESCAPE);await _frames(4);_check(not panel.visible and _selected()=="hanseong","Esc restores auto target")
	print("[SPY640] checks=",checks," failures=",failures);quit(0 if failures.is_empty() else 1)
