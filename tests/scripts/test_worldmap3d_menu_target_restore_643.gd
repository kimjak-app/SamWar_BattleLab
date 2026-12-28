extends SceneTree
## Regression from 643: temporary foreign target must not change the next menu's city.
## Use actual F5 title, real viewport button / visible map plate clicks.
var w:Node
var hud:Control
var router:Control
var camera:Camera3D
var checks:=0
var fails:Array[String]=[]
func _initialize()->void:call_deferred("_run")
func _check(ok:bool,tag:String)->void:
	checks+=1
	if not ok:fails.append(tag);printerr("[TARGET643] FAIL ",tag)
func _frames(n:=4)->void:
	for i in n:await process_frame
func _click(p:Vector2)->void:
	var m:=InputEventMouseMotion.new();m.position=p;root.push_input(m);await _frames(3)
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0;e.pressed=down;root.push_input(e);await _frames(2)
func _menu(i:int)->void:
	await _click(hud.menus[i].get_global_rect().get_center());await _frames(4)
	# 640 native external relations has a visible map/detail route. Exercise
	# the old map-plate invariants through that real button, not a hidden pane.
	if i==3 and hud.diplomacy_window.visible:
		_check(router.open_menu==&"diplomacy" and not router.get_city_detail_panel().visible,"native diplomacy only")
		await _click(hud.diplomacy_window.legacy.get_global_rect().get_center());await _frames(4)
		_check(not hud.diplomacy_window.visible and router.get_city_detail_panel().visible,"actual map/detail route opens")

	if i==5 and hud.intel_window.visible:
		_check(router.open_menu==&"intel" and not router.get_city_detail_panel().visible,"native intel only")
		await _click(hud.intel_window.legacy.get_global_rect().get_center());await _frames(4)
		_check(not hud.intel_window.visible and router.get_city_detail_panel().visible,"actual intel map/detail route opens")

	if i==4 and hud.trade_window.visible:
		_check(router.open_menu==&"trade" and not router.get_city_detail_panel().visible,"native trade only")
		await _click(hud.trade_window.legacy.get_global_rect().get_center());await _frames(4)
		_check(not hud.trade_window.visible and w.get("_manual_trade_order_panel").visible,"actual trade legacy route opens")

	if i==6 and hud.tech_window.visible:
		_check(not bool(w.call("_is_domestic_tech_tree_overlay_open_mvp")),"native tech only")
		await _click(hud.tech_window.legacy.get_global_rect().get_center());await _frames(4)
		_check(not hud.tech_window.visible and bool(w.call("_is_domestic_tech_tree_overlay_open_mvp")),"actual legacy tech route opens")

func _selected()->String:return str(w.get("selected_city_id"))
func _plate(id:String)->Vector2:return hud.city_labels[id].get_child(1).get_global_rect().get_center()
func _foreign(id:String)->bool:
	var city:Dictionary=w.call("_get_city_hud_entry",id)
	return not str(city.get("owner_faction_id",city.get("owner",""))).is_empty() and not bool(w.call("_is_city_owned_by_player_mvp",id))
func _reset()->void:
	router.close_all();hud.call("_select_city","hanseong");router.close_all();await _frames(4)
func _capture(tag:String)->void:
	var dest:=OS.get_environment("EASTWAR_643_CAPTURE_DIR")
	if dest.is_empty():return
	await _frames(2);await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image();print("[CAPTURE643] ",tag," ",img.get_size()," ",img.save_png(dest+"/"+tag+".png"))
func _run()->void:
	root.size=Vector2i(1920,1080)
	WorldMap3DSettings.path="user://test_643_restore.cfg";WorldMap3DSettings.set_wants_3d(true)
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")));await _frames(5)
	_check(current_scene.get_node("TitleMenu/NewGame").is_visible_in_tree(),"actual title new-game route visible")
	await _click(current_scene.get_node("TitleMenu/NewGame").get_global_rect().get_center());await _frames(4)
	_check(current_scene.get_node("Panel").visible and not current_scene.get_node("TitleMenu").visible,"actual title enters existing faction selection")
	await _click(current_scene.nation_pick.start_button.get_global_rect().get_center());await _frames(20)
	w=current_scene;hud=w.get_node("TopNavCanvas/TopNav/Hud623");router=hud.nav.menu_router;camera=w.get_node("WorldMap3DHost").adapter.get_camera()
	_check(hud.active and _selected()=="hanseong","F5 actual Joseon selection")
	var far_target:Vector2=camera.target;var far_zoom:float=camera.zoom
	for res in [Vector2i(1920,1080),Vector2i(1280,720)]:
		root.size=res;await _frames(4);await _reset();var tag:=str(res)
		await _menu(3)
		var temp:=_selected();_check(router.open_menu==&"diplomacy" and _foreign(temp),tag+" diplomacy auto foreign")
		if res.x==1920:await _capture("643_fix_01_diplomacy_auto")
		await _menu(3);_check(router.open_menu==&"" and _selected()=="hanseong",tag+" same-button close restores original")
		await _menu(4)
		var order:Control=w.get("_manual_trade_order_panel")
		_check(_selected()=="hanseong" and router.open_menu==&"trade" and order!=null and order.is_visible_in_tree(),tag+" restored trade has actual candidate/order")
		if res.x==1920:await _capture("643_fix_02_trade_restored")
		await _menu(4);await _menu(6)
		var tech=w.call("_ensure_domestic_tech_tree_presentation_controller")
		var overlay:Control=tech.get_overlay()
		_check(tech.is_open() and _selected()=="hanseong" and overlay.find_child("CityTechList",true,false)!=null,tag+" city tech populated after close")
		var provider=tech.call("_ensure_domestic_tech_effect_provider")
		var refs:Dictionary=tech.get("_domestic_tech_compact_node_refs_mvp")
		var policy_node:Control=null
		for node in refs.values():
			if str(node.get_meta("domestic_tech_city_id"))=="" and provider.has_effect_mapping("national_policy",str(node.get_meta("domestic_tech_id"))):policy_node=node;break
		_check(policy_node!=null,tag+" real national bonus node exists")
		if policy_node!=null:
			var parent:Node=policy_node.get_parent()
			while parent!=null and not parent is ScrollContainer:parent=parent.get_parent()
			if parent is ScrollContainer:parent.ensure_control_visible(policy_node);await _frames(4)
			await _click(policy_node.get_global_rect().get_center())
			var label:Label=tech.get("_domestic_tech_detail_inspector_label_mvp")
			_check(label.text.contains("조선 국가 보너스") and not label.text.contains("PLAYER"),tag+" actual tech detail nation name")
			if res.x==1920:await _capture("643_fix_03_tech_restored")
		var close:Button=overlay.find_child("DomesticTechTreeCloseButton",true,false)
		await _click(close.get_global_rect().get_center());await _frames(4)
		await _menu(5);_check(_foreign(_selected()) and router.open_menu==&"intel",tag+" Intel auto foreign")
		await _menu(5);_check(_selected()=="hanseong" and router.open_menu==&"",tag+" Intel close restores")
		await _menu(3);await _menu(6)
		_check(_selected()=="hanseong" and tech.is_open() and tech.get_overlay().find_child("CityTechList",true,false)!=null,tag+" direct diplomacy -> tech restores before open")
		close=tech.get_overlay().find_child("DomesticTechTreeCloseButton",true,false);await _click(close.get_global_rect().get_center());await _frames(4)
		await _menu(3);await _menu(5);_check(router.open_menu==&"intel" and _foreign(_selected()),tag+" diplomacy -> intel auto target")
		await _menu(5);_check(_selected()=="hanseong",tag+" switched foreign menu restores original")
		await _menu(3);await _menu(4)
		order=w.get("_manual_trade_order_panel")
		_check(_selected()=="hanseong" and order!=null and order.visible,tag+" direct diplomacy -> trade restores before opening")
		await _menu(4)
		await _menu(3);router.close_all();await _frames(4)
		_check(_selected()=="hanseong",tag+" non-button router close restores")
		await _reset();await _menu(3)
		var auto:=_selected();var manual:=""
		for id in hud.city_labels:
			if str(id)!=auto and hud.city_labels[id].visible and _foreign(str(id)):
				manual=str(id);break
		_check(not manual.is_empty(),tag+" a different visible map plate")
		if not manual.is_empty():
			await _click(_plate(manual));_check(_selected()==manual,tag+" real manual map plate selection")
			await _menu(3);_check(_selected()==manual,tag+" manual target remains on close")
		await _reset()
		# The preceding manual selection may shift the settled camera. Restore the
		# same far overview BEFORE the same-target click, not after the assertion.
		camera.set_view(far_target,far_zoom,0.0,true);await _frames(8)
		await _menu(3)
		auto=_selected()
		_check(hud.city_labels[auto].visible,tag+" auto target plate is available to click")
		if hud.city_labels[auto].visible:
			await _click(_plate(auto));_check(_selected()==auto,tag+" explicitly clicked same auto target")
		await _menu(3);_check(_selected()==auto,tag+" same manual target remains")
		if res.x==1280:
			# 649: exact font-dependent outer window extent from the independent reviewer.
			await _reset();camera.set_view(far_target,far_zoom,0.0,true);await _frames(8);await _menu(3)
			auto=_selected()
			var panel:Control=router.get_city_detail_panel()
			var old_min:=panel.custom_minimum_size;var old_size:=panel.size
			panel.custom_minimum_size.x=402.0;panel.size.x=402.0;await _frames(6)
			var disc:Control=hud.city_labels[auto].get_child(1)
			var window_rect:=panel.get_global_rect();var disc_rect:=disc.get_global_rect()
			_check(absf(window_rect.position.x-866.0)<=1.0,tag+" independent reviewer x866 window fixture")
			_check(window_rect.intersects(disc_rect) and not window_rect.has_point(disc_rect.get_center()),tag+" selected emblem edge overlaps but center outside")
			_check(hud.city_labels[auto].visible,tag+" selected emblem stays visible on x866 edge")
			await _capture("649_x866_edge_visible")
			if hud.city_labels[auto].visible:
				await _click(disc_rect.get_center());_check(_selected()==auto,tag+" x866 actual center click")
			await _menu(3);_check(_selected()==auto,tag+" x866 direct selection remains on close")
			panel.custom_minimum_size=old_min;panel.size=old_size
		await _reset()
		camera.set_view(far_target,far_zoom,0.0,true);await _frames(4)
		# Opening with a deliberately selected foreign city must not create a restore token.
		hud.call("_select_city","sabi");await _frames(4);await _menu(5);await _menu(5)
		_check(_selected()=="sabi",tag+" originally selected foreign city retained")
	# Verify dynamic country text is not merely replacing PLAYER with a Joseon literal.
	root.size=Vector2i(1920,1080)
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")));await _frames(5)
	_check(current_scene.get_node("TitleMenu/NewGame").is_visible_in_tree(),"actual title new-game route visible")
	await _click(current_scene.get_node("TitleMenu/NewGame").get_global_rect().get_center());await _frames(4)
	_check(current_scene.get_node("Panel").visible and not current_scene.get_node("TitleMenu").visible,"actual title enters existing faction selection")
	await _click(current_scene.nation_pick.crests["goguryeo"].get_global_rect().get_center());await _frames(4)
	await _click(current_scene.nation_pick.start_button.get_global_rect().get_center());await _frames(20)
	w=current_scene;hud=w.get_node("TopNavCanvas/TopNav/Hud623");router=hud.nav.menu_router
	_check(str(w.call("_get_current_player_faction_id"))=="goguryeo","actual second faction Goguryeo F5 start")
	await _menu(6)
	var tech=w.call("_ensure_domestic_tech_tree_presentation_controller")
	var provider=tech.call("_ensure_domestic_tech_effect_provider")
	var node:Control=null
	for n in tech.get("_domestic_tech_compact_node_refs_mvp").values():
		if str(n.get_meta("domestic_tech_city_id"))=="" and provider.has_effect_mapping("national_policy",str(n.get_meta("domestic_tech_id"))):node=n;break
	_check(node!=null,"second faction actual policy tech node")
	if node!=null:
		var parent:Node=node.get_parent()
		while parent!=null and not parent is ScrollContainer:parent=parent.get_parent()
		if parent is ScrollContainer:parent.ensure_control_visible(node);await _frames(4)
		await _click(node.get_global_rect().get_center())
		var label:Label=tech.get("_domestic_tech_detail_inspector_label_mvp")
		_check(label.text.contains("고구려 국가 보너스") and not label.text.contains("PLAYER") and not label.text.contains("조선 국가 보너스"),"Goguryeo displayed dynamically")
	print("[TARGET643] checks=",checks," failures=",fails)
	quit(0 if fails.is_empty() else 1)
