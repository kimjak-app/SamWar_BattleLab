extends SceneTree
# The face cut-in: every general with a unique skill has a line and a see-through
# picture whose whole face stays on the screen; the sounds and the length keep real time at every battle speed.
var FaceCutin: GDScript # loaded at run time: autoload names are not known when this script compiles
var Reader: GDScript
var checks := 0
var failed := 0
var heard := []

func _initialize() -> void: call_deferred("_run")

func expect(ok: bool, what: String) -> void:
	checks += 1
	if ok: return
	failed += 1
	print("[FAIL] ", what)

func _run() -> void:
	FaceCutin = load("res://scripts/battle3d/battle3d_face_cutin.gd")
	Reader = load("res://scripts/battle3d/battle3d_cutin_reader.gd")
	var skills: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/heroes/generated/hero_unique_skills.json")).skills
	var hud = load("res://scenes/battle3d/Battle3D_CutinToastHud.tscn").instantiate()
	root.add_child(hud)
	await process_frame
	var fc = hud.face_cutin
	fc.set_process(false)
	var faces := 0
	for skill: Dictionary in skills:
		var hero: String = Reader.canonical_hero(str(skill.hero_id))
		faces += 1
		var data: Dictionary = FaceCutin.data_for(hero)
		expect(str(data.get("line", "")).length() >= 5, "a line: " + hero)
		expect(FaceCutin.portrait_for(hero) != null, "a see-through picture: " + hero)
		for enemy in [false, true]:
			expect(hud.play_face_cutin(hero, str(skill.skill_id), "이름", str(skill.display_name), enemy), "plays: " + hero)
			fc.set_process(false)
			var box := _face_box(fc, enemy)
			expect(box.position.x > 0 and box.end.x < fc.view.x and box.position.y > 0, "the whole face is on the screen: %s %s" % [hero, box])
			expect(box.end.y < fc._mid(box.get_center().x) + FaceCutin.BAND * 0.5, "the band does not cut the face: %s %s" % [hero, box])
			expect(fc._wrap(FaceCutin.LINE_FONT, fc._line, 64.0, FaceCutin.LINE_WIDTH * fc.k).size() <= 2, "two lines at most: " + hero)
			for part: String in fc._wrap(FaceCutin.LINE_FONT, fc._line, 64.0, FaceCutin.LINE_WIDTH * fc.k):
				expect(FaceCutin.LINE_FONT.get_string_size(part, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(64.0 * fc.k)).x <= FaceCutin.LINE_WIDTH * fc.k, "the line stays beside the face: %s %s" % [hero, part])
			hud.end_cutin()
	expect(faces >= 267, "every general with a unique skill (%d)" % faces)
	for at_sea in [true, false]: # 이순신: one skill, two names and lines
		var shown: Dictionary = FaceCutin.shown_skill("yi_sun_sin", {"name":"학익진", "display_name":"학익진", "power":88}, at_sea)
		expect(shown.name == ("학익진" if at_sea else "일휘소탕") and shown.power == 88, "이순신's skill name at sea %s: %s" % [at_sea, shown.name])
		hud.play_face_cutin("yi_sun_sin", "yi_sun_sin_unique", "이순신", str(shown.name), false, at_sea)
		expect(fc._line.begins_with("죽고자") == at_sea and fc._line.contains("일휘소탕") != at_sea, "이순신's line at sea %s: %s" % [at_sea, fc._line])
		hud.end_cutin()
	expect(FaceCutin.shown_skill("yi_sunsin", {"name":"학익진"}, false).name == "일휘소탕", "the engine's older id is the same general")
	expect(FaceCutin.shown_skill("guan_yu", {"name":"청룡언월참"}, false).name == "청룡언월참", "another general keeps the name")
	expect(not hud.play_face_cutin("nobody", "x", "", "", false) and not hud.cutin_playing, "no picture and no line: no cut-in")
	var audio = root.get_node("GameAudio")
	audio.played.connect(func(event: String): heard.append([event, snappedf(fc.seconds, 0.01)]))
	audio._enabled = true
	audio._volume = 0.5
	for speed in [1.0, 2.0, 4.0]:
		audio._last_played.clear()
		for voice in audio._voices: voice.stop() # the run is faster than the sounds
		heard.clear()
		Engine.time_scale = speed
		hud.play_face_cutin("guan_yu", "guan_yu_unique", "관우", "청룡언월참", false)
		var started := Time.get_ticks_msec()
		var frames := 0
		while not hud.cutin_schedule_done() and frames < 100000:
			await process_frame
			frames += 1
		var length := (Time.get_ticks_msec() - started) / 1000.0
		if length < 1.0: length = frames / 60.0 # run with --fixed-fps 60, faster than the clock
		hud.end_cutin()
		expect(heard.map(func(e): return e[0]) == ["cutin_in", "skill_strike", "cutin_out"], "x%s: the wind, the blow and the way out, once each %s" % [speed, heard])
		expect(length > FaceCutin.DURATION - 0.1 and length < FaceCutin.DURATION + 0.6, "x%s: %.2f s of real time" % [speed, length])
		expect(not fc.visible and not hud.cutin_playing, "x%s: nothing is left on the screen" % speed)
	Engine.time_scale = 1.0
	for ready_after in [0.0, 0.6, 99.0]: # the battle is not ready yet: the name stays, never longer than LONGEST_WAIT
		hud.play_face_cutin("guan_yu", "guan_yu_unique", "관우", "청룡언월참", false)
		fc.set_process(false)
		var spent := 0.0
		while not fc.finished() and spent < 20.0:
			fc.battle_ready = spent >= FaceCutin.CLOSE_AT + ready_after - 0.05
			fc._process(1.0 / 60.0)
			spent += 1.0 / 60.0
		hud.end_cutin()
		var wanted: float = FaceCutin.DURATION + minf(ready_after, FaceCutin.LONGEST_WAIT)
		expect(absf(spent - wanted) < 0.08, "ready %.1f s late: %.2f s, not %.2f" % [ready_after, spent, wanted])
	# the real battle, on land and at sea: the name on the skill button and in the cut-in
	for sea in [false, true]:
		var shell = load("res://scenes/battle3d/%s.tscn" % ("Battle3D_NavalTrial" if sea else "Battle3D_ScenarioShell")).instantiate()
		root.add_child(shell)
		await process_frame
		shell.start_scenario("bf15_harbor" if sea else "default")
		while not shell.lab.ready_for_input: await process_frame
		var id := ""
		for unit in shell.lab.engine.get("ally_unit_states"):
			if Reader.canonical_hero(shell.lab.hud_hero_id(unit.unit_id)) == "yi_sun_sin": id = unit.unit_id
		expect(shell.lab.hud_at_sea(id) == sea, "a ship only at sea %s" % sea)
		expect(shell.lab.hud_unique_skill(id).name == ("학익진" if sea else "일휘소탕"), "real battle, sea %s: %s" % [sea, shell.lab.hud_unique_skill(id).name])
		shell.queue_free()
		await process_frame
	print("[FACE_CUTIN] generals=%d checks=%d failed=%d" % [faces, checks, failed])
	quit(1 if failed > 0 else 0)

func _face_box(fc, enemy: bool) -> Rect2:
	var size: Vector2 = fc._portrait.get_size()
	var fit: float = minf(FaceCutin.FACE_HEIGHT / (float(fc._face[2]) * size.y), FaceCutin.MAX_SCALE) * fc.k * 1.05
	var x: float = fc.view.x * (0.5 + (0.235 if enemy else -0.235))
	var high: float = float(fc._face[2]) * size.y * fit
	return Rect2(x - high * 0.4, fc._mid(x) - 46.0 * fc.k - high * 0.5, high * 0.8, high)
