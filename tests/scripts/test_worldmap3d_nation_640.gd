extends SceneTree
## Native national menu test: actual F5 scene, choosing Joseon, viewport pointer and Esc.
const RESOLUTIONS:=[Vector2i(1920,1080),Vector2i(1920,1009),Vector2i(1280,720),Vector2i(2560,1440)]
var checks:=0
var failures:Array[String]=[]
var w:Node
var hud:Control
var nation:Control
var camera:Camera3D
func _initialize()->void:call_deferred("_run")
func _check(ok:bool,tag:String)->void:
	checks+=1
	if not ok:failures.append(tag);printerr("[NATION640] FAIL ",tag)
func _frames(n:=4)->void:
	for i in n:await process_frame
func _click(p:Vector2)->void:
	var motion:=InputEventMouseMotion.new();motion.position=p;root.push_input(motion)
	await _frames(3)
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0;e.pressed=down;e.position=p;root.push_input(e)
		await _frames(2)
func _key(code:Key)->void:
	for down in [true,false]:
		var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=down;root.push_input(e);await _frames(2)
func _bounds(c:Control,tag:String)->void:
	_check(c.visible and Rect2(Vector2.ZERO,Vector2(root.size)).grow(2).encloses(c.get_global_rect()),tag+" bounds/visible "+str(c.get_global_rect()))
func _run()->void:
	root.size=RESOLUTIONS[0]
	WorldMap3DSettings.path="user://test_nation640.cfg";WorldMap3DSettings.set_wants_3d(true)
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	await _frames(5)
	_check(current_scene.get_node("TitleMenu/NewGame").is_visible_in_tree(),"actual title new-game route visible")
	await _click(current_scene.get_node("TitleMenu/NewGame").get_global_rect().get_center());await _frames(4)
	_check(current_scene.get_node("Panel").visible and not current_scene.get_node("TitleMenu").visible,"actual title enters existing faction selection")
	var start:Button=current_scene.get_node("Panel/Margin/VBox/HanseongButton")
	await _click(start.get_global_rect().get_center());await _frames(20)
	w=current_scene;hud=w.get_node("TopNavCanvas/TopNav/Hud623");nation=hud.nation_window
	camera=w.get_node("WorldMap3DHost").adapter.get_camera()
	_check(hud.active and str(w.call("_get_current_player_faction_id"))=="player","F5 Joseon actual user entry")
	for res in RESOLUTIONS:
		root.size=res;await _frames(5)
		# Select foreign to prove row click routes a new existing city; camera stays exactly as before.
		hud.call("_select_city","sabi");await _frames(4)
		var before:=Vector3(camera.target.x,camera.target.y,camera.zoom);var angle:float=camera.yaw
		await _click(hud.menus[0].get_global_rect().get_center());await _frames(5)
		var tag:=str(res)
		_check(nation.visible and not hud.left.visible and hud._modal_open,tag+" native panel")
		_check(nation.get_node_or_null("Back")==null,tag+" obsolete back removed")
		for p in ["Close","Cities","ChancellorAssignment","ChancellorPolicy","TaxSlider","LegacyAccess","NationSummary","PolicyDescription"]:_bounds(nation.get_node(p),tag+" "+p)
		for i in 3:_check(nation.get_node("Delegation%d"%i).disabled and not nation.get_node("Delegation%d"%i).visible,tag+" unapproved mode disabled")
		var ids:Array=w.call("_get_player_city_ids_for_national_stock_mvp")
		_check(nation.rows.get_child_count()==ids.size(),tag+" owned city count")
		for cid in ids:
			var row:Button=nation._row_buttons[str(cid)];var city:Dictionary=w.call("_get_city_hud_entry",cid)
			_check(row.get_parent().get_node("Troops").text==nation.format_count(int(city.get("troops",0))),tag+" authoritative troops "+str(cid))
			_check(row.get_parent().get_node("Food").text==nation.format_count(int(w.call("_get_t03_city_food_total",cid))),tag+" authoritative food "+str(cid))
		var row:Button=nation._row_buttons.hanseong
		await _click(row.get_global_rect().get_center());await _frames(4)
		_check(str(w.get("selected_city_id"))=="hanseong" and nation.visible,tag+" real city selection keeps menu")
		_check(Vector3(camera.target.x,camera.target.y,camera.zoom).is_equal_approx(before) and is_equal_approx(camera.yaw,angle),tag+" camera preserved during selection")
		if res==RESOLUTIONS[0]:
			var assignment:OptionButton=nation.assignment
			_check(assignment.item_count>1,"assignable candidate exists")
			# UI popup uses focused keyboard navigation, not a direct game method.
			await _click(assignment.get_global_rect().get_center());await _frames(4)
			var popup:=assignment.get_popup();_check(popup.visible,"chancellor popup actual input")
			var index:=1;var aid:=str(assignment.get_item_metadata(index))
			# Embedded popup window receives actual click at the target item center.
			var pos:=Vector2(popup.position)+Vector2(popup.size.x/2.0,float(popup.size.y)/assignment.item_count*(index+.5))
			await _click(pos);await _frames(5)
			if str(w.get("_player_state").get("chancellor_id",""))!=aid:
				# If window manager doesn't route viewport events to embedded popup, deliver keys to popup viewport.
				if not popup.visible:await _click(assignment.get_global_rect().get_center())
				popup.set_focused_item(index)
				var key:=InputEventKey.new();key.keycode=KEY_ENTER;key.pressed=true;popup.push_input(key);await _frames(5)
			_check(str(w.get("_player_state").get("chancellor_id",""))==aid,"chancellor selection updates existing state")
			_check(nation.chancellor_name.text==str(w.call("_get_hero_entry",aid).get("name","")),"actual chancellor displayed")
			var opt:OptionButton=nation.policy
			var next: int=(opt.selected+1)%opt.item_count;var pid:=str(opt.get_item_metadata(next))
			await _click(opt.get_global_rect().get_center());await _frames(4)
			var pp:=opt.get_popup();_check(pp.visible,"policy popup opens")
			var pp_pos:=Vector2(pp.position)+Vector2(pp.size.x/2.0,float(pp.size.y)/opt.item_count*(next+.5))
			await _click(pp_pos);await _frames(5)
			if str(w.get("_player_state").get("chancellor_policy_id",""))!=pid:
				if not pp.visible:await _click(opt.get_global_rect().get_center())
				pp.set_focused_item(next);var key:=InputEventKey.new();key.keycode=KEY_ENTER;key.physical_keycode=KEY_ENTER;key.pressed=true;pp.push_input(key);await _frames(5)
			_check(str(w.get("_player_state").get("chancellor_policy_id",""))==pid,"policy command existing state")
			var oldtax:int=w.get("_player_state").get("tax_level",0)
			await _click(nation.tax.get_global_rect().position+Vector2(nation.tax.get_global_rect().size.x*.74,15));await _frames(4)
			_check(int(w.get("_player_state").get("tax_level",0))!=oldtax,"tax command actual slider")
		if res==RESOLUTIONS[1]:await _key(KEY_ESCAPE)
		else:await _click(nation.close_right.get_global_rect().get_center())
		await _frames(4)
		_check(not nation.visible and not hud._modal_open,tag+" closes")
		_check(Vector3(camera.target.x,camera.target.y,camera.zoom).is_equal_approx(before) and is_equal_approx(camera.yaw,angle),tag+" camera preserved on close")
		_check(hud.menus[0].visible and w.get_node("WorldMapUI/TurnEndCompass").visible,tag+" normal HUD returns")
		await _click(hud.menus[0].get_global_rect().get_center());await _frames(4)
		await _click(nation.legacy.get_global_rect().get_center());await _frames(4)
		_check(hud.left.visible and not nation.visible,tag+" old detail preserved")
		await _key(KEY_ESCAPE);await _frames(4)
		_check(not hud.left.visible and not hud._modal_open,tag+" old detail closes")
	print("[NATION640] checks=",checks," failures=",failures)
	quit(0 if failures.is_empty() else 1)
