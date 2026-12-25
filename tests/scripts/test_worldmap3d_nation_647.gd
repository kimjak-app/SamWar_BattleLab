extends SceneTree
## 647 visual contract. Initial map is real F5 Joseon; five-city fixture changes ONLY ownership of four actual cities.
## No invented troop/food values, no persistent save changes.
var w:Node
var hud:Control
var nation:Control
var checks:=0
var failures:Array[String]=[]
func _initialize()->void:call_deferred("_run")
func _check(ok:bool,tag:String)->void:
	checks+=1
	if not ok:failures.append(tag);printerr("[NATION647] FAIL ",tag)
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
	await _click(hud.menus[0].get_global_rect().get_center());await _frames(5)
func _visual_checks(tag:String)->void:
	_check(nation.visible and not hud.left.visible,tag+" native national panel")
	_check(nation.get_node_or_null("Back")==null and nation.get_node_or_null("SelectedHint")==null,tag+" back/hint removed")
	_check(nation.legacy.text=="자세히",tag+" detail label")
	for i in 3:
		var b:Button=nation.get_node("Delegation%d"%i)
		_check(not b.visible and b.disabled and b.tooltip_text.is_empty() and not nation.get_node("ModeHint%d"%i).visible,tag+" delegation hidden no dev tooltip")
	_check(not nation.get_node("Column744").visible and not nation.get_node("ReserveApproval").visible,tag+" nonfunctional header/reserve hidden")
	for box in [nation.assignment,nation.policy]:
		_check(box.get_theme_stylebox("normal").get_content_margin(SIDE_LEFT)==14.0,tag+" dropdown pad14")
	_check(nation.summary.text.find("주둔")==-1 and absf(nation.summary.position.y-hud.ruler.position.y)<1.0 and nation.summary.position.x>hud.ruler.position.x+hud.ruler.get_minimum_size().x,tag+" ruler and counts on one line")
	_check(nation.chancellor_portrait.size.x==290.0 and nation.chancellor_name.position.x>=nation.chancellor_portrait.position.x+nation.chancellor_portrait.size.x,tag+" portrait width and text to right")
	_check(nation.format_count(12000)=="12,000" and nation.format_count(1000)=="1,000" and nation.format_count(0)=="0",tag+" comma format")
	var mat:ShaderMaterial=hud.host.adapter.root3d.terrain_mat
	var slot:float=mat.get_shader_parameter("nation_highlight_slot")
	_check(slot>0.0 and slot==float(hud.host.adapter.root3d.regions.faction_slot["player"]),tag+" own border slot")
	var occupied:Array[Rect2]=[];var country_count:=0;var city_count:=0;var hidden_captions:=0
	for key in hud.nation_map_labels:
		var item:Control=hud.nation_map_labels[key]
		if not item.visible:continue
		var visible_parts:Array[Control]=[]
		if item.get_meta("kind")=="faction":
			var caption:Control=item.get_node("Caption")
			visible_parts.append(item.get_node("Disc"))
			if caption.visible:
				country_count+=1;visible_parts.append(caption)
				_check(caption.text==str(w.call("_format_faction_label",str(item.get_meta("faction")))),tag+" actual country name "+key)
			else:hidden_captions+=1
		else:
			city_count+=1;visible_parts.append(item.get_node("Caption"));_check(bool(w.call("_is_city_owned_by_player_mvp",str(key).substr(2))),tag+" only own city name "+key)
		for part in visible_parts:
			var bounds:=part.get_global_rect();_check(not occupied.any(func(r):return r.intersects(bounds)),tag+" no visible label/emblem overlap "+key+"/"+str(part.name));occupied.append(bounds)
	print("[NATION649] ",tag," country captions=",country_count," city names=",city_count," hidden=",hidden_captions)
	_check(country_count>0 and city_count>0,tag+" both country and own city names visible")
	# All 30 names may now fit after 649's adjacent-position search. Exercise
	# the required hiding behavior with deterministic real controls and a true collision.
	var example:Control=hud.nation_map_labels.get("f_player")
	if example!=null and example.visible:
		var disc:Control=example.get_node("Disc");var caption:Control=example.get_node("Caption")
		var old_caption_position:=caption.position;var old_caption_visible:=caption.visible
		var dp:=example.position+disc.position;var ds:=disc.size
		var cp:=caption.size;var center:=dp+ds*.5
		var blocks:Array[Rect2]=[
			Rect2(Vector2(center.x-cp.x*.5,dp.y+ds.y+3),cp),
			Rect2(Vector2(center.x-cp.x*.5,dp.y-cp.y-3),cp),
			Rect2(Vector2(dp.x+ds.x+3,center.y-cp.y*.5),cp),
			Rect2(Vector2(dp.x-cp.x-3,center.y-cp.y*.5),cp)]
		_check(blocks.all(func(r):return not r.intersects(Rect2(dp,ds))),tag+" forced collisions cover captions only, not emblem")
		hud.call("_place_nation_caption",example,Rect2(Vector2.ZERO,hud._logical_size),blocks)
		_check(example.visible and not caption.visible,tag+" overlapping captions hidden while non-overlapping emblem remains")
		caption.position=old_caption_position;caption.visible=old_caption_visible
	else:_check(false,tag+" actual own emblem available for forced caption collision")
	var root3d=hud.host.adapter.root3d
	var expected:Dictionary={}
	var logical_size:Vector2=hud._logical_size
	for cid in w.get("_city_markers_by_id"):
		var pos=hud.call("_screen_pos",cid)
		var entry:Dictionary=w.call("_get_city_hud_entry",cid)
		var owner:=str(entry.get("owner_faction_id",entry.get("owner","")))
		if pos!=null and not owner.is_empty() and Rect2(900,0,logical_size.x-900,logical_size.y).has_point(pos):expected[owner]=true
	var actual:Dictionary={}
	for key in hud.nation_map_labels:
		var item:Control=hud.nation_map_labels[key]
		if not item.visible or item.get_meta("kind")!="faction":continue
		var owner:=str(item.get_meta("faction"));actual[owner]=true
		var disc:Control=item.get_node("Disc")
		var region:int=root3d.region_at(root3d.screen_to_ground(disc.get_global_rect().get_center()))
		_check(str(root3d.regions.region_owner.get(region,""))==owner,tag+" emblem actually on its own land "+owner)
		if owner=="goguryeo":_check(item.get_meta("representative_city")=="pyeongyang",tag+" Goguryeo representative Pyongyang")
		if owner=="jurchen_jin":_check(disc.get_global_rect().position.y>=56*hud._layout_scale,tag+" Jin below resources")
	print("[NATION649] ",tag," expected=",expected.size()," actual=",actual.size()," missing=",expected.keys().filter(func(owner):return not actual.has(owner)))
	_check(actual.size()==expected.size() and expected.keys().all(func(owner):return actual.has(owner)),tag+" all on-map factions have emblems")
	for n in root3d.markers.values()+root3d.glows.values()+[root3d.road_node,root3d.sea_route_node]:
		if is_instance_valid(n):_check(not n.visible,tag+" national-only city/road visuals hidden")

	for b in hud.city_labels.values():_check(not b.visible,tag+" ordinary city plate hidden in national view")
func _capture(tag:String)->void:
	var dest:=OS.get_environment("EASTWAR_647_CAPTURE_DIR")
	if dest.is_empty():return
	await _frames(3);await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image();print("[CAPTURE647] ",tag," ",img.get_size()," ",img.save_png(dest+"/"+tag+".png"))
func _fixture()->void:
	# These are live existing city resources and governors; only the test's possession of four changes.
	for cid in ["gaeseong","cheorwon","sabi","sangju"]:
		var state:Dictionary=w.call("_get_mutable_city_runtime_state",cid)
		for key in ["owner","owner_faction_id","faction","nation"]:state[key]="player"
		(w.get("_city_runtime_states") as Dictionary)[cid]=state
		var marker=w.get("_city_markers_by_id").get(cid)
		if marker!=null:marker.owner_faction_id="player"
	w.call("_refresh_city_marker_owner_states_from_runtime")
	w.call("_refresh_city_hud_data_bindings")
	w.call("_refresh_left_world_status_panel")
	hud.host.adapter.sync_all()
func _run()->void:
	root.size=Vector2i(1920,1080)
	WorldMap3DSettings.path="user://test_nation647.cfg";WorldMap3DSettings.set_wants_3d(true)
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")));await _frames(5)
	_check(current_scene.get_node("TitleMenu/NewGame").is_visible_in_tree(),"actual title new-game route visible")
	await _click(current_scene.get_node("TitleMenu/NewGame").get_global_rect().get_center());await _frames(4)
	_check(current_scene.get_node("Panel").visible and not current_scene.get_node("TitleMenu").visible,"actual title enters existing faction selection")
	await _click(current_scene.get_node("Panel/Margin/VBox/HanseongButton").get_global_rect().get_center());await _frames(20)
	w=current_scene;hud=w.get_node("TopNavCanvas/TopNav/Hud623");nation=hud.nation_window
	var before_visibility:Dictionary={}
	var root3d=hud.host.adapter.root3d
	for n in root3d.markers.values()+root3d.glows.values()+[root3d.road_node,root3d.sea_route_node]:
		if is_instance_valid(n):before_visibility[n]=n.visible
	await _open();_visual_checks("1920 actual new game")
	_check(nation.rows.get_child_count()==1,"actual start has one city")
	await _capture("647_nation_actual_initial_1920")
	root.size=Vector2i(1280,720);await _frames(6);_visual_checks("1280 actual initial")
	await _capture("649_nation_actual_initial_1280")
	root.size=Vector2i(1920,1080);await _frames(6)
	# Select the real first candidate by pointer, and wait existing speech popup to finish before screenshots.
	if nation.assignment.item_count>1:
		await _click(nation.assignment.get_global_rect().get_center());await _frames(4)
		var pop:PopupMenu=nation.assignment.get_popup();var target:=str(nation.assignment.get_item_metadata(1));var p:=Vector2(pop.position)+Vector2(pop.size.x*.5,float(pop.size.y)/nation.assignment.item_count*1.5)
		await _click(p);await _frames(5)
		_check(str(w.get("_player_state").get("chancellor_id",""))==target,"real chancellor appointed")
		if not OS.get_environment("EASTWAR_647_CAPTURE_DIR").is_empty():
			var speech:Control=w.get_node("WorldMapUI/CharacterSpeechPopup");var waited:=0
			while speech.visible and waited<180:await process_frame;waited+=1
			_check(not speech.visible,"existing speech naturally finished")
	await _capture("647_nation_actual_assigned_1920")
	await _click(nation.close_right.get_global_rect().get_center());await _frames(5)
	_check(not nation.visible and not hud.nation_map_overlay.visible and float(hud.host.adapter.root3d.terrain_mat.get_shader_parameter("nation_highlight_slot"))==0.0,"close resets national-only visuals")
	for n in before_visibility:
		_check(n.visible==before_visibility[n],"close restores original city/road visibility")
	root.size=Vector2i(1280,720);await _frames(6);await _open();_visual_checks("1280 actual new game")
	await _capture("647_nation_actual_assigned_1280")
	await _key(KEY_ESCAPE);await _frames(5);_check(not nation.visible,"Esc closes")
	root.size=Vector2i(1920,1080);await _frames(6);_fixture();await _frames(6);await _open()
	_check(nation.rows.get_child_count()==5,"five real city rows without invented values")
	var scroll:Control=nation.get_node("Cities");var vacancy:=false
	for row in nation.rows.get_children():
		_check(scroll.get_global_rect().grow(1).encloses(row.get_global_rect()),"all five rows fully visible with no scroll")
		var b:Button=row.get_child(0);var cid:=str(b.name).trim_prefix("City_");var state:Dictionary=w.call("_get_city_hud_entry",cid)
		_check(row.get_node("Troops").text==nation.format_count(int(state.get("troops",0))) and row.get_node("Food").text==nation.format_count(int(w.call("_get_t03_city_food_total",cid))),"actual row values "+cid)
		_check(not row.get_node("Management").visible,"management cells hidden "+cid)
		if str(state.get("governor_id","" )).is_empty():
			vacancy=true;_check(row.get_node_or_null("VacancyRing")!=null and row.get_node("Warning").text=="태수가 비어 있다","real vacant governor red dashed ring and label")
	_check(vacancy,"fixture includes actual vacant governor")
	_check(scroll.scroll_vertical==0,"five rows fit at initial scroll0")
	await _capture("647_nation_five_city_fixture_1920")
	root.size=Vector2i(1280,720);await _frames(8)
	for row in nation.rows.get_children():_check(scroll.get_global_rect().grow(1).encloses(row.get_global_rect()),"five rows fit 1280")
	await _capture("647_nation_five_city_fixture_1280")
	print("[NATION647] checks=",checks," failures=",failures)
	quit(0 if failures.is_empty() else 1)
