extends SceneTree
## 629G + 638: the full-3D visible controls replace the legacy always-open panels.
## The original exhaustive test_worldmap_hud_layout_3d.gd is unchanged and
## remains in C-track, including old trade subwindow and interior invariants.
## This checks the new live entry points at the same resolutions plus 1440p.
var checks:=0
var failures: Array[String]=[]
var w: Node
var hud: Control
var host: Node
const RESOLUTIONS := [Vector2i(1920,1080),Vector2i(1920,1009),Vector2i(1600,900),Vector2i(1280,720),Vector2i(2560,1440)]
func _initialize() -> void: call_deferred("_run")
func _expect(ok: bool, what: String) -> void:
	checks+=1
	if not ok: failures.append(what);printerr("[HUD623_LAYOUT] FAIL ",what)
func _frames(n:=4) -> void:
	for i in n: await process_frame
func _click(p: Vector2) -> void:
	var motion:=InputEventMouseMotion.new()
	motion.position=p
	root.push_input(motion)
	await _frames(3)
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
		e.pressed=down
		e.position=p
		root.push_input(e)
		await _frames(2)
func _open(i: int) -> void:
	var b: Button=hud.menus[i]
	await _click(b.get_global_rect().get_center())
	await _frames(3)
func _reset() -> void:
	w.call("_close_domestic_tech_tree_overlay_mvp")
	hud.nav.menu_router.close_all()
	hud.legacy_mode=""
	hud.call("_select_city","hanseong")
	hud.nav.menu_router.close_all()
	await _frames(4)
func _screen_window(c: Control,tag: String) -> void:
	_expect(c!=null and c.is_visible_in_tree(),tag+" visible")
	if c!=null:
		_expect(Rect2(Vector2.ZERO,Vector2(root.size)).grow(2).encloses(c.get_global_rect()),tag+" inside screen "+str(c.get_global_rect()))
func _run() -> void:
	root.size=RESOLUTIONS[0]
	WorldMap3DSettings.path="user://test_worldmap3d_hud623_layout.cfg"
	WorldMap3DSettings.set_wants_3d(true)
	root.get_node("GameSession").call("request_new_game","player")
	change_scene_to_file("res://WorldMap.tscn")
	await _frames(10)
	w=current_scene
	hud=w.get_node("TopNavCanvas/TopNav/Hud623")
	host=w.get_node("WorldMap3DHost")
	_expect(hud.active,"3D new HUD really active")
	if not hud.active: _finish();return
	var camera: Camera3D=host.adapter.get_camera()
	var centre: Vector2=host.adapter.root3d.marker_xz.hanseong
	camera.call("set_view",centre+Vector2(30,18),0.85,0.0,true)
	var compass: Control=w.get_node("WorldMapUI/TurnEndCompass")
	for res in RESOLUTIONS:
		root.size=res
		await _reset()
		var tag:=str(res)
		_expect(not hud.left.visible and not hud.right.visible,tag+" normal view old panels hidden")
		_screen_window(compass,tag+" turn control baseline")
		for i in range(hud.menus.size()):
			await _reset()
			var b: Button=hud.menus[i]
			_screen_window(b,tag+" menu "+str(i))
			await _open(i)
			_expect(hud._modal_open and not compass.visible,tag+" menu modal hides turn "+str(i))
			if i==0:
				_screen_window(hud.nation_window,tag+" nation")
				_expect(not hud.left.visible and hud.nation_window.get_node("NationSummary").visible,tag+" native country panel replaces old pane")
				await _click(hud.nation_window.legacy.get_global_rect().get_center())
				_screen_window(hud.left,tag+" old country detail still accessible")
				_expect(hud.left.get_global_rect().position.x>=390*hud._layout_scale,tag+" legacy panel avoids portraits")
			elif i==1:
				# 640 replaces the old military popup with one native full-screen
				# recruitment window and a real ×/Esc close path.
				_screen_window(hud.military_window,tag+" military")
				_expect(hud.nav.menu_router.get_center_windows().is_empty() and not hud.nation_window.visible,tag+" one active native military window")
				_screen_window(hud.military_window.recruit_button,tag+" actual recruit action")
				_screen_window(hud.military_window.slider,tag+" actual recruit scale")
				_expect(hud.military_window.row_buttons.size()>0,tag+" actual officer list populated")
			elif i==2:
				_screen_window(hud.personnel_window,tag+" native personnel")
				_expect(not hud.right.visible and not hud.nation_window.visible and not hud.military_window.visible,tag+" one personnel window")
				_screen_window(hud.personnel_window.legacy,tag+" accessible city details")
				await _click(hud.personnel_window.legacy.get_global_rect().get_center())
				_screen_window(hud.right,tag+" personnel legacy details")
				var ctl=w.get_node("WorldMapCityInteriorController")
				var button: Button=ctl.call("get_view_button")
				_expect(button!=null and button.is_visible_in_tree() and not button.disabled,tag+" personnel still exposes interior action")
				if button!=null and button.is_visible_in_tree():
					await _click(button.get_global_rect().get_center())
					_expect(bool(ctl.call("is_open")),tag+" interior actually opens")
					ctl.call("close")
			elif i==3:
				_screen_window(hud.diplomacy_window,tag+" native diplomacy")
				_expect(hud.nav.menu_router.get_center_windows().is_empty() and not hud.personnel_window.visible,tag+" native diplomacy is the only window")
				_screen_window(hud.diplomacy_window.legacy,tag+" reachable legacy diplomacy")
				await _click(hud.diplomacy_window.legacy.get_global_rect().get_center())
				var windows:Array=hud.nav.menu_router.get_center_windows()
				_expect(windows.size()==1,tag+" old map/detail remains available")
				for c in windows:_screen_window(c,tag+" legacy diplomacy")
				_expect(not bool(w.call("_is_city_owned_by_player_mvp",str(w.get("selected_city_id")))),tag+" live foreign target")
			elif i==5:
				_screen_window(hud.intel_window,tag+" native intel")
				_expect(hud.nav.menu_router.get_center_windows().is_empty(),tag+" native intel only")
				_screen_window(hud.intel_window.legacy,tag+" legacy intel access")
				await _click(hud.intel_window.legacy.get_global_rect().get_center())
				var windows:Array=hud.nav.menu_router.get_center_windows()
				_expect(windows.size()==1,tag+" legacy intel still available")
				for c in windows:_screen_window(c,tag+" legacy intel")
				_expect(not bool(w.call("_is_city_owned_by_player_mvp",str(w.get("selected_city_id")))),tag+" live foreign intel target")
			elif i==6:
				_screen_window(hud.tech_window,tag+" native technology")
				_expect(hud.tech_window.visible,tag+" native technology open")
				await _click(hud.tech_window.legacy.get_global_rect().get_center());await _frames(4)
				var tech=w.call("_ensure_domestic_tech_tree_presentation_controller")
				var panel: Control=tech.get_overlay()
				_screen_window(panel,tag+" tech")
				_expect(panel.get_global_rect().position.y>=58,tag+" tech leaves resource strip")
				var close_button: Button=panel.find_child("DomesticTechTreeCloseButton",true,false)
				if close_button!=null: await _click(close_button.get_global_rect().get_center())
				_expect(not tech.is_open(),tag+" tech closes with real input")
			else:
				if i==4:
					_screen_window(hud.trade_window,tag+" native trade")
					_expect(hud.nav.menu_router.get_center_windows().is_empty(),tag+" native trade only")
					await _click(hud.trade_window.legacy.get_global_rect().get_center());await _frames(4)
				var windows: Array=hud.nav.menu_router.get_center_windows()
				_expect(windows.size()==1,tag+" one active menu window "+str(i))
				for c in windows: _screen_window(c,tag+" menu window "+str(i))
				if i in [3,5]:
					_expect(not bool(w.call("_is_city_owned_by_player_mvp",str(w.get("selected_city_id")))),tag+" default foreign target")
				if i==4:
					var order: Control=w.get("_manual_trade_order_panel")
					_expect(order!=null and order.is_visible_in_tree(),tag+" actual trade order")
					_expect(not hud.nav.menu_router.get_city_detail_panel().visible,tag+" trade order replaces detail")
					w.call("_on_manual_trade_order_cancel_pressed")
					await _frames(4)
					_expect(not order.visible and hud.nav.menu_router.get_city_detail_panel().visible,tag+" cancel returns to trade detail")
				if i in [3,4,5]:
					var visible_count:=0
					for plate in hud.city_labels.values():
						if plate.visible: visible_count+=1
					_expect(visible_count>0,tag+" side menu retains unclipped emblems")
			if i==1: await _click(hud.military_window.close_button.get_global_rect().get_center())
			elif i!=6: await _open(i)
			await _frames(3)
			_expect(not hud._modal_open and compass.visible,tag+" modal closes and turn returns "+str(i))
	_finish()
func _finish() -> void:
	print("[HUD623_LAYOUT] checks=",checks," failures=",failures)
	quit(0 if failures.is_empty() else 1)
