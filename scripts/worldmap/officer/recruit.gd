class_name WorldMapRecruit
extends RefCounted

## Queue 68: 등용 - an officer of an own city is sent to a ronin (재야) waiting in that city.
##   chance = clamp(base + (지력 + 정치) / stat_divisor * stat_weight, min, max)   (the sent officer's stats)
##   cost   = gold_cost, paid when the officer is sent; the officer is dispatched (queue 65) for busy_turns.recruit
##   result = when the turn ends: success -> the ronin joins that city's garrison under the city's owner,
##            failure -> that ronin cannot be asked again for fail_cooldown_turns turns
## Every number is 임시 and lives in data/worldmap/officer_actions_tuning.json ("recruit").
## The roll is drawn when the officer is sent and kept with the request, and the generator's state is saved too, so
## loading a save never changes a result. Everything is in the player state (saved as a whole):
##   recruit_pending  [{ronin_id, city_id, officer_id, start_turn, chance, roll}]
##   recruit_cooldown {ronin id: first turn the ronin can be asked again}
##   recruit_results  the requests resolved at the last turn end (what the window and the status line show)
##   recruit_rng      {seed, state} as text (JSON numbers cannot hold 64 bits)
## A save without them reads as "nothing pending". worldmap_main.gd is not touched: the turn controller calls
## resolve_turn() next to the strategy requests. AI factions do not recruit yet (queue 74).

const COMMAND := "recruit"
const PENDING_KEY := "recruit_pending"
const COOLDOWN_KEY := "recruit_cooldown"
const RESULTS_KEY := "recruit_results"
const RNG_KEY := "recruit_rng"
const PLACEMENT_PATH := "res://data/worldmap/placement_a_runtime.json"
const RONIN_DATA_PATH := "res://data/worldmap/ronin_placement.json"
const REASON_TEXT := {
	"not_own_city": "내 성이 아닙니다.",
	"not_here": "이 성에 없는 재야입니다.",
	"region": "이 성의 지역과 출신 지역이 달라 등용할 수 없습니다.",
	"pending": "이미 등용 중입니다.",
	"cooldown": "거절당해 아직 다시 등용할 수 없습니다.",
	"garrison_full": "주둔 장수 자리가 없습니다.",
	"gold": "금이 모자랍니다.",
	"officer": "보낼 장수가 없습니다.",
}

static var _garrison_cap: Dictionary = {}
static var _city_groups: Dictionary = {}


static func rule(key: String, fallback: float) -> float:
	return float(WorldMapOfficerDispatch.tuning_number("recruit", key, fallback))


static func gold_cost() -> int:
	return int(rule("gold_cost", 50.0))


static func fail_cooldown_turns() -> int:
	return int(rule("fail_cooldown_turns", 3.0))


## The chance for the officer who is sent (hero entry or definition).
static func chance_for(hero: Dictionary) -> float:
	var score := WorldMapOfficerDispatch.stat(hero, "intelligence") + WorldMapOfficerDispatch.stat(hero, "politics")
	return chance_for_score(score)


static func chance_for_score(score: int) -> float:
	var raw := rule("base", 0.10) + float(score) / rule("stat_divisor", 200.0) * rule("stat_weight", 0.60)
	return clampf(raw, rule("min", 0.10), rule("max", 0.85))


## The region group of a city (한반도 / 일본 열도 / 대륙), from the ronin data file's city table.
static func city_group(city_id: String) -> String:
	if _city_groups.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(RONIN_DATA_PATH))
		if parsed is Dictionary and (parsed as Dictionary).get("city_groups") is Dictionary:
			_city_groups = (parsed as Dictionary).city_groups
	return str(_city_groups.get(city_id, ""))


## The region group the ronin comes from (the roster's region).
static func ronin_group(ronin_id: String) -> String:
	return str(WorldMapRonin.row(ronin_id).get("group", ""))


## Whether the ronin's home region group lets it be asked from this city. The roster factions named in
## "region_exempt_factions" are not checked (queue 78: 발해's officers are 한반도 officers waiting in a 대륙 city).
static func region_ok(city_id: String, ronin_id: String) -> bool:
	if rule("require_same_region_group", 1.0) <= 0.0:
		return true
	var block: Variant = WorldMapOfficerDispatch.tuning().get("recruit", {})
	var exempt: Variant = (block as Dictionary).get("region_exempt_factions", []) if block is Dictionary else []
	if exempt is Array and (exempt as Array).has(str(WorldMapRonin.row(ronin_id).get("roster_faction", ""))):
		return true
	return not city_group(city_id).is_empty() and city_group(city_id) == ronin_group(ronin_id)


static func garrison_cap(city_id: String) -> int:
	if _garrison_cap.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PLACEMENT_PATH))
		if parsed is Dictionary and (parsed as Dictionary).get("garrison_cap") is Dictionary:
			_garrison_cap = (parsed as Dictionary).garrison_cap
	var exceptions: Variant = _garrison_cap.get("exceptions", {})
	if exceptions is Dictionary and (exceptions as Dictionary).has(city_id):
		return int((exceptions as Dictionary)[city_id])
	return int(_garrison_cap.get("default", 5))


static func _state(worldmap: Node) -> Dictionary:
	var player_state: Variant = worldmap.get("_player_state") if worldmap != null else null
	return player_state if player_state is Dictionary else {}


static func pending(worldmap: Node) -> Array:
	var rows: Variant = _state(worldmap).get(PENDING_KEY, [])
	return rows if rows is Array else []


static func pending_for(worldmap: Node, ronin_id: String) -> Dictionary:
	for row in pending(worldmap):
		if row is Dictionary and str((row as Dictionary).get("ronin_id", "")) == ronin_id:
			return row
	return {}


static func pending_count_in_city(worldmap: Node, city_id: String) -> int:
	var count := 0
	for row in pending(worldmap):
		if row is Dictionary and str((row as Dictionary).get("city_id", "")) == city_id:
			count += 1
	return count


## Turns until the ronin can be asked again (0 = now).
static func cooldown_left(worldmap: Node, ronin_id: String) -> int:
	var table: Variant = _state(worldmap).get(COOLDOWN_KEY, {})
	if not table is Dictionary:
		return 0
	return maxi(0, int((table as Dictionary).get(ronin_id, 0)) - WorldMapOfficerDispatch.current_turn(worldmap))


static func last_results(worldmap: Node) -> Array:
	var rows: Variant = _state(worldmap).get(RESULTS_KEY, [])
	return rows if rows is Array else []


static func player_gold(worldmap: Node) -> int:
	var stock: Variant = worldmap.call("_get_player_national_resource_stock_mvp")
	return int((stock as Dictionary).get("gold", 0)) if stock is Dictionary else 0


## Whether this ronin can be asked from this city now. {ok, reason, text}; "officer" is checked last, so a window can
## show the other reasons on the ronin's row.
static func check(worldmap: Node, city_id: String, ronin_id: String) -> Dictionary:
	var reason := ""
	if worldmap == null or city_id.is_empty() or not bool(worldmap.call("_is_city_owned_by_player_mvp", city_id)):
		reason = "not_own_city"
	elif WorldMapRonin.city_of(worldmap, ronin_id) != city_id:
		reason = "not_here"
	elif not region_ok(city_id, ronin_id):
		reason = "region"
	elif not pending_for(worldmap, ronin_id).is_empty():
		reason = "pending"
	elif cooldown_left(worldmap, ronin_id) > 0:
		reason = "cooldown"
	elif rule("respect_garrison_cap", 1.0) > 0.0 and (worldmap.call("_get_city_stationed_hero_ids_for_battle_context", city_id) as Array).size() + pending_count_in_city(worldmap, city_id) >= garrison_cap(city_id):
		reason = "garrison_full"
	elif player_gold(worldmap) < gold_cost():
		reason = "gold"
	elif WorldMapOfficerDispatch.candidates(worldmap, city_id, COMMAND).is_empty():
		reason = "officer"
	return {"ok": reason.is_empty(), "reason": reason, "text": str(REASON_TEXT.get(reason, ""))}


## Sends the officer: pays the gold, dispatches the officer, draws the roll and keeps the request.
static func start(worldmap: Node, city_id: String, ronin_id: String, officer_id: String) -> Dictionary:
	var allowed := check(worldmap, city_id, ronin_id)
	if not bool(allowed.ok):
		return allowed
	if not WorldMapOfficerDispatch.candidates(worldmap, city_id, COMMAND).any(func(row: Dictionary) -> bool: return str(row.hero_id) == officer_id):
		return {"ok": false, "reason": "officer", "text": str(REASON_TEXT.officer)}
	var officer: Dictionary = worldmap.call("_get_hero_entry", officer_id)
	var chance := chance_for(officer)
	var gold_before := player_gold(worldmap)
	worldmap.call("_apply_generic_resource_cost", {"gold": gold_cost()})
	if gold_before - player_gold(worldmap) != gold_cost():
		return {"ok": false, "reason": "gold", "text": str(REASON_TEXT.gold)}
	var sent := WorldMapOfficerDispatch.dispatch(worldmap, officer_id, COMMAND)
	var turn := WorldMapOfficerDispatch.current_turn(worldmap)
	var request := {"ronin_id": ronin_id, "city_id": city_id, "officer_id": officer_id, "start_turn": turn, "chance": chance, "roll": _roll(worldmap)}
	var rows := pending(worldmap).duplicate(true)
	rows.append(request)
	_state(worldmap)[PENDING_KEY] = rows
	print("[RECRUIT_68] sent officer=%s ronin=%s city=%s turn=%d chance=%.3f gold=%d" % [officer_id, ronin_id, city_id, turn, chance, gold_cost()])
	return {"ok": true, "reason": "", "text": "", "request": request, "busy_until_turn": int(sent.get("busy_until_turn", 0)), "gold_paid": gold_cost()}


## Turn end: every request sent on or before source_turn gets its result. Returns the results (also kept in
## recruit_results). A request already resolved is gone from the list, so a second call changes nothing.
static func resolve_turn(worldmap: Node, source_turn: int) -> Array:
	var results: Array = []
	var waiting: Array = []
	for row_variant in pending(worldmap):
		if not row_variant is Dictionary:
			continue
		var row: Dictionary = row_variant
		if int(row.get("start_turn", 0)) > source_turn:
			waiting.append(row)
			continue
		results.append(_resolve(worldmap, row, source_turn))
	var state := _state(worldmap)
	if results.is_empty() and waiting.size() == pending(worldmap).size():
		return results
	state[PENDING_KEY] = waiting
	state[RESULTS_KEY] = results
	return results


static func _resolve(worldmap: Node, row: Dictionary, source_turn: int) -> Dictionary:
	var ronin_id := str(row.get("ronin_id", ""))
	var city_id := str(row.get("city_id", ""))
	var hero := HeroDefinitionRegistry.get_hero(ronin_id)
	var result := {"ronin_id": ronin_id, "name": str(hero.get("display_name", hero.get("name", ronin_id))), "city_id": city_id, "officer_id": str(row.get("officer_id", "")),
		"chance": float(row.get("chance", 0.0)), "roll": float(row.get("roll", 1.0)), "turn": source_turn, "outcome": "failed"}
	if not bool(worldmap.call("_is_city_owned_by_player_mvp", city_id)) or WorldMapRonin.city_of(worldmap, ronin_id) != city_id:
		result.outcome = "cancelled"   # the city was lost meanwhile: no answer, no waiting time
	elif float(row.get("roll", 1.0)) < float(row.get("chance", 0.0)):
		var owner := str(worldmap.call("_get_city_owner_id_for_battle_context", city_id))
		if bool(worldmap.call("_apply_battle_settlement_hero_faction", ronin_id, owner, city_id, "", "")):
			WorldMapRonin.state(worldmap).erase(ronin_id)
			result.outcome = "joined"
	if str(result.outcome) == "failed":
		var table: Variant = _state(worldmap).get(COOLDOWN_KEY, {})
		var cooldown: Dictionary = (table as Dictionary).duplicate() if table is Dictionary else {}
		cooldown[ronin_id] = source_turn + 1 + fail_cooldown_turns()
		_state(worldmap)[COOLDOWN_KEY] = cooldown
	print("[RECRUIT_68] result ronin=%s city=%s outcome=%s chance=%.3f roll=%.3f" % [ronin_id, city_id, str(result.outcome), float(result.chance), float(result.roll)])
	return result


## "등용 성공: 김종서 · 등용 실패: 세종" for the status line; "" when nothing was resolved.
static func summary_text(results: Array) -> String:
	var parts: Array[String] = []
	for result in results:
		match str((result as Dictionary).get("outcome", "")):
			"joined":
				parts.append("등용 성공: %s" % str(result.name))
			"failed":
				parts.append("등용 실패: %s" % str(result.name))
			_:
				parts.append("등용 취소: %s" % str(result.name))
	return " · ".join(parts)


## For tests (and a fixed game seed later): the generator starts again from this seed.
static func set_seed(worldmap: Node, seed_value: int) -> void:
	_state(worldmap)[RNG_KEY] = {"seed": str(seed_value), "state": ""}


static func _roll(worldmap: Node) -> float:
	var state := _state(worldmap)
	var saved: Variant = state.get(RNG_KEY, {})
	var rng := RandomNumberGenerator.new()
	if saved is Dictionary and not str((saved as Dictionary).get("seed", "")).is_empty():
		rng.seed = str((saved as Dictionary).seed).to_int()
		if not str((saved as Dictionary).get("state", "")).is_empty():
			rng.state = str((saved as Dictionary).state).to_int()
	else:
		rng.randomize()
	var seed_text := str(rng.seed)
	var roll := rng.randf()
	state[RNG_KEY] = {"seed": seed_text, "state": str(rng.state)}
	return roll
