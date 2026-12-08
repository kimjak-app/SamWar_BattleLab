class_name WorldMapSpyMission
extends RefCounted

## Queue 70: 첩보(정탐) sends an officer.
##   success = clamp(success_base + 지력 / 100 x success_weight, success_min, success_max)
##   failure -> escape = clamp(escape_base + 무력 / 100 x escape_weight, escape_min, escape_max)
##              escaped  -> away for escape_busy_turns turns
##              caught   -> '부상': cannot act for wounded_turns turns (포로 is a later step)
##   success -> away for busy_turns.spy; the report (troops, stock, the garrison's officers with their four stats)
##              is fresh for intel_fresh_turns turns, after that it is shown as '오래된 정보' (the values stay)
## Numbers: data/worldmap/officer_actions_tuning.json "spy" (임시). The officer is any free officer of the player's
## cities, 지력 high first (ties: 무력); a window sets requested_officer_id, without one the best goes.
## The existing 정탐 (spy_action_service.gd) calls this; the other four spy actions are unchanged.

const COMMAND := "spy"
const WOUNDED_REASON := "wounded"

static var requested_officer_id := ""
## Tests: 1..100 fixes the escape roll (the success / detection rolls have their own forced arguments).
static var forced_escape_roll := -1


static func rule(key: String, fallback: float) -> float:
	return float(WorldMapOfficerDispatch.tuning_number("spy", key, fallback))


static func success_percent_for(intelligence: int) -> int:
	return roundi(clampf(rule("success_base", 0.15) + float(intelligence) / 100.0 * rule("success_weight", 0.70), rule("success_min", 0.15), rule("success_max", 0.90)) * 100.0)


static func escape_percent_for(martial: int) -> int:
	return roundi(clampf(rule("escape_base", 0.20) + float(martial) / 100.0 * rule("escape_weight", 0.60), rule("escape_min", 0.20), rule("escape_max", 0.90)) * 100.0)


static func success_percent(hero: Dictionary) -> int:
	return success_percent_for(WorldMapOfficerDispatch.stat(hero, "intelligence"))


static func escape_percent(hero: Dictionary) -> int:
	return escape_percent_for(WorldMapOfficerDispatch.stat(hero, "martial"))


static func escape_busy_turns() -> int:
	return int(rule("escape_busy_turns", 3.0))


static func wounded_turns() -> int:
	return int(rule("wounded_turns", 5.0))


static func intel_fresh_turns() -> int:
	return int(rule("intel_fresh_turns", 30.0))


## A report observed on observed_turn is old once intel_fresh_turns turns have passed.
static func is_stale(observed_turn: int, current_turn: int) -> bool:
	return observed_turn > 0 and current_turn - observed_turn >= intel_fresh_turns()


## Every free officer of the player's cities, 지력 high first.
static func candidates(worldmap: Node) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if worldmap == null:
		return rows
	for city_id in worldmap.call("_get_player_city_ids_for_national_stock_mvp"):
		rows.append_array(WorldMapOfficerDispatch.candidates(worldmap, str(city_id), COMMAND))
	return WorldMapOfficerDispatch.sort_rows(rows)


## The officer who goes: the requested one if free (never somebody else in their place), else the best free one.
static func officer_id(worldmap: Node) -> String:
	var rows := candidates(worldmap)
	if rows.is_empty():
		return ""
	if not requested_officer_id.is_empty():
		return requested_officer_id if rows.any(func(row: Dictionary) -> bool: return str(row.hero_id) == requested_officer_id) else ""
	return str(rows[0].hero_id)


## Queue 65b: who goes, for the status line of main's 첩보 card ("정탐 장수 정도전(지력 95)").
static func officer_status_text(worldmap: Node) -> String:
	var hero_id := officer_id(worldmap)
	if hero_id.is_empty():
		return "정탐 장수 없음"
	return "정탐 장수 %s(지력 %d)" % [str(worldmap.call("_format_hero_name_by_id", hero_id, hero_id)), WorldMapOfficerDispatch.stat(worldmap.call("_get_hero_entry", hero_id), "intelligence")]


## What happens to the officer after the roll. {outcome: returned / escaped / wounded, busy_turns, escape_chance, escape_roll}
static func settle_officer(worldmap: Node, hero_id: String, success: bool, escape_roll: int = -1) -> Dictionary:
	var hero: Dictionary = worldmap.call("_get_hero_entry", hero_id)
	if success:
		var sent := WorldMapOfficerDispatch.dispatch(worldmap, hero_id, COMMAND)
		return {"outcome": "returned", "busy_turns": int(sent.get("turns", 0)), "escape_chance": 0, "escape_roll": -1}
	var chance := escape_percent(hero)
	var roll := escape_roll if escape_roll >= 1 else (forced_escape_roll if forced_escape_roll >= 1 else (randi() % 100) + 1)
	roll = clampi(roll, 1, 100)
	if roll <= chance:
		WorldMapOfficerDispatch.dispatch(worldmap, hero_id, COMMAND, escape_busy_turns())
		return {"outcome": "escaped", "busy_turns": escape_busy_turns(), "escape_chance": chance, "escape_roll": roll}
	WorldMapOfficerDispatch.dispatch(worldmap, hero_id, COMMAND, wounded_turns(), WOUNDED_REASON)
	return {"outcome": "wounded", "busy_turns": wounded_turns(), "escape_chance": chance, "escape_roll": roll}


static func outcome_text(hero_name: String, settled: Dictionary) -> String:
	match str(settled.get("outcome", "")):
		"escaped":
			return "%s은(는) 탈출했습니다(%d턴 뒤 복귀)." % [hero_name, int(settled.get("busy_turns", 0))]
		"wounded":
			return "%s은(는) 붙잡혀 다쳤습니다(%d턴 행동 불가)." % [hero_name, int(settled.get("busy_turns", 0))]
	return "%s은(는) %d턴 뒤 돌아옵니다." % [hero_name, int(settled.get("busy_turns", 0))]
