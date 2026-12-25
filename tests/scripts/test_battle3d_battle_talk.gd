extends SceneTree
# The generals' lines (658 step 2): both sides open the battle once, a turn has at most two others, no line repeats, a
# click skips, and the battle's whole event record is the same with the lines on and off.
const Profile := preload("res://scripts/battle3d/battle3d_board_profile.gd")
const SHELL := "res://scenes/battle3d/Battle3D_ScenarioShell.tscn"
var checks := 0
var failures: Array[String] = []
var shell: Node

func _initialize() -> void: call_deferred("_run")

func _check(ok: bool, tag: String) -> void:
	checks += 1
	if not ok:
		failures.append(tag)
		printerr("[TALK] FAIL ", tag)

func _open(lines: bool, scenario := "win_practice") -> void:
	seed(20261226)
	shell = load(SHELL).instantiate()
	root.add_child(shell)
	await process_frame
	shell.battle_talk.enabled = lines
	shell.start_scenario(scenario)
	for frame in 900:
		await process_frame
		if shell.lab.ready_for_input: break

func _play(lines: bool) -> Dictionary:
	await _open(lines)
	Engine.time_scale = 8.0
	Engine.max_physics_steps_per_frame = 1
	var lab: Node = shell.lab
	var frames := 0
	var spoken := []
	while lab.battle_result.is_empty() and lab.engine.battle_round < 7 and frames < 20000:
		await process_frame
		frames += 1
		spoken = shell.battle_talk.spoken.duplicate(true)
		if not lab.hud_command_panel_open(): continue
		var unit = lab.engine.active_unit_state
		# The nearest enemy: attack in range, else defend or wait by turn.
		var target = null
		for foe in lab.engine._get_alive_enemy_units():
			if lab.engine.is_unit_in_attack_range(unit, foe): target = foe
		if target != null:
			lab.request_attack()
			lab._click_attack_cell(target.grid_cell)
			lab._click_attack_cell(target.grid_cell)
		elif int(lab.engine.battle_round) % 2 == 0: lab.request_defend()
		else: lab.request_wait()
	var record := {"actions": lab.engine.battle_action_event_log.export(), "enemy": lab.engine.enemy_action_event_log.export(), "tactics": lab.engine.tactic_event_log.export(), "round": lab.engine.battle_round, "result": lab.battle_result}
	for i in 30: await process_frame
	spoken = shell.battle_talk.spoken.duplicate(true)
	Engine.time_scale = 1.0
	shell.free()
	await process_frame
	return {"record": var_to_str(record), "round": record.round, "result": record.result, "spoken": spoken, "enemy": record.enemy.size(), "actions": record.actions.size()}

func _run() -> void:
	root.size = Vector2i(1920, 1080)
	Profile.override = Profile.BF05_RIVER
	await _opening()
	var off: Dictionary = await _play(false)
	var on: Dictionary = await _play(true)
	_check(off.spoken.is_empty() and not on.spoken.is_empty(), "lines only when on")
	_check(off.record == on.record, "the same battle with and without lines")
	print("[TALK] turns %d result '%s' actions %d enemy events %d lines %d" % [on.round, on.result, on.actions, on.enemy, on.spoken.size()])
	var seen := {}
	for row in on.spoken:
		print("[TALK] ", row.kind, " ", row.moment, " ", row.id, " ", row.text)
		_check(not str(row.text).is_empty(), "a line has text")
		_check(not seen.has(row.text), "no line twice: " + row.text)
		seen[row.text] = true
	Profile.override = ""
	print("BATTLE_TALK checks=%d failures=%d" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)

func _opening() -> void:
	await _open(true, "default")
	var talk = shell.battle_talk
	for i in 5: await process_frame
	_check(talk.spoken.size() == 2 and talk.spoken[0].ally != talk.spoken[1].ally and talk.spoken[0].kind == "start", "each side opens once")
	_check(talk.catcher.visible and talk.scene.step == 0, "the first speaker")
	talk.skip()
	_check(talk.scene.step == 1, "a click goes to the second speaker")
	talk.skip()
	_check(talk.scene.stage == "out", "a click ends the scene")
	for i in 600:
		await process_frame
		if talk.scene.is_empty(): break
	_check(talk.scene.is_empty() and not talk.catcher.visible, "the scene is gone and takes no click")
	for i in 60: await process_frame
	_check(talk.spoken.size() == 2, "it opens only once")
	_dropped_offers(talk)
	for id in shell.lab.hud_ally_unit_ids(): _check(["맹장", "명장", "책사", "문관", "군주"].has(talk.manner(id)), "manner " + id)
	shell.free()
	await process_frame
	var other := Profile.override
	Profile.override = Profile.DEFAULT
	await _open(true, "default")
	for i in 10: await process_frame
	_check(shell.battle_talk.spoken.is_empty(), "no lines on another board")
	shell.free()
	Profile.override = other
	await process_frame

## A line that was offered but never shown is not used up, and one that was shown does not come back before the rest.
func _dropped_offers(talk) -> void:
	var lines: Array = talk._data["전투중"]["방어하거나 기다릴 때"][0]
	var before: Array = talk.spoken.duplicate(true)
	for turn in lines.size():
		for dropped in lines.size() * 3: talk._pick(lines)
		var line: String = talk._pick(lines)
		_check(not talk.spoken.any(func(row): return row.text == line), "dropped offers do not bring a line back")
		talk.spoken.append({"text": line})
	_check(lines.has(talk._pick(lines)), "a list that was all spoken still gives a line")
	talk.spoken = before
