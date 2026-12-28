extends SceneTree
## 640 title: actual F5 routes, save metadata from real checkpoint, old faction selection/settings preserved.
var checks:=0
var failures:Array[String]=[]
var title:Control
var game:Node
const CHECKPOINT: String = "user://worldmap_left_panel_state.json"
var _backup_path: String
var _test_settings_path: String
var _isolated:=false
var _original_hash: String
var _original_mtime: int

# The official WorldMap3D CI loops serially through tests with one user://.
# Preserve a pre-existing checkpoint intact by renaming it atomically in the
# same directory, rather than overwriting it or skipping the empty-state test.
func _begin_isolation()->bool:
	var unique_id:="%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	_test_settings_path="user://title640-test-%s.cfg"%unique_id
	if FileAccess.file_exists(CHECKPOINT):
		_backup_path=CHECKPOINT+".title640-"+unique_id+".backup"
		_original_hash=FileAccess.get_sha256(CHECKPOINT)
		_original_mtime=FileAccess.get_modified_time(CHECKPOINT)
		if _original_hash.is_empty() or FileAccess.file_exists(_backup_path):return false
		if DirAccess.rename_absolute(ProjectSettings.globalize_path(CHECKPOINT),ProjectSettings.globalize_path(_backup_path))!=OK:
			printerr("[TITLE705] Could not move original checkpoint; it has not been overwritten.")
			_backup_path=""
			return false
	_isolated=true
	return not FileAccess.file_exists(CHECKPOINT)

# All normal success/failure paths use this cleanup, including the early
# scene-transition failures. Stop the game scene before restoring the original.
func _finish()->void:
	if _isolated:
		unload_current_scene()
		await _frames(3)
		var clean:=true
		if FileAccess.file_exists(CHECKPOINT):
			clean=DirAccess.remove_absolute(ProjectSettings.globalize_path(CHECKPOINT))==OK
		_check(clean and not FileAccess.file_exists(CHECKPOINT),"test checkpoint fixture removed")
		if not _backup_path.is_empty() and clean:
			var restored:=DirAccess.rename_absolute(ProjectSettings.globalize_path(_backup_path),ProjectSettings.globalize_path(CHECKPOINT))==OK
			_check(restored and FileAccess.get_sha256(CHECKPOINT)==_original_hash and FileAccess.get_modified_time(CHECKPOINT)==_original_mtime,"original checkpoint bytes and mtime restored")
			if not restored:printerr("[TITLE705] Original preserved at ",_backup_path)
		else:
			_check(_backup_path.is_empty() and not FileAccess.file_exists(CHECKPOINT),"empty checkpoint path preserved")
		if FileAccess.file_exists(_test_settings_path):
			_check(DirAccess.remove_absolute(ProjectSettings.globalize_path(_test_settings_path))==OK,"test-only settings removed")
		else:_check(true,"test-only settings absent")
		WorldMap3DSettings.path=WorldMap3DSettings.PATH_DEFAULT
	print("[TITLE702] checks=",checks," failures=",failures)
	quit(0 if failures.is_empty() else 1)
func _initialize()->void:call_deferred("_run")
func _check(ok:bool,tag:String)->void:
	checks+=1
	if not ok:failures.append(tag);printerr("[TITLE702] FAIL ",tag)
func _frames(n:=4)->void:
	for i in n:await process_frame
func _click(p:Vector2,window:Window=root)->void:
	var m:=InputEventMouseMotion.new();m.position=p;window.push_input(m);await _frames(3)
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0;e.pressed=down;window.push_input(e);await _frames(2)
func _button(b:Control)->void:await _click(b.get_global_rect().get_center());await _frames(4)
func _key(code:Key)->void:
	for down in [true,false]:
		var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=down;root.push_input(e);await _frames(2)
func _capture(name:String)->void:
	var dest:=OS.get_environment("EASTWAR_TITLE702_CAPTURE_DIR")
	if dest.is_empty():return
	await _frames(3);await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image();print("[CAPTURE_TITLE702]",name," ",im.get_size()," ",im.save_png(dest+"/"+name+".png"))
func _bounds(c:Control,tag:String)->void:
	_check(Rect2(Vector2.ZERO,Vector2(root.size)).grow(2).encloses(c.get_global_rect()),tag)
func _load_title()->void:
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")));await _frames(10)
	title=current_scene.get_node("TitleMenu")
func _run()->void:
	_check(_begin_isolation(),"isolated checkpoint path")
	if not _isolated:print("[TITLE702] checks=",checks," failures=",failures);quit(1);return
	if FileAccess.file_exists(CHECKPOINT):await _finish();return
	root.size=Vector2i(1920,1080)
	WorldMap3DSettings.path=_test_settings_path;WorldMap3DSettings.set_wants_3d(true)
	await _load_title()
	_check(not current_scene.get_node("Panel").visible,"title first, old faction panel hidden")
	_check(title.continue_button.disabled and title.continue_details.text=="저장 데이터 없음","no invented save summary")
	_check(title.manual_button.disabled and title.manual_button.tooltip_text.contains("게임 안"),"unapproved manual load clearly disabled")
	_check(title._portrait_visuals.size()==3 and title._portrait_visuals.all(func(t):return t.texture!=null),"three approved existing portraits")
	_check(title._portrait_visuals[0].size.x==600 and title._portrait_visuals[1].size.x==570 and title._portrait_visuals[2].size.x==790,"approved portrait logical widths exactly")
	_check(title._map.size==Vector2(1700,1120),"existing map has intended logical bounds")
	for res in [Vector2i(1920,1080),Vector2i(1280,720),Vector2i(1920,1009),Vector2i(2560,1440)]:
		root.size=res;await _frames(5)
		for b in title.rows:_bounds(b,str(res)+" "+str(b.name)+" in screen")
		_check(title.visible and not title.new_button.disabled,str(res)+" actual new-game visible")
		if res in [Vector2i(1920,1080),Vector2i(1280,720)]:await _capture("TITLE702_"+str(res.x)+"_empty")
		await _button(title.new_button)
		_check(current_scene.get_node("Panel").visible and not title.visible,str(res)+" actual old faction selection")
		for n in ["player","goguryeo","silla","baekje_faction"]:_bounds(current_scene.nation_pick.crests[n],str(res)+" "+n+" reachable")
		_bounds(current_scene.nation_pick.start_button,str(res)+" start reachable")
		if res==Vector2i(1280,720):
			await _capture("TITLE702_1280_faction_pick")
			await _button(current_scene.nation_pick.back_button)
		else:await _key(KEY_ESCAPE)
		_check(title.visible and not current_scene.get_node("Panel").visible,str(res)+" back to title")
	root.size=Vector2i(1280,720);await _frames(5)
	await _button(title.settings_button)
	_check(title.settings.visible and title.settings.map_3d_enabled!=null,"existing actual settings panel opens")
	_check(title.settings.map_3d_enabled.button_pressed==WorldMap3DSettings.wants_3d(),"existing real settings value")
	_check(title.settings.position.y>=16 and title.settings.position.y+title.settings.size.y<=root.size.y-16,"1280 settings vertical breathing room")
	_check(absi(title.settings.position.y-(root.size.y-title.settings.size.y)/2)<=2,"1280 settings centered")
	# Existing window's own mouse route.
	var close:Control=title.settings.get_node("Margin/Content/Buttons/Close")
	await _click(Vector2(title.settings.position)+close.get_global_rect().get_center())
	_check(not title.settings.visible,"existing actual settings close button")
	await _button(title.exit_button)
	_check(title._confirmed_quit.visible,"existing quit confirmation button opens")
	title._confirmed_quit.hide();await _frames(3)
	_check(title.visible,"cancelled quit remains title")
	# Real F5 → New Game → original Hanseong choice; create actual old checkpoint.
	await _button(title.new_button);await _button(current_scene.nation_pick.start_button);await _frames(20)
	game=current_scene
	_check(game.has_method("_get_current_player_faction_id"),"real faction scene transition")
	if not game.has_method("_get_current_player_faction_id"):await _finish();return
	_check(str(game.call("_get_current_player_faction_id"))=="player","actual Joseon game starts")
	var turn:int=game.call("_get_current_world_turn_number_mvp")
	_check(bool(game.call("_checkpoint_worldmap_state_mvp")) and FileAccess.file_exists("user://worldmap_left_panel_state.json"),"actual engine checkpoint saved (isolated test)")
	await _load_title()
	_check(not title.continue_button.disabled and title.continue_details.text.contains("조선") and title.continue_details.text.contains("%d턴"%turn),"real checkpoint metadata")
	_check(title.continue_details.text.contains("조선 이성계"),"existing actual Joseon monarch shown")
	_check(title.continue_details.text.contains("오늘") and title.continue_details.text.contains(":"),"actual saved file timestamp")
	var current_time:=int(Time.get_unix_time_from_system())
	_check(title.continue_details.text.ends_with(title._local_save_timestamp(FileAccess.get_modified_time(CHECKPOINT),current_time)),"actual checkpoint file timestamp exactly matches")
	_check(title._local_save_timestamp(current_time,current_time).begins_with("오늘 "),"relative current local day")
	_check(title._local_save_timestamp(current_time-86400,current_time).begins_with("어제 "),"relative previous local day")
	_check(title._local_save_timestamp(current_time-172800,current_time).contains("/"),"older local date shown")
	_check(WorldMapFactionNames.confirmed_ruler_label("goguryeo").is_empty(),"unconfirmed monarch not fabricated")
	await _capture("TITLE702_1280_saved")
	root.size=Vector2i(1920,1080);await _frames(5);await _capture("TITLE702_1920_saved")
	await _button(title.continue_button);await _frames(30)
	game=current_scene
	_check(game.has_method("_get_current_player_faction_id"),"real checkpoint scene transition")
	if not game.has_method("_get_current_player_faction_id"):await _finish();return
	_check(str(game.call("_get_current_player_faction_id"))=="player","checkpoint continuation retains faction")
	_check(int(game.call("_get_current_world_turn_number_mvp"))==turn,"checkpoint continuation retains turn")
	await _finish()
