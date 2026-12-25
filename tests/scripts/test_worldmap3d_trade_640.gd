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
	if not ok:failures.append(tag);printerr("[TRADE695] FAIL ",tag)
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
	await _click(hud.menus[4].get_global_rect().get_center());await _frames(5)
func _capture(tag:String)->void:
	var dest:=OS.get_environment("EASTWAR_TRADE695_CAPTURE_DIR")
	if dest.is_empty():return
	await _frames(3);await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image();print("[CAPTURE_TRADE695] ",tag," ",img.get_size()," ",img.save_png(dest+"/"+tag+".png"))
func _selected()->String:return str(w.get("selected_city_id"))
func _owner(cid:String)->String:return str(w.call("_get_city_owner_faction_id_for_trade_display",cid))



func _run()->void:
	root.size=Vector2i(1920,1080)
	WorldMap3DSettings.path="user://trade695.cfg";WorldMap3DSettings.set_wants_3d(true)
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")));await _frames(5)
	_check(current_scene.get_node("TitleMenu/NewGame").is_visible_in_tree(),"actual title new-game route visible")
	await _click(current_scene.get_node("TitleMenu/NewGame").get_global_rect().get_center());await _frames(4)
	_check(current_scene.get_node("Panel").visible and not current_scene.get_node("TitleMenu").visible,"actual title enters existing faction selection")
	await _click(current_scene.get_node("Panel/Margin/VBox/HanseongButton").get_global_rect().get_center());await _frames(20)
	w=current_scene;hud=w.get_node("TopNavCanvas/TopNav/Hud623");router=hud.nav.menu_router;panel=hud.trade_window
	# Use actual officer assignment bridge, not a fictional portrait.
	var assignment:OptionButton=w.get("chancellor_assignment_option")
	for idx in assignment.item_count:
		if str(assignment.get_item_metadata(idx))=="jeong_do_jeon":
			assignment.select(idx);w.call("_on_chancellor_assignment_selected",idx);break
	_check(WorldMapChancellor.chancellor_id(w)=="jeong_do_jeon","real chancellor assigned")
	for res in [Vector2i(1920,1080),Vector2i(1280,720)]:
		root.size=res;await _frames(5)
		hud.call("_select_city","hanseong");router.close_all();await _frames(4)
		await _open()
		var tag:=str(res.x)
		_check(panel.visible and panel.city_id=="hanseong" and router.open_menu==&"trade",tag+" native")
		_check(router.get_center_windows().is_empty(),tag+" no overlapping legacy")
		_check(panel.rows.size()==8,tag+" eight actual resources")
		_check(panel._targets==panel.controller.get_external_trade_candidate_city_ids("hanseong"),tag+" real neighbors")
		await _click(panel.manual_button.get_global_rect().get_center());await _frames(4)
		_check(not panel._auto(),tag+" actual manual mode")
		var eligible:=""
		for id in panel._targets:
			if panel.controller.get_trade_efficiency_for_cities("hanseong",id)>0:eligible=id;break
		_check(not eligible.is_empty(),tag+" real trade partner")
		if eligible.is_empty():continue
		await _click(panel.target_buttons[eligible].get_global_rect().get_center())
		var stock:Dictionary=panel.controller.get_city_storage("hanseong").duplicate(true)
		var price:int=w.call("_get_trade_market_price","rice")
		_check(panel.rows.rice.price.text==panel._count(price),tag+" actual one-unit market price")
		await _click(panel.rows.rice.plus.get_global_rect().get_center())
		_check(int(panel.values.rice)==1,tag+" actual plus click")
		_check(panel._last_preview==panel.controller.build_external_manual_trade_execution_preview(panel._order()),tag+" real preview")
		var eff:float=panel.controller.get_trade_efficiency_for_cities("hanseong",eligible)
		var cost:int=panel.controller.calculate_trade_import_cost("rice",1,eff)
		_check(int(panel._last_preview.gold)==-cost,tag+" actual cost")
		_check(panel.controller.get_city_storage("hanseong")==stock,tag+" preview no reserve")
		# A second export in the same order uses actual separate reservation.
		if int(stock.barley)>0:
			await _click(panel.rows.barley.minus.get_global_rect().get_center())
			_check(panel.values.barley==-1 and int(panel._last_preview.barley)==-1,tag+" export signed")
		# Verify unfunded imports are rejected by the same existing validator.
		var saved_values:Dictionary=panel.values.duplicate(true)
		panel.values.rice=999;panel.call("_refresh")
		if 999*price>int(stock.gold)*eff:
			_check(panel.send_button.disabled,tag+" insufficient gold blocks")
		panel.values=saved_values;panel.call("_refresh")
		await _capture("TRADE695_"+tag+"_external")
		if not panel.send_button.disabled:
			await _click(panel.send_button.get_global_rect().get_center())
			_check(bool(panel._last_action_result.get("ok",false)),tag+" real submit")
			_check(int(panel.controller.get_city_storage("hanseong").gold)==int(stock.gold)-cost,tag+" actual reserve")
			_check(int(panel.controller.get_city_storage("hanseong").rice)==int(stock.rice),tag+" receipt delayed")
			if int(stock.barley)>0:_check(int(panel.controller.get_city_storage("hanseong").barley)==int(stock.barley)-1,tag+" export reserved")
			_check(panel.send_button.disabled,tag+" duplicate click blocked")
		else:_check(false,tag+" submit enabled")
		await _click(panel.internal_tab.get_global_rect().get_center());await _frames(3)
		_check(panel.rows.size()==9 and panel._targets==panel.controller.get_internal_trade_connected_player_city_ids("hanseong"),tag+" actual internal routes")
		_check(panel._targets.size()>0 or panel.send_button.disabled,tag+" no false internal route")
		await _capture("TRADE695_"+tag+"_internal_empty")
		# Runtime city ownership fixture using existing capture-owner bridge,
		# retains real city stock and actual adjacency; never alters save data.
		var captured:=eligible
		var previous_owner:=_owner(captured)
		w.call("_set_city_runtime_owner",captured,str(w.call("_get_current_player_faction_id")));await _frames(5)
		panel.call("_refresh")
		_check(panel._targets.has(captured),tag+" captured adjacent city available")
		await _click(panel.manual_button.get_global_rect().get_center());await _frames(4)
		await _click(panel.target_buttons[captured].get_global_rect().get_center())
		var a:Dictionary=panel.controller.get_city_storage("hanseong").duplicate(true)
		var b:Dictionary=panel.controller.get_city_storage(captured).duplicate(true)
		await _click(panel.rows.rice.plus.get_global_rect().get_center())
		_check(not panel.send_button.disabled,tag+" valid internal transfer")
		for rid in panel.rows:
			if int(a.get(rid,0))==0:
				var row:Dictionary=panel.rows[rid]
				_check(not row.slider.editable and row.slider.min_value==0 and row.slider.max_value==1 and row.slider.value==0 and row.minus.disabled and row.plus.disabled,tag+" zero stock left disabled "+rid)
		await _capture("TRADE695_"+tag+"_internal_fixture")
		await _click(panel.send_button.get_global_rect().get_center())
		_check(int(panel.controller.get_city_storage("hanseong").rice)==int(a.rice)-1 and int(panel.controller.get_city_storage(captured).rice)==int(b.rice)+1,tag+" actual immediate transfer conserved")
		_check(panel.send_button.disabled,tag+" internal duplicate blocked")
		# Open the real legacy internal panel through its visible button.
		await _click(panel.legacy.get_global_rect().get_center());await _frames(4)
		_check(not panel.visible and w.get("_internal_trade_transfer_panel").visible,tag+" actual internal legacy reachable")
		router.close_all();await _frames(3)
		w.call("_set_city_runtime_owner",captured,previous_owner);await _frames(4)
		await _open()
		if res.x==1920:await _click(panel.close_button.get_global_rect().get_center())
		else:await _key(KEY_ESCAPE)
		_check(not panel.visible and router.open_menu==&"",tag+" close")
	print("TRADE695 checks=",checks," failed=",failures.size()," ",failures)
	quit(0 if failures.is_empty() else 1)
