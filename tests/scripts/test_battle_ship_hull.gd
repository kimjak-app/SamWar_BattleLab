extends SceneTree
## A ship's two lives (김작 2026-12-27 11:46): the hull and the soldiers aboard; either at 0 and it sinks.
const Attack := preload("res://scripts/battle/services/battle_attack_state_service.gd")
const Enemy := preload("res://scripts/battle/services/battle_enemy_event_log_service.gd")
const Tactic := preload("res://scripts/battle/services/battle_tactic_event_log_service.gd")
const Log := preload("res://scripts/battle/services/battle_event_log_service.gd")
const Contract := preload("res://scripts/battle/unit_type_contract.gd")
var checks := 0
var failures := 0


func _expect(ok: bool, label: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	print("[SHIP_HULL] FAIL ", label)


func _unit(type: String, troops: int, side := "ally") -> BattleUnitState:
	var unit := BattleUnitState.new()
	unit.unit_id = side + "_" + type
	unit.side = side
	unit.unit_type = type
	unit.grid_cell = Vector2i(2, 2)
	unit.max_hp = troops
	unit.current_hp = troops
	unit.max_troops = troops
	unit.current_troops = troops
	unit.allocated_troops = troops
	unit.fit_ship()
	return unit


func _initialize() -> void:
	for type in ["turtle_ship", "panokseon", "atakebune", "sekibune", "doujian", "mengchong"]:
		var rule := Contract.get_rule(type)
		_expect(int(rule.get("hull_points", 0)) > 0 and float(rule.get("hull_damage", 0)) > 0.0 and float(rule.get("crew_damage", 0)) > 0.0, type + " has a hull and its own way to hurt one")
		var ship := _unit(type, 100)
		_expect(ship.max_hull == int(rule.hull_points) and ship.current_hull == ship.max_hull and ship.is_alive(), type + " sails with a whole hull")
	for type in ["infantry", "cavalry", "archer", "gunner", "mounted_archer"]:
		var land := _unit(type, 100)
		land.apply_damage(30)
		_expect(land.max_hull == 0 and land.current_hp == 70 and land.current_troops == 70 and land.ship_loss().is_empty() and not land.serialize_battle_runtime().has("current_hull"), type + " is as before")
		_expect(not land.would_fall(69) and land.would_fall(70), type + " falls when its men are gone")

	var cannon := _unit("panokseon", 100)
	var bow := _unit("sekibune", 100, "enemy")
	var a := _unit("doujian", 100, "enemy")
	var b := _unit("doujian", 100, "enemy")
	a.apply_damage(20, cannon)
	b.apply_damage(20, bow)
	_expect(a.current_hull < b.current_hull and a.current_troops > b.current_troops, "cannon break the hull, arrows clear the deck")

	var hulk := _unit("sekibune", 300, "enemy")
	while hulk.is_alive() and hulk.current_hull > 20: hulk.apply_damage(20, cannon)
	_expect(hulk.current_troops > 100 and hulk.is_alive() and hulk.would_fall(20, cannon), "a broken hull with many aboard still floats, one blow from the end")
	hulk.apply_damage(20, cannon)
	_expect(hulk.current_hull == 0 and hulk.current_troops == 0 and hulk.current_hp == 0 and not hulk.is_alive(), "the hull gone, the ship sinks with all aboard")
	var ghost := _unit("turtle_ship", 20)
	while ghost.is_alive(): ghost.apply_damage(10, bow)
	_expect(ghost.current_hull > 0 and ghost.current_troops == 0 and ghost.current_hp == 0, "nobody aboard, the ship is lost with its hull whole")

	var hungry := _unit("panokseon", 100)
	hungry.lose_soldiers(10)
	_expect(hungry.current_hull == hungry.max_hull and hungry.current_troops == 90, "deserters do not hurt the hull")
	var soldiers := _unit("infantry", 100)
	soldiers.lose_soldiers(10)
	_expect(soldiers.current_hp == 90 and soldiers.current_troops == 90, "on land deserting is as before")

	var saved := a.serialize_battle_runtime()
	var again := _unit("doujian", 100, "enemy")
	again.restore_battle_runtime(saved)
	_expect(again.current_hull == a.current_hull and again.current_troops == a.current_troops, "both numbers come back from a save")
	saved.erase("current_hull")
	var older := _unit("doujian", 100, "enemy")
	older.restore_battle_runtime(saved)
	_expect(older.current_hull == older.max_hull, "a save from before has a whole hull")

	# The logs carry both losses for a ship, and nothing new for soldiers.
	var target := _unit("doujian", 100, "enemy")
	var hit: Dictionary = Attack.new().apply_attack_damage(cannon, target, 12, "front")
	var log := Log.new()
	var event := log.emit("attack_resolved", hit.fields)
	_expect(event.get("hull_lost") == target.max_hull - target.current_hull and event.get("crew_lost") == 100 - target.current_troops, "our blow is logged with both losses")
	var broken: Dictionary = hit.fields.duplicate()
	broken.erase("crew_lost")
	_expect(log.emit("attack_resolved", broken).is_empty(), "one loss without the other is refused")
	hit = Attack.new().apply_attack_damage(cannon, _unit("infantry", 100, "enemy"), 12, "front")
	_expect(not log.emit("attack_resolved", hit.fields).is_empty() and not hit.fields.has("hull_lost"), "soldiers are logged as before")
	cannon.apply_damage(8, bow)
	event = Enemy.new().record_attack(bow, cannon, 8, 8, "front")
	_expect(event.has("hull_lost") and event.has("crew_lost"), "their blow too")
	# The last blow on a hull: the forecast, the log and the ship agree that everyone aboard is lost (채비서 779).
	var last := _unit("sekibune", 270, "enemy")
	last.current_hull = 1
	var told: Dictionary = last.split_damage(12, cannon)
	hit = Attack.new().apply_attack_damage(cannon, last, 12, "front")
	_expect(told.hull == 1 and told.crew == 270 and last.current_troops == 0 and hit.fields.get("hull_lost") == 1 and hit.fields.get("crew_lost") == 270 and hit.damage_applied < 270, "a sinking ship tells everyone aboard")
	_expect(not log.emit("attack_resolved", hit.fields).is_empty(), "and the log takes it")
	var tactic := Tactic.new()
	tactic.stage_skill_command(cannon, target)
	target.apply_damage(30, cannon)
	event = tactic.record_skill_damage(cannon, target, 30, "")
	_expect(event.get("hull_lost") == 30, "a skill too")
	tactic.stage_status_tick(target)
	target.apply_damage(5)
	event = tactic.emit_staged_status_tick(target)
	_expect(event.get("hull_lost") == 4 and event.get("burn_damage") == 4 and int(event.get("crew_lost", 0)) > 0, "fire too")
	print("[SHIP_HULL] checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
