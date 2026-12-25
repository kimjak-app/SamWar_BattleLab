from pathlib import Path
import json, re
ROOT=Path(__file__).resolve().parents[1]
S=ROOT/'scripts/battle3d'
# Independent literal from B3D-F1 contract; never derive expectations from source.
EXPECTED_VIEW_FIELDS = ["unit_id","side","unit_type","grid_cell","facing","current_troops","max_troops","allocated_troops","footprint","has_moved","has_acted","status_effects","move_range","attack_range"]
adapter=(S/'battle3d_unit_adapter.gd').read_text(encoding='utf8')
match=re.search(r'^const\s+VIEW_FIELDS\s*(?::=|=)\s*(\[[^\]]*\])',adapter,re.M)
assert match is not None, 'VIEW_FIELDS declaration missing'
assert json.loads(match.group(1)) == EXPECTED_VIEW_FIELDS, 'VIEW_FIELDS exact size/order/elements mismatch'
projection=(S/'battle3d_grid_projection.gd').read_text(encoding='utf8')
assert projection.startswith('extends BattleGridController')
for name in ['is_in_bounds','get_distance','get_tiles_in_range','grid_to_world','world_to_grid']:
    assert not re.search(r'^func '+name+r'\(',projection,re.M), name
query=(S/'battle3d_movement_adapter.gd').read_text(encoding='utf8')
assert 'battle/services/battle_movement_query_service.gd' in query
assert 'get_effective_move_range' in query and 'get_reachable_paths' in query
assert 'terrain_rules_enabled' not in query
view=(S/'battle3d_connect_lab.gd').read_text(encoding='utf8')
assert 'var terrain_rules_enabled := false' in view
assert 'var query_mode := true' in view
# M7-1: the one test that builds a real worldmap battle context loads WorldMap.tscn once (in the test only); the 3D
# scripts and every other battle3d test still never name it.
CONTEXT_ENTRY_TEST=ROOT/'tests/scripts/test_battle3d_worldmap_context_entry.gd'
# M7-2: the result return test also builds the context and returns to WorldMap.tscn (named once, in the test only).
RESULT_RETURN_TEST=ROOT/'tests/scripts/test_battle3d_worldmap_result_return.gd'
# M7-4: the retreat test as well.
RETREAT_TEST=ROOT/'tests/scripts/test_battle3d_worldmap_retreat.gd'
for file in list(S.glob('*.gd'))+list((ROOT/'tests/scripts').glob('test_battle3d_*.gd')):
    text=file.read_text(encoding='utf8')
    if file in (CONTEXT_ENTRY_TEST, RESULT_RETURN_TEST, RETREAT_TEST):
        assert text.count('WorldMap.tscn') == 1, f'{file.name}: WorldMap.tscn once'
    else:
        assert 'WorldMap.tscn' not in text
    if file != S/'battle3d_engine_host.gd':
        assert 'Battle_Main.tscn' not in text
    for path in re.findall(r'(?:load|preload)\("res://([^"%]+)"\)',text):
        assert (ROOT/path).exists(), path
data=json.loads((ROOT/'assets/battle3d/heightfield.json').read_text(encoding='utf8'))
# Block 7: the one 18x10 assertion is split by meaning (none dropped): the play area (the engine's battle grid) stays
# 18x10 in its one definition; the board (ground, heights, terrain types) is 20x20 of 3 m cells; the height grid
# covers the board at 0.5 m (20 x 3 / 0.5 + 1 = 121 per axis).
heightfield=(S/'lab_heightfield.gd').read_text(encoding='utf8')
# Queue 49: the play area comes from the board profile (one definition per board): default18x10 = 18x10, pc20 = 20x20;
# the heightfield reads it there and holds no size of its own.
profile=(S/'battle3d_board_profile.gd').read_text(encoding='utf8')
play=re.findall(r'"play_cells":\s*Vector2i\((\d+),\s*(\d+)\)',profile)
# The Hanseong trial battlefield (12-25) is the third board: bf05_river, 20x20.
assert play==[('18','10'),('20','20'),('20','20')], ('play areas: default 18x10, pc20 20x20, bf05_river 20x20, each defined once', play)
assert re.search(r'^const DEFAULT := "default18x10"$',profile,re.M) and re.search(r'^const PC20 := "pc20"$',profile,re.M)
assert re.findall(r'^var PLAY_SIZE: Vector2i = Profile\.play_cells\(\)$',heightfield,re.M)==['var PLAY_SIZE: Vector2i = Profile.play_cells()'], 'the heightfield reads the play area from the profile'
assert not re.search(r'Vector2i\(\s*(18|20)\s*,',heightfield), 'no play area size in the heightfield'
assert 'grid_width=heightfield.PLAY_SIZE.x' in projection and 'grid_height=heightfield.PLAY_SIZE.y' in projection, 'the projection grid is the play area'
assert (data['board']['width'],data['board']['height'])==(20,20), 'board 20x20'
assert data['board']['cell_size']==3.0 and data['step']==0.5, 'cell 3 m, height step 0.5 m'
assert (data['nx'],data['nz'])==(121,121) and len(data['heights'])==121 and all(len(r)==121 for r in data['heights']), 'height grid 121x121'
print('BATTLE3D_CONTRACT PASS: 14-field ordered view contract, projection inheritance, engine query ownership, resources, play 18x10 (default) or 20x20 (pc20) from the board profile / board 20x20 / heights 121x121 metadata')
