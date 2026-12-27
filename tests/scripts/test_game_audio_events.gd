extends SceneTree
# The sound events: every one has a sound without the private folder, the private folder replaces it when it is there and
# never breaks the game when it is broken, one press makes one sound, a 3D battle keeps the 2D engine's fighting sounds quiet.
var checks := 0
var failures: Array[String] = []
var heard: Array[String] = []

func _initialize() -> void: call_deferred("_run")

func _check(ok: bool, tag: String) -> void:
	checks += 1
	if not ok:
		failures.append(tag)
		printerr("[AUDIO_EVENTS] FAIL ", tag)

func _press(button: Button) -> Array:
	heard.clear()
	OS.delay_msec(180)
	button.pressed.emit()
	return heard.duplicate()

func _run() -> void:
	var audio := root.get_node("GameAudio")
	audio.set("_enabled", true)
	audio.set("_volume", 0.65)
	audio.played.connect(func(event_id: String) -> void: heard.append(event_id))
	audio.read_pack("user://no_such_folder")
	_check(audio._pack.is_empty(), "no private folder: nothing in the pack")
	for event_id in audio.STREAMS.keys() + audio.SAME_AS.keys():
		_check(audio.has_event(event_id), "public sound for " + event_id)
		for take in audio._takes(event_id): _check(take[0] is AudioStream, "loaded " + event_id)
	_check(not audio.has_event("no_such_event"), "an unknown event has no sound")
	# one press, one sound
	var button := Button.new()
	root.add_child(button)
	await process_frame
	_check(_press(button) == ["ui_click"], "common click")
	var close := func() -> void: button.hide()
	button.pressed.disconnect(Callable(audio, "_on_button_pressed").bind(button))
	button.pressed.connect(close)
	button.pressed.connect(Callable(audio, "_on_button_pressed").bind(button))
	button.button_down.emit()
	_check(_press(button) == ["ui_click"], "a close button is heard although it closes itself")
	_check(_press(button) == [], "a hidden button pressed by code is not")
	button.pressed.disconnect(close)
	button.show()
	button.set_meta("sfx_id", "command_confirm")
	_check(_press(button) == ["command_confirm"], "own sound instead of the click")
	button.set_meta("sfx_id", func() -> String: return "")
	_check(_press(button) == ["ui_click"], "asked: nothing opened, common click")
	button.set_meta("sfx_id", func() -> String: return "open_diplomacy")
	_check(_press(button) == ["open_diplomacy"], "asked: the window's own sound")
	button.set_meta("sfx_silent", true)
	_check(_press(button) == [], "silent button")
	button.queue_free()
	heard.clear()
	OS.delay_msec(180)
	audio.quietly(audio.play_sfx.bind("city_select"))
	audio.play_sfx("open_spy")
	_check(heard == ["open_spy"], "what a window does by itself is quiet")
	# never the same take twice in a row
	var before := -1
	var again := 0
	audio.set("_duplicate_limit_enabled", false)
	for index in 40:
		audio.play_sfx("melee_hit")
		for voice in audio.get_children(): if voice is AudioStreamPlayer: voice.stop()
		if int(audio._last_take["melee_hit"]) == before: again += 1
		before = int(audio._last_take["melee_hit"])
	_check(again == 0, "takes change")
	# all twelve voices busy with fighting: the cut-in is still heard, one more hit is not, and nothing important is cut
	audio.play_sfx("victory")
	audio.play_sfx("turn_end")
	for index in 11: audio.play_sfx("infantry_move" if index % 2 == 0 else "archer_volley", true)
	heard.clear()
	audio.play_sfx("melee_hit", true)
	_check(heard == [], "a full battle takes no more hits")
	audio.play_sfx("cutin_in", true)
	audio.play_sfx("skill_strike", true)
	_check(heard == ["cutin_in", "skill_strike"], "a full battle still plays the cut-in %s" % str(heard))
	var held: Array = audio._voices.filter(func(voice): return voice.playing).map(func(voice): return str(voice.get_meta("event", "")))
	_check(held.size() == 12 and "turn_end" in held and "cutin_in" in held and "skill_strike" in held and audio._music.playing, "only fighting sounds made room %s" % str(held))
	for voice in audio.get_children(): if voice is AudioStreamPlayer: voice.stop()
	# a 3D battle
	var stage := Node.new()
	root.add_child(stage)
	audio.enter_battle_stage(stage)
	heard.clear()
	audio.play_sfx("infantry_attack")
	_check(heard.is_empty(), "the 2D engine is quiet while a 3D battle is on")
	audio.play_sfx("infantry_attack", true)
	audio.play_sfx("round_start")
	_check(heard == ["infantry_attack", "round_start"], "the 3D battle and the banners are heard")
	stage.free()
	heard.clear()
	audio.play_sfx("infantry_attack")
	_check(heard == ["infantry_attack"], "a battle that is gone never mutes")
	# the result tune: its own player, faded
	audio.play_sfx("victory")
	_check(audio._music.playing, "result tune plays")
	audio.fade_result_music(0.05)
	await create_timer(0.3).timeout
	_check(not audio._music.playing and audio._music.stream == null, "result tune has gone out")
	# private folder: one good file, one missing, one event broken
	var folder := ProjectSettings.globalize_path("user://sound_pack_test")
	DirAccess.make_dir_recursive_absolute(folder)
	DirAccess.copy_absolute(ProjectSettings.globalize_path("res://assets/audio/sfx/guard.wav"), folder.path_join("mine.wav"))
	var file := FileAccess.open(folder.path_join("pack.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"events": {"ui_click": [{"file": "mine.wav", "db": -9.0}, {"file": "gone.wav"}], "scroll": [{"file": "../../secret.wav"}]}}))
	file.close()
	_check(audio.read_pack(folder) == 1, "only the event with a sound comes from the folder")
	_check(audio._takes("ui_click").size() == 1 and is_equal_approx(audio._takes("ui_click")[0][1], -9.0), "the folder's sound and volume")
	_check(audio._takes("scroll") == audio._own["scroll"], "a missing file leaves the public sound")
	file = FileAccess.open(folder.path_join("pack.json"), FileAccess.WRITE)
	file.store_string("not json")
	file.close()
	_check(audio.read_pack(folder) == 0 and audio.has_event("ui_click"), "a broken list leaves the public sounds")
	for name in ["mine.wav", "pack.json"]: DirAccess.remove_absolute(folder.path_join(name))
	DirAccess.remove_absolute(folder)
	audio.set("_duplicate_limit_enabled", true)
	audio._load_pack()
	for voice in audio.get_children(): if voice is AudioStreamPlayer: voice.stop()
	print("[AUDIO_EVENTS] checks=", checks, " failures=", failures)
	quit(0 if failures.is_empty() else 1)
