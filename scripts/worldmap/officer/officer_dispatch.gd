class_name WorldMapOfficerDispatch
extends RefCounted

## Queue 65: what the officer commands share - the sorted candidate list of a city and the "dispatched" (파견 중) state.
##   candidates(worldmap, city_id, command_id) -> rows sorted by the command's score, the busy / wounded / captured /
##     dead officers left out
##   dispatch(worldmap, hero_id, command_id)   -> busy_until_turn = this turn + busy_turns[command]
## An officer is dispatched while the world turn is below busy_until_turn, so nothing has to run at turn end to
## release them. The records live in the player state ("officer_busy": hero id -> {busy_until_turn, command}), which
## the world map saves as a whole; a save without it reads as "nobody dispatched".
## worldmap_main.gd is not touched: the lists that leave a dispatched officer out are this file's candidates() and
## PlayerAttackDeploymentService.get_deployable_heroes().
## The sort keys are Kim's decision (Drive 271~273) and are fixed here. Every number comes from
## data/worldmap/officer_actions_tuning.json (임시값).

const TUNING_PATH := "res://data/worldmap/officer_actions_tuning.json"
const COMMAND_IDS: Array[String] = ["recruit", "conscript", "spy", "diplomacy", "chancellor"]
## label, the stats summed into the score, the stats that break a tie (higher first) before the name.
const COMMANDS := {
	"recruit": {"label": "등용", "score": ["intelligence", "politics"], "tie": []},
	"conscript": {"label": "모병", "score": ["leadership", "martial"], "tie": []},
	"spy": {"label": "첩보", "score": ["intelligence"], "tie": ["martial"]},
	"diplomacy": {"label": "외교", "score": ["politics"], "tie": []},
	"chancellor": {"label": "재상", "score": ["intelligence"], "tie": []},
}
const STAT_LABELS := {"leadership": "지휘", "martial": "무력", "intelligence": "지력", "politics": "정치"}
const EXCLUSION_REASON := "dispatched"
const STATE_KEY := "officer_busy"

static var _tuning: Dictionary = {}


static func tuning() -> Dictionary:
	if _tuning.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(TUNING_PATH))
		_tuning = parsed if parsed is Dictionary else {}
	return _tuning


static func tuning_number(section: String, key: String, fallback: float) -> float:
	var block: Variant = tuning().get(section, {})
	if block is Dictionary and (block as Dictionary).has(key):
		return float((block as Dictionary).get(key))
	return fallback


static func has_command(command_id: String) -> bool:
	return COMMANDS.has(command_id)


static func command_label(command_id: String) -> String:
	return str((COMMANDS.get(command_id, {}) as Dictionary).get("label", command_id))


static func busy_turns(command_id: String) -> int:
	return maxi(0, int(tuning_number("busy_turns", command_id, 0.0)))


static func stat(hero: Dictionary, field: String) -> int:
	match field:
		"leadership":
			return int(hero.get("leadership", hero.get("command", 0)))
		"martial":
			return int(hero.get("martial", hero.get("war", 0)))
	return int(hero.get(field, 0))


static func score(hero: Dictionary, command_id: String) -> int:
	var total := 0
	for field in (COMMANDS.get(command_id, {}) as Dictionary).get("score", []):
		total += stat(hero, str(field))
	return total


static func score_text(hero: Dictionary, command_id: String) -> String:
	return "%s %d" % [command_label(command_id), score(hero, command_id)]


static func build_row(hero_id: String, hero: Dictionary, command_id: String) -> Dictionary:
	var ties: Array[int] = []
	for field in (COMMANDS.get(command_id, {}) as Dictionary).get("tie", []):
		ties.append(stat(hero, str(field)))
	return {
		"hero_id": hero_id,
		"name": str(hero.get("display_name", hero.get("name", hero_id))),
		"score": score(hero, command_id),
		"score_text": score_text(hero, command_id),
		"ties": ties,
		"hero": hero,
	}


## Score high first, then the tie stats high first, then the name (가나다), then the id.
static func sort_rows(rows: Array[Dictionary]) -> Array[Dictionary]:
	var sorted := rows.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.score) != int(b.score):
			return int(a.score) > int(b.score)
		var a_ties: Array = a.ties
		var b_ties: Array = b.ties
		for index in mini(a_ties.size(), b_ties.size()):
			if int(a_ties[index]) != int(b_ties[index]):
				return int(a_ties[index]) > int(b_ties[index])
		if str(a.name) != str(b.name):
			return str(a.name) < str(b.name)
		return str(a.hero_id) < str(b.hero_id))
	return sorted


static func current_turn(worldmap: Node) -> int:
	return int(worldmap.call("_get_current_world_turn_number_mvp"))


static func busy_records(worldmap: Node) -> Dictionary:
	var player_state: Variant = worldmap.get("_player_state")
	if not player_state is Dictionary:
		return {}
	var records: Variant = (player_state as Dictionary).get(STATE_KEY, {})
	return records if records is Dictionary else {}


static func busy_until_turn(worldmap: Node, hero_id: String) -> int:
	var record: Variant = busy_records(worldmap).get(hero_id, {})
	return maxi(0, int((record as Dictionary).get("busy_until_turn", 0))) if record is Dictionary else 0


static func busy_command(worldmap: Node, hero_id: String) -> String:
	var record: Variant = busy_records(worldmap).get(hero_id, {})
	return str((record as Dictionary).get("command", "")) if record is Dictionary and is_busy(worldmap, hero_id) else ""


static func is_busy(worldmap: Node, hero_id: String) -> bool:
	return busy_until_turn(worldmap, hero_id) > current_turn(worldmap)


static func busy_turns_left(worldmap: Node, hero_id: String) -> int:
	return maxi(0, busy_until_turn(worldmap, hero_id) - current_turn(worldmap))


## " [파견 2턴]" for a dispatched officer, "" otherwise (the same shape as the wounded badge).
static func badge_text(worldmap: Node, hero_id: String) -> String:
	if not is_busy(worldmap, hero_id):
		return " [재상]" if WorldMapChancellor.is_chancellor(worldmap, hero_id) else ""
	return (" [부상 %d턴]" if busy_reason(worldmap, hero_id) == "wounded" else " [파견 %d턴]") % busy_turns_left(worldmap, hero_id)


## Queue 70: "" for an ordinary dispatch, "wounded" for an officer hurt on a failed 첩보.
static func busy_reason(worldmap: Node, hero_id: String) -> String:
	var record: Variant = busy_records(worldmap).get(hero_id, {})
	return str((record as Dictionary).get("reason", "")) if record is Dictionary and is_busy(worldmap, hero_id) else ""


## The officers of one own city the command can send: stationed there, not dead / captured / wounded / dispatched.
static func candidates(worldmap: Node, city_id: String, command_id: String) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if worldmap == null or city_id.is_empty() or not has_command(command_id):
		return rows
	if not bool(worldmap.call("_is_city_owned_by_player_mvp", city_id)):
		return rows
	for hero_id_variant in worldmap.call("_get_city_stationed_hero_ids_for_battle_context", city_id):
		var hero_id := str(hero_id_variant)
		if hero_id.is_empty() or bool(worldmap.call("_is_hero_captured_for_battle", hero_id)) or is_busy(worldmap, hero_id):
			continue
		if WorldMapChancellor.is_chancellor(worldmap, hero_id):   # Queue 72: the chancellor stays at court
			continue
		var hero: Dictionary = worldmap.call("_get_hero_entry", hero_id)
		if hero.is_empty():
			continue
		rows.append(build_row(hero_id, hero, command_id))
	return sort_rows(rows)


## The same order for a list of hero ids that something else already filtered (the chancellor dropdown).
static func sort_hero_ids(worldmap: Node, hero_ids: Array, command_id: String) -> Array[String]:
	var rows: Array[Dictionary] = []
	for hero_id_variant in hero_ids:
		var hero_id := str(hero_id_variant)
		rows.append(build_row(hero_id, worldmap.call("_get_hero_entry", hero_id), command_id))
	var sorted_ids: Array[String] = []
	for row in sort_rows(rows):
		sorted_ids.append(str(row.hero_id))
	return sorted_ids


## Marks the officer dispatched for busy_turns[command] turns (turns < 0) or the given number of turns.
static func dispatch(worldmap: Node, hero_id: String, command_id: String, turns: int = -1, reason: String = "") -> Dictionary:
	if worldmap == null or hero_id.is_empty() or not has_command(command_id):
		return {"ok": false, "reason": "invalid_request"}
	if (worldmap.call("_get_hero_entry", hero_id) as Dictionary).is_empty():
		return {"ok": false, "reason": "missing_hero"}
	if is_busy(worldmap, hero_id):
		return {"ok": false, "reason": EXCLUSION_REASON}
	if WorldMapChancellor.is_chancellor(worldmap, hero_id):   # Queue 72
		return {"ok": false, "reason": "chancellor"}
	if bool(worldmap.call("_is_hero_captured_for_battle", hero_id)):
		return {"ok": false, "reason": str(worldmap.call("_get_hero_battle_exclusion_reason", hero_id))}
	var length := busy_turns(command_id) if turns < 0 else turns
	var turn := current_turn(worldmap)
	var records := busy_records(worldmap).duplicate(true)
	for other_id in records.keys():   # the records of officers who are back are dropped here
		if int((records[other_id] as Dictionary).get("busy_until_turn", 0)) <= turn:
			records.erase(other_id)
	if length > 0:
		records[hero_id] = {"busy_until_turn": turn + length, "command": command_id}
		if not reason.is_empty():   # Queue 70: why the officer cannot act ("wounded" after a failed 첩보)
			(records[hero_id] as Dictionary)["reason"] = reason
	(worldmap.get("_player_state") as Dictionary)[STATE_KEY] = records
	print("[OFFICER_DISPATCH] hero=%s command=%s turn=%d busy_until_turn=%d" % [hero_id, command_id, turn, turn + length if length > 0 else 0])
	return {"ok": true, "hero_id": hero_id, "command_id": command_id, "busy_until_turn": turn + length if length > 0 else 0, "turns": length}


## Queue 74: marks many officers dispatched at once ({hero_id: command_id}), each for the command's busy turns. For a
## caller that has already chosen free officers (the AI step sends about 46 a turn); the records are written once.
static func mark_busy(worldmap: Node, commands_by_hero: Dictionary) -> void:
	if worldmap == null or commands_by_hero.is_empty():
		return
	var turn := current_turn(worldmap)
	var records := busy_records(worldmap).duplicate(true)
	for other_id in records.keys():
		if int((records[other_id] as Dictionary).get("busy_until_turn", 0)) <= turn:
			records.erase(other_id)
	for hero_id in commands_by_hero:
		var command_id := str(commands_by_hero[hero_id])
		if has_command(command_id) and busy_turns(command_id) > 0:
			records[str(hero_id)] = {"busy_until_turn": turn + busy_turns(command_id), "command": command_id}
	(worldmap.get("_player_state") as Dictionary)[STATE_KEY] = records


static func release(worldmap: Node, hero_id: String) -> void:
	var records := busy_records(worldmap).duplicate(true)
	records.erase(hero_id)
	(worldmap.get("_player_state") as Dictionary)[STATE_KEY] = records
