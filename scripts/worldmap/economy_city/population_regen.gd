class_name WorldMapPopulationRegen
extends RefCounted

## Queue 79 (김작 12-08 17:20 "A로 가자. 인구 회복 규칙을 새로 만들어", Drive 323 → 326): a city's population grows back.
## At turn end, for every city (the player's, the AI's and the empty ones alike, one function):
##   gain = round(initial population x regen_rate x support multiplier)
##   support multiplier = support_base + 민심 / support_divisor   (민심 0 -> x0.5, 50 -> x1.0, 100 -> x1.5);
##                        a city without a 민심 value takes x1.0
##   cap  = round(initial population x (1 + the owner's "인구 정책" research bonus))
##   a city that conscripted on this turn (the player's 모병, the AI's reinforcement / 모병) gains nothing.
## An empty city starts with 1,000 people and grows back to 1,000 the same way. The tax level is not part of the rule.
## Numbers: data/worldmap/officer_actions_tuning.json "population" (임시값).
##
## The save: the city payload of the save does not carry the population (worldmap_main.gd writes a fixed key list), so
## this file keeps its own ledger in the player state, which is saved whole:
##   {initial: {city_id: people at the start}, current: {city_id: people now}, conscripted: {city_id: turn}, turn, gains}
## `current` is written on every change (conscription, turn end) and put back into the cities after a load.
## A save from before this queue has no ledger: the population the cities have then counts as the initial one.

const STATE_KEY := "population_regen"
const NO_SUPPORT := -1   # "this city has no 민심 value"


static func rule(key: String, fallback: float) -> float:
	return float(WorldMapOfficerDispatch.tuning_number("population", key, fallback))


static func regen_rate() -> float:
	return maxf(0.0, rule("regen_rate", 0.02))


static func support_multiplier(support: int) -> float:
	if support < 0:
		return 1.0
	return maxf(0.0, rule("support_base", 0.5) + float(clampi(support, 0, 100)) / maxf(1.0, rule("support_divisor", 100.0)))


static func cap_for(initial: int, research_bonus: float) -> int:
	return maxi(0, int(round(float(maxi(0, initial)) * (1.0 + maxf(0.0, research_bonus)))))


## What one turn end does to one city: {gain, cap, at_cap, conscripted, after}. Pure numbers, no world state.
static func plan_for(initial: int, population: int, support: int, research_bonus: float, conscripted: bool) -> Dictionary:
	var cap := cap_for(initial, research_bonus)
	var now := maxi(0, population)
	var gain := 0
	if not conscripted and now < cap:
		gain = mini(cap - now, maxi(0, int(round(float(maxi(0, initial)) * regen_rate() * support_multiplier(support)))))
	return {"gain": gain, "cap": cap, "at_cap": now >= cap, "conscripted": conscripted, "after": now + gain}


static func _player_state(worldmap: Node) -> Dictionary:
	var state: Variant = worldmap.get("_player_state") if worldmap != null else null
	return state if state is Dictionary else {}


static func _city(worldmap: Node, city_id: String) -> Dictionary:
	var city: Variant = worldmap.call("_get_city_hud_entry", city_id)
	return city if city is Dictionary else {}


static func _table(ledger_state: Dictionary, key: String) -> Dictionary:
	if not ledger_state.get(key) is Dictionary:
		ledger_state[key] = {}
	return ledger_state[key]


## The ledger, made when it is missing. Every city without an initial population takes the people it has now.
static func ledger(worldmap: Node) -> Dictionary:
	var state := _player_state(worldmap)
	if not state.get(STATE_KEY) is Dictionary:
		state[STATE_KEY] = {}
	var ledger_state: Dictionary = state[STATE_KEY]
	var initial := _table(ledger_state, "initial")
	var current := _table(ledger_state, "current")
	_table(ledger_state, "conscripted")
	for city_id_variant in (worldmap.get("CITY_HUD_DATA") as Dictionary).keys():
		var city_id := str(city_id_variant)
		if not initial.has(city_id):
			var people := maxi(0, int(_city(worldmap, city_id).get("population", 0)))
			initial[city_id] = people
			current[city_id] = people
	return ledger_state


## New game: the ledger starts again from the cities as they were placed.
static func start_new_game(worldmap: Node) -> void:
	_player_state(worldmap).erase(STATE_KEY)
	ledger(worldmap)


## After a load: the saved populations go back into the cities (the save's city payload has none).
## An old save (no ledger) changes nothing here; its ledger is made on first use from the cities as loaded.
static func restore_after_load(worldmap: Node) -> void:
	var saved: Variant = _player_state(worldmap).get(STATE_KEY)
	if not saved is Dictionary or not (saved as Dictionary).get("current") is Dictionary:
		return
	var current: Dictionary = (saved as Dictionary).current
	for city_id_variant in current.keys():
		var city_id := str(city_id_variant)
		var people := maxi(0, int(current[city_id]))
		if _city(worldmap, city_id).is_empty() or int(_city(worldmap, city_id).get("population", 0)) == people:
			continue
		var city: Dictionary = worldmap.call("_get_mutable_city_runtime_state", city_id)
		city["population"] = people


static func initial_population(worldmap: Node, city_id: String) -> int:
	return maxi(0, int((ledger(worldmap).initial as Dictionary).get(city_id, 0)))


static func _turn(worldmap: Node) -> int:
	return maxi(1, int(_player_state(worldmap).get("turn_number", 1)))


## A conscription took people from this city on the current turn (the player's 모병, the AI's reinforcement / 모병).
## Call it after the city's population was lowered; `population_before` seeds the ledger if this city is new to it.
static func note_conscript(worldmap: Node, city_id: String, population_before: int, population_after: int) -> void:
	if worldmap == null or city_id.is_empty() or population_after >= population_before:
		return
	var state := _player_state(worldmap)
	if not state.get(STATE_KEY) is Dictionary:
		state[STATE_KEY] = {}
	var initial := _table(state[STATE_KEY], "initial")
	if not initial.has(city_id):
		initial[city_id] = maxi(0, population_before)   # before ledger() reads the lowered population
	var ledger_state := ledger(worldmap)
	(ledger_state.current as Dictionary)[city_id] = maxi(0, population_after)
	(ledger_state.conscripted as Dictionary)[city_id] = _turn(worldmap)


static func conscripted_on(worldmap: Node, city_id: String, turn: int) -> bool:
	return int((ledger(worldmap).conscripted as Dictionary).get(city_id, 0)) == turn


## The owner's "인구 정책" research bonus (0.10 once researched). Only the player researches; an AI city has 0.
static func research_bonus(worldmap: Node, city_id: String) -> float:
	if not bool(worldmap.call("_is_city_owned_by_player_mvp", city_id)):
		return 0.0
	var modifier: Variant = worldmap.call("_get_national_domestic_economy_modifier_mvp")
	return maxf(0.0, float((modifier as Dictionary).get("population_growth_pct", 0.0))) if modifier is Dictionary else 0.0


## What the turn end of `turn` does to this city (plan_for with the city's own numbers).
static func city_plan(worldmap: Node, city_id: String, turn: int = 0) -> Dictionary:
	var city := _city(worldmap, city_id)
	var support := clampi(int(city.get("publicSupport", 0)), 0, 100) if city.has("publicSupport") else NO_SUPPORT
	return plan_for(initial_population(worldmap, city_id), int(city.get("population", 0)), support, research_bonus(worldmap, city_id),
		conscripted_on(worldmap, city_id, turn if turn > 0 else _turn(worldmap)))


## The city window text next to the population: "+600/턴", or "최대" at the cap.
static func label(worldmap: Node, city_id: String) -> String:
	var plan := city_plan(worldmap, city_id)
	return "최대" if bool(plan.at_cap) else "+%d/턴" % int(plan.gain)


## Turn end of `turn`: every city grows back. A second call on the same turn (a re-entered resolution after a load)
## changes nothing. Returns {turn, total, gains: {city_id: people gained}}.
static func apply_turn_end(worldmap: Node, turn: int) -> Dictionary:
	if worldmap == null or not worldmap.has_method("_get_mutable_city_runtime_state"):
		return {}
	var ledger_state := ledger(worldmap)
	if int(ledger_state.get("turn", 0)) == turn:
		return {"turn": turn, "total": 0, "gains": {}, "repeated": true}
	var current: Dictionary = ledger_state.current
	var gains := {}
	var total := 0
	for city_id_variant in (ledger_state.initial as Dictionary).keys():
		var city_id := str(city_id_variant)
		if _city(worldmap, city_id).is_empty():
			continue
		var plan := city_plan(worldmap, city_id, turn)
		if int(plan.gain) > 0:
			var city: Dictionary = worldmap.call("_get_mutable_city_runtime_state", city_id)
			city["population"] = int(plan.after)
			gains[city_id] = int(plan.gain)
			total += int(plan.gain)
		current[city_id] = int(plan.after)
	ledger_state["turn"] = turn
	ledger_state["gains"] = gains
	# only this turn's notes are ever read again
	var conscripted: Dictionary = ledger_state.conscripted
	for city_id in conscripted.keys():
		if int(conscripted[city_id]) <= turn:
			conscripted.erase(city_id)
	print("[POP_REGEN_79] turn=%d cities=%d population=+%d" % [turn, gains.size(), total])
	return {"turn": turn, "total": total, "gains": gains}
