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
	if not ok:failures.append(tag);printerr("[SPY693] FAIL ",tag)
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
	var dest:=OS.get_environment("EASTWAR_SPY693_CAPTURE_DIR")
	if dest.is_empty():return
	await _frames(3);await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image();print("[CAPTURE_SPY693] ",tag," ",img.get_size()," ",img.save_png(dest+"/"+tag+".png"))
func _selected()->String:return str(w.get("selected_city_id"))
func _owner(cid:String)->String:return str(w.call("_get_city_owner_faction_id_for_trade_display",cid))


var cam:Camera3D
var adapter
func _pose()->Vector3:return Vector3(cam.target.x,cam.target.y,cam.zoom)
func _wait_focus()->void:
	for i in range(80):
		if cam.target.distance_to(cam.get("_target_goal"))<0.05 and absf(cam.zoom-cam.zoom_goal)<0.001:break
		await create_timer(.04).timeout
	await _frames(3)
func _project(id:String)->Vector2:
	var marker:Node3D=adapter.root3d.markers[id]
	return cam.unproject_position(marker.global_position)/Vector2(root.size)
func _check_focus(id:String,tag:String)->void:
	var uv:=_project(id)
	print("[SPY693_FOCUS] ",tag," city=",id," uv=",uv," zoom=",cam.zoom)
	_check(panel.city_id==id and panel._camera_focus_id==id,tag+" selected real city")
	_check(Rect2(.28,.23,.22,.40).has_point(uv),tag+" actual city projects in middle gap")
	_check(absf(cam.zoom-1.0)<.003,tag+" near zoom")
func _run()->void:
	root.size=Vector2i(1920,1080)
	WorldMap3DSettings.path="user://spy693.cfg";WorldMap3DSettings.set_wants_3d(true)
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")));await _frames(5)
	_check(current_scene.get_node("TitleMenu/NewGame").is_visible_in_tree(),"actual title new-game route visible")
	await _click(current_scene.get_node("TitleMenu/NewGame").get_global_rect().get_center());await _frames(4)
	_check(current_scene.get_node("Panel").visible and not current_scene.get_node("TitleMenu").visible,"actual title enters existing faction selection")
	await _click(current_scene.get_node("Panel/Margin/VBox/HanseongButton").get_global_rect().get_center());await _frames(20)
	w=current_scene;hud=w.get_node("TopNavCanvas/TopNav/Hud623");router=hud.nav.menu_router;panel=hud.intel_window;adapter=hud.host.adapter;cam=adapter.get_camera()
	for res in [Vector2i(1920,1080),Vector2i(1280,720)]:
		root.size=res;await _frames(5)
		hud.call("_select_city","hanseong");router.close_all();await _frames(4)
		cam.set_view(adapter.focus_for_city("hanseong")+Vector2(70,-45),.37,19.0,true);await _frames(4)
		var original:=_pose();var yaw_before:float=cam.yaw;var pose_before:Transform3D=cam.global_transform;var old_pitch:float=cam.near_pitch_deg;var old_fov:float=cam.near_fov
		var tag:=str(res.x)
		await _open()
		_check(panel.visible and panel._camera_before.target.is_equal_approx(Vector2(original.x,original.y)),tag+" captured opening target")
		_check(not cam.target.is_equal_approx(cam.get("_target_goal")) and cam.zoom_goal==1.0,tag+" smooth, not instant")
		await _wait_focus();var first:=str(panel.city_id);_check_focus(first,tag+" first")
		await _capture("SPY693_"+tag+"_"+first)
		var second:="gaeseong" if first!="gaeseong" else "cheorwon"
		await _click(panel.city_buttons[second].get_global_rect().get_center());await _frames(3)
		_check(not cam.target.is_equal_approx(cam.get("_target_goal")),tag+" second city smooth")
		await _wait_focus();_check_focus(second,tag+" second")
		await _capture("SPY693_"+tag+"_"+second)
		# Actual UI values and action penalty are never fabricated.
		_check(panel.action_desc["gather_info"].text=="병력, 창고, 장수, 태수, 충성도를 알아낸다",tag+" corrected description")
		_check(panel.judge_title.text.ends_with(" 가면") and panel.chance_caption.text=="알아낼 가능성",tag+" corrected judgment")
		_check(is_equal_approx(panel.chance_bar.size.x,323.0*float(panel.validations["gather_info"].get("success_chance",0))/100.0),tag+" actual chance bar")
		_check(panel.wound_label.text=="%d턴 부상"%WorldMapSpyMission.wounded_turns() and panel.penalty_label.text=="관계 -6",tag+" real injury/relation")
		_check(not panel.report_status.visible,tag+" duplicate status hidden")
		_check(panel.chance_bar.size.y<=8.0,tag+" thin success bar")
		var row:Control=panel.city_buttons[second].get_parent()
		var c:Label=row.get_node("City");var o:Label=row.get_node("Owner")
		var width:=c.get_theme_font("font").get_string_size(c.text,HORIZONTAL_ALIGNMENT_LEFT,-1,c.get_theme_font_size("font_size")).x
		_check(is_equal_approx(o.position.x,c.position.x+minf(width,155.0)+8.0),tag+" nation immediately after city without overlap")
		for id in ["public_support_disrupt","loyalty_disrupt","revolt_instigate","wedge"]:
			await _click(panel.action_buttons[id].get_global_rect().get_center())
			_check(panel.penalty_label.text=="관계 -20" if id=="wedge" else panel.penalty_label.text=="관계 -10",tag+" real penalty "+id)
		await _click(panel.action_buttons["gather_info"].get_global_rect().get_center())
		if res.x==1920:await _click(panel.close_button.get_global_rect().get_center())
		else:await _key(KEY_ESCAPE)
		await _frames(5)
		_check(not panel.visible and router.open_menu==&"",tag+" closed")
		_check(_pose().is_equal_approx(original) and is_equal_approx(cam.yaw,yaw_before),tag+" exact opening target zoom yaw restored")
		_check(cam.global_transform.is_equal_approx(pose_before) and is_equal_approx(cam.near_pitch_deg,old_pitch) and is_equal_approx(cam.near_fov,old_fov),tag+" opening physical transform and lens settings restored")
		_check(_selected()==second,tag+" explicit selection survives camera restore")
	# 691 actual diplomacy appearance retained, then screenshot in 1920.
	root.size=Vector2i(1920,1080);await _frames(4);hud.call("_select_city","hanseong");router.close_all();await _frames(4)
	await _click(hud.menus[3].get_global_rect().get_center());await _frames(4)
	var dip:Control=hud.diplomacy_window
	await _click(dip.action_buttons["alliance_proposal"].get_global_rect().get_center())
	_check(dip.judgement_cost.get_theme_font_size("font_size")==dip.judgement_envoy.get_theme_font_size("font_size") and dip.judgement_tech.get_theme_font_size("font_size")==dip.judgement_envoy.get_theme_font_size("font_size"),"691 same modifiers font")
	_check(dip.action_desc["alliance_proposal"].get_theme_color("font_color")==dip.MUTED.darkened(.25),"691 blocked rule explanation gray")
	await _capture("DIP691_revised_1920")
	print("[SPY693] checks=",checks," failures=",failures);quit(0 if failures.is_empty() else 1)
