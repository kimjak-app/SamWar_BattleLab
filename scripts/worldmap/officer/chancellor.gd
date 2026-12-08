class_name WorldMapChancellor
extends RefCounted

## Queue 72: the chancellor (재상) speeds research up. Research itself is the faction's; an empty seat = base speed.
##   multiplier = min(1 + 지력 / 100 x intelligence_weight + field bonus, max_multiplier)
##   field bonus (+field_bonus) when the tech's field matches the chancellor:
##     military techs (categories military, nation_military)                       지휘 >= field_stat_min
##     domestic / economy techs (agri, fish, commerce, nation_admin, nation_economy)  정치 >= field_stat_min
##     diplomacy techs (nation_diplomacy) count with them: 정치 >= field_stat_min (APPROVALS 12-08 07:50, "외교 = 정치")
##   A new chancellor counts from the next turn; on the turn of the change research runs at base speed.
##   The chancellor cannot march and cannot be sent on a command (WorldMapOfficerDispatch leaves them out).
## Numbers: data/worldmap/officer_actions_tuning.json "chancellor" (임시).
##
## How the speed is applied: the existing research still loses one turn at every turn end. Before that step the
## chancellor's surplus (multiplier - 1) is added to a carry kept per running research; each whole point of carry
## takes one more turn off, never the last one - so a research always completes through the existing path.
## 6 turns at x1.5 -> 4 turns, at x1.3 -> 5 turns, at x1.0 -> 6 turns.

const OFFICE_KEY := "chancellor_office"            # {hero_id, since_turn}: who sits, and since when
const CARRY_KEY := "chancellor_research_carry"     # {"national:<tech>" / "city:<city>:<tech>": carry}
const APPLIED_KEY := "chancellor_research_turn"    # the turn whose research step already got its surplus
const FIELD_MILITARY := "military"
const FIELD_DOMESTIC := "domestic"
const FIELD_OF_CATEGORY := {
	"military": FIELD_MILITARY, "nation_military": FIELD_MILITARY,
	"agri": FIELD_DOMESTIC, "fish": FIELD_DOMESTIC, "commerce": FIELD_DOMESTIC, "nation_admin": FIELD_DOMESTIC, "nation_economy": FIELD_DOMESTIC,
	"nation_diplomacy": FIELD_DOMESTIC,
}
const FIELD_STAT := {FIELD_MILITARY: "leadership", FIELD_DOMESTIC: "politics"}
const FIELD_LABEL := {FIELD_MILITARY: "군사", FIELD_DOMESTIC: "내정·경제·외교"}

static var _catalog: WorldMapDomesticTechCatalog = null


static func rule(key: String, fallback: float) -> float:
	return float(WorldMapOfficerDispatch.tuning_number("chancellor", key, fallback))


## "" for a category without a field.
static func field_of_category(category: String) -> String:
	return str(FIELD_OF_CATEGORY.get(category, ""))


static func field_of_tech(tech_id: String) -> String:
	if _catalog == null:
		_catalog = WorldMapDomesticTechCatalog.new()
	return field_of_category(str(_catalog.get_definition(tech_id).get("category", "")))


static func multiplier_for(intelligence: int, field_match: bool) -> float:
	var value := 1.0 + float(maxi(0, intelligence)) / 100.0 * rule("intelligence_weight", 0.30) + (rule("field_bonus", 0.10) if field_match else 0.0)
	return minf(value, rule("max_multiplier", 1.50))


static func field_matches(hero: Dictionary, field: String) -> bool:
	return FIELD_STAT.has(field) and WorldMapOfficerDispatch.stat(hero, str(FIELD_STAT[field])) >= int(rule("field_stat_min", 80.0))


## The multiplier of this officer for a field ("" = no field). 1.0 for nobody.
static func multiplier(hero: Dictionary, field: String) -> float:
	if hero.is_empty():
		return 1.0
	return multiplier_for(WorldMapOfficerDispatch.stat(hero, "intelligence"), field_matches(hero, field))


static func _state(worldmap: Node) -> Dictionary:
	var state: Variant = worldmap.get("_player_state") if worldmap != null else null
	return state if state is Dictionary else {}


static func chancellor_id(worldmap: Node) -> String:
	return str(_state(worldmap).get("chancellor_id", ""))


static func is_chancellor(worldmap: Node, hero_id: String) -> bool:
	return not hero_id.is_empty() and chancellor_id(worldmap) == hero_id


## Notes a change of chancellor with the turn it happened on. A save from before this queue has no note: whoever
## sits then is taken to have sat all along (since_turn 0).
static func sync_office(worldmap: Node) -> Dictionary:
	var state := _state(worldmap)
	var current := chancellor_id(worldmap)
	var office: Variant = state.get(OFFICE_KEY)
	if not (office is Dictionary):
		office = {"hero_id": current, "since_turn": 0}
		state[OFFICE_KEY] = office
	elif str((office as Dictionary).get("hero_id", "")) != current:
		office = {"hero_id": current, "since_turn": WorldMapOfficerDispatch.current_turn(worldmap)}
		state[OFFICE_KEY] = office
	return office


## The chancellor whose speed counts on this turn: "" on the turn of a change, and for an empty seat.
static func effective_id(worldmap: Node, turn: int) -> String:
	var office := sync_office(worldmap)
	return str(office.get("hero_id", "")) if int(office.get("since_turn", 0)) < turn else ""


## The multiplier that counts on this turn for a tech.
static func research_multiplier(worldmap: Node, tech_id: String, turn: int) -> float:
	var hero_id := effective_id(worldmap, turn)
	if hero_id.is_empty():
		return 1.0
	var hero: Dictionary = worldmap.call("_get_hero_entry", hero_id)
	if hero.is_empty() or bool(worldmap.call("_is_hero_captured_for_battle", hero_id)):
		return 1.0
	return multiplier(hero, field_of_tech(tech_id))


## Called once per turn end, before the turn's own research step. Returns what it did:
## [{scope, city_id, tech_id, multiplier, before_remaining, after_remaining, carry}].
static func apply_research_turn(worldmap: Node, source_turn: int) -> Array:
	var events: Array = []
	var state := _state(worldmap)
	if state.is_empty() or int(state.get(APPLIED_KEY, 0)) == source_turn:
		return events
	state[APPLIED_KEY] = source_turn
	var old_carry: Dictionary = state.get(CARRY_KEY, {}) if state.get(CARRY_KEY, {}) is Dictionary else {}
	var carry := {}
	var national: Variant = state.get("national_tech_research", {})
	if national is Dictionary and (national as Dictionary).get(WorldMapDomesticTechResearchService.ACTIVE_KEY) is Dictionary:
		var active: Dictionary = (national as Dictionary)[WorldMapDomesticTechResearchService.ACTIVE_KEY]
		_step(worldmap, source_turn, active, "national:%s" % str(active.get("tech_id", "")), "national", "", old_carry, carry, events)
	var cities: Variant = worldmap.get("_city_runtime_states")
	if cities is Dictionary:
		for city_id in worldmap.call("_get_player_city_ids_for_national_stock_mvp"):
			var city: Variant = (cities as Dictionary).get(str(city_id))
			var city_tech: Variant = (city as Dictionary).get("city_tech") if city is Dictionary else null
			var research: Variant = (city_tech as Dictionary).get(WorldMapDomesticTechResearchService.RESEARCH_KEY) if city_tech is Dictionary else null
			if research is Dictionary and (research as Dictionary).get(WorldMapDomesticTechResearchService.ACTIVE_KEY) is Dictionary:
				var city_active: Dictionary = (research as Dictionary)[WorldMapDomesticTechResearchService.ACTIVE_KEY]
				_step(worldmap, source_turn, city_active, "city:%s:%s" % [str(city_id), str(city_active.get("tech_id", ""))], "city", str(city_id), old_carry, carry, events)
	state[CARRY_KEY] = carry   # only the researches still running keep a carry
	return events


static func _step(worldmap: Node, turn: int, active: Dictionary, key: String, scope: String, city_id: String, old_carry: Dictionary, carry: Dictionary, events: Array) -> void:
	var tech_id := str(active.get("tech_id", ""))
	if tech_id.is_empty():
		return
	var speed := research_multiplier(worldmap, tech_id, turn)
	var before := maxi(0, int(active.get("remaining_turns", active.get("duration_turns", 1))))
	var remaining := before
	var value := float(old_carry.get(key, 0.0)) + speed - 1.0
	while value >= 1.0 - 0.0001 and remaining > 1:
		remaining -= 1
		value -= 1.0
	active["remaining_turns"] = remaining
	if remaining > 1:   # on its last turn the research completes in the usual step: nothing is carried past it
		carry[key] = value
	if speed > 1.0 or remaining != before:
		events.append({"scope": scope, "city_id": city_id, "tech_id": tech_id, "multiplier": speed, "before_remaining": before, "after_remaining": remaining, "carry": value})


## How many turn ends a research still needs at this speed (what the window shows).
static func estimated_turns(remaining_turns: int, speed: float, carry: float = 0.0) -> int:
	var remaining := maxi(0, remaining_turns)
	var value := carry
	var turns := 0
	while remaining > 0 and turns < 1000:
		turns += 1
		value += speed - 1.0
		while value >= 1.0 - 0.0001 and remaining > 1:
			remaining -= 1
			value -= 1.0
		remaining -= 1
	return turns


static func carry_of(worldmap: Node, key: String) -> float:
	var carry: Variant = _state(worldmap).get(CARRY_KEY, {})
	return float((carry as Dictionary).get(key, 0.0)) if carry is Dictionary else 0.0


## The officers who may sit (main's own rule; queue 65b: every free officer stationed in the capital), 지력 high first.
static func candidates(worldmap: Node) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if worldmap == null or not worldmap.has_method("_get_player_chancellor_candidate_hero_ids"):
		return rows
	for hero_id in worldmap.call("_get_player_chancellor_candidate_hero_ids"):
		if WorldMapOfficerDispatch.is_busy(worldmap, str(hero_id)):   # APPROVALS 12-08 07:50: an officer who is away cannot be seated
			continue
		rows.append(WorldMapOfficerDispatch.build_row(str(hero_id), worldmap.call("_get_hero_entry", str(hero_id)), "chancellor"))
	return WorldMapOfficerDispatch.sort_rows(rows)


## Seats an officer ("" empties the seat). The speed changes from the next turn.
static func appoint(worldmap: Node, hero_id: String) -> bool:
	if worldmap == null:
		return false
	if not hero_id.is_empty() and not candidates(worldmap).any(func(row: Dictionary) -> bool: return str(row.hero_id) == hero_id):
		return false
	_state(worldmap)["chancellor_id"] = hero_id
	sync_office(worldmap)
	return true


## The line of the 재상 seat in the tech window.
static func summary_text(worldmap: Node) -> String:
	var hero_id := chancellor_id(worldmap)
	if hero_id.is_empty():
		return "재상: 없음 · 연구 속도 기본(×1.00)"
	var hero: Dictionary = worldmap.call("_get_hero_entry", hero_id)
	var turn := WorldMapOfficerDispatch.current_turn(worldmap)
	var text := "재상: %s(지력 %d) · 연구 속도 ×%.2f" % [str(worldmap.call("_format_hero_name_by_id", hero_id, hero_id)), WorldMapOfficerDispatch.stat(hero, "intelligence"), multiplier(hero, "")]
	for field in [FIELD_MILITARY, FIELD_DOMESTIC]:
		if field_matches(hero, field):
			text += " · %s ×%.2f" % [str(FIELD_LABEL[field]), multiplier(hero, field)]
	if effective_id(worldmap, turn) != hero_id:
		text += " · 다음 턴부터 적용"
	return text


## Queue 65b: " → 재상 속도로 4턴" after main's "(남은 6턴)" of a running research ("" when the seat changes nothing).
static func research_estimate_suffix(worldmap: Node, active: Dictionary) -> String:
	var tech_id := str(active.get("tech_id", ""))
	var hero_id := chancellor_id(worldmap)
	if worldmap == null or tech_id.is_empty() or hero_id.is_empty():
		return ""
	var remaining := maxi(1, int(active.get("remaining_turns", active.get("duration_turns", 1))))
	var speed := multiplier(worldmap.call("_get_hero_entry", hero_id), field_of_tech(tech_id))
	var estimate := estimated_turns(remaining, speed, carry_of(worldmap, _carry_key_of(worldmap, tech_id)))
	return " → 재상 속도로 %d턴" % estimate if estimate < remaining else ""


## The carry key of a running research: the national one, else the player's city that runs this tech.
static func _carry_key_of(worldmap: Node, tech_id: String) -> String:
	var national: Variant = _state(worldmap).get("national_tech_research", {})
	var active: Variant = (national as Dictionary).get(WorldMapDomesticTechResearchService.ACTIVE_KEY) if national is Dictionary else null
	if active is Dictionary and str((active as Dictionary).get("tech_id", "")) == tech_id:
		return "national:%s" % tech_id
	var cities: Variant = worldmap.get("_city_runtime_states")
	if cities is Dictionary:
		for city_id in worldmap.call("_get_player_city_ids_for_national_stock_mvp"):
			var city: Variant = (cities as Dictionary).get(str(city_id))
			var city_tech: Variant = (city as Dictionary).get("city_tech") if city is Dictionary else null
			var research: Variant = (city_tech as Dictionary).get(WorldMapDomesticTechResearchService.RESEARCH_KEY) if city_tech is Dictionary else null
			var city_active: Variant = (research as Dictionary).get(WorldMapDomesticTechResearchService.ACTIVE_KEY) if research is Dictionary else null
			if city_active is Dictionary and str((city_active as Dictionary).get("tech_id", "")) == tech_id:
				return "city:%s:%s" % [str(city_id), tech_id]
	return ""


## "남은 6턴 → 재상 4턴" for the national research that is running ("" when none).
static func national_research_text(worldmap: Node) -> String:
	var national: Variant = _state(worldmap).get("national_tech_research", {})
	var active: Variant = (national as Dictionary).get(WorldMapDomesticTechResearchService.ACTIVE_KEY) if national is Dictionary else null
	if not (active is Dictionary) or str((active as Dictionary).get("tech_id", "")).is_empty():
		return ""
	var tech_id := str((active as Dictionary).get("tech_id", ""))
	var remaining := int((active as Dictionary).get("remaining_turns", 0))
	var hero_id := chancellor_id(worldmap)
	var speed := multiplier(worldmap.call("_get_hero_entry", hero_id), field_of_tech(tech_id)) if not hero_id.is_empty() else 1.0
	return "국가 연구 남은 %d턴 → 재상 속도로 %d턴" % [remaining, estimated_turns(remaining, speed, carry_of(worldmap, "national:%s" % tech_id))]
