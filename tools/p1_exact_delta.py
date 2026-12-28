"""Exact, reviewable deltas approved after the WorldMap warning-cleanup checkpoint.

The checkpoint-style guards (diplomacy routing, AF-1 settlement) deliberately compare
files byte-for-byte against an approved commit. P-1C/P-1D then changed two files on
purpose. Instead of relaxing those guards, the new state is pinned to a commit AND the
exact line delta between the old approved state and the new one is spelled out here,
so any further drift still fails.

Regenerate only with a reviewed, intentional change:
    delta = line_delta(git_show(OLD, path), git_show(NEW, path))
"""

import difflib
import subprocess

WARNING_CLEANUP_CHECKPOINT = "c098fb7e92006103c630aefb20b99067e2822caf"

# Last commit that touched worldmap_main.gd on the P-1 line (P-1D retreat label hotfix).
P1_MAIN_CHECKPOINT = "9b2cd8ee6d5ab2aac1071af8e43ed5f7360bde2d"
# Last commit that touched battle_settlement_applier.gd on the P-1 line (P-1D hotfix).
P1D_SETTLEMENT_CHECKPOINT = "f1f3fde1e0698a94e1de29fdeb942ab96e4c2226"

EXPECTED_P1_MAIN_DELTA = ['-const WORLDMAP_BATTLE_SCENE_PATH := "res://Battle_Land.tscn"',
 '+const WORLDMAP_BATTLE_SCENE_PATH := "res://scenes/battle/Battle_Main.tscn"',
 '-\tvar attacker_won := str(plan.get("result_kind", "")) == INVASION_RESULT_ATTACKER_WIN',
 '-\tvar outcome_label := "점령 성공" if attacker_won else ("30턴 제한 패배" if '
 'str(result.get("result_reason", "")) == "turn_limit" else "공격 패배")',
 '+\tvar result_kind := str(plan.get("result_kind", ""))',
 '+\tvar attacker_won := result_kind == INVASION_RESULT_ATTACKER_WIN',
 '+\tvar outcome_label := "점령 성공" if attacker_won else ("후퇴" if result_kind == '
 'INVASION_RESULT_RETREAT or str(result.get("result_reason", "")) == "retreat" else ("30턴 제한 패배" '
 'if str(result.get("result_reason", "")) == "turn_limit" else "공격 패배"))',
 '+\t_refresh_territory_overlay_if_present()',
 '+',
 '+',
 '+func _refresh_territory_overlay_if_present() -> void:',
 '+\tvar territory := get_node_or_null("WorldMapTerritoryController")',
 '+\tif territory != null and territory.has_method("refresh_territory_data"):',
 '+\t\tterritory.call_deferred("refresh_territory_data")',
 '+\t_refresh_worldmap_tech_badge_summary_if_present()',
 '+',
 '+',
 '+func _refresh_worldmap_tech_badge_summary_if_present() -> void:',
 '+\tvar badges := get_node_or_null("WorldMapTechBadgeSummaryController")',
 '+\tif badges != null and badges.has_method("refresh_from_runtime"):',
 '+\t\tbadges.call_deferred("refresh_from_runtime")',
 '+\t_refresh_worldmap_tech_badge_summary_if_present()',
 '+\t_refresh_territory_overlay_if_present()']

EXPECTED_P1D_SETTLEMENT_DELTA = ['-\tif result_kind == RESULT_RETREAT:',
 '+\tif result_kind == RESULT_RETREAT and str(plan.get("settlement_profile", "standard")) != '
 '"t02_return":',
 '+\telif not attacker_won:',
 '+\t\tvar defending_wounded := maxi(0, int(troop_plan.get("defender_wounded", 0)))',
 '+\t\tif defending_wounded > 0:',
 '+\t\t\t_m("add_wounded", [target_city_id, defending_wounded, '
 'int(_config.get("normal_wounded_turns", 3)), "normal", str(plan.get("transaction_id", ""))], '
 'null)',
 '+\t\t\treport["troop_changes"].append({"city_id": target_city_id, "wounded_added": '
 'defending_wounded})',
 '-\tif str(plan.get("result_kind", "")) == RESULT_ATTACKER_WIN:',
 '+\tif str(plan.get("result_kind", "")) == RESULT_ATTACKER_WIN or '
 'str(plan.get("settlement_profile", "standard")) == "t02_return":']


# Queue 36 STOCK-AUTHORITY-P0 (Kim approved re-pin 11-27): the code commit that made each city's resource_stock the only
# stock ledger. worldmap_main.gd must equal that commit and differ from P1_MAIN_CHECKPOINT by exactly
# EXPECTED_P0_STOCK_MAIN_DELTA. Other files the same commit changed on purpose, which older guards freeze byte for byte,
# are listed in EXPECTED_P0_STOCK_FROZEN_DELTAS: path -> exact delta from the text such a guard expects.
# Empty checkpoint = no approved P0 state yet (only the P-1 state is accepted).
P0_STOCK_CHECKPOINT = "e206d60678196550a4763906456bbc0ce11a67a4"
EXPECTED_P0_STOCK_MAIN_DELTA: list[str] = ['+const STOCK_LEDGER_VERSION := "resource_stock_v1"',
 '-\t\t\t_player_state["resource_stock"] = (args[0] as Dictionary).duplicate(true)',
 '+\t\t\t# Queue 36: both national caches hold the same live owned-city sum the warehouse window reads.',
 '+\t\t\tvar national := _get_player_national_resource_stock_mvp()',
 '+\t\t\t_player_state["resource_stock"] = national.duplicate(true)',
 '+\t\t\tvar aggregation: Dictionary = _player_state.get("national_aggregation", {}) if '
 '_player_state.get("national_aggregation", {}) is Dictionary else {}',
 '+\t\t\taggregation["resources"] = national.duplicate(true)',
 '+\t\t\t_player_state["national_aggregation"] = aggregation',
 '+\t\t"national_resource_stock":',
 '+\t\t\treturn _get_player_national_resource_stock_mvp().duplicate(true)',
 '+\t\t"charge_national_city_stock":',
 '+\t\t\treturn bool(_commit_national_city_stock_payment_mvp((args[0] as Dictionary).duplicate(true)).get("ok", '
 'false))',
 '-\tmutable_city_state["storage"] = _ensure_city_resource_service().ensure_city_storage_keys(storage)',
 '+\tmutable_city_state["resource_stock"] = _ensure_city_resource_service().ensure_city_storage_keys(storage)',
 '+\t_sync_player_resource_compatibility_from_city_stock_mvp()',
 '-\tvar resource_stock: Dictionary = _player_state.get("resource_stock", {})',
 '+\tvar resource_stock := _get_player_national_resource_stock_mvp()',
 '-\tvar city_ids: Array[String] = []',
 '-\tfor city_id_variant in _city_runtime_states.keys():',
 '-\t\tvar city_id := str(city_id_variant)',
 '-\t\tif _get_city_owner_id_for_battle_context(city_id) == _get_current_player_faction_id():',
 '-\t\t\tcity_ids.append(city_id)',
 '-\tcity_ids.sort()',
 '+\tvar city_ids := _get_player_city_ids_for_national_stock_mvp()',
 '-\tvar resource_stock: Dictionary = _player_state.get("resource_stock", {})',
 '+\tvar resource_stock := _get_player_national_resource_stock_mvp()',
 '+# Queue 36: a national cost is paid out of the owned cities (capital first, then by city id; "food" = rice, barley,',
 '+# seafood in that order). All or nothing: if any item is short, no city stock changes and every paid amount is 0.',
 '-\tvar resource_stock: Dictionary = _player_state.get("resource_stock", {}).duplicate(true)',
 '-\tvar before_stock := resource_stock.duplicate(true)',
 '+\tvar before_stock := _get_player_national_resource_stock_mvp().duplicate(true)',
 '+\tvar payment := _plan_national_city_stock_payment_mvp(cost)',
 '+\tvar plan: Dictionary = payment.get("plan", {}) if bool(payment.get("ok", false)) else {}',
 '+\tvar paid_by_resource := {}',
 '+\tfor raw_city_id in plan:',
 '+\t\tfor raw_resource_id in (plan[raw_city_id] as Dictionary):',
 '+\t\t\tpaid_by_resource[str(raw_resource_id)] = int(paid_by_resource.get(str(raw_resource_id), 0)) + '
 'int((plan[raw_city_id] as Dictionary).get(raw_resource_id, 0))',
 '-\t\tvar required_amount := maxi(0, int(cost.get(resource_id_variant, 0)))',
 '-\t\t\tvar remaining_food := required_amount',
 '-\t\t\t\tvar food_before_amount := maxi(0, int(resource_stock.get(food_resource_id, 0)))',
 '-\t\t\t\tvar food_paid_amount := mini(food_before_amount, remaining_food)',
 '-\t\t\t\tresource_stock[food_resource_id] = food_before_amount - food_paid_amount',
 '-\t\t\t\tremaining_food -= food_paid_amount',
 '-\t\t\t\tfood_paid[food_resource_id] = food_paid_amount',
 '+\t\t\t\tfood_paid[food_resource_id] = int(paid_by_resource.get(food_resource_id, 0))',
 '-\t\tvar before_amount := maxi(0, int(resource_stock.get(resource_id, 0)))',
 '-\t\tvar paid_amount := mini(before_amount, required_amount)',
 '-\t\tresource_stock[resource_id] = before_amount - paid_amount',
 '-\t\tpaid[resource_id] = paid_amount',
 '-\t_player_state["resource_stock"] = resource_stock',
 '+\t\tpaid[resource_id] = int(paid_by_resource.get(resource_id, 0))',
 '+\tif not plan.is_empty():',
 '+\t\t_commit_city_stock_payment_plan_mvp(payment)',
 '-\t\t"after": resource_stock.duplicate(true),',
 '+\t\t"after": _get_player_national_resource_stock_mvp().duplicate(true),',
 '-\tvar resource_stock: Dictionary = _player_state.get("resource_stock", {})',
 '+\tvar resource_stock := _get_player_national_resource_stock_mvp()',
 '-\tvar resource_stock: Dictionary = _player_state.get("resource_stock", {})',
 '+\tvar resource_stock := _get_player_national_resource_stock_mvp()',
 '+\t\t"stock_ledger": STOCK_LEDGER_VERSION,',
 '-\t_apply_worldmap_city_runtime_state(data.get("worldmap_city_state", {}))',
 '+\t_apply_worldmap_city_runtime_state(data.get("worldmap_city_state", {}), str(data.get("stock_ledger", "")) != '
 'STOCK_LEDGER_VERSION)',
 '-\tif not mutable_city_state.has("storage") or not (mutable_city_state["storage"] is Dictionary):',
 '-\t\tmutable_city_state["storage"] = _build_default_city_storage(city_id, mutable_city_state)',
 '-\telse:',
 '-\t\tmutable_city_state["storage"] = _normalize_city_storage(mutable_city_state.get("storage"))',
 '-\t\tif source.has("storage") and source.get("storage") is Dictionary:',
 '-\t\t\tcity_payload["storage"] = _normalize_city_storage(source.get("storage"))',
 '-func _apply_worldmap_city_runtime_state(raw_state: Variant) -> void:',
 '+func _apply_worldmap_city_runtime_state(raw_state: Variant, legacy_stock_ledger: bool = false) -> void:',
 '-\t\tif source.has("storage") and source.get("storage") is Dictionary:',
 '-\t\t\tcity_state["storage"] = _normalize_city_storage(source.get("storage"))',
 '-\t\telse:',
 '-\t\t\tcity_state["storage"] = _build_default_city_storage(city_id, city_state)',
 '+\t\tif legacy_stock_ledger and source.get("storage") is Dictionary:',
 '+\t\t\t# Queue 36 option A: an old save keeps only resource_stock; the separate storage ledger is dropped, not '
 'added.',
 '+\t\t\tprint("[STOCK_MIGRATION] city=%s dropped_storage=%s" % [city_id, str(source.get("storage"))])',
 '-\tvar aggregation: Variant = _player_state.get("national_aggregation", {})',
 '-\tif aggregation is Dictionary and (aggregation as Dictionary).get("resources", {}) is Dictionary:',
 '-\t\treturn ((aggregation as Dictionary).get("resources", {}) as Dictionary)',
 '-\treturn _player_state.get("resource_stock", {})',
 '-',
 '-',
 '+\t# Queue 36: computed from the owned cities every time; national_aggregation / resource_stock are only caches.',
 '+\treturn _sum_city_resource_stocks_mvp(_get_player_city_ids_for_national_stock_mvp())',
 '+',
 '+',
 "+# Queue 36 (STOCK-AUTHORITY-P0): the national stock is only the sum of the owned cities' resource_stock. Same owner",
 '+# test as _rebuild_occupation_runtime_indexes_mvp.',
 '+func _get_player_city_ids_for_national_stock_mvp() -> Array[String]:',
 '+\tvar player_cities: Array[String] = []',
 '+\tfor city_id_variant in CITY_HUD_DATA.keys():',
 '+\t\tvar city_id := str(city_id_variant)',
 '+\t\tif _get_city_owner_id_for_battle_context(city_id) == _get_current_player_faction_id():',
 '+\t\t\tplayer_cities.append(city_id)',
 '+\tplayer_cities.sort()',
 '+\treturn player_cities',
 '+',
 '+',
 '+func _sum_city_resource_stocks_mvp(city_ids: Array[String]) -> Dictionary:',
 '+\tvar resources := {}',
 '+\tfor city_id in city_ids:',
 '+\t\tvar stock: Variant = _get_city_hud_entry(city_id).get("resource_stock", {})',
 '+\t\tif stock is Dictionary:',
 '+\t\t\tfor resource_id in (stock as Dictionary).keys():',
 '+\t\t\t\tresources[str(resource_id)] = int(resources.get(str(resource_id), 0)) + maxi(0, int((stock as '
 'Dictionary).get(resource_id, 0)))',
 '+\treturn resources',
 '+',
 '+',
 '+# Queue 36: the city "storage" ledger is gone. This adapter name stays for the trade / research / UI services and',
 "+# returns the city's resource_stock (supply defaults ensured) with the 9 resource keys.",
 '-\tif source_data.is_empty() and not city_id.is_empty():',
 '+\tif not city_id.is_empty():',
 '+\t\t_ensure_city_supply_resource_defaults(city_id)',
 '-\tvar player_resource_stock: Dictionary = _player_state.get("resource_stock", {}) if '
 '_player_state.get("resource_stock", {}) is Dictionary else {}',
 '-\tvar storage := _ensure_city_resource_service().get_city_storage(city_id, source_data, player_resource_stock)',
 '-\tif not city_id.is_empty():',
 '-\t\tvar runtime_state := _get_mutable_city_runtime_state(city_id)',
 '-\t\tif not runtime_state.is_empty():',
 '-\t\t\truntime_state["storage"] = storage.duplicate(true)',
 '-\t\t\t_city_runtime_states[city_id] = runtime_state',
 '-\treturn storage',
 '-',
 '-',
 '-func _normalize_city_storage(raw_storage: Variant) -> Dictionary:',
 '-\treturn _ensure_city_resource_service().normalize_city_storage(raw_storage)',
 '-',
 '-',
 '-func _build_default_city_storage(city_id: String, _city_data: Dictionary) -> Dictionary:',
 '-\tvar player_resource_stock: Dictionary = _player_state.get("resource_stock", {}) if '
 '_player_state.get("resource_stock", {}) is Dictionary else {}',
 '-\treturn _ensure_city_resource_service().build_default_city_storage(city_id, player_resource_stock)',
 '+\treturn _ensure_city_resource_service().get_city_storage(source_data)']
EXPECTED_P0_STOCK_FROZEN_DELTAS: dict[str, list[str]] = {'scripts/worldmap/actions/diplomacy_action_service.gd': ['+\t# Queue 36: the live host pays national costs out of the '
                                                          'owned cities; the code below is the plain-host fallback.',
                                                          '+\tif host.has_method("_can_pay_national_city_stock_cost"):',
                                                          '+\t\treturn host.call("_can_pay_national_city_stock_cost", '
                                                          'cost)',
                                                          '+\tif host.has_method("_pay_national_city_stock_cost"):',
                                                          '+\t\treturn host.call("_pay_national_city_stock_cost", '
                                                          'cost)'],
 'tests/scripts/test_worldmap_diplomacy_alliance_extraction.gd': ['-\t_worldmap.set("_player_state", state)',
                                                                  '+\t_set_state(state)',
                                                                  '-\t_worldmap.set("_player_state", state)',
                                                                  '+\t_set_state(state)',
                                                                  '-\t_worldmap.set("_player_state", '
                                                                  'before.duplicate(true))',
                                                                  '+\t_set_state(before.duplicate(true))',
                                                                  '-\t_worldmap.set("_player_state", '
                                                                  'before.duplicate(true))',
                                                                  '+\t_set_state(before.duplicate(true))',
                                                                  '-\t_worldmap.set("_player_state", state)',
                                                                  '+\t_set_state(state)',
                                                                  '-\t_worldmap.set("_player_state", state)',
                                                                  '+\t_set_state(state)',
                                                                  '-\t_worldmap.set("_player_state", '
                                                                  'before_sync.duplicate(true))',
                                                                  '+\t_set_state(before_sync.duplicate(true))',
                                                                  '+',
                                                                  '+# Queue 36 (STOCK-AUTHORITY-P0): the national '
                                                                  "stock is only the sum of the owned cities' "
                                                                  'resource_stock, so the stock a',
                                                                  '+# test puts in _player_state is seeded into the '
                                                                  'first national payment city (the capital) and the '
                                                                  'other owned cities',
                                                                  '+# are emptied. A state reset therefore resets the '
                                                                  'city stock too.',
                                                                  '+func _set_state(state: Dictionary) -> void:',
                                                                  '+\t_worldmap.set("_player_state", state)',
                                                                  '+\tvar stock: Dictionary = '
                                                                  '(state.get("resource_stock", {}) as '
                                                                  'Dictionary).duplicate(true) if '
                                                                  'state.get("resource_stock", {}) is Dictionary else '
                                                                  '{}',
                                                                  '+\tvar city_ids: Array = '
                                                                  '_worldmap.call("_get_national_payment_city_ids_mvp")',
                                                                  '+\tfor index in city_ids.size():',
                                                                  '+\t\t_worldmap.call("_set_city_storage", '
                                                                  'str(city_ids[index]), stock if index == 0 else {})',
                                                                  '+'],
 'tests/scripts/test_worldmap_diplomacy_mutation_extraction.gd': ['-\t_worldmap.set("_player_state", state)',
                                                                  '+\t_set_state(state)',
                                                                  '-\t_worldmap.set("_player_state", '
                                                                  'before.duplicate(true))',
                                                                  '+\t_set_state(before.duplicate(true))',
                                                                  '-\t_worldmap.set("_player_state", '
                                                                  'before.duplicate(true))',
                                                                  '+\t_set_state(before.duplicate(true))',
                                                                  '-\t_worldmap.set("_player_state", '
                                                                  'before.duplicate(true))',
                                                                  '+\t_set_state(before.duplicate(true))',
                                                                  '+',
                                                                  '+# Queue 36 (STOCK-AUTHORITY-P0): the national '
                                                                  "stock is only the sum of the owned cities' "
                                                                  'resource_stock, so the stock a',
                                                                  '+# test puts in _player_state is seeded into the '
                                                                  'first national payment city (the capital) and the '
                                                                  'other owned cities',
                                                                  '+# are emptied. A state reset therefore resets the '
                                                                  'city stock too.',
                                                                  '+func _set_state(state: Dictionary) -> void:',
                                                                  '+\t_worldmap.set("_player_state", state)',
                                                                  '+\tvar stock: Dictionary = '
                                                                  '(state.get("resource_stock", {}) as '
                                                                  'Dictionary).duplicate(true) if '
                                                                  'state.get("resource_stock", {}) is Dictionary else '
                                                                  '{}',
                                                                  '+\tvar city_ids: Array = '
                                                                  '_worldmap.call("_get_national_payment_city_ids_mvp")',
                                                                  '+\tfor index in city_ids.size():',
                                                                  '+\t\t_worldmap.call("_set_city_storage", '
                                                                  'str(city_ids[index]), stock if index == 0 else {})',
                                                                  '+'],
 'tests/scripts/test_worldmap_diplomacy_routing.gd': ['-\t_worldmap.set("_player_state", state)',
                                                      '+\t_set_state(state)',
                                                      '-\t_worldmap.set("_player_state", before.duplicate(true))',
                                                      '+\t_set_state(before.duplicate(true))',
                                                      '-\t_worldmap.get("_player_state")["resource_stock"]["gold"] = 0',
                                                      '+\t_set_national_gold(0)',
                                                      '+',
                                                      '+# Queue 36 (STOCK-AUTHORITY-P0): the national stock is only '
                                                      "the sum of the owned cities' resource_stock, so the stock a",
                                                      '+# test puts in _player_state is seeded into the first national '
                                                      'payment city (the capital) and the other owned cities',
                                                      '+# are emptied. A state reset therefore resets the city stock '
                                                      'too.',
                                                      '+func _set_state(state: Dictionary) -> void:',
                                                      '+\t_worldmap.set("_player_state", state)',
                                                      '+\tvar stock: Dictionary = (state.get("resource_stock", {}) as '
                                                      'Dictionary).duplicate(true) if state.get("resource_stock", {}) '
                                                      'is Dictionary else {}',
                                                      '+\tvar city_ids: Array = '
                                                      '_worldmap.call("_get_national_payment_city_ids_mvp")',
                                                      '+\tfor index in city_ids.size():',
                                                      '+\t\t_worldmap.call("_set_city_storage", str(city_ids[index]), '
                                                      'stock if index == 0 else {})',
                                                      '+',
                                                      '+',
                                                      '+# Queue 36: set the national gold through the cities (capital '
                                                      'gets the amount, the other owned cities 0).',
                                                      '+func _set_national_gold(gold: int) -> void:',
                                                      '+\tvar city_ids: Array = '
                                                      '_worldmap.call("_get_national_payment_city_ids_mvp")',
                                                      '+\tfor index in city_ids.size():',
                                                      '+\t\tvar stock: Dictionary = '
                                                      '_worldmap.call("_get_city_storage", str(city_ids[index]))',
                                                      '+\t\tstock["gold"] = gold if index == 0 else 0',
                                                      '+\t\t_worldmap.call("_set_city_storage", str(city_ids[index]), '
                                                      'stock)',
                                                      '+'],
 'tests/scripts/test_worldmap_diplomacy_state_extraction.gd': ['-\t_worldmap.set("_player_state", state)',
                                                               '+\t_set_state(state)',
                                                               '-\t_worldmap.set("_player_state", state)',
                                                               '+\t_set_state(state)',
                                                               '-\t_worldmap.set("_player_state", '
                                                               'before.duplicate(true))',
                                                               '+\t_set_state(before.duplicate(true))',
                                                               '-\t_worldmap.set("_player_state", state)',
                                                               '+\t_set_state(state)',
                                                               '-\t_worldmap.set("_player_state", '
                                                               'before.duplicate(true))',
                                                               '+\t_set_state(before.duplicate(true))',
                                                               '+',
                                                               '+# Queue 36 (STOCK-AUTHORITY-P0): the national stock '
                                                               "is only the sum of the owned cities' resource_stock, "
                                                               'so the stock a',
                                                               '+# test puts in _player_state is seeded into the first '
                                                               'national payment city (the capital) and the other '
                                                               'owned cities',
                                                               '+# are emptied. A state reset therefore resets the '
                                                               'city stock too.',
                                                               '+func _set_state(state: Dictionary) -> void:',
                                                               '+\t_worldmap.set("_player_state", state)',
                                                               '+\tvar stock: Dictionary = '
                                                               '(state.get("resource_stock", {}) as '
                                                               'Dictionary).duplicate(true) if '
                                                               'state.get("resource_stock", {}) is Dictionary else {}',
                                                               '+\tvar city_ids: Array = '
                                                               '_worldmap.call("_get_national_payment_city_ids_mvp")',
                                                               '+\tfor index in city_ids.size():',
                                                               '+\t\t_worldmap.call("_set_city_storage", '
                                                               'str(city_ids[index]), stock if index == 0 else {})',
                                                               '+'],
 'tests/scripts/test_worldmap_diplomacy_validation_extraction.gd': ['-\t_worldmap.set("_player_state", state)',
                                                                    '+\t_set_state(state)',
                                                                    '+',
                                                                    '+# Queue 36 (STOCK-AUTHORITY-P0): the national '
                                                                    "stock is only the sum of the owned cities' "
                                                                    'resource_stock, so the stock a',
                                                                    '+# test puts in _player_state is seeded into the '
                                                                    'first national payment city (the capital) and the '
                                                                    'other owned cities',
                                                                    '+# are emptied. A state reset therefore resets '
                                                                    'the city stock too.',
                                                                    '+func _set_state(state: Dictionary) -> void:',
                                                                    '+\t_worldmap.set("_player_state", state)',
                                                                    '+\tvar stock: Dictionary = '
                                                                    '(state.get("resource_stock", {}) as '
                                                                    'Dictionary).duplicate(true) if '
                                                                    'state.get("resource_stock", {}) is Dictionary '
                                                                    'else {}',
                                                                    '+\tvar city_ids: Array = '
                                                                    '_worldmap.call("_get_national_payment_city_ids_mvp")',
                                                                    '+\tfor index in city_ids.size():',
                                                                    '+\t\t_worldmap.call("_set_city_storage", '
                                                                    'str(city_ids[index]), stock if index == 0 else '
                                                                    '{})',
                                                                    '+']}


# Queue 39 CITIES65 0.7 (Kim approved 11-27, re-pin allowed): the code commit that added the 52 unclaimed cities.
# worldmap_main.gd must equal that commit and differ from the P0-stock text by exactly this delta (CITY_HUD_DATA rows,
# 상도 name, the roster call). Empty checkpoint = not approved yet.
CITIES65_CHECKPOINT = "215de311b325c15d49f6c7d394f562ef797c246d"
EXPECTED_CITIES65_MAIN_DELTA: list[str] = ['-\t"pyeongyang": {"id": "pyeongyang", "name": "평양", "owner": "goguryeo", "nation": "goguryeo", "region": "한반도", '
 '"region_key": "region.korean_peninsula", "type": "production_city", "population": 42000, "population_rating": 3, '
 '"commerce_rating": 3, "gold": 420, "food": 512, "troops": 280, "public_order": 66, "commerce": 42, "agriculture": '
 '68, "defense": 3, "governor_id": "gwanggaeto", "governor_policy_id": "military", "stationed_hero_ids": '
 '["gwanggaeto", "eulji_mundeok", "dorim", "cheok_jun_gyeong"], "hero_ids": ["gwanggaeto", "eulji_mundeok", "dorim", '
 '"cheok_jun_gyeong"], "loyalty": 72, "resources": "쌀 ★★★ / 보리 ★★★ / 수산물 ★ / 목재 ★★★ / 철 ★★ / 말 ★★★ / 비단 ★ / 소금 ★", '
 '"military": "도시 주둔군 280 / 치안 기준 500 / 방어력 3", "trade": "내부 교역로: 한성-카라코룸 연결 후보", "rating": "인구 ★★★ · 상업력 ★★★ · 금전 '
 '420", "resource_seed": {"rice": 3, "barley": 3, "seafood": 1, "wood": 3, "iron": 2, "horses": 3, "silk": 1, "salt": '
 '1, "gold": 420, "specialty": 1}, "domestic_seed": {"publicSupport": 62, "publicOrder": 66, "agriculture": 68, '
 '"commerce": 42, "stability": 58}, "yield_seed": {"riceHarvest": 340, "barleyHarvest": 160, "seafoodPerTurn": 12, '
 '"commerceIncome": 90, "specialtyIncome": 260}},',
 '-\t"karakorum": {"id": "karakorum", "name": "카라코룸", "owner": "mongol_faction", "nation": "mongol_faction", "region": '
 '"북방초원", "region_key": "region.northern_steppe", "type": "military_fortress", "population": 36000, '
 '"population_rating": 3, "commerce_rating": 2, "gold": 620, "food": 380, "troops": 460, "public_order": 74, '
 '"commerce": 44, "agriculture": 42, "defense": 4, "governor_id": "genghis_khan", "governor_policy_id": "military", '
 '"stationed_hero_ids": ["genghis_khan", "subutai", "jebe"], "hero_ids": ["genghis_khan", "subutai", "jebe"], '
 '"loyalty": 78, "resources": "쌀 ★ / 보리 ★★★★ / 수산물 - / 목재 ★★ / 철 ★★★★ / 말 ★★★★★ / 비단 ★★ / 소금 ★", "military": "도시 주둔군 '
 '460 / 치안 기준 900 / 방어력 4", "trade": "내부 교역로: 평양-업성 북방 연결", "rating": "인구 ★★★ · 상업력 ★★ · 금전 620", "resource_seed": '
 '{"rice": 1, "barley": 4, "seafood": 0, "wood": 2, "iron": 4, "horses": 5, "silk": 2, "salt": 1, "gold": 620, '
 '"specialty": 2}, "domestic_seed": {"publicSupport": 68, "publicOrder": 74, "agriculture": 42, "commerce": 44, '
 '"stability": 70}, "yield_seed": {"riceHarvest": 160, "barleyHarvest": 220, "seafoodPerTurn": 0, "commerceIncome": '
 '105, "specialtyIncome": 360}},',
 '+\t"pyeongyang": {"id": "pyeongyang", "name": "평양", "owner": "goguryeo", "nation": "goguryeo", "region": "한반도", '
 '"region_key": "region.korean_peninsula", "type": "production_city", "population": 42000, "population_rating": 3, '
 '"commerce_rating": 3, "gold": 420, "food": 512, "troops": 280, "public_order": 66, "commerce": 42, "agriculture": '
 '68, "defense": 3, "governor_id": "gwanggaeto", "governor_policy_id": "military", "stationed_hero_ids": '
 '["gwanggaeto", "eulji_mundeok", "dorim", "cheok_jun_gyeong"], "hero_ids": ["gwanggaeto", "eulji_mundeok", "dorim", '
 '"cheok_jun_gyeong"], "loyalty": 72, "resources": "쌀 ★★★ / 보리 ★★★ / 수산물 ★ / 목재 ★★★ / 철 ★★ / 말 ★★★ / 비단 ★ / 소금 ★", '
 '"military": "도시 주둔군 280 / 치안 기준 500 / 방어력 3", "trade": "내부 교역로: 한성-상도 연결 후보", "rating": "인구 ★★★ · 상업력 ★★★ · 금전 420", '
 '"resource_seed": {"rice": 3, "barley": 3, "seafood": 1, "wood": 3, "iron": 2, "horses": 3, "silk": 1, "salt": 1, '
 '"gold": 420, "specialty": 1}, "domestic_seed": {"publicSupport": 62, "publicOrder": 66, "agriculture": 68, '
 '"commerce": 42, "stability": 58}, "yield_seed": {"riceHarvest": 340, "barleyHarvest": 160, "seafoodPerTurn": 12, '
 '"commerceIncome": 90, "specialtyIncome": 260}},',
 '+\t"karakorum": {"id": "karakorum", "name": "상도", "owner": "mongol_faction", "nation": "mongol_faction", "region": '
 '"내몽골", "region_key": "region.northern_steppe", "type": "military_fortress", "population": 36000, '
 '"population_rating": 3, "commerce_rating": 2, "gold": 620, "food": 380, "troops": 460, "public_order": 74, '
 '"commerce": 44, "agriculture": 42, "defense": 4, "governor_id": "genghis_khan", "governor_policy_id": "military", '
 '"stationed_hero_ids": ["genghis_khan", "subutai", "jebe"], "hero_ids": ["genghis_khan", "subutai", "jebe"], '
 '"loyalty": 78, "resources": "쌀 ★ / 보리 ★★★★ / 수산물 - / 목재 ★★ / 철 ★★★★ / 말 ★★★★★ / 비단 ★★ / 소금 ★", "military": "도시 주둔군 '
 '460 / 치안 기준 900 / 방어력 4", "trade": "내부 교역로: 평양-업성 북방 연결", "rating": "인구 ★★★ · 상업력 ★★ · 금전 620", "resource_seed": '
 '{"rice": 1, "barley": 4, "seafood": 0, "wood": 2, "iron": 4, "horses": 5, "silk": 2, "salt": 1, "gold": 620, '
 '"specialty": 2}, "domestic_seed": {"publicSupport": 68, "publicOrder": 74, "agriculture": 42, "commerce": 44, '
 '"stability": 70}, "yield_seed": {"riceHarvest": 160, "barleyHarvest": 220, "seafoodPerTurn": 0, "commerceIncome": '
 '105, "specialtyIncome": 360}},',
 '-\t"yecheng": {"id": "yecheng", "name": "업성", "owner": "wei", "nation": "wei", "region": "중국대륙", "region_key": '
 '"region.china_mainland", "type": "military_fortress", "population": 55000, "population_rating": 4, '
 '"commerce_rating": 3, "gold": 720, "food": 550, "troops": 450, "public_order": 68, "commerce": 52, "agriculture": '
 '64, "defense": 5, "governor_id": "cao_cao", "governor_policy_id": "military", "stationed_hero_ids": ["cao_cao", '
 '"xiahou_dun", "xun_yu", "guo_jia"], "hero_ids": ["cao_cao", "xiahou_dun", "xun_yu", "guo_jia"], "loyalty": 70, '
 '"resources": "쌀 ★★★ / 보리 ★★★★ / 수산물 - / 목재 ★★ / 철 ★★★★★ / 말 ★★★★ / 비단 ★★ / 소금 ★", "military": "도시 주둔군 450 / 치안 기준 '
 '1000 / 방어력 5", "trade": "내부 교역로: 낙양-건업-카라코룸 연결", "rating": "인구 ★★★★ · 상업력 ★★★ · 금전 720", "resource_seed": {"rice": '
 '3, "barley": 4, "seafood": 0, "wood": 2, "iron": 5, "horses": 4, "silk": 2, "salt": 1, "gold": 720, "specialty": 1}, '
 '"domestic_seed": {"publicSupport": 60, "publicOrder": 68, "agriculture": 64, "commerce": 52, "stability": 58}, '
 '"yield_seed": {"riceHarvest": 350, "barleyHarvest": 200, "seafoodPerTurn": 0, "commerceIncome": 110, '
 '"specialtyIncome": 280}},',
 '+\t"yecheng": {"id": "yecheng", "name": "업성", "owner": "wei", "nation": "wei", "region": "중국대륙", "region_key": '
 '"region.china_mainland", "type": "military_fortress", "population": 55000, "population_rating": 4, '
 '"commerce_rating": 3, "gold": 720, "food": 550, "troops": 450, "public_order": 68, "commerce": 52, "agriculture": '
 '64, "defense": 5, "governor_id": "cao_cao", "governor_policy_id": "military", "stationed_hero_ids": ["cao_cao", '
 '"xiahou_dun", "xun_yu", "guo_jia"], "hero_ids": ["cao_cao", "xiahou_dun", "xun_yu", "guo_jia"], "loyalty": 70, '
 '"resources": "쌀 ★★★ / 보리 ★★★★ / 수산물 - / 목재 ★★ / 철 ★★★★★ / 말 ★★★★ / 비단 ★★ / 소금 ★", "military": "도시 주둔군 450 / 치안 기준 '
 '1000 / 방어력 5", "trade": "내부 교역로: 낙양-건업-상도 연결", "rating": "인구 ★★★★ · 상업력 ★★★ · 금전 720", "resource_seed": {"rice": 3, '
 '"barley": 4, "seafood": 0, "wood": 2, "iron": 5, "horses": 4, "silk": 2, "salt": 1, "gold": 720, "specialty": 1}, '
 '"domestic_seed": {"publicSupport": 60, "publicOrder": 68, "agriculture": 64, "commerce": 52, "stability": 58}, '
 '"yield_seed": {"riceHarvest": 350, "barleyHarvest": 200, "seafoodPerTurn": 0, "commerceIncome": 110, '
 '"specialtyIncome": 280}},',
 '+\t# Queue 39 (CITIES65 0.7): 52 unclaimed cities (빈 성) — owner "", 0 troops, display-only minimum values.',
 '+\t"ansiseong": {"id": "ansiseong", "name": "안시성", "owner": "", "nation": "", "region": "만주", "region_key": '
 '"region.korean_peninsula", "type": "military_fortress", "population": 1000, "population_rating": 1, '
 '"commerce_rating": 1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, '
 '"defense": 1, "governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": '
 '[], "loyalty": 50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", '
 '"resource_seed": {"rice": 0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, '
 '"gold": 0, "specialty": 0}, "domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": '
 '10, "stability": 50}, "yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, '
 '"specialtyIncome": 0}},',
 '+\t"gungnaeseong": {"id": "gungnaeseong", "name": "국내성", "owner": "", "nation": "", "region": "만주", "region_key": '
 '"region.korean_peninsula", "type": "military_fortress", "population": 1000, "population_rating": 1, '
 '"commerce_rating": 1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, '
 '"defense": 1, "governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": '
 '[], "loyalty": 50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", '
 '"resource_seed": {"rice": 0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, '
 '"gold": 0, "specialty": 0}, "domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": '
 '10, "stability": 50}, "yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, '
 '"specialtyIncome": 0}},',
 '+\t"sanggyeong_yongcheonbu": {"id": "sanggyeong_yongcheonbu", "name": "상경 용천부", "owner": "", "nation": "", "region": '
 '"만주", "region_key": "region.korean_peninsula", "type": "commercial_capital", "population": 1000, '
 '"population_rating": 1, "commerce_rating": 1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, '
 '"agriculture": 10, "defense": 1, "governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": '
 '[], "hero_ids": [], "loyalty": 50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 '
 '없음)", "resource_seed": {"rice": 0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": '
 '0, "gold": 0, "specialty": 0}, "domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, '
 '"commerce": 10, "stability": 50}, "yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, '
 '"commerceIncome": 0, "specialtyIncome": 0}},',
 '+\t"byeokjin": {"id": "byeokjin", "name": "벽진 성주", "owner": "", "nation": "", "region": "한반도", "region_key": '
 '"region.korean_peninsula", "type": "production_city", "population": 1000, "population_rating": 1, "commerce_rating": '
 '1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, "defense": 1, '
 '"governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": [], "loyalty": '
 '50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", "resource_seed": {"rice": '
 '0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, "gold": 0, "specialty": 0}, '
 '"domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": 10, "stability": 50}, '
 '"yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, "specialtyIncome": '
 '0}},',
 '+\t"cheorwon": {"id": "cheorwon", "name": "철원", "owner": "", "nation": "", "region": "한반도", "region_key": '
 '"region.korean_peninsula", "type": "military_fortress", "population": 1000, "population_rating": 1, '
 '"commerce_rating": 1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, '
 '"defense": 1, "governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": '
 '[], "loyalty": 50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", '
 '"resource_seed": {"rice": 0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, '
 '"gold": 0, "specialty": 0}, "domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": '
 '10, "stability": 50}, "yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, '
 '"specialtyIncome": 0}},',
 '+\t"gaeseong": {"id": "gaeseong", "name": "개성", "owner": "", "nation": "", "region": "한반도", "region_key": '
 '"region.korean_peninsula", "type": "commercial_capital", "population": 1000, "population_rating": 1, '
 '"commerce_rating": 1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, '
 '"defense": 1, "governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": '
 '[], "loyalty": 50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", '
 '"resource_seed": {"rice": 0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, '
 '"gold": 0, "specialty": 0}, "domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": '
 '10, "stability": 50}, "yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, '
 '"specialtyIncome": 0}},',
 '+\t"goryeong": {"id": "goryeong", "name": "고령", "owner": "", "nation": "", "region": "한반도", "region_key": '
 '"region.korean_peninsula", "type": "production_city", "population": 1000, "population_rating": 1, "commerce_rating": '
 '1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, "defense": 1, '
 '"governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": [], "loyalty": '
 '50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", "resource_seed": {"rice": '
 '0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, "gold": 0, "specialty": 0}, '
 '"domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": 10, "stability": 50}, '
 '"yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, "specialtyIncome": '
 '0}},',
 '+\t"jeju": {"id": "jeju", "name": "제주", "owner": "", "nation": "", "region": "한반도", "region_key": '
 '"region.korean_peninsula", "type": "coastal_trade_city", "population": 1000, "population_rating": 1, '
 '"commerce_rating": 1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, '
 '"defense": 1, "governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": '
 '[], "loyalty": 50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", '
 '"resource_seed": {"rice": 0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, '
 '"gold": 0, "specialty": 0}, "domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": '
 '10, "stability": 50}, "yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, '
 '"specialtyIncome": 0}},',
 '+\t"jeonju": {"id": "jeonju", "name": "전주", "owner": "", "nation": "", "region": "한반도", "region_key": '
 '"region.korean_peninsula", "type": "production_city", "population": 1000, "population_rating": 1, "commerce_rating": '
 '1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, "defense": 1, '
 '"governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": [], "loyalty": '
 '50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", "resource_seed": {"rice": '
 '0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, "gold": 0, "specialty": 0}, '
 '"domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": 10, "stability": 50}, '
 '"yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, "specialtyIncome": '
 '0}},',
 '+\t"jinju": {"id": "jinju", "name": "진주 강주", "owner": "", "nation": "", "region": "한반도", "region_key": '
 '"region.korean_peninsula", "type": "coastal_trade_city", "population": 1000, "population_rating": 1, '
 '"commerce_rating": 1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, '
 '"defense": 1, "governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": '
 '[], "loyalty": 50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", '
 '"resource_seed": {"rice": 0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, '
 '"gold": 0, "specialty": 0}, "domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": '
 '10, "stability": 50}, "yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, '
 '"specialtyIncome": 0}},',
 '+\t"myeongju": {"id": "myeongju", "name": "명주 강릉", "owner": "", "nation": "", "region": "한반도", "region_key": '
 '"region.korean_peninsula", "type": "coastal_trade_city", "population": 1000, "population_rating": 1, '
 '"commerce_rating": 1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, '
 '"defense": 1, "governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": '
 '[], "loyalty": 50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", '
 '"resource_seed": {"rice": 0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, '
 '"gold": 0, "specialty": 0}, "domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": '
 '10, "stability": 50}, "yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, '
 '"specialtyIncome": 0}},',
 '+\t"naju": {"id": "naju", "name": "나주", "owner": "", "nation": "", "region": "한반도", "region_key": '
 '"region.korean_peninsula", "type": "river_trade_city", "population": 1000, "population_rating": 1, '
 '"commerce_rating": 1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, '
 '"defense": 1, "governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": '
 '[], "loyalty": 50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", '
 '"resource_seed": {"rice": 0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, '
 '"gold": 0, "specialty": 0}, "domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": '
 '10, "stability": 50}, "yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, '
 '"specialtyIncome": 0}},',
 '+\t"sangju": {"id": "sangju", "name": "상주", "owner": "", "nation": "", "region": "한반도", "region_key": '
 '"region.korean_peninsula", "type": "production_city", "population": 1000, "population_rating": 1, "commerce_rating": '
 '1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, "defense": 1, '
 '"governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": [], "loyalty": '
 '50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", "resource_seed": {"rice": '
 '0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, "gold": 0, "specialty": 0}, '
 '"domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": 10, "stability": 50}, '
 '"yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, "specialtyIncome": '
 '0}},',
 '+\t"aizu": {"id": "aizu", "name": "아이즈", "owner": "", "nation": "", "region": "일본", "region_key": '
 '"region.japanese_archipelago", "type": "production_city", "population": 1000, "population_rating": 1, '
 '"commerce_rating": 1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, '
 '"defense": 1, "governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": '
 '[], "loyalty": 50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", '
 '"resource_seed": {"rice": 0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, '
 '"gold": 0, "specialty": 0}, "domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": '
 '10, "stability": 50}, "yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, '
 '"specialtyIncome": 0}},',
 '+\t"bungo": {"id": "bungo", "name": "분고 후나이", "owner": "", "nation": "", "region": "일본", "region_key": '
 '"region.japanese_archipelago", "type": "coastal_trade_city", "population": 1000, "population_rating": 1, '
 '"commerce_rating": 1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, '
 '"defense": 1, "governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": '
 '[], "loyalty": 50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", '
 '"resource_seed": {"rice": 0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, '
 '"gold": 0, "specialty": 0}, "domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": '
 '10, "stability": 50}, "yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, '
 '"specialtyIncome": 0}},',
 '+\t"echigo": {"id": "echigo", "name": "에치고", "owner": "", "nation": "", "region": "일본", "region_key": '
 '"region.japanese_archipelago", "type": "military_fortress", "population": 1000, "population_rating": 1, '
 '"commerce_rating": 1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, '
 '"defense": 1, "governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": '
 '[], "loyalty": 50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", '
 '"resource_seed": {"rice": 0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, '
 '"gold": 0, "specialty": 0}, "domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": '
 '10, "stability": 50}, "yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, '
 '"specialtyIncome": 0}},',
 '+\t"hiroshima": {"id": "hiroshima", "name": "히로시마", "owner": "", "nation": "", "region": "일본", "region_key": '
 '"region.japanese_archipelago", "type": "coastal_trade_city", "population": 1000, "population_rating": 1, '
 '"commerce_rating": 1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, '
 '"defense": 1, "governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": '
 '[], "loyalty": 50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", '
 '"resource_seed": {"rice": 0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, '
 '"gold": 0, "specialty": 0}, "domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": '
 '10, "stability": 50}, "yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, '
 '"specialtyIncome": 0}},',
 '+\t"hitachi": {"id": "hitachi", "name": "히타치 미토", "owner": "", "nation": "", "region": "일본", "region_key": '
 '"region.japanese_archipelago", "type": "production_city", "population": 1000, "population_rating": 1, '
 '"commerce_rating": 1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, '
 '"defense": 1, "governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": '
 '[], "loyalty": 50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", '
 '"resource_seed": {"rice": 0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, '
 '"gold": 0, "specialty": 0}, "domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": '
 '10, "stability": 50}, "yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, '
 '"specialtyIncome": 0}},',
 '+\t"hizen": {"id": "hizen", "name": "히젠 사가", "owner": "", "nation": "", "region": "일본", "region_key": '
 '"region.japanese_archipelago", "type": "coastal_trade_city", "population": 1000, "population_rating": 1, '
 '"commerce_rating": 1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, '
 '"defense": 1, "governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": '
 '[], "loyalty": 50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", '
 '"resource_seed": {"rice": 0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, '
 '"gold": 0, "specialty": 0}, "domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": '
 '10, "stability": 50}, "yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, '
 '"specialtyIncome": 0}},',
 '+\t"kagoshima": {"id": "kagoshima", "name": "가고시마", "owner": "", "nation": "", "region": "일본", "region_key": '
 '"region.japanese_archipelago", "type": "coastal_trade_city", "population": 1000, "population_rating": 1, '
 '"commerce_rating": 1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, '
 '"defense": 1, "governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": '
 '[], "loyalty": 50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", '
 '"resource_seed": {"rice": 0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, '
 '"gold": 0, "specialty": 0}, "domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": '
 '10, "stability": 50}, "yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, '
 '"specialtyIncome": 0}},',
 '+\t"kitaomi": {"id": "kitaomi", "name": "북오미 오다니", "owner": "", "nation": "", "region": "일본", "region_key": '
 '"region.japanese_archipelago", "type": "military_fortress", "population": 1000, "population_rating": 1, '
 '"commerce_rating": 1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, '
 '"defense": 1, "governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": '
 '[], "loyalty": 50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", '
 '"resource_seed": {"rice": 0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, '
 '"gold": 0, "specialty": 0}, "domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": '
 '10, "stability": 50}, "yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, '
 '"specialtyIncome": 0}},',
 '+\t"kofu": {"id": "kofu", "name": "고후", "owner": "", "nation": "", "region": "일본", "region_key": '
 '"region.japanese_archipelago", "type": "military_fortress", "population": 1000, "population_rating": 1, '
 '"commerce_rating": 1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, '
 '"defense": 1, "governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": '
 '[], "loyalty": 50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", '
 '"resource_seed": {"rice": 0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, '
 '"gold": 0, "specialty": 0}, "domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": '
 '10, "stability": 50}, "yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, '
 '"specialtyIncome": 0}},',
 '+\t"nagoya": {"id": "nagoya", "name": "나고야", "owner": "", "nation": "", "region": "일본", "region_key": '
 '"region.japanese_archipelago", "type": "coastal_trade_city", "population": 1000, "population_rating": 1, '
 '"commerce_rating": 1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, '
 '"defense": 1, "governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": '
 '[], "loyalty": 50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", '
 '"resource_seed": {"rice": 0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, '
 '"gold": 0, "specialty": 0}, "domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": '
 '10, "stability": 50}, "yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, '
 '"specialtyIncome": 0}},',
 '+\t"odawara": {"id": "odawara", "name": "오다와라", "owner": "", "nation": "", "region": "일본", "region_key": '
 '"region.japanese_archipelago", "type": "military_fortress", "population": 1000, "population_rating": 1, '
 '"commerce_rating": 1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, '
 '"defense": 1, "governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": '
 '[], "loyalty": 50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", '
 '"resource_seed": {"rice": 0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, '
 '"gold": 0, "specialty": 0}, "domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": '
 '10, "stability": 50}, "yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, '
 '"specialtyIncome": 0}},',
 '+\t"sendai": {"id": "sendai", "name": "센다이", "owner": "", "nation": "", "region": "일본", "region_key": '
 '"region.japanese_archipelago", "type": "production_city", "population": 1000, "population_rating": 1, '
 '"commerce_rating": 1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, '
 '"defense": 1, "governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": '
 '[], "loyalty": 50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", '
 '"resource_seed": {"rice": 0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, '
 '"gold": 0, "specialty": 0}, "domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": '
 '10, "stability": 50}, "yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, '
 '"specialtyIncome": 0}},',
 '+\t"tosa": {"id": "tosa", "name": "토사", "owner": "", "nation": "", "region": "일본", "region_key": '
 '"region.japanese_archipelago", "type": "coastal_trade_city", "population": 1000, "population_rating": 1, '
 '"commerce_rating": 1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, '
 '"defense": 1, "governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": '
 '[], "loyalty": 50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", '
 '"resource_seed": {"rice": 0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, '
 '"gold": 0, "specialty": 0}, "domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": '
 '10, "stability": 50}, "yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, '
 '"specialtyIncome": 0}},',
 '+\t"jiangdong": {"id": "jiangdong", "name": "강동", "owner": "", "nation": "", "region": "강남", "region_key": '
 '"region.china_mainland", "type": "river_trade_city", "population": 1000, "population_rating": 1, "commerce_rating": '
 '1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, "defense": 1, '
 '"governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": [], "loyalty": '
 '50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", "resource_seed": {"rice": '
 '0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, "gold": 0, "specialty": 0}, '
 '"domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": 10, "stability": 50}, '
 '"yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, "specialtyIncome": '
 '0}},',
 '+\t"lingnan": {"id": "lingnan", "name": "영남 광주", "owner": "", "nation": "", "region": "강남", "region_key": '
 '"region.china_mainland", "type": "coastal_trade_city", "population": 1000, "population_rating": 1, '
 '"commerce_rating": 1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, '
 '"defense": 1, "governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": '
 '[], "loyalty": 50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", '
 '"resource_seed": {"rice": 0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, '
 '"gold": 0, "specialty": 0}, "domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": '
 '10, "stability": 50}, "yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, '
 '"specialtyIncome": 0}},',
 '+\t"yangzhou": {"id": "yangzhou", "name": "양주", "owner": "", "nation": "", "region": "강남", "region_key": '
 '"region.china_mainland", "type": "river_trade_city", "population": 1000, "population_rating": 1, "commerce_rating": '
 '1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, "defense": 1, '
 '"governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": [], "loyalty": '
 '50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", "resource_seed": {"rice": '
 '0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, "gold": 0, "specialty": 0}, '
 '"domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": 10, "stability": 50}, '
 '"yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, "specialtyIncome": '
 '0}},',
 '+\t"changsha": {"id": "changsha", "name": "장사", "owner": "", "nation": "", "region": "남방", "region_key": '
 '"region.china_mainland", "type": "river_trade_city", "population": 1000, "population_rating": 1, "commerce_rating": '
 '1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, "defense": 1, '
 '"governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": [], "loyalty": '
 '50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", "resource_seed": {"rice": '
 '0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, "gold": 0, "specialty": 0}, '
 '"domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": 10, "stability": 50}, '
 '"yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, "specialtyIncome": '
 '0}},',
 '+\t"hetuala": {"id": "hetuala", "name": "허투알라", "owner": "", "nation": "", "region": "만주", "region_key": '
 '"region.china_mainland", "type": "military_fortress", "population": 1000, "population_rating": 1, "commerce_rating": '
 '1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, "defense": 1, '
 '"governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": [], "loyalty": '
 '50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", "resource_seed": {"rice": '
 '0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, "gold": 0, "specialty": 0}, '
 '"domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": 10, "stability": 50}, '
 '"yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, "specialtyIncome": '
 '0}},',
 '+\t"huining": {"id": "huining", "name": "회령", "owner": "", "nation": "", "region": "만주", "region_key": '
 '"region.china_mainland", "type": "military_fortress", "population": 1000, "population_rating": 1, "commerce_rating": '
 '1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, "defense": 1, '
 '"governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": [], "loyalty": '
 '50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", "resource_seed": {"rice": '
 '0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, "gold": 0, "specialty": 0}, '
 '"domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": 10, "stability": 50}, '
 '"yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, "specialtyIncome": '
 '0}},',
 '+\t"liaodong": {"id": "liaodong", "name": "요동 양평", "owner": "", "nation": "", "region": "만주", "region_key": '
 '"region.china_mainland", "type": "military_fortress", "population": 1000, "population_rating": 1, "commerce_rating": '
 '1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, "defense": 1, '
 '"governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": [], "loyalty": '
 '50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", "resource_seed": {"rice": '
 '0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, "gold": 0, "specialty": 0}, '
 '"domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": 10, "stability": 50}, '
 '"yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, "specialtyIncome": '
 '0}},',
 '+\t"shangjing": {"id": "shangjing", "name": "상경", "owner": "", "nation": "", "region": "만주", "region_key": '
 '"region.china_mainland", "type": "military_fortress", "population": 1000, "population_rating": 1, "commerce_rating": '
 '1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, "defense": 1, '
 '"governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": [], "loyalty": '
 '50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", "resource_seed": {"rice": '
 '0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, "gold": 0, "specialty": 0}, '
 '"domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": 10, "stability": 50}, '
 '"yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, "specialtyIncome": '
 '0}},',
 '+\t"lhasa": {"id": "lhasa", "name": "라싸", "owner": "", "nation": "", "region": "서남", "region_key": '
 '"region.china_mainland", "type": "military_fortress", "population": 1000, "population_rating": 1, "commerce_rating": '
 '1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, "defense": 1, '
 '"governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": [], "loyalty": '
 '50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", "resource_seed": {"rice": '
 '0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, "gold": 0, "specialty": 0}, '
 '"domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": 10, "stability": 50}, '
 '"yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, "specialtyIncome": '
 '0}},',
 '+\t"nanzhong": {"id": "nanzhong", "name": "운남(남중)", "owner": "", "nation": "", "region": "서남", "region_key": '
 '"region.china_mainland", "type": "production_city", "population": 1000, "population_rating": 1, "commerce_rating": '
 '1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, "defense": 1, '
 '"governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": [], "loyalty": '
 '50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", "resource_seed": {"rice": '
 '0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, "gold": 0, "specialty": 0}, '
 '"domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": 10, "stability": 50}, '
 '"yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, "specialtyIncome": '
 '0}},',
 '+\t"wuguo": {"id": "wuguo", "name": "오과 독룡", "owner": "", "nation": "", "region": "서남", "region_key": '
 '"region.china_mainland", "type": "military_fortress", "population": 1000, "population_rating": 1, "commerce_rating": '
 '1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, "defense": 1, '
 '"governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": [], "loyalty": '
 '50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", "resource_seed": {"rice": '
 '0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, "gold": 0, "specialty": 0}, '
 '"domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": 10, "stability": 50}, '
 '"yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, "specialtyIncome": '
 '0}},',
 '+\t"yunnan": {"id": "yunnan", "name": "운남", "owner": "", "nation": "", "region": "서남", "region_key": '
 '"region.china_mainland", "type": "production_city", "population": 1000, "population_rating": 1, "commerce_rating": '
 '1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, "defense": 1, '
 '"governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": [], "loyalty": '
 '50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", "resource_seed": {"rice": '
 '0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, "gold": 0, "specialty": 0}, '
 '"domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": 10, "stability": 50}, '
 '"yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, "specialtyIncome": '
 '0}},',
 '+\t"hexi": {"id": "hexi", "name": "하서 고장", "owner": "", "nation": "", "region": "서북", "region_key": '
 '"region.china_mainland", "type": "military_fortress", "population": 1000, "population_rating": 1, "commerce_rating": '
 '1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, "defense": 1, '
 '"governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": [], "loyalty": '
 '50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", "resource_seed": {"rice": '
 '0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, "gold": 0, "specialty": 0}, '
 '"domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": 10, "stability": 50}, '
 '"yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, "specialtyIncome": '
 '0}},',
 '+\t"longxi": {"id": "longxi", "name": "농서", "owner": "", "nation": "", "region": "서북", "region_key": '
 '"region.china_mainland", "type": "military_fortress", "population": 1000, "population_rating": 1, "commerce_rating": '
 '1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, "defense": 1, '
 '"governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": [], "loyalty": '
 '50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", "resource_seed": {"rice": '
 '0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, "gold": 0, "specialty": 0}, '
 '"domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": 10, "stability": 50}, '
 '"yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, "specialtyIncome": '
 '0}},',
 '+\t"xingqing": {"id": "xingqing", "name": "흥경", "owner": "", "nation": "", "region": "서북", "region_key": '
 '"region.china_mainland", "type": "military_fortress", "population": 1000, "population_rating": 1, "commerce_rating": '
 '1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, "defense": 1, '
 '"governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": [], "loyalty": '
 '50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", "resource_seed": {"rice": '
 '0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, "gold": 0, "specialty": 0}, '
 '"domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": 10, "stability": 50}, '
 '"yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, "specialtyIncome": '
 '0}},',
 '+\t"ordubaliq": {"id": "ordubaliq", "name": "오르두발릭", "owner": "", "nation": "", "region": "오르도스", "region_key": '
 '"region.china_mainland", "type": "military_fortress", "population": 1000, "population_rating": 1, "commerce_rating": '
 '1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, "defense": 1, '
 '"governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": [], "loyalty": '
 '50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", "resource_seed": {"rice": '
 '0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, "gold": 0, "specialty": 0}, '
 '"domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": 10, "stability": 50}, '
 '"yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, "specialtyIncome": '
 '0}},',
 '+\t"orkhon": {"id": "orkhon", "name": "오르혼", "owner": "", "nation": "", "region": "오르도스", "region_key": '
 '"region.china_mainland", "type": "military_fortress", "population": 1000, "population_rating": 1, "commerce_rating": '
 '1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, "defense": 1, '
 '"governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": [], "loyalty": '
 '50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", "resource_seed": {"rice": '
 '0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, "gold": 0, "specialty": 0}, '
 '"domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": 10, "stability": 50}, '
 '"yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, "specialtyIncome": '
 '0}},',
 '+\t"changan": {"id": "changan", "name": "장안", "owner": "", "nation": "", "region": "중원", "region_key": '
 '"region.china_mainland", "type": "commercial_capital", "population": 1000, "population_rating": 1, '
 '"commerce_rating": 1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, '
 '"defense": 1, "governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": '
 '[], "loyalty": 50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", '
 '"resource_seed": {"rice": 0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, '
 '"gold": 0, "specialty": 0}, "domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": '
 '10, "stability": 50}, "yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, '
 '"specialtyIncome": 0}},',
 '+\t"dadu": {"id": "dadu", "name": "대도", "owner": "", "nation": "", "region": "중원", "region_key": '
 '"region.china_mainland", "type": "commercial_capital", "population": 1000, "population_rating": 1, '
 '"commerce_rating": 1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, '
 '"defense": 1, "governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": '
 '[], "loyalty": 50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", '
 '"resource_seed": {"rice": 0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, '
 '"gold": 0, "specialty": 0}, "domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": '
 '10, "stability": 50}, "yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, '
 '"specialtyIncome": 0}},',
 '+\t"jizhou": {"id": "jizhou", "name": "기주", "owner": "", "nation": "", "region": "중원", "region_key": '
 '"region.china_mainland", "type": "production_city", "population": 1000, "population_rating": 1, "commerce_rating": '
 '1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, "defense": 1, '
 '"governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": [], "loyalty": '
 '50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", "resource_seed": {"rice": '
 '0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, "gold": 0, "specialty": 0}, '
 '"domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": 10, "stability": 50}, '
 '"yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, "specialtyIncome": '
 '0}},',
 '+\t"kaifeng": {"id": "kaifeng", "name": "개봉", "owner": "", "nation": "", "region": "중원", "region_key": '
 '"region.china_mainland", "type": "commercial_capital", "population": 1000, "population_rating": 1, '
 '"commerce_rating": 1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, '
 '"defense": 1, "governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": '
 '[], "loyalty": 50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", '
 '"resource_seed": {"rice": 0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, '
 '"gold": 0, "specialty": 0}, "domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": '
 '10, "stability": 50}, "yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, '
 '"specialtyIncome": 0}},',
 '+\t"pengcheng": {"id": "pengcheng", "name": "팽성", "owner": "", "nation": "", "region": "중원", "region_key": '
 '"region.china_mainland", "type": "river_trade_city", "population": 1000, "population_rating": 1, "commerce_rating": '
 '1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, "defense": 1, '
 '"governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": [], "loyalty": '
 '50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", "resource_seed": {"rice": '
 '0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, "gold": 0, "specialty": 0}, '
 '"domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": 10, "stability": 50}, '
 '"yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, "specialtyIncome": '
 '0}},',
 '+\t"puyang": {"id": "puyang", "name": "복양", "owner": "", "nation": "", "region": "중원", "region_key": '
 '"region.china_mainland", "type": "production_city", "population": 1000, "population_rating": 1, "commerce_rating": '
 '1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, "defense": 1, '
 '"governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": [], "loyalty": '
 '50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", "resource_seed": {"rice": '
 '0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, "gold": 0, "specialty": 0}, '
 '"domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": 10, "stability": 50}, '
 '"yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, "specialtyIncome": '
 '0}},',
 '+\t"xiangyang": {"id": "xiangyang", "name": "양양", "owner": "", "nation": "", "region": "중원", "region_key": '
 '"region.china_mainland", "type": "military_fortress", "population": 1000, "population_rating": 1, "commerce_rating": '
 '1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, "defense": 1, '
 '"governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": [], "loyalty": '
 '50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", "resource_seed": {"rice": '
 '0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, "gold": 0, "specialty": 0}, '
 '"domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": 10, "stability": 50}, '
 '"yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, "specialtyIncome": '
 '0}},',
 '+\t"xianyang": {"id": "xianyang", "name": "함양", "owner": "", "nation": "", "region": "중원", "region_key": '
 '"region.china_mainland", "type": "commercial_capital", "population": 1000, "population_rating": 1, '
 '"commerce_rating": 1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, '
 '"defense": 1, "governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": '
 '[], "loyalty": 50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", '
 '"resource_seed": {"rice": 0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, '
 '"gold": 0, "specialty": 0}, "domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": '
 '10, "stability": 50}, "yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, '
 '"specialtyIncome": 0}},',
 '+\t"xuchang": {"id": "xuchang", "name": "허창", "owner": "", "nation": "", "region": "중원", "region_key": '
 '"region.china_mainland", "type": "production_city", "population": 1000, "population_rating": 1, "commerce_rating": '
 '1, "gold": 0, "food": 0, "troops": 0, "public_order": 50, "commerce": 10, "agriculture": 10, "defense": 1, '
 '"governor_id": "", "governor_policy_id": "follow_chancellor", "stationed_hero_ids": [], "hero_ids": [], "loyalty": '
 '50, "resources": "-", "military": "도시 주둔군 0 / 빈 성", "trade": "-", "rating": "빈 성(주인 없음)", "resource_seed": {"rice": '
 '0, "barley": 0, "seafood": 0, "wood": 0, "iron": 0, "horses": 0, "silk": 0, "salt": 0, "gold": 0, "specialty": 0}, '
 '"domestic_seed": {"publicSupport": 50, "publicOrder": 50, "agriculture": 10, "commerce": 10, "stability": 50}, '
 '"yield_seed": {"riceHarvest": 0, "barleyHarvest": 0, "seafoodPerTurn": 0, "commerceIncome": 0, "specialtyIncome": '
 '0}},',
 '+\tWorldMapCityRosterService.add_missing_city_markers(city_layer, CITY_HUD_DATA)  # Queue 39: 52 unclaimed cities.']


# Queue 41 3D HUD connection (Kim approved 11-27 order, re-pin allowed): the code commit that wired the hidden windows.
# worldmap_main.gd must equal that commit and differ from the CITIES65 text by exactly this delta (city storage / spy
# report / strategy request texts in CityDetailPanel, three missing refresh calls). Empty checkpoint = not approved yet.
HUD41_CHECKPOINT = "2d347342b3b2db0e36b81cb26ae7a0b50f8c43ed"
EXPECTED_HUD41_MAIN_DELTA: list[str] = ['+const WORLDMAP_MANUAL_SAVE_PATH := "user://worldmap_manual_save.json"  # Queue 41: system menu save slot',
 '-\t\t\tcity_detail_status_label.text = ""',
 '+\t\t\tcity_detail_status_label.text = WorldMapHudConnectPresenter.format_strategy_requests(self, "trade")',
 '-\t\t"storage_summary": _format_city_storage_summary(_get_city_storage(city_id, city_data)),',
 '+\t\t"storage_summary": WorldMapHudConnectPresenter.format_city_storage(self, city_id, '
 '_format_city_storage_summary(_get_city_storage(city_id, city_data))),',
 '-\t\tcity_detail_rating_label.text = ""',
 '+\t\tcity_detail_rating_label.text = WorldMapHudConnectPresenter.format_intel_card(self, current_selected_city_id)',
 '-\t\tcity_detail_rating_label.text = ""',
 '+\t\tcity_detail_rating_label.text = WorldMapHudConnectPresenter.format_strategy_requests(self, "diplomacy")',
 '+\t# Queue 41: the research cost left the city stock — refresh the national / city stock now, not at the next click.',
 '+\t_refresh_left_world_status_panel()',
 '+\t_refresh_city_hud_data_bindings()',
 '+\t_refresh_city_hud_data_bindings()  # Queue 41: the reserved cost left the city stock; show it now.',
 '+\t_refresh_left_world_status_panel()  # Queue 41: the spy cost left the city stock; national stock now.',
 '-func _write_worldmap_state_mvp(show_status: bool) -> bool:',
 "+## Queue 41: the system menu's save is its own slot (same JSON), so the turn-end checkpoint — which rewrites",
 '+## WORLDMAP_SAVE_PATH every turn — cannot overwrite it. Load reads it first (else the checkpoint slot, as before).',
 '+func _save_worldmap_manual_slot_mvp() -> bool:',
 '+\treturn _write_worldmap_state_mvp(true, WORLDMAP_MANUAL_SAVE_PATH)',
 '+',
 '+',
 '+func _load_worldmap_manual_slot_mvp() -> void:',
 '+\t_load_worldmap_state(WORLDMAP_MANUAL_SAVE_PATH if FileAccess.file_exists(WORLDMAP_MANUAL_SAVE_PATH) else '
 'WORLDMAP_SAVE_PATH)',
 '+',
 '+',
 '+func _write_worldmap_state_mvp(show_status: bool, path: String = WORLDMAP_SAVE_PATH) -> bool:',
 '-\tvar file := FileAccess.open(WORLDMAP_SAVE_PATH, FileAccess.WRITE)',
 '+\tvar file := FileAccess.open(path, FileAccess.WRITE)',
 '-\t\tpush_warning("[WorldMap] Failed to open worldmap save path: %s" % WORLDMAP_SAVE_PATH)',
 '+\t\tpush_warning("[WorldMap] Failed to open worldmap save path: %s" % path)',
 '-func _load_worldmap_state() -> void:',
 '-\tif not FileAccess.file_exists(WORLDMAP_SAVE_PATH):',
 '+func _load_worldmap_state(path: String = WORLDMAP_SAVE_PATH) -> void:',
 '+\tif not FileAccess.file_exists(path):',
 '-\tvar file := FileAccess.open(WORLDMAP_SAVE_PATH, FileAccess.READ)',
 '+\tvar file := FileAccess.open(path, FileAccess.READ)']


def line_delta(old_text: str, new_text: str) -> list[str]:
    return [
        line
        for line in difflib.unified_diff(old_text.split("\n"), new_text.split("\n"), lineterm="", n=0)
        if not line.startswith(("---", "+++", "@@"))
    ]


def git_show_text(root, commit: str, path: str) -> str:
    return subprocess.check_output(["git", "show", f"{commit}:{path}"], cwd=root).decode("utf-8").replace("\r\n", "\n")


# Queue 46 (PLACEMENT_A + 0.7 roads): three hook lines - the placement-A new game, markers take the runtime owner,
# placement-A static city values restored on load (WorldMapPlacementA).
PLACEMENT46_CHECKPOINT = "1b3bfad812d12385e20d7d17e2dc695ec2877b82"
EXPECTED_PLACEMENT46_MAIN_DELTA: list[str] = ['+\tWorldMapPlacementA.apply_new_game(self)  # Queue 46: placement A (39 cities, 34 factions; the 119 new heroes via '
 'the seeder).',
 '+\t_refresh_city_marker_owner_states_from_runtime()  # Queue 46: markers built from CITY_HUD_DATA take the runtime '
 'owner.',
 '+\tWorldMapPlacementA.restore_static_values(self)  # Queue 46: placement-A city values not in the save; old saves '
 'untouched.']


# Queue 54 (START_STOCK): one line of the load path - a saved city stock is closed for wood / iron / horses
# (WorldMapCityResourceService.close_saved_start_stock), so the new-game start stock is not handed to a save.
START_STOCK54_CHECKPOINT = "b78ad558ad94d85a50c0cc6bc85e6105db8f2c37"
EXPECTED_START_STOCK54_MAIN_DELTA: list[str] = ['-			city_state["resource_stock"] = resource_stock',
 '+			# Queue 54: a saved stock without wood / iron / horses keeps showing 0 (no new-game start stock on a load).',
 '+			city_state["resource_stock"] = _ensure_city_resource_service().close_saved_start_stock(resource_stock)']


# Queue 56 (FACTION_NAMES): one line - the world map's faction label reads the one name table (WorldMapFactionNames,
# faction_names of the runtime placement file) instead of the 13-entry FACTION_LABELS (kept: it orders the AI turn).
FACTION_NAMES56_CHECKPOINT = "57938dc4c36f618c152953d5bec7270551e7ce5b"
EXPECTED_FACTION_NAMES56_MAIN_DELTA: list[str] = ['-	return UIFormatterHelpers.format_faction_label(owner_faction_id, FACTION_LABELS)',
 '+	return WorldMapFactionNames.label(owner_faction_id)  # Queue 56: the one name table (runtime placement file), never '
 'the id.']


# Queue 65b (MAIN_PENDING; Kim approved 12-08 11:22 and 11:52 - "65b는 지금 바로", worldmap_main.gd edits allowed, each one
# confirmed by Kim in the permission window): the lines that waited for worldmap_main.gd since queues 65-72 (APPROVALS
# 295, the queue 70 follow-up, the main lists of the reports 69-72). The code commit is pinned here with its exact delta.
# Two of the changed functions are also frozen function by function by the M-7 / M-8 / M-9 guards
# (_is_hero_captured_for_battle, _get_hero_battle_exclusion_reason: a dispatched officer fights no battle); those
# guards accept the body of this commit only when it differs from their baseline by exactly the delta below.
MAIN_PENDING_65B_CHECKPOINT = "1c2309c3578ba830532a7c8de3b4c202f0d58eec"
EXPECTED_MAIN_PENDING_65B_MAIN_DELTA: list[str] = ['-\tvar message := "%s 모병 +%d · 병력 %d → %d" % [city_name, amount, before_troops, after_troops]',
 '+\tvar message := "%s 모병 +%d · 병력 %d → %d" % [city_name, after_troops - before_troops, before_troops, after_troops]  '
 '# Queue 65b: the real gain.',
 '-\t_diplomacy_action_status_label.text = str(model["status"])',
 '+\t_diplomacy_action_status_label.text = "%s / %s" % [str(model["status"]), '
 'WorldMapEnvoyMission.officer_status_text(self)]  # Queue 65b: the envoy.',
 '-\tvar intel_entry := _get_city_intel_entry_for_ui(city_id)',
 '+\tvar intel_entry := _ensure_spy_presenter().get_saved_city_intel_entry(city_id)  # Queue 65b: saved intel only, '
 'never the debug reveal.',
 '+\t\tWorldMapSpyMission.officer_status_text(self),  # Queue 65b: who goes on 정탐.',
 '-\treturn ""',
 '+\treturn WorldMapOfficerDispatch.badge_text(self, hero_id)  # Queue 65b: " [파견 N턴]" / " [재상]", "" otherwise.',
 '-\treturn false',
 '+\treturn WorldMapOfficerDispatch.is_busy(self, hero_id)  # Queue 65b: a dispatched officer fights no battle.',
 '-\treturn ""',
 '+\treturn WorldMapOfficerDispatch.EXCLUSION_REASON if WorldMapOfficerDispatch.is_busy(self, hero_id) else ""  # '
 'Queue 65b',
 '-\treturn "%s (남은 %d턴)" % [',
 '+\treturn "%s (남은 %d턴%s)" % [',
 '+\t\tWorldMapChancellor.research_estimate_suffix(self, active_research),  # Queue 65b: " → 재상 속도로 N턴".',
 '-\tvar primary_aptitude := int(hero_data.get("chancellor_primary_aptitude", 0))',
 '-\tvar secondary_aptitude := int(hero_data.get("chancellor_secondary_aptitude", 0))',
 '-\treturn primary_aptitude > 0 or secondary_aptitude > 0',
 '+\treturn true  # Queue 65b: any officer may sit (지력 decides); a chancellor aptitude is no longer required.',
 '-\t\tif not _is_valid_player_chancellor_candidate(hero_id, hero_data):',
 '+\t\tif not _is_valid_player_chancellor_candidate(hero_id, hero_data) or WorldMapOfficerDispatch.is_busy(self, '
 'hero_id):  # Queue 65b: nobody who is away.',
 '-\treturn result',
 '+\treturn WorldMapOfficerDispatch.sort_hero_ids(self, result, "chancellor")  # Queue 65b: 지력 high first.',
 '-\t\tchancellor_assignment_option.add_item(hero_name)',
 '+\t\tchancellor_assignment_option.add_item("%s · %s" % [hero_name, '
 'WorldMapOfficerDispatch.score_text(_get_hero_entry(str(hero_id)), "chancellor")])  # Queue 65b: the score.']
EXPECTED_MAIN_PENDING_65B_MAIN_FUNCTION_DELTAS: dict[str, list[str]] = {'_get_hero_battle_exclusion_reason': ['-\treturn ""',
                                       '+\treturn WorldMapOfficerDispatch.EXCLUSION_REASON if '
                                       'WorldMapOfficerDispatch.is_busy(self, hero_id) else ""  # Queue 65b'],
 '_is_hero_captured_for_battle': ['-\treturn false',
                                  '+\treturn WorldMapOfficerDispatch.is_busy(self, hero_id)  # Queue 65b: a dispatched '
                                  'officer fights no battle.']}


# Queue 71 full (QUEUE_71_ALLIANCE; APPROVALS 306, Kim approved 12-08 11:52 - "고정 파일 4개 + 검증기 3개 재고정 허락",
# the diplomacy_action_service / diplomacy_controller part): the envoy's 정치 moves the 동맹 acceptance rate
# (commit 5b2eaee, brought into the queue 65b code commit). Frozen files: path -> exact delta from the P1-strategy
# text (or the guard's text). Controller functions frozen function by function: path -> {name -> exact delta}.
QUEUE_71_ALLIANCE_CHECKPOINT = "1c2309c3578ba830532a7c8de3b4c202f0d58eec"
EXPECTED_QUEUE_71_ALLIANCE_FROZEN_DELTAS: dict[str, list[str]] = {'scripts/worldmap/actions/diplomacy_action_service.gd': ['+\t# Queue 71: the immediate path sends the envoy here; a '
                                                          'request sent it when it was submitted.',
                                                          '+\tvar envoy := {"envoy_id": '
                                                          'str(prepaid_payment.get("envoy_id", "")), "envoy_name": '
                                                          'str(prepaid_payment.get("envoy_name", ""))}',
                                                          '+\tif prepaid_payment.is_empty():',
                                                          '+\t\tenvoy = WorldMapEnvoyMission.send(host.get("_host") as '
                                                          'Node, str(validation.get("envoy_id", "")))',
                                                          '+\t\talliance_result.merge(envoy)   # the stored last '
                                                          'result is this same dictionary',
                                                          '+\tresult.merge(envoy)',
                                                          '+\tif bool(context.get("envoy_required", false)) and '
                                                          'str(context.get("envoy_id", "")).is_empty():   # Queue 71',
                                                          '+\t\treturn {"ok": false, "reason": "no_envoy", "message": '
                                                          '"보낼 장수가 없습니다.", "cost": cost, "action_id": action_id, '
                                                          '"target_city_id": resolved_city_id, "target_faction_id": '
                                                          'target_faction_id}',
                                                          '+\t\t"envoy_id": str(context.get("envoy_id", "")),',
                                                          '-\treturn '
                                                          'int(host.call("_get_modified_diplomacy_success_chance_mvp", '
                                                          'base_chance, ACTION_ALLIANCE_PROPOSAL, target_faction_id))',
                                                          '+\tvar chance := '
                                                          'int(host.call("_get_modified_diplomacy_success_chance_mvp", '
                                                          'base_chance, ACTION_ALLIANCE_PROPOSAL, target_faction_id))',
                                                          "+\t# Queue 71: the envoy's 정치 moves the rate: clamp(p + (정치 "
                                                          '- 60) / 100 x 0.30, 0.05, 0.95).',
                                                          '+\treturn '
                                                          'WorldMapEnvoyMission.adjusted_percent(host.get("_host") as '
                                                          'Node, chance)'],
 'tests/scripts/test_worldmap_diplomacy_alliance_extraction.gd': ["+\t# Queue 71: the envoy's 정치 moves the rate: "
                                                                  'clamp(p + (정치 - 60) / 100 x 0.30, 0.05, 0.95).',
                                                                  '+\texpected = '
                                                                  'WorldMapEnvoyMission.adjusted_percent(_worldmap, '
                                                                  'expected)']}
EXPECTED_QUEUE_71_ALLIANCE_FUNCTION_DELTAS: dict[str, dict[str, list[str]]] = {'scripts/worldmap/actions/diplomacy_controller.gd': {'_build_diplomacy_action_validation_context': ['+\t'
                                                                                                     'context["envoy_required"] '
                                                                                                     '= '
                                                                                                     'WorldMapEnvoyMission.is_required(_host)',
                                                                                                     '+\t'
                                                                                                     'context["envoy_id"] '
                                                                                                     '= '
                                                                                                     'WorldMapEnvoyMission.officer_id(_host) '
                                                                                                     'if _host != null '
                                                                                                     'else ""']}}


# Queue 73b (EMPTY_CITY_73B / QUEUE_73B_EMPTY_CITY; 김작 12-08 11:52 승인 - "고정 파일 4개 + 검증기 3개 재고정 허락 ...
# battle_result_service, battle_settlement_applier ... 범위 안에서 65b·73b·75가 필요한 만큼", worldmap_main.gd 수정 허락 11:25):
# the player's sortie against an empty city. One code commit carries both stages:
#   EMPTY_CITY_73B          worldmap_main.gd - exact delta from the MAIN-PENDING-65B text (attack window accepts an
#                           empty city; the battle roster / hero entry of an empty city is the militia leader)
#   QUEUE_73B_EMPTY_CITY    the two byte-frozen battle files - exact delta each (owner transfer also from an empty
#                           owner; the empty owner is never a "defeated faction"; ownership line "empty -> new owner")
# Empty checkpoint = no approved 73b state.
EMPTY_CITY_73B_CHECKPOINT = "6bd4ff049fc3dcd3f98847c5621075c00426fabd"
EXPECTED_EMPTY_CITY_73B_MAIN_DELTA: list[str] = ['-\t\t"hero_entry": return _get_hero_entry(str(args[0])).duplicate(true)',
 '+\t\t"hero_entry": return WorldMapEmptyCityMilitia.battle_hero_entry(str(args[0]), '
 '_get_hero_entry(str(args[0]))).duplicate(true)',
 '-\tif not _is_city_owned_by_enemy_mvp(target_city_id):',
 '-\t\treturn "적 도시만 공격할 수 있습니다."',
 '+\tif not _is_city_owned_by_enemy_mvp(target_city_id) and not WorldMapEmptyCityMilitia.is_militia_city(self, '
 'target_city_id):',
 '+\t\treturn "적 도시 또는 빈 성만 공격할 수 있습니다."',
 '-\tfor hero_id in _get_stationed_hero_ids_for_city(_get_city_hud_entry(city_id)):',
 '+\tfor hero_id in WorldMapEmptyCityMilitia.battle_roster(self, city_id, '
 '_get_stationed_hero_ids_for_city(_get_city_hud_entry(city_id))):']
QUEUE_73B_EMPTY_CITY_CHECKPOINT = "6bd4ff049fc3dcd3f98847c5621075c00426fabd"
EXPECTED_QUEUE_73B_EMPTY_CITY_FROZEN_DELTAS: dict[str, list[str]] = {'scripts/worldmap/battle/battle_result_service.gd': ['-\tvar transfer_required := result_kind == RESULT_ATTACKER_WIN '
                                                      'and not defender_city_id.is_empty() and not '
                                                      'old_owner.is_empty() and not new_owner.is_empty() and old_owner '
                                                      '!= new_owner',
                                                      '+\tvar transfer_required := result_kind == RESULT_ATTACKER_WIN '
                                                      'and not defender_city_id.is_empty() and not '
                                                      'new_owner.is_empty() and old_owner != new_owner',
                                                      '-\t\t"faction_defeated": remaining_city_count <= 0, '
                                                      '"defeated_faction_id": defeated_owner,',
                                                      '+\t\t"faction_defeated": remaining_city_count <= 0 and not '
                                                      'defeated_owner.is_empty(), "defeated_faction_id": '
                                                      'defeated_owner,',
                                                      '-\tvar normalized_old_owner := old_owner if not '
                                                      'old_owner.is_empty() else _city_owner(defender_city_id)',
                                                      '+\tvar from_empty_city := old_owner.is_empty() and not '
                                                      'new_owner.is_empty() and result_kind == RESULT_ATTACKER_WIN',
                                                      '+\tvar normalized_old_owner := old_owner if not '
                                                      'old_owner.is_empty() or from_empty_city else '
                                                      '_city_owner(defender_city_id)',
                                                      '-\tvar owner_changed := not normalized_old_owner.is_empty() and '
                                                      'not normalized_new_owner.is_empty() and normalized_old_owner != '
                                                      'normalized_new_owner',
                                                      '+\tvar owner_changed := (from_empty_city or not '
                                                      'normalized_old_owner.is_empty()) and not '
                                                      'normalized_new_owner.is_empty() and normalized_old_owner != '
                                                      'normalized_new_owner'],
 'scripts/worldmap/battle/battle_settlement_applier.gd': ['-\tif city_id.is_empty() or old_owner.is_empty() or '
                                                          'new_owner.is_empty():',
                                                          '+\tif city_id.is_empty() or new_owner.is_empty():']}


# Queue 75 (AI_INVASION_75 / QUEUE_75_AI_INVASION; 김작 12-08 11:52 승인 - "고정 파일 4개 + 검증기 3개 재고정 허락 ...
# t03 AI 전투 2개 범위 안에서 65b·73b·75가 필요한 만큼", worldmap_main.gd 수정 허락 11:25; 4성 제한 풀기 11:16):
# the AI invasion rule of the whole map. One code commit carries both stages:
#   AI_INVASION_75          worldmap_main.gd - exact delta from the EMPTY-CITY-73B text (the four-city pair list, the
#                           20 % roll and the old peace / cooldown gates give way to WorldMapAiInvasionPolicy; the t03
#                           troop allocation keeps the militia leader of an empty city)
#   QUEUE_75_AI_INVASION    the byte-frozen t03 strategic battle transaction service - exact delta (the attacker's
#                           troops are capped by attacker_troop_limit: the AI sends what its food carries).
#                           t03/auto_battle_resolver.gd needed no change.
# Empty checkpoint = no approved 75 state.
AI_INVASION_75_CHECKPOINT = "f1b88039aa13f956a2b506920f2f6cf11debf71b"
EXPECTED_AI_INVASION_75_MAIN_DELTA: list[str] = ['-\t\t"build_troop_allocation": return '
 '_build_command_limit_troop_allocation_for_heroes(_normalize_hero_id_array(args[0]), maxi(0, int(args[1])), '
 'str(args[2]))',
 '+\t\t"build_troop_allocation": return _build_command_limit_troop_allocation_for_heroes(args[0] as Array, maxi(0, '
 'int(args[1])), str(args[2]))',
 '-\tif turn_number <= T03_PEACE_GRACE_TURNS:',
 '-\t\t_player_state["enemy_invasion_roll_turn"] = turn_number',
 '-\t\treturn {}',
 '-\tif turn_number <= int(_player_state.get("t03_global_war_cooldown_until_turn", 0)):',
 '-\t\t_player_state["enemy_invasion_roll_turn"] = turn_number',
 '-\t\treturn {}',
 '-\tvar candidate_pairs := _get_enemy_invasion_pairs_mvp()',
 '-\tif candidate_pairs.is_empty():',
 '-\t\tprint("[WorldMap] T03: no eligible Korea invasion pairs.")',
 '-\t\treturn {}',
 '-\tvar roll := roll_value if roll_value >= 0.0 else randf()',
 '-\tif roll >= ENEMY_INVASION_CHANCE:',
 '-\t\tprint("[WorldMap] Enemy invasion MVP: no invasion this turn. roll=%.3f" % roll)',
 '-\t\treturn {}',
 '-\tvar pair_index := candidate_index if candidate_index >= 0 else randi() % candidate_pairs.size()',
 '-\tpair_index = clampi(pair_index, 0, candidate_pairs.size() - 1)',
 '-\tvar selected_pair := candidate_pairs[pair_index] as Dictionary',
 '-\tvar event := _create_pending_invasion_event_mvp(',
 '-\t\tstr(selected_pair.get("attacker_city_id", "")),',
 '-\t\tstr(selected_pair.get("defender_city_id", ""))',
 '-\t)',
 '-\tif event.is_empty():',
 '-\t\treturn {}',
 '-\t_player_state["t03_global_war_cooldown_until_turn"] = turn_number + T03_GLOBAL_WAR_COOLDOWN_TURNS',
 '-\tif str(event.get("defender_owner", "")) != _get_current_player_faction_id():',
 '-\t\tvar result := _resolve_t03_automatic_invasion(event)',
 '-\t\tif not result.is_empty():',
 '-\t\t\tevent["resolved_automatically"] = true',
 '-\t\t\tevent["result_id"] = str(result.get("result_id", ""))',
 '-\treturn event',
 '+\treturn WorldMapAiInvasionPolicy.run_turn(self, roll_value, candidate_index)',
 '-\treturn _ensure_enemy_warfare_service().get_invasion_pairs()',
 '+\treturn WorldMapAiInvasionPolicy.invasion_pairs(self)',
 '-\treturn _ensure_enemy_warfare_service().is_invasion_pair_eligible(attacker_city_id, defender_city_id)',
 '+\treturn WorldMapAiInvasionPolicy.is_pair_eligible(self, attacker_city_id, defender_city_id)']
QUEUE_75_AI_INVASION_CHECKPOINT = "f1b88039aa13f956a2b506920f2f6cf11debf71b"
EXPECTED_QUEUE_75_AI_INVASION_FROZEN_DELTAS: dict[str, list[str]] = {'scripts/worldmap/t03/strategic_battle_transaction_service.gd': ['+\tvar attacker_troop_limit := '
                                                                  'int(context.get("attacker_troop_limit", '
                                                                  'event.get("attacker_troop_limit", 0)))  # Queue 75: '
                                                                  'the AI sends what its food carries',
                                                                  '+\tif attacker_troop_limit > 0:',
                                                                  '+\t\tattacker_available = mini(attacker_available, '
                                                                  'attacker_troop_limit)']}


# BATTLEFIELD-HANSEONG (김작 12-25 "승인할게" = worldmap_main.gd 최소 변경, 12-26 01:09 "전부 허락해" = 이 3줄만 보호 규칙에 추가):
# the battle scene's path is asked of battle3d_battlefield_router.gd, which answers with the 3D shell for a listed target
# city and with the path it was given for every other battle. Exact delta from the AI-INVASION-75 text and, for the two
# protected handoff functions, from the body their guard holds. Empty checkpoint = no approved state.
BATTLEFIELD_HANSEONG_CHECKPOINT = "a51c04b9654508ef54af2b0136ff67671677d926"
EXPECTED_BATTLEFIELD_HANSEONG_MAIN_DELTA: list[str] = [
    '+const WORLDMAP_BATTLEFIELD_ROUTER := preload("res://scripts/battle3d/battle3d_battlefield_router.gd")',
    '-\tif not ResourceLoader.exists(WORLDMAP_BATTLE_SCENE_PATH):',
    '+\tif not ResourceLoader.exists(WORLDMAP_BATTLEFIELD_ROUTER.scene_for(battle_context, WORLDMAP_BATTLE_SCENE_PATH)):',
    '-\tvar transition_result := get_tree().change_scene_to_file(WORLDMAP_BATTLE_SCENE_PATH)',
    '+\tvar transition_result := get_tree().change_scene_to_file(WORLDMAP_BATTLEFIELD_ROUTER.scene_for(handoff_context, WORLDMAP_BATTLE_SCENE_PATH))',
]
EXPECTED_BATTLEFIELD_HANSEONG_FUNCTION_DELTAS: dict[str, list[str]] = {
    "_handoff_battle_context_to_battle_scene": EXPECTED_BATTLEFIELD_HANSEONG_MAIN_DELTA[1:3],
    "_change_scene_to_battle_with_context": EXPECTED_BATTLEFIELD_HANSEONG_MAIN_DELTA[3:5],
}


# SEA-BATTLE (김작 12-27 07:35 "오케이" to changing worldmap_main.gd and one new saved item; 07:41 the winner keeps the sea):
# the lines that call sea_battle_service.gd, the saved "held_seas" and the words for a battle won at sea. Exact delta from
# the BATTLEFIELD-HANSEONG text. Empty checkpoint = no approved state.
SEA_BATTLE_CHECKPOINT = "747583353cf80cd2e6c956034c803316fff72baa"
EXPECTED_SEA_BATTLE_MAIN_DELTA: list[str] = [
    '+const WORLDMAP_SEA_BATTLE := preload("res://scripts/worldmap/naval_siege/sea_battle_service.gd")',
    '+\t"held_seas": {},',
    '+\tvar sea_block_reason := WORLDMAP_SEA_BATTLE.block_reason(_player_state, source_city_id, target_city_id)',
    '+\tif not sea_block_reason.is_empty():',
    '+\t\treturn sea_block_reason',
    '+\tbattle_context = WORLDMAP_SEA_BATTLE.prepare(battle_context, _player_state, WorldMapEmptyCityMilitia.is_militia_city(self, target_city_id))',
    '+\tWORLDMAP_SEA_BATTLE.settle(result, _player_state)',
    '-\tvar outcome_label := "점령 성공" if attacker_won else ("후퇴" if result_kind == INVASION_RESULT_RETREAT or str(result.get("result_reason", "")) == "retreat" else ("30턴 제한 패배" if str(result.get("result_reason", "")) == "turn_limit" else "공격 패배"))',
    '+\tvar outcome_label := "점령 성공" if attacker_won else "해전 승리" if bool(result.get("sea_won", false)) else ("후퇴" if result_kind == INVASION_RESULT_RETREAT or str(result.get("result_reason", "")) == "retreat" else ("30턴 제한 패배" if str(result.get("result_reason", "")) == "turn_limit" else "공격 패배"))',
    '+\tif bool(result.get("sea_won", false)):',
    '+\t\tresult_lines.append(WORLDMAP_SEA_BATTLE.result_line(result, _format_city_name_by_id(target_city_id, target_city_id)))',
]


# INVASION-DEFENCE (김작 12-27 08:40 "일단 만들자"; the two lines wait for his word before a push): the defence battle's place and
# the report of a battle at sea, both asked of sea_battle_service.gd. Exact delta from the SEA-BATTLE text.
INVASION_DEFENCE_CHECKPOINT = "64837987b64c213c32e3dfa3d0046e4f64b72a27"
EXPECTED_INVASION_DEFENCE_MAIN_DELTA: list[str] = [
    '-\tbattle_context = _prepare_t03_battle_transaction(event, battle_context, "direct")',
    '+\tbattle_context = WORLDMAP_SEA_BATTLE.prepare_defence(_prepare_t03_battle_transaction(event, battle_context, "direct"), event)',
    '-\treturn _ensure_t03_battle_presentation().build_report(result)',
    '+\treturn WORLDMAP_SEA_BATTLE.close_defence(result, _player_state, _ensure_t03_battle_presentation().build_report(result))',
]

# 김작 2026-12-27 09:26 "네가 말한 것들 3가지도 넣자": helpers of neighbouring cities, the food of a defence.
DEFENCE_MUSTER_CHECKPOINT = "a36f00519d0423b38fbe9cf46901f2b5339dfc7a"
EXPECTED_DEFENCE_MUSTER_MAIN_DELTA: list[str] = [
    '+const WORLDMAP_DEFENCE_MUSTER := preload("res://scripts/worldmap/military/defence_muster_service.gd")',
    '-\tvar validation := _validate_defense_deployment(deployment)',
    '+\tvar validation := WORLDMAP_DEFENCE_MUSTER.validate(self, deployment)',
    '-\tbattle_context = WORLDMAP_SEA_BATTLE.prepare_defence(_prepare_t03_battle_transaction(event, battle_context, "direct"), event)',
    '+\tbattle_context = WORLDMAP_DEFENCE_MUSTER.equip(WORLDMAP_SEA_BATTLE.prepare_defence(_prepare_t03_battle_transaction(event, battle_context, "direct"), event), event)',
    '-\treturn WORLDMAP_SEA_BATTLE.close_defence(result, _player_state, _ensure_t03_battle_presentation().build_report(result))',
    '+\treturn WORLDMAP_DEFENCE_MUSTER.close(self, result, WORLDMAP_SEA_BATTLE.close_defence(result, _player_state, _ensure_t03_battle_presentation().build_report(result)))',
]

# HARBOUR (김작 2026-12-27 11:04~11:12, more harbours; the line waits for his word before a push): a city with a harbour can
# research ports and warships.
HARBOUR_CHECKPOINT = "0c2e3f6d9b2e54f76b4f2b66aed1c659c0bc1416"
EXPECTED_HARBOUR_MAIN_DELTA: list[str] = [
    '-\treturn city_type.find("coastal") >= 0 or city_type.find("port") >= 0 or city_type.find("maritime") >= 0',
    '+\treturn city_type.find("coastal") >= 0 or city_type.find("port") >= 0 or city_type.find("maritime") >= 0 or WorldMapCityRosterService.has_harbour(city_id)',
]

# ALL_NATIONS (김작 2026-12-28 11:11, 11:41; the lines and the two save items wait for his word before a push): every country can
# start, the three lands are the goal, a truce can open the game, and work on many cities draws the city panel once.
ALL_NATIONS_CHECKPOINT = "47c0f10dbc22bf6aefb6fd3025b0c1d08619941b"
EXPECTED_ALL_NATIONS_MAIN_DELTA: list[str] = [
    '+const WORLDMAP_SCENARIO_GOAL := preload("res://scripts/worldmap/scenario/scenario_goal.gd")',
    '+var _city_hud_refresh_held := false',
    '-\t_refresh_domestic_tech_tree_overlay_mvp()',
    '+\t_player_state["war_from_turn"] = _get_game_session().war_from_turn',
    '-\tfor city_id_variant in _city_runtime_states.keys():',
    '-\t\t_ensure_city_supply_resource_defaults(str(city_id_variant))',
    '+\t_with_one_city_hud_refresh(func():',
    '+\t\tfor city_id_variant in _city_runtime_states.keys():',
    '+\t\t\t_ensure_city_supply_resource_defaults(str(city_id_variant))',
    '+\t)',
    '-\t\t\treturn _process_enemy_faction_turn_mvp()',
    '+\t\t\treturn _with_one_city_hud_refresh(_process_enemy_faction_turn_mvp)',
    '-\t\t\treturn _roll_enemy_invasion_event_mvp()',
    '+\t\t\treturn _with_one_city_hud_refresh(_roll_enemy_invasion_event_mvp)',
    '-\t\t\treturn _apply_domestic_turn_mvp()',
    '+\t\t\treturn _with_one_city_hud_refresh(_apply_domestic_turn_mvp)',
    '+\tvar truce_reason := WORLDMAP_SCENARIO_GOAL.truce_reason(self, target_city_id)',
    '+\tif not truce_reason.is_empty():',
    '+\t\treturn truce_reason',
    '-\t\tresult_lines.append("한반도 네 도시를 모두 장악했습니다. T05 승리 화면 연결 대기 중입니다.")',
    '+\t\tresult_lines.append("한반도와 중원과 왜를 모두 하나로 모았습니다.")',
    '-\tvar count := 0',
    '-\tfor city_id in ["hanseong", "pyeongyang", "gyeongju", "sabi"]:',
    '-\t\tif _get_city_owner_id_for_battle_context(city_id) == _get_current_player_faction_id():',
    '-\t\t\tcount += 1',
    '-\treturn count',
    '+\treturn WORLDMAP_SCENARIO_GOAL.steps(self)',
    '+\tWORLDMAP_SCENARIO_GOAL.note(self)',
    '-\tvar outcome: Dictionary = _player_state.get("game_outcome", {})',
    '-\tvar status := str(outcome.get("status", TurnOutcomeRulesScript.OUTCOME_ACTIVE))',
    '-\tvar faction_label := _format_faction_label(_get_current_player_faction_id())',
    '-\tvar resolved_turn := maxi(1, int(outcome.get("resolved_turn", _player_state.get("turn_number", 1))))',
    '-\tif status == TurnOutcomeRulesScript.OUTCOME_VICTORY:',
    '-\t\t_t05_outcome_title.text = "한반도 통일"',
    '-\t\t_t05_outcome_title.modulate = Color(1.0, 0.88, 0.58, 1.0)',
    '-\t\t_t05_outcome_body.text = "%s 세력이 한성·평양·경주·사비를 모두 장악했습니다.\\n제 %d턴, 한반도의 패권이 하나로 모였습니다." % [faction_label, resolved_turn]',
    '-\telse:',
    '-\t\t_t05_outcome_title.text = "세력 멸망"',
    '-\t\t_t05_outcome_title.modulate = Color(0.9, 0.44, 0.42, 1.0)',
    '-\t\t_t05_outcome_body.text = "%s 세력이 지배하던 마지막 도시를 잃었습니다.\\n제 %d턴, 한반도 쟁패에서 패배했습니다." % [faction_label, resolved_turn]',
    '+\tWORLDMAP_SCENARIO_GOAL.show_end(self, _t05_outcome_presentation_root)',
    "+## Work that changes many cities draws the city panel once, at its end. It drew it once a city: ten seconds of a new game's loading",
    '+## and of every enemy turn went into pictures nobody saw.',
    '+func _with_one_city_hud_refresh(work: Callable) -> Variant:',
    '+\tvar held := _city_hud_refresh_held',
    '+\t_city_hud_refresh_held = true',
    '+\tvar result: Variant = work.call()',
    '+\t_city_hud_refresh_held = held',
    '+\t_refresh_city_hud_data_bindings()',
    '+\treturn result',
    '+',
    '+',
    '-\tif city_info_panel == null:',
    '+\tif city_info_panel == null or _city_hud_refresh_held:',
]


def approved_battle_handoff_body(root, main_path: str, name: str, baseline_body: str, functions_of):
    """The body a guard must see for the two protected battle handoff functions: the baseline taken to the
    BATTLEFIELD_HANSEONG commit by exactly its approved delta. None = the delta drifted."""
    if not BATTLEFIELD_HANSEONG_CHECKPOINT:
        return baseline_body
    stage_body = functions_of(git_show_text(root, BATTLEFIELD_HANSEONG_CHECKPOINT, main_path)).get(name)
    if stage_body is None or line_delta(baseline_body, stage_body) != EXPECTED_BATTLEFIELD_HANSEONG_FUNCTION_DELTAS[name]:
        return None
    return stage_body


def approved_main_function_body(root, main_path: str, name: str, baseline_body: str, functions_of):
    """The body a guard must see for a frozen worldmap_main.gd function: its baseline, or (queue 65b) the body of the
    MAIN_PENDING_65B commit when that commit changed it by exactly the approved delta. None = the delta drifted."""
    changed = EXPECTED_MAIN_PENDING_65B_MAIN_FUNCTION_DELTAS
    if not MAIN_PENDING_65B_CHECKPOINT or name not in changed:
        return baseline_body
    stage_body = functions_of(git_show_text(root, MAIN_PENDING_65B_CHECKPOINT, main_path)).get(name)
    if stage_body is None or line_delta(baseline_body, stage_body) != changed[name]:
        return None
    return stage_body


def assert_main_is_approved_p1_state(root, current_main: str, warning_cleanup_main: str, main_path: str) -> None:
    p1_main = git_show_text(root, P1_MAIN_CHECKPOINT, main_path)
    assert line_delta(warning_cleanup_main, p1_main) == EXPECTED_P1_MAIN_DELTA, (
        "P-1 worldmap_main.gd delta no longer matches the approved exact delta"
    )
    approved_main = git_show_text(root, P0_STOCK_CHECKPOINT, main_path) if P0_STOCK_CHECKPOINT else p1_main
    if P0_STOCK_CHECKPOINT:
        assert line_delta(p1_main, approved_main) == EXPECTED_P0_STOCK_MAIN_DELTA, (
            "P0-stock worldmap_main.gd delta no longer matches the approved exact delta"
        )
    if CITIES65_CHECKPOINT:
        cities65_main = git_show_text(root, CITIES65_CHECKPOINT, main_path)
        assert line_delta(approved_main, cities65_main) == EXPECTED_CITIES65_MAIN_DELTA, (
            "CITIES65 worldmap_main.gd delta no longer matches the approved exact delta"
        )
        approved_main = cities65_main
    if HUD41_CHECKPOINT:
        hud41_main = git_show_text(root, HUD41_CHECKPOINT, main_path)
        assert line_delta(approved_main, hud41_main) == EXPECTED_HUD41_MAIN_DELTA, (
            "HUD-41 worldmap_main.gd delta no longer matches the approved exact delta"
        )
        approved_main = hud41_main
    if PLACEMENT46_CHECKPOINT:
        placement46_main = git_show_text(root, PLACEMENT46_CHECKPOINT, main_path)
        assert line_delta(approved_main, placement46_main) == EXPECTED_PLACEMENT46_MAIN_DELTA, (
            "PLACEMENT-46 worldmap_main.gd delta no longer matches the approved exact delta"
        )
        approved_main = placement46_main
    if START_STOCK54_CHECKPOINT:
        start_stock54_main = git_show_text(root, START_STOCK54_CHECKPOINT, main_path)
        assert line_delta(approved_main, start_stock54_main) == EXPECTED_START_STOCK54_MAIN_DELTA, (
            "START-STOCK-54 worldmap_main.gd delta no longer matches the approved exact delta"
        )
        approved_main = start_stock54_main
    if FACTION_NAMES56_CHECKPOINT:
        faction_names56_main = git_show_text(root, FACTION_NAMES56_CHECKPOINT, main_path)
        assert line_delta(approved_main, faction_names56_main) == EXPECTED_FACTION_NAMES56_MAIN_DELTA, (
            "FACTION-NAMES-56 worldmap_main.gd delta no longer matches the approved exact delta"
        )
        approved_main = faction_names56_main
    if MAIN_PENDING_65B_CHECKPOINT:
        main_pending_65b_main = git_show_text(root, MAIN_PENDING_65B_CHECKPOINT, main_path)
        assert line_delta(approved_main, main_pending_65b_main) == EXPECTED_MAIN_PENDING_65B_MAIN_DELTA, (
            "MAIN-PENDING-65B worldmap_main.gd delta no longer matches the approved exact delta"
        )
        approved_main = main_pending_65b_main
    if EMPTY_CITY_73B_CHECKPOINT:
        empty_city_73b_main = git_show_text(root, EMPTY_CITY_73B_CHECKPOINT, main_path)
        assert line_delta(approved_main, empty_city_73b_main) == EXPECTED_EMPTY_CITY_73B_MAIN_DELTA, (
            "EMPTY-CITY-73B worldmap_main.gd delta no longer matches the approved exact delta"
        )
        approved_main = empty_city_73b_main
    if AI_INVASION_75_CHECKPOINT:
        ai_invasion_75_main = git_show_text(root, AI_INVASION_75_CHECKPOINT, main_path)
        assert line_delta(approved_main, ai_invasion_75_main) == EXPECTED_AI_INVASION_75_MAIN_DELTA, (
            "AI-INVASION-75 worldmap_main.gd delta no longer matches the approved exact delta"
        )
        approved_main = ai_invasion_75_main
    if BATTLEFIELD_HANSEONG_CHECKPOINT:
        hanseong_main = git_show_text(root, BATTLEFIELD_HANSEONG_CHECKPOINT, main_path)
        assert line_delta(approved_main, hanseong_main) == EXPECTED_BATTLEFIELD_HANSEONG_MAIN_DELTA, (
            "BATTLEFIELD-HANSEONG worldmap_main.gd delta no longer matches the approved exact delta"
        )
        approved_main = hanseong_main
    if SEA_BATTLE_CHECKPOINT:
        sea_battle_main = git_show_text(root, SEA_BATTLE_CHECKPOINT, main_path)
        assert line_delta(approved_main, sea_battle_main) == EXPECTED_SEA_BATTLE_MAIN_DELTA, (
            "SEA-BATTLE worldmap_main.gd delta no longer matches the approved exact delta"
        )
        approved_main = sea_battle_main
    if INVASION_DEFENCE_CHECKPOINT:
        invasion_defence_main = git_show_text(root, INVASION_DEFENCE_CHECKPOINT, main_path)
        assert line_delta(approved_main, invasion_defence_main) == EXPECTED_INVASION_DEFENCE_MAIN_DELTA, (
            "INVASION-DEFENCE worldmap_main.gd delta no longer matches the approved exact delta"
        )
        approved_main = invasion_defence_main
    if DEFENCE_MUSTER_CHECKPOINT:
        defence_muster_main = git_show_text(root, DEFENCE_MUSTER_CHECKPOINT, main_path)
        assert line_delta(approved_main, defence_muster_main) == EXPECTED_DEFENCE_MUSTER_MAIN_DELTA, (
            "DEFENCE-MUSTER worldmap_main.gd delta no longer matches the approved exact delta"
        )
        approved_main = defence_muster_main
    if HARBOUR_CHECKPOINT:
        harbour_main = git_show_text(root, HARBOUR_CHECKPOINT, main_path)
        assert line_delta(approved_main, harbour_main) == EXPECTED_HARBOUR_MAIN_DELTA, (
            "HARBOUR worldmap_main.gd delta no longer matches the approved exact delta"
        )
        approved_main = harbour_main
    if ALL_NATIONS_CHECKPOINT:
        all_nations_main = git_show_text(root, ALL_NATIONS_CHECKPOINT, main_path)
        assert line_delta(approved_main, all_nations_main) == EXPECTED_ALL_NATIONS_MAIN_DELTA, (
            "ALL-NATIONS worldmap_main.gd delta no longer matches the approved exact delta"
        )
        approved_main = all_nations_main
    assert current_main == approved_main, (
        "worldmap_main.gd changed after the approved P-1/P0-stock/CITIES65/HUD-41/PLACEMENT-46/START-STOCK-54/FACTION-NAMES-56/MAIN-PENDING-65B/EMPTY-CITY-73B/AI-INVASION-75/BATTLEFIELD-HANSEONG/SEA-BATTLE/INVASION-DEFENCE/DEFENCE-MUSTER/HARBOUR/ALL-NATIONS checkpoint; review a new exact delta "
        "instead of relaxing the guard"
    )


def frozen_text_matches(root, path: str, expected_text: str, current_text: str) -> bool:
    """A frozen file equals what its guard expects, after the approved stages in order: each stage that lists the path
    must be reached by exactly its approved delta (queue 36 P0-stock, then queue 38 P1-strategy)."""
    current_text = current_text.replace("\r\n", "\n")
    approved_text = expected_text
    for checkpoint, deltas in _approved_frozen_stages():
        if not checkpoint or path not in deltas:
            continue
        stage_text = git_show_text(root, checkpoint, path)
        if line_delta(approved_text, stage_text) != deltas[path]:
            return False
        approved_text = stage_text
    return current_text == approved_text


# Queue 38 STRATEGY-P1 (Kim approved 11-27, re-pin allowed): the code commit that added the strategy request ledger.
# Frozen files it changed on purpose: path -> exact delta from the P0-stock text (or from the guard's text when the
# file has no P0 stage). Controller functions it changed on purpose, which a guard freezes function by function:
# path -> {function name -> exact delta of the normalized body}. Empty checkpoint = no approved P1 state yet.
P1_STRATEGY_CHECKPOINT = "45ee6d9565bec6c8493a375bd86214be593d6290"
EXPECTED_P1_STRATEGY_FROZEN_DELTAS: dict[str, list[str]] = {'scripts/worldmap/actions/diplomacy_action_service.gd': ['-\t_source_city_id: String = ""',
                                                          '+\t_source_city_id: String = "",',
                                                          '+\tprepaid_payment: Dictionary = {}',
                                                          "+\t# Queue 38: prepaid_payment = a strategy request's own "
                                                          'reservation (cost already taken out of the cities when it',
                                                          '+\t# was submitted). With it, the payment check passes and '
                                                          'nothing is charged again; everything else is unchanged.',
                                                          '+\tif not prepaid_payment.is_empty():',
                                                          '+\t\t(context_variant as Dictionary)["payment_check"] = '
                                                          '{"ok": true, "prepaid": true}',
                                                          '-\tvar payment_result := '
                                                          'apply_diplomacy_resource_cost(host, cost)',
                                                          '+\tvar payment_result := prepaid_payment if not '
                                                          'prepaid_payment.is_empty() else '
                                                          'apply_diplomacy_resource_cost(host, cost)'],
 'tests/scripts/test_worldmap_diplomacy_mutation_extraction.gd': ['+const Strategy := '
                                                                  'preload("res://scripts/worldmap/actions/strategy_request_service.gd")  '
                                                                  '# queue 38: player diplomacy is submitted (T) and '
                                                                  'resolved at the turn end',
                                                                  '-\tvar direct: Dictionary = '
                                                                  '_service.call("execute", '
                                                                  '_worldmap.call("_ensure_diplomacy_controller"), '
                                                                  'action_id, _foreign_city_id)',
                                                                  '+\tvar direct: Dictionary = '
                                                                  'Strategy.submit_player_diplomacy(_worldmap.call("_ensure_diplomacy_controller"), '
                                                                  'action_id, _foreign_city_id)'],
 'tests/scripts/test_worldmap_diplomacy_routing.gd': ['+const Strategy := '
                                                      'preload("res://scripts/worldmap/actions/strategy_request_service.gd")  '
                                                      '# queue 38: player diplomacy is submitted (T) and resolved at '
                                                      'the turn end',
                                                      '-\tvar service_result: Dictionary = _service.call("execute", '
                                                      '_worldmap.call("_ensure_diplomacy_controller"), action, '
                                                      '_target)',
                                                      '+\tvar service_result: Dictionary = '
                                                      'Strategy.submit_player_diplomacy(_worldmap.call("_ensure_diplomacy_controller"), '
                                                      'action, _target)',
                                                      '-\t\t_parity("alliance_proposal", faction, 0, "neutral", 10000, '
                                                      '0, false)',
                                                      '+\t\t_parity("alliance_proposal", faction, 0, "neutral", 10000, '
                                                      '0, true)  # queue 38: submitted; acceptance is judged at the '
                                                      'turn end'],
 'tests/scripts/test_worldmap_diplomacy_state_extraction.gd': ['+const Strategy := '
                                                               'preload("res://scripts/worldmap/actions/strategy_request_service.gd")  '
                                                               '# queue 38: player diplomacy is submitted (T) and '
                                                               'resolved at the turn end',
                                                               '-\tvar direct: Dictionary = _service.call("execute", '
                                                               '_worldmap.call("_ensure_diplomacy_controller"), '
                                                               '"trade_agreement", city_id)',
                                                               '+\tvar direct: Dictionary = '
                                                               'Strategy.submit_player_diplomacy(_worldmap.call("_ensure_diplomacy_controller"), '
                                                               '"trade_agreement", city_id)']}
EXPECTED_P1_STRATEGY_FUNCTION_DELTAS: dict[str, dict[str, list[str]]] = {'scripts/worldmap/actions/diplomacy_controller.gd': {'execute': ['-(action_id: String, target_city_id: String = "", '
                                                                  'source_city_id: String = "") -> Dictionary:',
                                                                  '-\treturn _service.execute(self, action_id, '
                                                                  'target_city_id, source_city_id)',
                                                                  '+(action_id: String, target_city_id: String = "", '
                                                                  '_source_city_id: String = "") -> Dictionary:',
                                                                  '+\treturn '
                                                                  'StrategyRequestServiceScript.submit_player_diplomacy(self, '
                                                                  'action_id, target_city_id)']}}


def _approved_frozen_stages():
    return [
        (P0_STOCK_CHECKPOINT, EXPECTED_P0_STOCK_FROZEN_DELTAS),
        (P1_STRATEGY_CHECKPOINT, EXPECTED_P1_STRATEGY_FROZEN_DELTAS),
        (QUEUE_71_ALLIANCE_CHECKPOINT, EXPECTED_QUEUE_71_ALLIANCE_FROZEN_DELTAS),
        (QUEUE_73B_EMPTY_CITY_CHECKPOINT, EXPECTED_QUEUE_73B_EMPTY_CITY_FROZEN_DELTAS),
        (QUEUE_75_AI_INVASION_CHECKPOINT, EXPECTED_QUEUE_75_AI_INVASION_FROZEN_DELTAS),
    ]


def frozen_bytes_match(root, path: str, baseline_bytes: bytes, current_bytes: bytes) -> bool:
    """A byte-frozen file: its baseline bytes, or - only for a path an approved stage lists - the baseline text taken
    through the approved stages by exactly their deltas (queue 73b: the two battle files; queue 75: the t03
    strategic battle transaction service)."""
    if current_bytes == baseline_bytes:
        return True
    if not any(checkpoint and path in deltas for checkpoint, deltas in _approved_frozen_stages()):
        return False
    return frozen_text_matches(root, path, baseline_bytes.decode("utf-8").replace("\r\n", "\n"), current_bytes.decode("utf-8"))


def approved_function_body(root, path: str, name: str, baseline_body: str, functions_of):
    """The body a guard must see for a frozen function: the baseline, then each approved stage in order (queue 38
    P1-strategy, queue 71 alliance) that changed it by exactly its approved delta. Returns None when an approved
    delta no longer matches."""
    body = baseline_body
    for checkpoint, deltas in (
        (P1_STRATEGY_CHECKPOINT, EXPECTED_P1_STRATEGY_FUNCTION_DELTAS),
        (QUEUE_71_ALLIANCE_CHECKPOINT, EXPECTED_QUEUE_71_ALLIANCE_FUNCTION_DELTAS),
    ):
        changed = deltas.get(path, {})
        if not checkpoint or name not in changed:
            continue
        stage_body = functions_of(git_show_text(root, checkpoint, path)).get(name)
        if stage_body is None or line_delta(body, stage_body) != changed[name]:
            return None
        body = stage_body
    return body


def assert_settlement_is_approved_p1d_state(root, current_bytes: bytes, af1_expected_bytes: bytes, path: str) -> None:
    p1d_text = git_show_text(root, P1D_SETTLEMENT_CHECKPOINT, path)
    # Queue 73b: after P-1D the file may differ only by the approved QUEUE_73B_EMPTY_CITY delta.
    assert frozen_text_matches(root, path, p1d_text, current_bytes.decode("utf-8")), (
        "battle settlement changed beyond the approved AF-1 rename + P-1D retreat/defender-wounded delta + queue 73b empty-city delta"
    )
    af1_text = af1_expected_bytes.decode("utf-8").replace("\r\n", "\n")
    assert line_delta(af1_text, p1d_text) == EXPECTED_P1D_SETTLEMENT_DELTA, (
        "P-1D settlement delta no longer matches the approved exact delta"
    )
