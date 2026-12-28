extends RefCounted
## What a game is won with and when its wars begin (김작 2026-12-28). 천하쟁패: the three lands - 한반도, 중원, 왜 - under one country.
## Every land that comes together is a middle ending and the game goes on; all three end it.
## The lands and their cities: data/worldmap/realms.json. Cities outside them count for nobody's goal.
const REALMS := "res://data/worldmap/realms.json"
const UNIFIED_KEY := "unified_realms" ## [{realm, turn, seen}] in the player's state
const WAR_KEY := "war_from_turn" ## the first turn on which countries may attack each other; 0 = a game begun before the choice

static var _realms: Dictionary = {}


static func realms() -> Dictionary:
	if _realms.is_empty(): _realms = JSON.parse_string(FileAccess.get_file_as_string(REALMS)).realms
	return _realms


static func _owns(main: Node, city: String) -> bool:
	return main._get_city_owner_id_for_battle_context(city) == main._get_current_player_faction_id()


static func unified_now(main: Node) -> Array[String]:
	var out: Array[String] = []
	for key in realms():
		if (realms()[key].cities as Array).all(func(city): return _owns(main, str(city))): out.append(str(key))
	return out


## The steps the outcome rules count: 0 without a city, 1 with one, and one more for every land that is ours; 4 is the whole world.
static func steps(main: Node) -> int:
	for city in main.CITY_HUD_DATA:
		if _owns(main, str(city)): return 1 + unified_now(main).size()
	return 0


## A land that has just come together is written down once, with its turn; a land lost again and won back has no second ending.
static func note(main: Node) -> void:
	var state: Dictionary = main._player_state
	var known: Array = state.get(UNIFIED_KEY, []) if state.get(UNIFIED_KEY, []) is Array else []
	for key in unified_now(main):
		if known.any(func(row): return row is Dictionary and str(row.get("realm", "")) == key): continue
		known.append({"realm": key, "turn": maxi(1, int(state.get("turn_number", 1))), "seen": false})
		state[UNIFIED_KEY] = known
	if main.is_inside_tree() and not waiting(state).is_empty(): show_next.call_deferred(main)


## The oldest ending that has not been seen, {} when there is none.
static func waiting(state: Dictionary) -> Dictionary:
	var known: Variant = state.get(UNIFIED_KEY, [])
	if known is Array:
		for row in known:
			if row is Dictionary and not bool(row.get("seen", false)): return row
	return {}


static func show_next(main: Node) -> void:
	if not is_instance_valid(main) or not main.is_inside_tree() or main.has_node("RealmEnding"): return
	var row := waiting(main._player_state)
	if row.is_empty() or unified_now(main).size() == realms().size(): return # the last land: the end of the game has its own page
	var page: CanvasLayer = load("res://scripts/ui/realm_ending.gd").new()
	page.name = "RealmEnding"
	main.add_child(page)
	page.open_realm(main, row)


## The last page of a game: the whole world is ours, or nothing is.
static func show_end(main: Node, root: Control) -> void:
	if root.has_node("Ending"): return
	var page: CanvasLayer = load("res://scripts/ui/realm_ending.gd").new()
	page.name = "Ending"
	root.add_child(page)
	page.open_end(main)


# ---- when the wars begin ----

static func war_from(state: Dictionary) -> int:
	return maxi(0, int(state.get(WAR_KEY, 0)))


static func truce(state: Dictionary) -> bool:
	return maxi(1, int(state.get("turn_number", 1))) < war_from(state)


## Why a city cannot be attacked yet, "" when it can. Land that nobody holds is always open.
static func truce_reason(main: Node, city: String) -> String:
	if not truce(main._player_state) or not main._is_city_owned_by_enemy_mvp(city): return ""
	return "%d턴부터 다른 나라를 칠 수 있습니다. 지금은 빈 성만 차지할 수 있습니다." % war_from(main._player_state)
