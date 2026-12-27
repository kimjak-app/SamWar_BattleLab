extends RefCounted
## What the player brings to the defence of a city besides its own garrison (김작 2026-12-27 09:26): commanders and soldiers of
## his neighbouring cities, and the food he picks. The helpers march in when he confirms, so everything after that sees one
## garrison; whoever is left goes home once the battle is settled. Food he does not take stays in the granary.
## The orders live in the pending invasion ("helpers", "defence_food"), then in the battle's context and its result.
const Router = preload("res://scripts/battle3d/battle3d_battlefield_router.gd")
const UiText = preload("res://scripts/worldmap/ui/worldmap_ui_text.gd")
const MAX_COMMANDERS := 5
const ALL_FOOD := "all"


## The deployment's payload with the commanders the neighbours can send, each marked with his home, and the three foods.
static func with_helpers(world: Node, payload: Dictionary) -> Dictionary:
	var next := payload.duplicate(true)
	var city := str(payload.get("source_city_id", ""))
	for food in ["rice", "barley", "seafood"]: next[food + "_available"] = int(world.call("_get_city_supply_resource_amount", city, food))
	var helpers := []
	for id in neighbours(world, city):
		var spare := int(world.call("_get_city_troops_for_battle_context", id)) - 1
		for hero in world.call("_get_deployable_player_heroes_for_city", id):
			var guest: Dictionary = hero.duplicate(true)
			guest["home_city_id"] = id
			guest["home_city_name"] = str(world.call("_format_city_name_by_id", id, ""))
			guest["home_spare_troops"] = spare
			guest["command_limit"] = _limit(world, str(hero.hero_id), city)
			helpers.append(guest)
	next["helpers"] = helpers
	return next


## Own cities one road or sea route away that can spare at least one soldier.
static func neighbours(world: Node, city: String) -> Array:
	return Array(world.call("_get_city_neighbors_mvp", city)).filter(func(id): return bool(world.call("_is_city_owned_by_player_mvp", id)) and int(world.call("_get_city_troops_for_battle_context", id)) > 1)


## Checks the order, lets the helpers march in, then asks the worldmap's own check of the whole garrison. Refused, they go back.
static func validate(world: Node, deployment: Dictionary) -> Dictionary:
	var event: Dictionary = world.call("_get_pending_invasion_event_mvp")
	recall(world)
	event.erase("defence_food")
	var city := str(event.get("defender_city_id", ""))
	if (deployment.get("selected_hero_ids", []) as Array).size() > MAX_COMMANDERS: return {"ok": false, "message": "한 번에 %d명까지 나갈 수 있습니다." % MAX_COMMANDERS}
	var homes: Dictionary = deployment.get("helper_homes", {})
	var troops: Dictionary = deployment.get("defender_troop_allocation", {})
	var open := neighbours(world, city)
	var asked := {}
	for id in homes:
		if not (deployment.get("selected_hero_ids", []) as Array).has(id): return {"ok": false, "message": "지원군으로 부를 수 없는 장수가 있습니다."}
		var home := str(homes[id])
		var count := int(troops.get(id, 0))
		asked[home] = int(asked.get(home, 0)) + count
		if not open.has(home) or not (world.call("_get_available_player_attack_main_hero_ids", home) as Array).has(id): return {"ok": false, "message": "지원군으로 부를 수 없는 장수가 있습니다."}
		if count <= 0 or count > _limit(world, id, city): return {"ok": false, "message": "지원군의 병력을 확인하십시오."}
		if int(asked[home]) >= int(world.call("_get_city_troops_for_battle_context", home)): return {"ok": false, "message": "이웃 성에도 병력을 1명은 남겨야 합니다."}
	var marched := []
	for id in homes:
		_march(world, str(id), str(homes[id]), city, int(troops[id]))
		marched.append({"hero_id": str(id), "home": str(homes[id]), "troops": int(troops[id])})
	if not marched.is_empty(): event["helpers"] = marched
	var food := str(deployment.get("defence_food_type", ALL_FOOD))
	if food != ALL_FOOD: event["defence_food"] = {"type": food, "amount": maxi(0, int(deployment.get("defence_food_amount", 0)))}
	var verdict: Dictionary = world.call("_validate_defense_deployment", deployment)
	if not bool(verdict.get("ok", false)): recall(world)
	return verdict


## Helpers who marched in for a battle that did not come about go home with every soldier.
static func recall(world: Node) -> void:
	var event: Dictionary = world.call("_get_pending_invasion_event_mvp")
	for helper in event.get("helpers", []): _march(world, helper.hero_id, str(event.get("defender_city_id", "")), helper.home, int(helper.troops))
	event.erase("helpers")


## Soldiers of helpers standing in a city that waits for the pending invasion.
static func marched_in(world: Node, city: String) -> int:
	var event: Variant = world.call("_get_pending_invasion_event_mvp")
	if not event is Dictionary or str(event.get("defender_city_id", "")) != city: return 0
	return (event.get("helpers", []) as Array).reduce(func(sum, helper): return sum + int(helper.troops), 0)


## The battle's context: only the chosen food goes along ("defence_kept" is what stays), and who has to go home.
static func equip(context: Dictionary, event: Dictionary) -> Dictionary:
	if context.is_empty(): return context
	var next := context.duplicate(true)
	if event.has("helpers"): next["defence_helpers"] = event.helpers.duplicate(true)
	var pick: Dictionary = event.get("defence_food", {})
	if pick.is_empty() or Router.profile_for(next) == "": return next # only the 3D battle gives the kept food back
	var kept: Dictionary = next.get("defender_food_stock", {}).duplicate(true)
	var taken := {}
	for food in kept: taken[food] = mini(int(pick.amount), int(kept[food])) if food == pick.type else 0
	for food in kept: kept[food] = int(kept[food]) - int(taken[food])
	next["defender_food_stock"] = taken
	next["defender_food_type"] = str(pick.type)
	next["defender_food_amount"] = int(taken.get(pick.type, 0))
	next["defence_kept"] = kept
	return next


## Written into the battle's result by the 3D battle, before the worldmap settles it.
static func mark_result(result: Dictionary, context: Dictionary) -> void:
	if context.has("defence_helpers"): result["defence_helpers"] = context.defence_helpers.duplicate(true)
	if not context.has("defence_kept") or result.has("defence_kept"): return
	result["defence_kept"] = context.defence_kept.duplicate(true)
	var left: Dictionary = result.get("defender_remaining_food_stock", {}).duplicate(true)
	for food in context.defence_kept: left[food] = int(left.get(food, 0)) + int(context.defence_kept[food])
	result["defender_remaining_food_stock"] = left


## After the settlement: helpers still free go home, each with his share of the healthy soldiers. The wounded stay where they are
## treated. A home lost meanwhile: he stays.
static func close(world: Node, result: Dictionary, report: Dictionary) -> Dictionary:
	report = _spoken(world, result, report)
	var helpers: Array = result.get("defence_helpers", [])
	if helpers.is_empty() or bool(result.get("helpers_home", false)): return report
	result["helpers_home"] = true
	var weights := {}
	var sum := 0
	var sent: Dictionary = result.get("defender_troop_allocation", {})
	var fates: Dictionary = result.get("defender_hero_outcomes", {})
	for id in sent:
		weights[id] = int((fates[id] as Dictionary).get("current_troops", 0)) if fates.get(id) is Dictionary else int(sent[id])
		sum += int(weights[id])
	var healthy := maxi(0, int(result.get("defender_healthy_survivors", 0)))
	var next := report.duplicate(true)
	var lines := Array(next.get("lines", []))
	for helper in helpers:
		var id := str(helper.hero_id)
		var hero: Dictionary = world.call("_get_hero_entry", id)
		var now := str(hero.get("current_city_id", hero.get("city_id", "")))
		if now == "" or now == str(helper.home) or not bool(world.call("_is_city_owned_by_player_mvp", str(helper.home))): continue
		if not (world.call("_get_available_player_attack_main_hero_ids", now) as Array).has(id) or not bool(world.call("_is_city_owned_by_player_mvp", now)): continue
		var share := 0 if sum <= 0 else floori(float(healthy) * int(weights.get(id, 0)) / sum)
		share = mini(share, int(world.call("_get_city_troops_for_battle_context", now)))
		_march(world, id, now, str(helper.home), share)
		var name := str(hero.get("name", id))
		var home := str(world.call("_format_city_name_by_id", str(helper.home), ""))
		lines.append("%s%s 병력 %d명과 함께 %s%s 돌아갔습니다." % [name, UiText.particle(name, "이", "가"), share, home, _towards(home)] if share > 0 else "%s%s 홀로 %s%s 돌아갔습니다." % [name, UiText.particle(name, "이", "가"), home, _towards(home)])
	next["lines"] = lines
	world.call("_rebuild_occupation_runtime_indexes_mvp")
	world.call("_refresh_city_hud_data_bindings")
	return next


## "사비을" -> "사비를", whoever fought and whoever led.
static func _spoken(world: Node, result: Dictionary, report: Dictionary) -> Dictionary:
	var city := str(world.call("_format_city_name_by_id", str(result.get("defender_city_id", "")), ""))
	if city == "" or report.is_empty(): return report
	var next := report.duplicate(true)
	var fit := func(text: String) -> String: return text.replace(city + "을 ", city + UiText.particle(city, "을", "를") + " ")
	next["title"] = fit.call(str(report.get("title", "")))
	next["lines"] = Array(report.get("lines", [])).map(fit)
	return next


static func _march(world: Node, hero: String, from: String, to: String, troops: int) -> void:
	world.call("_set_city_runtime_troops", from, maxi(0, int(world.call("_get_city_troops_for_battle_context", from)) - troops))
	world.call("_set_city_runtime_troops", to, int(world.call("_get_city_troops_for_battle_context", to)) + troops)
	world.call("_apply_battle_settlement_move_hero", hero, to)


static func _towards(place: String) -> String:
	return "로" if place != "" and (place.unicode_at(place.length() - 1) - 0xAC00) % 28 == 8 else UiText.particle(place, "으로", "로")


static func _limit(world: Node, hero: String, city: String) -> int:
	return int(world.call("_get_hero_command_limit_for_city_mvp", world.call("_get_hero_entry", hero), city))
