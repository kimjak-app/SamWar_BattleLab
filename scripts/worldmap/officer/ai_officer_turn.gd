class_name WorldMapAiOfficerTurn
extends RefCounted

## Queue 74: AI factions use the officer commands of queues 68 - 72 (김작 "AI 세력도 같은 규칙", Drive 267).
## Once per turn, in the enemy turn, right after the existing AI step (reinforcement / follow-up), for every AI faction
## in the existing order:
##   1. 재상: an empty seat gets the faction's officer with the highest 지력. A seat the existing game already filled
##      (faction_chancellors, the aptitude seeding) counts as filled and is left alone.
##   2. 등용: in an own city with a ronin, when that city's gold >= gold cost x recruit_gold_factor, the city's free
##      officer with the highest 지력 + 정치 asks one ronin. Same chance, cost, waiting time and region rule as the
##      player's 등용 (WorldMapRecruit). The garrison cap: the AI keeps to it (recruit.ai_respect_garrison_cap 1,
##      queue 80), the player does not (recruit.respect_garrison_cap 0, queue 78). The answer is drawn at once (the AI has no "next turn" window).
##   3. 모병: where the existing AI reinforcement raised troops this turn, that city's free officer with the highest
##      지휘 + 무력 leads it: the raised troops become round(raised x score / score_divisor), the player's 모병 rule.
##      Without a free officer the existing reinforcement stays as it was.
##      Queue 76 (김작 12-08 11:16 "AI 모병도 플레이어와 똑같이 인구 감소"): every troop the AI raises this way, led by an
##      officer or not, takes population_per_troop (10) people from the city, through the player's own function
##      (WorldMapMilitaryController.conscript_by_population): only as many troops as the population allows.
##      The AI alone has a floor: a city below ai_conscript.min_population (임시 8,000) raises no troops that turn.
##      ai_conscript.redirect_when_blocked (임시 1): the faction then raises that turn's troops in its own city with
##      the most people instead (at or above the floor) - a newly taken empty city has 1,000 people, and the
##      existing reinforcement keeps choosing such a frontier city.
##   At most max_commands_per_turn officer commands per faction and turn, in the order above.
##   첩보 / 외교: the AI's existing rules are unchanged (they move no officer).
## The player's faction is never touched. Numbers: data/worldmap/officer_actions_tuning.json "ai" (임시).

const STATE_KEY := "ai_officer_turn"          # {turn, results, counts, summary}: the last AI officer step
const OFFICE_KEY := "ai_chancellor_office"    # {faction_id: hero_id}: seats this queue filled
const RNG_KEY := "ai_officer_rng"
const COMMAND_CHANCELLOR := "chancellor"
const COMMAND_RECRUIT := "recruit"
const COMMAND_CONSCRIPT := "conscript"


static func rule(key: String, fallback: float) -> float:
	return float(WorldMapOfficerDispatch.tuning_number("ai", key, fallback))


static func max_commands() -> int:
	return maxi(0, int(rule("max_commands_per_turn", 2.0)))


## Queue 76: an AI city below this population raises no troops (the player has no such floor).
static func min_population() -> int:
	return maxi(0, int(WorldMapOfficerDispatch.tuning_number("ai_conscript", "min_population", 8000.0)))


static func redirect_when_blocked() -> bool:
	return WorldMapOfficerDispatch.tuning_number("ai_conscript", "redirect_when_blocked", 1.0) > 0.0


## The faction's own city with the most people at or above the floor, `except_city_id` left out ("" = none).
static func most_populous_city(worldmap: Node, faction_id: String, except_city_id: String) -> String:
	var best_city := ""
	var best_population := -1
	for city_id_variant in worldmap.call("_get_enemy_owned_city_ids_for_faction", faction_id):
		var city_id := str(city_id_variant)
		if city_id == except_city_id:
			continue
		var population := maxi(0, int((worldmap.call("_get_city_hud_entry", city_id) as Dictionary).get("population", 0)))
		if population >= min_population() and population > best_population:
			best_city = city_id
			best_population = population
	return best_city


## Queue 80 (김작 12-08 19:01, Drive 327): the AI's 등용 keeps to the city's garrison cap; the player's does not
## (recruit.respect_garrison_cap 0 since queue 78).
static func ai_respects_garrison_cap() -> bool:
	return WorldMapRecruit.rule("ai_respect_garrison_cap", 1.0) > 0.0


static func recruit_gold_needed() -> int:
	return int(ceil(float(WorldMapRecruit.gold_cost()) * maxf(1.0, rule("recruit_gold_factor", 3.0))))


static func _state(worldmap: Node) -> Dictionary:
	var player_state: Variant = worldmap.get("_player_state") if worldmap != null else null
	return player_state if player_state is Dictionary else {}


static func last_result(worldmap: Node) -> Dictionary:
	var saved: Variant = _state(worldmap).get(STATE_KEY, {})
	return saved if saved is Dictionary else {}


static func offices(worldmap: Node) -> Dictionary:
	var saved: Variant = _state(worldmap).get(OFFICE_KEY, {})
	return saved if saved is Dictionary else {}


## The faction's officers who can act: stationed in an own city, not captured. [{hero_id, city_id, hero}]
static func officers(worldmap: Node, faction_id: String) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for city_id in worldmap.call("_get_enemy_owned_city_ids_for_faction", faction_id):
		for hero_id_variant in worldmap.call("_get_city_stationed_hero_ids_for_battle_context", city_id):
			var hero_id := str(hero_id_variant)
			if hero_id.is_empty() or bool(worldmap.call("_is_hero_captured_for_battle", hero_id)):
				continue
			var hero: Dictionary = worldmap.call("_get_hero_entry", hero_id)
			if not hero.is_empty():
				rows.append({"hero_id": hero_id, "city_id": str(city_id), "hero": hero})
	return rows


## Who sits as the faction's chancellor: the existing game's seat first, then the seat this queue filled. "" = empty.
static func chancellor_id(worldmap: Node, faction_id: String) -> String:
	var seeded := str(worldmap.call("_get_enemy_faction_chancellor_id", faction_id))
	if not seeded.is_empty():
		return seeded
	var hero_id := str(offices(worldmap).get(faction_id, ""))
	if hero_id.is_empty():
		return ""
	for row in officers(worldmap, faction_id):
		if str(row.hero_id) == hero_id:
			return hero_id
	return ""   # the officer left the faction (captured, city lost): the seat is empty again


## The best of `rows` by the sum of `fields`; ties go to the lower hero id. {} when rows is empty.
static func best(rows: Array[Dictionary], fields: Array) -> Dictionary:
	var top := {}
	var top_score := -1
	for row in rows:
		var score := 0
		for field in fields:
			score += WorldMapOfficerDispatch.stat(row.hero, str(field))
		if score > top_score or (score == top_score and str(row.hero_id) < str(top.get("hero_id", ""))):
			top = row.duplicate()
			top["score"] = score
			top_score = score
	return top


## The officers of one city who are free to be sent: not dispatched, not the chancellor.
static func free_officers(worldmap: Node, faction_id: String, city_id: String) -> Array[Dictionary]:
	var seat := chancellor_id(worldmap, faction_id)
	var rows: Array[Dictionary] = []
	for row in officers(worldmap, faction_id):
		if str(row.city_id) == city_id and str(row.hero_id) != seat and not WorldMapOfficerDispatch.is_busy(worldmap, str(row.hero_id)):
			rows.append(row)
	return rows


## The AI officer step of `turn`. A second call on the same turn returns the first call's result and changes nothing.
## Time: 46 factions a turn, so the step asks the existing game for the seats once, reads each faction's officers once,
## and writes the dispatch records and the city display once at the end (each of those costs 8 - 55 ms a call).
static func run(worldmap: Node, turn: int, enemy_turn_result: Dictionary) -> Dictionary:
	if worldmap == null or not worldmap.has_method("_get_enemy_faction_ids_for_turn_mvp"):
		return {}
	var saved := last_result(worldmap)
	if int(saved.get("turn", 0)) == turn:
		return saved
	var player_faction := str(worldmap.call("_get_current_player_faction_id"))
	var reinforced := {}
	for action in enemy_turn_result.get("actions", []):
		if action is Dictionary and str((action as Dictionary).get("action_id", "")) == "reinforce_city":
			reinforced[str((action as Dictionary).get("faction_id", ""))] = action
	worldmap.call("_ensure_faction_chancellors_seeded")
	var seeded: Variant = _state(worldmap).get("faction_chancellors", {})
	var step := {"sent": {}, "cities_changed": false, "population": []}
	var results: Array = []
	for faction_id_variant in worldmap.call("_get_enemy_faction_ids_for_turn_mvp"):
		var faction_id := str(faction_id_variant)
		if faction_id.is_empty() or faction_id == player_faction:
			continue
		var rows := officers(worldmap, faction_id)
		var seat := _seat_of(worldmap, faction_id, rows, seeded if seeded is Dictionary else {})
		var left := max_commands()
		for command in [COMMAND_CHANCELLOR, COMMAND_RECRUIT, COMMAND_CONSCRIPT]:
			# 모병 runs even with no command left: the reinforcement is then not led by an officer, but it still takes
			# the people it raises from the population (queue 76)
			if left <= 0 and command != COMMAND_CONSCRIPT:
				continue
			var row := {}
			match command:
				COMMAND_CHANCELLOR:
					row = _seat_chancellor(worldmap, faction_id, rows, seat)
					seat = str(row.get("officer_id", seat))
				COMMAND_RECRUIT: row = _recruit(worldmap, faction_id, turn, rows, seat, step)
				COMMAND_CONSCRIPT: row = _conscript(worldmap, faction_id, reinforced.get(faction_id, {}), rows, seat, step, left > 0)
			if not row.is_empty():
				row["faction_id"] = faction_id
				row["turn"] = turn
				results.append(row)
				left -= 1
	WorldMapOfficerDispatch.mark_busy(worldmap, step.sent)
	if bool(step.cities_changed):
		worldmap.call("_refresh_city_hud_data_bindings")
	var counts := {COMMAND_CHANCELLOR: 0, COMMAND_RECRUIT: 0, "recruit_joined": 0, COMMAND_CONSCRIPT: 0}
	for row in results:
		counts[str(row.command)] = int(counts.get(str(row.command), 0)) + 1
		if str(row.command) == COMMAND_RECRUIT and str(row.get("outcome", "")) == "joined":
			counts["recruit_joined"] = int(counts["recruit_joined"]) + 1
	var blocked := 0
	for row in step.population:
		if bool(row.get("blocked", false)):
			blocked += 1
	counts["conscript_blocked"] = blocked   # cities below the AI's population floor this turn (queue 76)
	var result := {"turn": turn, "results": results, "counts": counts, "summary": summary_text(counts), "population": step.population}
	_state(worldmap)[STATE_KEY] = result
	print("[AI_OFFICERS_74] turn=%d commands=%d %s" % [turn, results.size(), str(result.summary)])
	return result


## The seat inside one step: the existing game's seat (validated the existing way), then this queue's note.
static func _seat_of(worldmap: Node, faction_id: String, rows: Array[Dictionary], seeded: Dictionary) -> String:
	var hero_id := str(seeded.get(faction_id, ""))
	if not hero_id.is_empty() and bool(worldmap.call("_is_valid_faction_chancellor_candidate", faction_id, hero_id)):
		return hero_id
	hero_id = str(offices(worldmap).get(faction_id, ""))
	return hero_id if rows.any(func(row: Dictionary) -> bool: return str(row.hero_id) == hero_id) else ""


## The officers of one city free to be sent in this step: not dispatched, not sent earlier in this step, not the seat.
static func _free_in_step(worldmap: Node, rows: Array[Dictionary], city_id: String, seat: String, step: Dictionary) -> Array[Dictionary]:
	var free: Array[Dictionary] = []
	for row in rows:
		var hero_id := str(row.hero_id)
		if str(row.city_id) == city_id and hero_id != seat and not (step.sent as Dictionary).has(hero_id) and not WorldMapOfficerDispatch.is_busy(worldmap, hero_id):
			free.append(row)
	return free


## "AI 세력 장수 명령: 재상 3 · 등용 2(성공 1) · 모병 12"; "" when no faction used a command.
static func summary_text(counts: Dictionary) -> String:
	var parts: Array[String] = []
	if int(counts.get(COMMAND_CHANCELLOR, 0)) > 0:
		parts.append("재상 %d" % int(counts[COMMAND_CHANCELLOR]))
	if int(counts.get(COMMAND_RECRUIT, 0)) > 0:
		parts.append("등용 %d(성공 %d)" % [int(counts[COMMAND_RECRUIT]), int(counts.get("recruit_joined", 0))])
	if int(counts.get(COMMAND_CONSCRIPT, 0)) > 0:
		parts.append("모병 %d" % int(counts[COMMAND_CONSCRIPT]))
	return "" if parts.is_empty() else "AI 세력 장수 명령: %s" % " · ".join(parts)


static func _seat_chancellor(worldmap: Node, faction_id: String, rows: Array[Dictionary], seat: String) -> Dictionary:
	if not seat.is_empty():
		return {}
	var top := best(rows, ["intelligence"])
	if top.is_empty():
		return {}
	var seats := offices(worldmap).duplicate()
	seats[faction_id] = str(top.hero_id)
	_state(worldmap)[OFFICE_KEY] = seats
	return {"command": COMMAND_CHANCELLOR, "officer_id": str(top.hero_id), "city_id": str(top.city_id), "score": int(top.score)}


## Why this ronin cannot be asked from this AI city now ("" = can). The player's rules, without the ownership and
## national gold lines (the AI pays from the city's own gold), and with the AI's own garrison cap switch (queue 80).
static func recruit_block_reason(worldmap: Node, city_id: String, ronin_id: String) -> String:
	if WorldMapRonin.city_of(worldmap, ronin_id) != city_id:
		return "not_here"
	if not WorldMapRecruit.region_ok(city_id, ronin_id):
		return "region"
	if WorldMapRecruit.cooldown_left(worldmap, ronin_id) > 0:
		return "cooldown"
	if ai_respects_garrison_cap() and (worldmap.call("_get_city_stationed_hero_ids_for_battle_context", city_id) as Array).size() >= WorldMapRecruit.garrison_cap(city_id):
		return "garrison_full"
	if int(worldmap.call("_get_city_supply_resource_amount", city_id, "gold")) < recruit_gold_needed():
		return "gold"
	return ""


static func _recruit(worldmap: Node, faction_id: String, turn: int, rows: Array[Dictionary], seat: String, step: Dictionary) -> Dictionary:
	for city_id_variant in worldmap.call("_get_enemy_owned_city_ids_for_faction", faction_id):
		var city_id := str(city_id_variant)
		var ronin_ids := WorldMapRonin.ids_in_city(worldmap, city_id)
		if ronin_ids.is_empty():
			continue
		var officer := best(_free_in_step(worldmap, rows, city_id, seat, step), ["intelligence", "politics"])
		if officer.is_empty():
			continue
		for ronin_id in ronin_ids:
			if not recruit_block_reason(worldmap, city_id, ronin_id).is_empty():
				continue
			if not _pay_city_gold(worldmap, city_id, WorldMapRecruit.gold_cost()):
				continue
			step.sent[str(officer.hero_id)] = COMMAND_RECRUIT
			step.cities_changed = true
			var chance := WorldMapRecruit.chance_for(officer.hero)
			var roll := _roll(worldmap)
			var hero := HeroDefinitionRegistry.get_hero(ronin_id)
			var row := {"command": COMMAND_RECRUIT, "officer_id": str(officer.hero_id), "city_id": city_id, "score": int(officer.score), "ronin_id": ronin_id,
				"name": str(hero.get("display_name", hero.get("name", ronin_id))), "chance": chance, "roll": roll, "gold_paid": WorldMapRecruit.gold_cost(), "outcome": "failed"}
			if roll < chance and bool(worldmap.call("_apply_battle_settlement_hero_faction", ronin_id, faction_id, city_id, "", "")):
				WorldMapRonin.state(worldmap).erase(ronin_id)
				row.outcome = "joined"
			else:
				var table: Variant = _state(worldmap).get(WorldMapRecruit.COOLDOWN_KEY, {})
				var cooldown: Dictionary = (table as Dictionary).duplicate() if table is Dictionary else {}
				cooldown[ronin_id] = turn + 1 + WorldMapRecruit.fail_cooldown_turns()
				_state(worldmap)[WorldMapRecruit.COOLDOWN_KEY] = cooldown
			return row
	return {}


## The troops the existing AI reinforcement raised in `action.city_id` this turn, settled the player's way:
## an officer (when one is free and the faction has a command left) scales them, the population pays for them.
## Returns the officer command row, {} when no officer led it. Every settled city adds a row to step.population:
## {faction_id, city_id, blocked, amount, population_before, population_after}.
static func _conscript(worldmap: Node, faction_id: String, action: Dictionary, rows: Array[Dictionary], seat: String, step: Dictionary, may_send_officer: bool = true) -> Dictionary:
	var city_id := str(action.get("city_id", ""))
	var base := int(action.get("delta", 0))
	if city_id.is_empty() or base <= 0:
		return {}
	var before := int(action.get("before_troops", 0))
	var city: Dictionary = worldmap.call("_get_mutable_city_runtime_state", city_id)
	if city.is_empty():
		return {}
	var population := maxi(0, int(city.get("population", 0)))
	if population < min_population():
		city["troops"] = before   # below the AI's floor: no troops are raised here this turn
		step.cities_changed = true
		var other := most_populous_city(worldmap, faction_id, city_id) if redirect_when_blocked() and not bool(action.get("redirected", false)) else ""
		(step.population as Array).append({"faction_id": faction_id, "city_id": city_id, "blocked": true, "redirected_to": other, "amount": 0, "population_before": population, "population_after": population})
		if other.is_empty():
			return {}
		return _conscript(worldmap, faction_id, {"city_id": other, "delta": base, "before_troops": int(worldmap.call("_get_city_troops_for_battle_context", other)), "redirected": true}, rows, seat, step, may_send_officer)
	var officer := best(_free_in_step(worldmap, rows, city_id, seat, step), ["leadership", "martial"]) if may_send_officer else {}
	var wanted := WorldMapMilitaryController.get_recruit_amount_for_score(base, int(officer.score)) if not officer.is_empty() else base
	var people := WorldMapMilitaryController.conscript_by_population(wanted, population)
	city["troops"] = maxi(0, int(worldmap.call("_clamp_invasion_troops", before + int(people.amount))))
	var after := int(city["troops"])
	var raised := maxi(0, after - before)
	city["population"] = maxi(0, population - raised * WorldMapMilitaryController.get_population_per_troop())
	WorldMapPopulationRegen.note_conscript(worldmap, city_id, population, int(city["population"]))   # Queue 79: no regrowth on a 모병 turn
	step.cities_changed = true
	(step.population as Array).append({"faction_id": faction_id, "city_id": city_id, "blocked": false, "amount": raised, "population_before": population, "population_after": int(city["population"])})
	if officer.is_empty():
		return {}
	step.sent[str(officer.hero_id)] = COMMAND_CONSCRIPT
	return {"command": COMMAND_CONSCRIPT, "officer_id": str(officer.hero_id), "city_id": city_id, "score": int(officer.score), "base_amount": base, "amount": raised, "before_troops": before, "after_troops": after,
		"population_before": population, "population_after": int(city["population"])}


static func _pay_city_gold(worldmap: Node, city_id: String, amount: int) -> bool:
	if int(worldmap.call("_get_city_supply_resource_amount", city_id, "gold")) < amount:
		return false
	var city: Dictionary = worldmap.call("_get_mutable_city_runtime_state", city_id)
	var stock: Variant = city.get("resource_stock", {})
	if not stock is Dictionary:
		return false
	(stock as Dictionary)["gold"] = int((stock as Dictionary).get("gold", 0)) - amount
	return true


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
