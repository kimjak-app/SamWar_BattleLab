class_name WorldMapEnvoyMission
extends RefCounted

## Queue 71: 외교 sends an envoy (사신).
##   every player diplomacy action needs one free officer; the envoy is away busy_turns.diplomacy turns
##   an existing success rate p (0..100) becomes clamp(p + (정치 - politics_pivot) x politics_weight, chance_min, chance_max)
##   Today the only rate is the 동맹 제안 acceptance score; 사절 파견 / 조공 / 교역 협정 / 관계 회복 always
##   succeed, so for them only the envoy is chosen and sent.
##   The 동맹 rate itself lives in diplomacy_action_service.gd, which the extraction guards freeze: applying
##   adjusted_percent there waits for an approved re-pin (approval request of queue 71). Until then the rule and its
##   bounds are here and tested, and every action already needs and sends its envoy (the request ledger asks).
## Numbers: data/worldmap/officer_actions_tuning.json "diplomacy" (임시). The envoy is any free officer of the
## player's cities, 정치 high first; a window sets requested_officer_id, without one the best goes.
## A request waits for the turn end with its envoy already away: while the ledger settles it, `resolving` is on and
## resolving_officer_id is that request's envoy ("" for a request written before this queue or by the AI).

const COMMAND := "diplomacy"

static var requested_officer_id := ""
static var resolving := false
static var resolving_officer_id := ""


static func rule(key: String, fallback: float) -> float:
	return float(WorldMapOfficerDispatch.tuning_number("diplomacy", key, fallback))


## p and the result are percents (0..100).
static func adjusted_percent_for(base_percent: int, politics: int) -> int:
	var chance := float(base_percent) / 100.0 + (float(politics) - rule("politics_pivot", 60.0)) / 100.0 * rule("politics_weight", 0.30)
	return roundi(clampf(chance, rule("chance_min", 0.05), rule("chance_max", 0.95)) * 100.0)


## Every free officer of the player's cities, 정치 high first.
static func candidates(worldmap: Node) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if worldmap == null or not worldmap.has_method("_get_player_city_ids_for_national_stock_mvp"):
		return rows
	for city_id in worldmap.call("_get_player_city_ids_for_national_stock_mvp"):
		rows.append_array(WorldMapOfficerDispatch.candidates(worldmap, str(city_id), COMMAND))
	return WorldMapOfficerDispatch.sort_rows(rows)


## The envoy: the settling request's own; else the requested one if free (never somebody else in their place);
## else the best free officer.
static func officer_id(worldmap: Node) -> String:
	if resolving:
		return resolving_officer_id
	var rows := candidates(worldmap)
	if rows.is_empty():
		return ""
	if not requested_officer_id.is_empty():
		return requested_officer_id if rows.any(func(row: Dictionary) -> bool: return str(row.hero_id) == requested_officer_id) else ""
	return str(rows[0].hero_id)


## False where there is no world map behind the caller (a bare service in a unit test) and while a request settles.
static func is_required(worldmap: Node) -> bool:
	return not resolving and worldmap != null and worldmap.has_method("_get_player_city_ids_for_national_stock_mvp")


static func politics_of(worldmap: Node, hero_id: String) -> int:
	return WorldMapOfficerDispatch.stat(worldmap.call("_get_hero_entry", hero_id), "politics")


## The rate with the envoy's 정치; unchanged when nobody goes (an older request, the AI, a bare service).
static func adjusted_percent(worldmap: Node, base_percent: int) -> int:
	if worldmap == null or not worldmap.has_method("_get_hero_entry"):
		return base_percent
	var envoy := officer_id(worldmap)
	return adjusted_percent_for(base_percent, politics_of(worldmap, envoy)) if not envoy.is_empty() else base_percent


## Sends the envoy. {envoy_id, envoy_name, envoy_busy_turns} ({} when nobody goes).
static func send(worldmap: Node, hero_id: String) -> Dictionary:
	if worldmap == null or hero_id.is_empty():
		return {}
	var sent := WorldMapOfficerDispatch.dispatch(worldmap, hero_id, COMMAND)
	return {"envoy_id": hero_id, "envoy_name": str(worldmap.call("_format_hero_name_by_id", hero_id, hero_id)), "envoy_busy_turns": int(sent.get("turns", 0))}
