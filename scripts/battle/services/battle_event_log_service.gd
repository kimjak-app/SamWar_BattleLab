class_name BattleEventLogService
extends RefCounted

const FIELDS := {
	"attack_resolved": ["attacker_id", "target_id", "angle_type", "damage_requested", "damage_applied", "troops_before", "troops_after", "target_defending", "killed"],
	"action_completed": ["unit_id"],
	"unit_defeated": ["unit_id"],
	"unit_moved": ["unit_id", "from", "to", "path", "movement_kind", "facing_before", "facing_after", "flags_before", "flags_after", "last_action_after"],
	"facing_changed": ["unit_id", "from", "to", "reason"],
	"move_confirmed": ["unit_id", "restored_fields"],
	"move_reverted": ["unit_id", "restored_fields"],
}
## Only when the target is a ship: what the blow took from the hull and from the soldiers aboard.
const SHIP_FIELDS := ["hull_lost", "crew_lost"]
const SHIP_KINDS := ["attack_resolved"]
const FACINGS := ["left", "right", "up", "down"]
var _events: Array[Dictionary] = []
var _sequence := 0

func clear() -> void:
	_events.clear()
	_sequence = 0

func emit(kind: String, fields: Dictionary) -> Dictionary:
	if not _valid_fields(kind, fields):
		return {}
	var event := fields.duplicate(true)
	event["schema_version"] = 0
	event["sequence"] = _sequence
	event["kind"] = kind
	_sequence += 1
	_events.append(event)
	return event.duplicate(true)

func export() -> Array[Dictionary]:
	return _events.duplicate(true)

func _valid_fields(kind: String, fields: Dictionary) -> bool:
	if not FIELDS.has(kind) or not _json_value(fields):
		return false
	var ship := SHIP_KINDS.has(kind) and fields.has("hull_lost")
	if ship and not (fields.hull_lost is int and fields.get("crew_lost") is int and fields.hull_lost >= 0 and fields.crew_lost >= 0):
		return false
	if fields.size() != FIELDS[kind].size() + (SHIP_FIELDS.size() if ship else 0):
		return false
	for key in FIELDS[kind]:
		if not fields.has(key):
			return false
	if kind == "attack_resolved":
		return _attack_fields(fields)
	if not fields.unit_id is String or fields.unit_id.is_empty():
		return false
	match kind:
		"action_completed", "unit_defeated":
			return true
		"unit_moved":
			if not _cell(fields.from) or not _cell(fields.to) or not fields.path is Array:
				return false
			if fields.path.size() < 2 or fields.path[0] != fields.from or fields.path[-1] != fields.to:
				return false
			for cell in fields.path:
				if not _cell(cell):
					return false
			if fields.movement_kind != "normal" or not FACINGS.has(fields.facing_before) or not FACINGS.has(fields.facing_after):
				return false
			return _flags(fields.flags_before) and _flags(fields.flags_after) and fields.last_action_after is Dictionary
		"facing_changed":
			return FACINGS.has(fields.from) and FACINGS.has(fields.to) and ["step", "manual"].has(fields.reason)
		"move_confirmed":
			return fields.restored_fields is Array and fields.restored_fields.is_empty()
		"move_reverted":
			return fields.restored_fields == ["grid_cell", "facing", "has_moved", "ally_has_moved"]
	return false

func _flags(value: Variant) -> bool:
	return value is Dictionary and value.size() == 1 and value.has("has_moved") and value.has_moved is bool

func _cell(value: Variant) -> bool:
	return value is Array and value.size() == 2 and value[0] is int and value[1] is int

func _json_value(value: Variant) -> bool:
	match typeof(value):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_STRING:
			return true
		TYPE_FLOAT:
			return is_finite(value)
		TYPE_ARRAY:
			for item in value:
				if not _json_value(item):
					return false
			return true
		TYPE_DICTIONARY:
			for key in value:
				if not key is String or not _json_value(value[key]):
					return false
			return true
	return false

func _attack_fields(fields: Dictionary) -> bool:
	for key in ["attacker_id", "target_id"]:
		if not fields[key] is String or fields[key].is_empty(): return false
	if not fields.angle_type in ["front", "side", "back"]: return false
	for key in ["damage_requested", "damage_applied", "troops_before", "troops_after"]:
		if not fields[key] is int: return false
	return fields.target_defending is bool and fields.killed is bool
