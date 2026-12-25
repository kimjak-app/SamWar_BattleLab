extends SceneTree
## Real WorldMap visible nameplate regression. Never invoke the hidden legacy banners.
var _checks := 0
var _failures: Array[String] = []
var _main: Node
var _hud: Control
var _camera: Camera3D
var _root3d: Node
var _saved := {}
const SAVES := ["user://worldmap_left_panel_state.json", "user://worldmap_manual_save.json"]
const SETTINGS_TEST := "user://test_worldmap_banner_click_3d.cfg"
func _initialize() -> void: call_deferred("_run")
func _expect(ok: bool,label: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(label)
		printerr("[BANNER_CLICK] FAIL: ",label)
func _frames(n: int) -> void:
	for i in n: await process_frame
func _motion(p: Vector2) -> void:
	var event:=InputEventMouseMotion.new()
	event.position=p
	root.push_input(event)
func _click(p: Vector2,hover:=true) -> String:
	if hover:
		_motion(p)
		await _frames(4)
	for pressed in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.button_mask=MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.pressed=pressed
		event.position=p
		root.push_input(event)
		await _frames(2)
	return str(_main.get("selected_city_id"))
func _close() -> void:
	_hud.nav.menu_router.close_all()
	_motion(Vector2(1900,1060))
	await _frames(4)
func _reset(city_id: String) -> void:
	_hud.call("_select_city",city_id)
	await _close()
func _view(centre: Vector2, zoom: float) -> void:
	_camera.call("set_view",centre,zoom,0.0,true)
	await _frames(6)
func _disc(id: String) -> Vector2:
	var b: Button=_hud.city_labels.get(id)
	return b.get_child(1).get_global_rect().get_center()
func _visible() -> Array[String]:
	var ids: Array[String]=[]
	for id in _hud.city_labels:
		if _hud.city_labels[id].visible: ids.append(str(id))
	return ids
func _run() -> void:
	for path in SAVES: _saved[path]=FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else null
	WorldMap3DSettings.path=SETTINGS_TEST
	WorldMap3DSettings.set_wants_3d(true)
	root.size=Vector2i(1920,1080)
	_expect(bool(root.get_node("GameSession").call("request_new_game","player")),"new game requested")
	change_scene_to_file("res://WorldMap.tscn")
	await _frames(4)
	_main=current_scene
	var host = _main.get_node_or_null("WorldMap3DHost")
	var waited:=0
	while waited<900 and (host==null or host.adapter==null or host.adapter.root3d==null or host.adapter.root3d.cities.is_empty()):
		await process_frame
		waited+=1
	await _frames(20)
	_hud=_main.get_node("TopNavCanvas/TopNav/Hud623")
	_expect(_hud.active,"new HUD active")
	if not _hud.active:
		_finish()
		return
	_root3d=host.adapter.root3d
	_camera=host.adapter.get_camera()
	var xz: Dictionary=_root3d.marker_xz
	var centre: Vector2=(xz.hanseong+xz.sabi)*0.5
	var far_centre: Vector2=_camera.get("target")
	for zoom in [0.5,0.85]:
		for id in ["hanseong","sabi"]:
			await _reset("hanseong")
			await _view(xz[id] if zoom>=0.8 else centre,zoom)
			_expect(_hud.city_labels[id].visible,"near %s %.2f visible" % [id,zoom])
			if _hud.city_labels[id].visible:
				_expect(await _click(_disc(id))==id,"near %s %.2f selects itself" % [id,zoom])
			await _close()
	await _reset("hanseong")
	await _view(far_centre,float(_camera.get("zoom_min")))
	var ids:=_visible()
	_expect(ids.size()>=20,"whole-map visible count %d" % ids.size())
	for id in ids:
		await _reset("hanseong")
		_expect(_hud.city_labels[id].visible,"far plate %s remains visible" % id)
		if not _hud.city_labels[id].visible: continue
		var p:=_disc(id)
		_motion(p)
		await _frames(4)
		_expect(_hud.city_labels[id].visible and _disc(id).distance_to(p)<1.0,"hover keeps %s emblem stationary" % id)
		var hovered := root.gui_get_hovered_control()
		var got := await _click(p,false)
		_expect(got==id,"far hover press/release %s got %s hover %s" % [id,got,str(hovered)])
	await _reset("hanseong")
	var visible:=_visible()
	if not visible.is_empty():
		var id: String=visible[0]
		_expect(await _click(_disc(id),false)==id,"press/release without preceding motion")
	await _reset("hanseong")
	# A nearby second emblem must not be swallowed by the first label expanding.
	var pair: Array[String]=[]
	var distance:=INF
	for a in _visible():
		for b in _visible():
			if a==b: continue
			var d:=_disc(a).distance_to(_disc(b))
			if d<distance: distance=d; pair=[a,b]
	if pair.size()==2:
		_motion(_disc(pair[0]))
		await _frames(3)
		_motion(_disc(pair[1]))
		await _frames(3)
		_expect(_hud.city_labels[pair[1]].visible and await _click(_disc(pair[1]),false)==pair[1],"hover transition between adjacent visible emblems")
	await _reset("hanseong")
	await _view(centre,0.5)
	# Preserve bare-ground selection semantics using an actual unhandled viewport input.
	var ground:=Vector2(-1,-1)
	var city: String=""
	for y in range(210,810,37):
		for x in range(500,1400,41):
			var p:=Vector2(x,y)
			if ground.x>=0: break
			var occupied:=false
			for id in _visible():
				if _hud.city_labels[id].get_global_rect().has_point(p): occupied=true; break
			if occupied: continue
			var candidate:=str(_root3d.regions.city_by_index.get(int(_root3d.call("region_at",_root3d.call("screen_to_ground",p))),""))
			if not candidate.is_empty(): ground=p;city=candidate
	_expect(ground.x>=0 and await _click(ground)==city,"bare territory selects region city %s" % city)
	# 638: real menu buttons at both approved small and normal resolutions.
	for res in [Vector2i(1280,720),Vector2i(1920,1080)]:
		root.size=res
		await _reset("hanseong")
		var diplomacy: Button=_hud.menus[3]
		await _click(diplomacy.get_global_rect().get_center())
		await _frames(4)
		_expect(_hud.nav.menu_router.open_menu==&"diplomacy","diplomacy open at %s" % res)
		_expect(_hud.diplomacy_window.is_visible_in_tree(),"native diplomacy visible")
		await _click(_hud.diplomacy_window.legacy.get_global_rect().get_center());await _frames(4)
		_expect(not _hud.diplomacy_window.visible and _hud.nav.menu_router.get_city_detail_panel().is_visible_in_tree(),"legacy map/detail visible via actual button")
		var cid:=str(_main.get("selected_city_id"))
		_expect(not bool(_main.call("_is_city_owned_by_player_mvp",cid)),"foreign target automatically selected")
		_expect(not str(_main.get("city_detail_hint_label").text).contains("PLAYER"),"nation label not PLAYER")
		_expect(not _visible().is_empty(),"side menu preserves visible labels")
		var oldzoom: float=_camera.zoom_goal
		var wheel:=InputEventMouseButton.new()
		wheel.button_index=MOUSE_BUTTON_WHEEL_UP
		wheel.position=Vector2(150,300)
		wheel.pressed=true
		root.push_input(wheel)
		wheel.pressed=false
		root.push_input(wheel)
		await _frames(3)
		_expect(is_equal_approx(_camera.zoom_goal,oldzoom),"modal camera wheel shield preserved")
		await _click(diplomacy.get_global_rect().get_center())
		await _frames(4)
		_expect(_hud.nav.menu_router.open_menu==&"","same menu closes")
		var compass: Control=_main.get_node("WorldMapUI/TurnEndCompass")
		_expect(compass.visible,"turn returns after close")
	_finish()
func _finish() -> void:
	for path in SAVES:
		if _saved.get(path)==null:
			if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		else:
			var file:=FileAccess.open(path,FileAccess.WRITE)
			file.store_buffer(_saved[path])
			file.close()
	print("[BANNER_CLICK] checks=%d failures=%s" % [_checks,str(_failures)])
	quit(0 if _failures.is_empty() else 1)
