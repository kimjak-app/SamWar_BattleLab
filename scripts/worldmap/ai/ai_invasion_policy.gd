class_name WorldMapAiInvasionPolicy
extends RefCounted

## Queue 75 (김작 12-08 11:16, Drive 314; 승인 11:25 / 11:52): which AI faction invades which city, and when.
## It replaces the old "only the four Korea cities, one war in the world, 20 % a turn" gate. Every AI faction of the
## map follows the same rule: it invades once it has its basic strength (기본 전력).
## Numbers: data/worldmap/officer_actions_tuning.json "ai_invasion" (임시, 클코치 초안).
##
##   source city   troops >= min_source_troops (200) and >= target defence x strength_ratio (1.3);
##                 an empty city counts as the full militia (100) whatever is left of it
##                 food >= expedition troops x food_per_troop (1), gold >= min_gold (100).
##                 The expedition is what the food carries: min(troops - 1, food / food_per_troop, what the
##                 officers can lead) - and that expedition alone must still be >= target defence x strength_ratio.
##                 The rest of the garrison stays at home.
##                 free officers (not dispatched, not the chancellor) >= min_officers (2);
##                 leave_officers (1) of them stay at home
##   when          no invasion on turns 1 .. peace_turns (5); one invasion a faction a turn at most;
##                 turn_chance (1.0 = every turn) is the old "willingness" roll, kept as a number for the coaches
##   target        the neighbour with the lowest (defence / own troops); on a tie an empty city first, then the id
##   never         its own city, a faction allied with the player attacking the player
##
## The battle itself is the existing strategic transaction (t03): cargo, pre-decrement, resolver, settlement,
## rollback. An invasion of a player city becomes the pending defence event (one a turn - the game has one slot);
## every other invasion is resolved at once.
## The automatic battles of one turn show at most max_reports_per_turn (임시 2) video reports - the ones next to the
## player first; the rest are acknowledged and only counted in the turn's status line.

const ScenarioGoal := preload("res://scripts/worldmap/scenario/scenario_goal.gd")
const RULE_SECTION := "ai_invasion"
const RESULT_KEY := "last_ai_invasion_turn_result"
const REPORT_QUEUE_KEY := "t03_automatic_battle_reports"
const ACKNOWLEDGED_KEY := "t03_acknowledged_report_ids"

const REASON_OK := ""
const REASON_PAIR := "pair"                 # same owner, not neighbours, unknown city, attacker is the player / nobody
const REASON_ALLY := "ally"
const REASON_TRUCE := "truce"             # the game began with a truce between countries; land nobody holds is open to all
const REASON_TROOPS := "troops"             # below min_source_troops
const REASON_RATIO := "ratio"               # below target defence x strength_ratio
const REASON_OFFICERS := "officers"
const REASON_FOOD := "food"                 # the expedition its food carries is below defence x strength_ratio
const REASON_GOLD := "gold"
const REASON_DEFENDER := "defender"         # an owned city with nobody to defend it (the battle needs a defender)
const REASON_CARGO := "cargo"               # the existing expedition cargo rule


static func rule(key: String, fallback: float) -> float:
	return float(WorldMapOfficerDispatch.tuning_number(RULE_SECTION, key, fallback))


static func min_source_troops() -> int:
	return maxi(1, int(round(rule("min_source_troops", 200.0))))


static func strength_ratio() -> float:
	return maxf(0.0, rule("strength_ratio", 1.3))


static func food_per_troop() -> float:
	return maxf(0.0, rule("food_per_troop", 1.0))


static func min_gold() -> int:
	return maxi(0, int(round(rule("min_gold", 100.0))))


static func min_officers() -> int:
	return maxi(1, int(round(rule("min_officers", 2.0))))


static func leave_officers() -> int:
	return maxi(0, int(round(rule("leave_officers", 1.0))))


static func peace_turns() -> int:
	return maxi(0, int(round(rule("peace_turns", 5.0))))


static func per_faction_per_turn() -> int:
	return maxi(0, int(round(rule("per_faction_per_turn", 1.0))))


static func turn_chance() -> float:
	return clampf(rule("turn_chance", 1.0), 0.0, 1.0)


static func max_reports_per_turn() -> int:
	return maxi(0, int(round(rule("max_reports_per_turn", 2.0))))


# ---- pure arithmetic (the boundaries the tests pin) ----

## Troops the source needs against a defence of defender_troops: max(min_source_troops, ceil(defence x ratio)).
static func troops_needed(defender_troops: int) -> int:
	return maxi(min_source_troops(), int(ceil(float(maxi(0, defender_troops)) * strength_ratio() - 0.000001)))


static func has_strength(source_troops: int, defender_troops: int) -> bool:
	return source_troops >= troops_needed(defender_troops)


static func has_officers(free_officer_count: int) -> bool:
	return free_officer_count >= min_officers() and free_officer_count - leave_officers() >= 1


static func is_peace_turn(turn_number: int) -> bool:
	return turn_number <= peace_turns()


## Lower is better: the defence measured against the attacker's own troops.
static func target_ratio(source_troops: int, defender_troops: int) -> float:
	return float(maxi(0, defender_troops)) / float(maxi(1, source_troops))


## Order of two candidates {attacker_city_id, defender_city_id, ratio, empty}: ratio, then the empty city, then ids.
static func is_better(left: Dictionary, right: Dictionary) -> bool:
	var left_ratio := float(left.get("ratio", 0.0))
	var right_ratio := float(right.get("ratio", 0.0))
	if not is_equal_approx(left_ratio, right_ratio):
		return left_ratio < right_ratio
	if bool(left.get("empty", false)) != bool(right.get("empty", false)):
		return bool(left.get("empty", false))
	return "%s:%s" % [left.get("attacker_city_id", ""), left.get("defender_city_id", "")] < "%s:%s" % [right.get("attacker_city_id", ""), right.get("defender_city_id", "")]


# ---- the world ----

static func _state(main: Node) -> Dictionary:
	return main.get("_player_state")


static func _owner(main: Node, city_id: String) -> String:
	return str(main.call("_get_city_owner_id_for_battle_context", city_id))


static func _troops(main: Node, city_id: String) -> int:
	return maxi(0, int(main.call("_get_city_troops_for_battle_context", city_id)))


## The defence a target counts for: its troops, or the full militia for an empty city.
static func defence_of(main: Node, city_id: String) -> int:
	if WorldMapEmptyCityMilitia.is_militia_city(main, city_id):
		return WorldMapEmptyCityMilitia.full_troops()
	# Helpers called in against an invasion that is already on its way do not turn it back.
	return maxi(0, _troops(main, city_id) - preload("res://scripts/worldmap/military/defence_muster_service.gd").marched_in(main, city_id))


## The officers of a city that can leave on an expedition: stationed, not captured / dispatched, not the chancellor.
## memo: one list of invasions asks the same faction seat and the same source city many times (a seat lookup reads
## every officer of the faction), so the answers of one pass are kept in it. null = no memory.
static func free_officer_ids(main: Node, city_id: String, memo_variant: Variant = null) -> Array[String]:
	var memo: Dictionary = memo_variant if memo_variant is Dictionary else {}
	var key := "free:" + city_id
	if memo.has(key):
		return memo[key]
	var owner_id := _owner(main, city_id)
	var seat_key := "seat:" + owner_id
	if not memo.has(seat_key):
		memo[seat_key] = WorldMapAiOfficerTurn.chancellor_id(main, owner_id) if not owner_id.is_empty() else ""
	var seat := str(memo[seat_key])
	var result: Array[String] = []
	for hero_id_variant in main.call("_get_t03_eligible_city_hero_ids", city_id):
		var hero_id := str(hero_id_variant)
		if hero_id != seat and not WorldMapOfficerDispatch.is_busy(main, hero_id):
			result.append(hero_id)
	memo[key] = result
	return result


## The officers that go: the free ones in the city's own order, all but leave_officers of them.
static func expedition_officer_ids(main: Node, city_id: String, memo: Variant = null) -> Array[String]:
	var free := free_officer_ids(main, city_id, memo)
	return free.slice(0, maxi(0, free.size() - leave_officers()))


## Troops the city would send now: all but one, cut down to what its food carries and its officers can lead.
static func expedition_troops(main: Node, city_id: String, memo_variant: Variant = null) -> int:
	var memo: Dictionary = memo_variant if memo_variant is Dictionary else {}
	var key := "expedition:" + city_id
	if memo.has(key):
		return int(memo[key])
	var officers := expedition_officer_ids(main, city_id, memo)
	var troops := 0
	if not officers.is_empty():
		main.call("_ensure_city_supply_resource_defaults", city_id)
		var by_food := int(floor(float(int(main.call("_get_t03_city_food_total", city_id))) / maxf(0.000001, food_per_troop()))) if food_per_troop() > 0.0 else 2147483647
		var limit := mini(maxi(0, _troops(main, city_id) - 1), by_food)
		troops = int(main.call("_sum_troop_allocation", main.call("_build_command_limit_troop_allocation_for_heroes", officers, limit, city_id)))
	memo[key] = troops
	return troops


## Troops an expedition needs against a defence: ceil(defence x ratio).
static func expedition_needed(defender_troops: int) -> int:
	return maxi(1, int(ceil(float(maxi(0, defender_troops)) * strength_ratio() - 0.000001)))


static func _is_player_ally(main: Node, faction_id: String) -> bool:
	var alliances: Variant = _state(main).get("alliances", {})
	if not alliances is Dictionary or not (alliances as Dictionary).has(faction_id):
		return false
	var entry: Variant = (alliances as Dictionary).get(faction_id, {})
	return not entry is Dictionary or int((entry as Dictionary).get("turns_remaining", 1)) > 0


## "" when attacker_city may invade defender_city now, else the first rule it fails (REASON_*).
static func block_reason(main: Node, attacker_city_id: String, defender_city_id: String, memo_variant: Variant = null) -> String:
	var memo: Dictionary = memo_variant if memo_variant is Dictionary else {}
	if main == null or attacker_city_id.is_empty() or defender_city_id.is_empty() or attacker_city_id == defender_city_id:
		return REASON_PAIR
	if not bool(main.call("_has_city_for_battle_context", attacker_city_id)) or not bool(main.call("_has_city_for_battle_context", defender_city_id)):
		return REASON_PAIR
	var attacker_owner := _owner(main, attacker_city_id)
	var defender_owner := _owner(main, defender_city_id)
	var player := str(main.call("_get_current_player_faction_id"))
	if attacker_owner.is_empty() or attacker_owner == player or attacker_owner == defender_owner:
		return REASON_PAIR
	if not (main.call("_get_city_neighbors_mvp", attacker_city_id) as Array).has(defender_city_id):
		return REASON_PAIR
	if bool(main.call("_is_t03_faction_defeated", attacker_owner)):
		return REASON_PAIR
	if defender_owner == player and _is_player_ally(main, attacker_owner):
		return REASON_ALLY
	if not defender_owner.is_empty() and ScenarioGoal.truce(_state(main)):
		return REASON_TRUCE
	var source_troops := _troops(main, attacker_city_id)
	if source_troops < min_source_troops():
		return REASON_TROOPS
	if not has_strength(source_troops, defence_of(main, defender_city_id)):
		return REASON_RATIO
	if not has_officers(free_officer_ids(main, attacker_city_id, memo).size()):
		return REASON_OFFICERS
	if not defender_owner.is_empty() and (main.call("_get_t03_eligible_city_hero_ids", defender_city_id) as Array).is_empty():
		return REASON_DEFENDER
	var deployable := expedition_troops(main, attacker_city_id, memo)
	if int(main.call("_get_city_supply_resource_amount", attacker_city_id, "gold")) < min_gold():
		return REASON_GOLD
	if deployable < expedition_needed(defence_of(main, defender_city_id)):
		return REASON_FOOD
	if not bool((main.call("_ensure_t03_transaction_service").build_expedition_cargo_plan(attacker_city_id, deployable) as Dictionary).get("ok", false)):
		return REASON_CARGO
	return REASON_OK


static func is_pair_eligible(main: Node, attacker_city_id: String, defender_city_id: String, memo: Variant = null) -> bool:
	return block_reason(main, attacker_city_id, defender_city_id, memo).is_empty()


static func _candidate(main: Node, attacker_city_id: String, defender_city_id: String) -> Dictionary:
	var source_troops := _troops(main, attacker_city_id)
	var defence := defence_of(main, defender_city_id)
	return {
		"attacker_city_id": attacker_city_id, "defender_city_id": defender_city_id,
		"attacker_owner": _owner(main, attacker_city_id), "defender_owner": _owner(main, defender_city_id),
		"source_troops": source_troops, "defence": defence, "ratio": target_ratio(source_troops, defence),
		"empty": WorldMapEmptyCityMilitia.is_militia_city(main, defender_city_id), "score": 0,
	}


## The one invasion a faction would start now: its best eligible (source, target). {} = none.
static func pick_for_faction(main: Node, faction_id: String, memo_variant: Variant = null) -> Dictionary:
	var memo: Dictionary = memo_variant if memo_variant is Dictionary else {}
	var best := {}
	for attacker_city_variant in main.call("_get_enemy_owned_city_ids_for_faction", faction_id):
		var attacker_city_id := str(attacker_city_variant)
		if _troops(main, attacker_city_id) < min_source_troops():
			continue
		for defender_city_variant in main.call("_get_city_neighbors_mvp", attacker_city_id):
			var defender_city_id := str(defender_city_variant)
			if not is_pair_eligible(main, attacker_city_id, defender_city_id, memo):
				continue
			var candidate := _candidate(main, attacker_city_id, defender_city_id)
			if best.is_empty() or is_better(candidate, best):
				best = candidate
	return best


## Every invasion that would start on this turn, one a faction at most, in faction order. No turn-number gate here.
static func invasion_pairs(main: Node) -> Array[Dictionary]:
	var pairs: Array[Dictionary] = []
	if main == null or per_faction_per_turn() <= 0:
		return pairs
	var memo := {}
	for faction_variant in main.call("_get_enemy_faction_ids_for_turn_mvp"):
		var pick := pick_for_faction(main, str(faction_variant), memo)
		if not pick.is_empty():
			pairs.append(pick)
	return pairs


static func last_result(main: Node) -> Dictionary:
	var saved: Variant = _state(main).get(RESULT_KEY, {}) if main != null else {}
	return saved if saved is Dictionary else {}


## The invasion step of one enemy turn. Returns the event the turn controller shows: the pending defence event when a
## player city is invaded, else the last automatic one ("resolved_automatically"), {} when nothing happened.
## roll_value < 0 = roll here; the turn has no invasion when the roll is not below turn_chance.
## only_index >= 0 (tests): just that pair of the turn's list.
static func run_turn(main: Node, roll_value: float = -1.0, only_index: int = -1) -> Dictionary:
	var state := _state(main)
	var turn_number := maxi(1, int(state.get("turn_number", 1)))
	var summary := {"turn": turn_number, "planned": 0, "automatic": [], "player_event": {}, "skipped": [], "reports_shown": 0, "reports_folded": 0}
	if is_peace_turn(turn_number) and ScenarioGoal.war_from(state) != 1: # 1 = the player chose war from the first turn
		summary["peace"] = true
		state[RESULT_KEY] = summary
		return {}
	if (roll_value if roll_value >= 0.0 else randf()) >= turn_chance():
		summary["no_roll"] = true
		state[RESULT_KEY] = summary
		return {}
	var pairs := invasion_pairs(main)
	if only_index >= 0:
		pairs = pairs.slice(clampi(only_index, 0, maxi(0, pairs.size() - 1)), clampi(only_index, 0, maxi(0, pairs.size() - 1)) + 1) if not pairs.is_empty() else pairs
	summary["planned"] = pairs.size()
	var reports_before := _report_ids(state)
	var player := str(main.call("_get_current_player_faction_id"))
	var player_pairs: Array[Dictionary] = []
	var last_event := {}
	for pair in pairs:
		var attacker_city_id := str(pair.attacker_city_id)
		var defender_city_id := str(pair.defender_city_id)
		# an earlier battle of this turn may have changed the world
		if not is_pair_eligible(main, attacker_city_id, defender_city_id):
			(summary.skipped as Array).append({"attacker_city_id": attacker_city_id, "defender_city_id": defender_city_id, "reason": block_reason(main, attacker_city_id, defender_city_id)})
			continue
		if _owner(main, defender_city_id) == player:
			player_pairs.append(pair)
			continue
		var event: Dictionary = main.call("_create_pending_invasion_event_mvp", attacker_city_id, defender_city_id)
		if event.is_empty():
			continue
		var result := _resolve_automatic(main, event)
		if result.is_empty():
			(summary.skipped as Array).append({"attacker_city_id": attacker_city_id, "defender_city_id": defender_city_id, "reason": "transaction"})
			continue
		event["resolved_automatically"] = true
		event["result_id"] = str(result.get("result_id", ""))
		(summary.automatic as Array).append({
			"attacker_city_id": attacker_city_id, "defender_city_id": defender_city_id,
			"attacker_owner": str(pair.attacker_owner), "defender_owner": str(pair.defender_owner),
			"winner": str(result.get("winner_side", result.get("winner", ""))), "result_id": str(result.get("result_id", "")),
		})
		last_event = event
	_fold_reports(main, reports_before, summary)
	# the automatic battles clear the pending slot, so the player's defence event is made last (one slot, one a turn)
	for pair in player_pairs:
		if bool(main.call("_has_pending_invasion_event_mvp")) or not is_pair_eligible(main, str(pair.attacker_city_id), str(pair.defender_city_id)):
			(summary.skipped as Array).append({"attacker_city_id": str(pair.attacker_city_id), "defender_city_id": str(pair.defender_city_id), "reason": "player_slot"})
			continue
		var player_event: Dictionary = main.call("_create_pending_invasion_event_mvp", str(pair.attacker_city_id), str(pair.defender_city_id))
		if not player_event.is_empty():
			player_event["attacker_troop_limit"] = expedition_troops(main, str(pair.attacker_city_id))
			summary["player_event"] = {"attacker_city_id": str(pair.attacker_city_id), "defender_city_id": str(pair.defender_city_id), "attacker_owner": str(pair.attacker_owner)}
			last_event = player_event
	state[RESULT_KEY] = summary
	print("[AI_INVASION] turn=%d planned=%d automatic=%d player=%s skipped=%d reports=%d folded=%d" % [
		turn_number, int(summary.planned), (summary.automatic as Array).size(), str(not (summary.player_event as Dictionary).is_empty()),
		(summary.skipped as Array).size(), int(summary.reports_shown), int(summary.reports_folded)])
	return last_event


## The existing automatic resolution, with the expedition cut down to the officers that go (leave_officers stay).
static func _resolve_automatic(main: Node, event: Dictionary) -> Dictionary:
	var attacker_city_id := str(event.get("attacker_city_id", ""))
	var context: Dictionary = main.call("_build_battle_context_from_pending_invasion", event, "auto")
	if context.is_empty():
		return {}
	var officers := expedition_officer_ids(main, attacker_city_id)
	if officers.is_empty():
		return {}
	for key in ["attacker_main_hero_ids", "attacker_hero_ids"]:
		context[key] = officers.duplicate()
	context["attacker_support_hero_ids"] = []
	context["attacker_support_city_ids"] = []
	context["attacker_troop_limit"] = expedition_troops(main, attacker_city_id)
	var transaction: Dictionary = main.call("_ensure_t03_transaction_service").execute(event, context)
	if not bool(transaction.get("ok", false)):
		print("[AI_INVASION] %s -> %s refused: %s" % [attacker_city_id, str(event.get("defender_city_id", "")), str(transaction.get("error_code", ""))])
		return {}
	var result: Dictionary = transaction.get("battle_result", {})
	main.call("_finalize_t03_strategic_battle_result", result, transaction.get("settlement", {}), false)
	return result


static func _report_ids(state: Dictionary) -> Array[String]:
	var ids: Array[String] = []
	var queue: Variant = state.get(REPORT_QUEUE_KEY, [])
	if queue is Array:
		for report in queue:
			if report is Dictionary:
				ids.append(str((report as Dictionary).get("report_id", "")))
	return ids


## Of the reports this turn's automatic battles queued, max_reports_per_turn stay to be shown (a battle next to a
## player city first); the others are acknowledged, so the player is not walked through every war of the map.
static func _fold_reports(main: Node, reports_before: Array[String], summary: Dictionary) -> void:
	var state := _state(main)
	var queue_variant: Variant = state.get(REPORT_QUEUE_KEY, [])
	if not queue_variant is Array:
		return
	var kept: Array = []
	var fresh: Array = []
	for report in queue_variant:
		if report is Dictionary and not reports_before.has(str((report as Dictionary).get("report_id", ""))):
			fresh.append(report)
		else:
			kept.append(report)
	if fresh.is_empty():
		return
	var near: Array = []
	var far: Array = []
	for report in fresh:
		(near if _report_touches_player(main, report as Dictionary) else far).append(report)
	var ordered: Array = near + far
	var limit := max_reports_per_turn()
	var acknowledged: Array = (state.get(ACKNOWLEDGED_KEY, []) as Array).duplicate() if state.get(ACKNOWLEDGED_KEY, []) is Array else []
	for index in ordered.size():
		if index < limit:
			kept.append(ordered[index])
		else:
			acknowledged.append(str((ordered[index] as Dictionary).get("report_id", "")))
	state[REPORT_QUEUE_KEY] = kept
	state[ACKNOWLEDGED_KEY] = acknowledged
	summary["reports_shown"] = mini(limit, ordered.size())
	summary["reports_folded"] = maxi(0, ordered.size() - limit)


static func _report_touches_player(main: Node, report: Dictionary) -> bool:
	for key in ["attacker_city_id", "defender_city_id", "city_id", "target_city_id"]:
		var city_id := str(report.get(key, ""))
		if city_id.is_empty():
			continue
		for neighbor in main.call("_get_city_neighbors_mvp", city_id):
			if bool(main.call("_is_city_owned_by_player_mvp", str(neighbor))):
				return true
	return false


## One line for the turn status: "AI 침공 3건(점령 2)".
static func summary_text(result: Dictionary) -> String:
	var automatic: Array = result.get("automatic", []) if result.get("automatic", []) is Array else []
	if automatic.is_empty():
		return ""
	var captured := 0
	for entry in automatic:
		if entry is Dictionary and str((entry as Dictionary).get("winner", "")) == "attacker":
			captured += 1
	return "AI 침공 %d건(점령 %d)" % [automatic.size(), captured]
