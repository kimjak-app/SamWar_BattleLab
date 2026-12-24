extends SceneTree
## Queue 41 + 629G: the visible circular contextual commands track the selected
## castle instead of the now-hidden legacy CityActionCanvas rectangle.
const CITY := "pyeongyang"
var checks:=0
var failures:Array[String]=[]
var hud:Control
var host:Node
var w:Node
func _initialize()->void:call_deferred("_run")
func _expect(ok:bool,what:String)->void:
	checks+=1
	if not ok: failures.append(what);printerr("[HUD_MENU_POSITION] FAIL ",what)
func _frames(n:int)->void:
	for i in n: await process_frame
func _click(p:Vector2)->void:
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
func _visible_count()->int:
	var n:=0
	for b in hud.commands:
		if b.visible:n+=1
	return n
func _check_positions(projected:Vector2,tag:String)->void:
	_expect(_visible_count()==4,tag+" four contextual commands")
	for i in range(hud.commands.size()):
		var b:Button=hud.commands[i]
		_expect(b.visible and b.get_global_rect().get_center().distance_to(projected)<240,tag+" command follows projection "+str(i))
func _run()->void:
	root.size=Vector2i(1920,1080)
	WorldMap3DSettings.path="user://test_623_menu_position.cfg"
	WorldMap3DSettings.set_wants_3d(true)
	root.get_node("GameSession").call("request_new_game","player")
	change_scene_to_file("res://WorldMap.tscn")
	await _frames(12)
	w=current_scene
	hud=w.get_node("TopNavCanvas/TopNav/Hud623")
	host=w.get_node("WorldMap3DHost")
	var adapter=host.adapter
	var cam:Camera3D=adapter.get_camera() if adapter!=null else null
	_expect(hud.active and cam!=null,"new 3D HUD active")
	if cam==null: _finish();return
	var target:Vector2=adapter.root3d.marker_xz[CITY]
	cam.call("set_view",target+Vector2(30,18),0.85,0.0,true)
	await _frames(5)
	var plate:Button=hud.city_labels[CITY]
	_expect(plate.visible,"city plate visible")
	if plate.visible:await _click(plate.get_child(1).get_global_rect().get_center())
	await _frames(4)
	_expect(str(w.get("selected_city_id"))==CITY,"real plate click selects pyeongyang")
	var projected=adapter.call("city_screen_position",CITY)
	if projected is Vector2:_check_positions(projected,"initial")
	else:_expect(false,"initial projection valid")
	var before:Vector2=hud.commands[0].position
	cam.call("set_view",target+Vector2(50,18),0.85,0.0,true)
	await _frames(5)
	var moved=adapter.call("city_screen_position",CITY)
	if moved is Vector2 and _visible_count()>0:
		_check_positions(moved,"pan")
		_expect(hud.commands[0].position!=before,"pan really moves commands")
	else:_expect(_visible_count()==0,"outside viewport commands hidden")
	var castle:Node3D=adapter.root3d.markers[CITY]
	var at:=castle.global_position
	castle.global_position=cam.global_position+cam.global_transform.basis.z*50.0
	await _frames(4)
	_expect(adapter.call("city_screen_position",CITY)==null and _visible_count()==0,"behind camera hides commands")
	castle.global_position=at
	_expect(adapter.call("city_screen_position","no_such_city")==null,"unknown city no projection")
	host.call("set_map_view_3d",false)
	await _frames(3)
	_expect(adapter.call("city_screen_position",CITY)==null and not hud.visible,"2D fallback, no 3D projection")
	_finish()
func _finish()->void:
	print("[HUD_MENU_POSITION] checks=",checks," failures=",failures)
	quit(0 if failures.is_empty() else 1)
