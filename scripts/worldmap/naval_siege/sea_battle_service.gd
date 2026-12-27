extends RefCounted
## The battle at sea before a landing (김작 2026-12-26 19:53, 12-27 07:35). A direct attack over a sea route on a nation's city
## is first fought on the sea between the two; won, that sea is the winner's until somebody beats him on it (김작 07:41: no fleet stays
## there, each side sends what it needs when the other comes) and from the next turn his attacks over it land at once.
## How much of the garrison sails is the defending commander's own choice, never a fixed share. worldmap_main.gd only calls
## Over his own sea a general of the sea, or a hot-headed one, still meets the landing off the harbour once ("포구 막기", 07:48).
## An enemy who comes over the sea is met where the player says ("defence" of the pending invasion): on the sea, off the harbour,
## or at the castle.
## prepare / settle / block_reason; the seas held are its player state's "held_seas": {"city|city": {"owner", "from", "port_beaten"}}.
const Router = preload("res://scripts/battle3d/battle3d_battlefield_router.gd")
const HeroData = preload("res://scripts/battle3d/battle3d_hero_data_reader.gd")
const UiText = preload("res://scripts/worldmap/ui/worldmap_ui_text.gd")
const SEAS := "held_seas"
const MIN_CREW := 20 # soldiers a ship puts to sea with
const SEA_MIND := 1.0 # hero data battle_multipliers.naval / .land: from here a general of the sea
const LAND_MIND := 0.75 # below: a general of the land
const SHARES := {"sea": 0.75, "even": 0.5, "land": 0.25}
const HOT := 20 # martial above intelligence by this much: sails out whatever the odds
const WISE := 85 # intelligence from here: weighs the two armies first


## The attack's context, with the fleets when it is to be fought at sea first. `militia`: nobody's city has no ships.
static func prepare(context: Dictionary, state: Dictionary, militia: bool) -> Dictionary:
	var next := context.duplicate(true)
	next["sea_battle"] = true
	if militia or not Router.sea_battle(next) or Router.profile_for(next) == "": return context # a road has no fleet: nothing of a land attack changes
	var source := str(context.get("source_city_id", ""))
	var target := str(context.get("target_city_id", ""))
	if holds(state, str(context.get("attacker_faction_id", "")), source, target):
		if bool(_sea(state, source, target).get("port_beaten", false)) or not blocks_port(chief_of(context)): return context
		next["sea_port"] = true
	var plan := fleet_plan(context)
	next["sea_note"] = plan.note
	if plan.crews.is_empty():
		next.erase("sea_battle")
		next.erase("sea_port")
		return next
	var ids: Array = plan.crews.keys()
	var total := 0
	var heroes := []
	for id in ids:
		total += int(plan.crews[id])
		for hero in context.get("defender_heroes", []):
			if str(hero.get("hero_id", "")) != str(id): continue
			var aboard: Dictionary = hero.duplicate(true)
			for key in ["troops", "troop_count", "allocated_troops", "initial_allocated_troops", "max_troops"]: aboard[key] = int(plan.crews[id])
			heroes.append(aboard)
	if next.has("sea_port"): next["sea_note"] = "%s, 상륙하기 전에 포구 앞에서 막아섰다" % _name(context, chief_of(context))
	next["defender_heroes"] = heroes
	for key in ["defender_hero_ids", "defender_general_ids", "defender_main_hero_ids"]: next[key] = ids.duplicate()
	next["defender_support_hero_ids"] = []
	next["defender_support_city_ids"] = []
	next["defender_governor_id"] = str(ids[0])
	for key in ["defender_troop_allocation", "defender_troop_composition"]: next[key] = plan.crews.duplicate()
	next["sea_ashore"] = maxi(0, int(context.get("defender_troops", 0)) - total)
	for key in ["defender_troops", "defender_initial_healthy_troops", "defender_total_allocated_troops"]: next[key] = total
	return next


static func comes_by_sea(event: Dictionary) -> bool:
	return Router.comes_by_sea(event)


## The defence battle's context, at sea or off the harbour when the player chose so.
static func prepare_defence(context: Dictionary, event: Dictionary) -> Dictionary:
	var place := str(event.get("defence", "castle"))
	if place == "castle" or context.is_empty(): return context
	var next := context.duplicate(true)
	next["sea_battle"] = true
	if place == "port": next["sea_port"] = true
	return next if Router.profile_for(next) != "" else context


## After an invasion of one of the player's cities, led by him or left to his officers: who holds the sea now, and the words
## for a battle at sea. Called where the report is made, the one step both ways share; calling it again changes nothing.
static func close_defence(result: Dictionary, state: Dictionary, report: Dictionary) -> Dictionary:
	if str(result.get("player_side", "")) != "defender": return report
	report = report.duplicate(true)
	var city := str(result.get("defender_city_name", ""))
	if city != "": # "사비을" -> "사비를"
		var spoken := func(text: String) -> String: return text.replace(city + "을", city + UiText.particle(city, "을", "를"))
		report["title"] = spoken.call(str(report.get("title", "")))
		report["lines"] = Array(report.get("lines", [])).map(spoken)
	settle(result, state)
	if not bool(result.get("sea_battle", false)):
		if str(result.get("winner_side", result.get("winner", ""))) == "attacker" and Router.comes_by_sea(result):
			var seas: Dictionary = state.get(SEAS, {}).duplicate(true) if state.get(SEAS) is Dictionary else {}
			seas[sea_key(str(result.get("attacker_city_id", "")), str(result.get("defender_city_id", "")))] = {"owner": str(result.get("attacker_owner", "")), "from": maxi(1, int(state.get("turn_number", 1)))}
			state[SEAS] = seas # he crossed it and took the city
		return report
	var next := report.duplicate(true)
	var lost := bool(result.get("sea_won", false))
	var port := bool(result.get("sea_port", false))
	next["title"] = ("포구 앞에서 밀려났습니다" if port else "바다를 빼앗겼습니다") if lost else ("포구를 지켜냈습니다" if port else "바다를 지켜냈습니다")
	var line := ("적이 이제 땅을 노립니다. 성에서 맞을 준비를 해야 합니다." if lost else "적은 땅을 밟지 못하고 돌아갔습니다.") if port else ("그 바다는 이제 적의 것입니다." if lost else "그 바다는 우리 것입니다.")
	next["lines"] = [line] + Array(report.get("lines", []))
	return next


## {"crews": {hero_id: soldiers}, "note": why}. The commander is the governor, or the best leader there.
static func fleet_plan(context: Dictionary) -> Dictionary:
	var generals := _generals(context)
	if generals.is_empty(): return {"crews": {}, "note": ""}
	var chief := chief_of(context)
	var garrison := maxi(0, int(context.get("defender_troops", 0)))
	var foe := maxi(1, int(context.get("attacker_troops", 0)))
	var name := _name(context, chief)
	var mind := mind_of(chief)
	var share: float = SHARES[mind]
	var note: String = {"sea": "%s, 바다에서 끝낼 작정으로 함대를 크게 띄웠다", "even": "%s, 병력을 나눠 바다와 성을 함께 지킨다", "land": "%s, 바다에는 적게 보내고 성에서 기다린다"}[mind] % name
	if _hot(chief):
		share += 0.2
		note = "%s, 앞뒤 재지 않고 배를 몰고 나왔다" % name
	elif _stat(chief, "intelligence") >= WISE:
		if garrison * share < foe * 0.6:
			share = 0.0 if mind != "sea" else share - 0.3
			note = ("%s, 바다에서는 진다고 보고 배를 묶어 둔 채 성문을 닫았다" if mind != "sea" else "%s, 불리한 바다에서 날랜 배만 내보냈다") % name
		elif garrison * share > foe * 1.3:
			share += 0.15
			note = "%s, 이길 싸움이라 보고 함대를 더 냈다" % name
	var crew := floori(garrison * clampf(share, 0.0, 0.9))
	if crew < MIN_CREW: return {"crews": {}, "note": note if share <= 0.0 else "%s, 띄울 배가 모자라 성에서 기다린다" % name}
	# The best at sea go, as many ships as the crews fill; the others hold the castle.
	generals.sort_custom(func(a, b): return _worth(a) > _worth(b) if _worth(a) != _worth(b) else a < b)
	var ships := clampi(ceili(generals.size() * share), 1, mini(generals.size(), maxi(1, crew / MIN_CREW)))
	var crews := {}
	var left := crew
	for index in generals.size(): # nobody leads more than his rank allows; what is over goes to one more ship
		if left <= 0 or (index >= ships and left < MIN_CREW): break
		var each := ceili(float(left) / maxi(1, ships - index))
		crews[generals[index]] = mini(each, _limit(context, generals[index]))
		left -= int(crews[generals[index]])
	return {"crews": crews, "note": note}


static func _generals(context: Dictionary) -> Array:
	return (context.get("defender_main_hero_ids", context.get("defender_hero_ids", [])) as Array).map(func(id): return str(id))


static func chief_of(context: Dictionary) -> String:
	var generals := _generals(context)
	var chief := str(context.get("defender_governor_id", ""))
	if generals.is_empty() or generals.has(chief): return chief
	chief = generals[0]
	for id in generals:
		if _stat(id, "leadership") > _stat(chief, "leadership"): chief = id
	return chief


static func blocks_port(chief: String) -> bool:
	return chief != "" and (mind_of(chief) == "sea" or _hot(chief))


static func _hot(id: String) -> bool:
	return _stat(id, "martial") - _stat(id, "intelligence") >= HOT


static func mind_of(id: String) -> String:
	var rates: Dictionary = HeroData.base_stats(HeroData.resolve_hero_id(id, id)).get("battle_multipliers", {})
	var rate := float(rates.get("naval", 1.0)) / maxf(0.1, float(rates.get("land", 1.0)))
	return "sea" if rate >= SEA_MIND else ("land" if rate < LAND_MIND else "even")


## After the settlement: who won at sea holds it. Won as the attacker, the landing is for the next turn; the defender who
## won keeps or takes it too.
static func settle(result: Dictionary, state: Dictionary) -> void:
	var key := sea_key(str(result.get("attacker_city_id", "")), str(result.get("defender_city_id", "")))
	if not bool(result.get("sea_battle", false)):
		if state.get(SEAS) is Dictionary and state[SEAS].get(key) is Dictionary: state[SEAS][key].erase("port_beaten") # the landing it opened is fought
		return
	var won := bool(result.get("sea_won", false))
	if not won and str(result.get("winner", "")) != "defender": return # broken off: the sea stays as it was
	var seas: Dictionary = (state.get(SEAS, {}) as Dictionary).duplicate(true) if state.get(SEAS) is Dictionary else {}
	if bool(result.get("sea_port", false)):
		if won and seas.get(key) is Dictionary: seas[key].merge({"from": maxi(1, int(state.get("turn_number", 1))) + 1, "port_beaten": true}, true)
		state[SEAS] = seas # lost off the harbour, the sea itself stays with its holder
		return
	seas[key] = {
		"owner": str(result.get("attacker_owner" if won else "defender_owner", "")), "from": maxi(1, int(state.get("turn_number", 1))) + (1 if won else 0)}
	state[SEAS] = seas


static func result_line(result: Dictionary, city: String) -> String:
	if bool(result.get("sea_port", false)): return "%s 포구를 막던 함대를 물리쳤습니다. 다음 턴부터 상륙할 수 있습니다." % city
	return "%s로 가는 바다는 이제 우리 바다입니다. 다음 턴부터 포구에 상륙할 수 있습니다." % city


static func sea_key(a: String, b: String) -> String:
	return "%s|%s" % ([a, b] if a < b else [b, a])


static func holder(state: Dictionary, a: String, b: String) -> String:
	return str(_sea(state, a, b).get("owner", ""))


static func holds(state: Dictionary, faction: String, a: String, b: String) -> bool:
	return faction != "" and holder(state, a, b) == faction and int(state.get("turn_number", 1)) >= int(_sea(state, a, b).get("from", 0))


## The turn in which the player won the sea: his landing is for the next one.
static func block_reason(state: Dictionary, source: String, target: String) -> String:
	var sea := _sea(state, source, target)
	if sea.is_empty() or str(sea.get("owner", "")) != str(state.get("player_faction_id", "")) or int(state.get("turn_number", 1)) >= int(sea.get("from", 0)): return ""
	return "함대가 방금 바다에서 이겼습니다. 포구 상륙은 다음 턴부터 할 수 있습니다."


static func _sea(state: Dictionary, a: String, b: String) -> Dictionary:
	var seas: Variant = state.get(SEAS, {})
	var key := sea_key(a, b)
	return seas[key] if seas is Dictionary and (seas as Dictionary).get(key) is Dictionary else {}


static func _stat(id: String, key: String) -> int:
	return int((HeroData.base_stats(HeroData.resolve_hero_id(id, id)).get("stats", {}) as Dictionary).get(key, 60))


static func _limit(context: Dictionary, id: String) -> int:
	for hero in context.get("defender_heroes", []):
		if str(hero.get("hero_id", "")) == id and int(hero.get("command_limit", 0)) > 0: return int(hero.command_limit)
	return 1 << 30


static func _worth(id: String) -> float:
	var rates: Dictionary = HeroData.base_stats(HeroData.resolve_hero_id(id, id)).get("battle_multipliers", {})
	return _stat(id, "leadership") * float(rates.get("naval", 1.0))


static func _name(context: Dictionary, id: String) -> String:
	for hero in context.get("defender_heroes", []):
		if str(hero.get("hero_id", "")) == id: return str(hero.get("display_name", id))
	return id
