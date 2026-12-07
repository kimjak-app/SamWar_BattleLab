extends SceneTree

# Queue 58 [FACTIONS_211_58]: the 211 faction plan (김작 12-03 17:03) - 12 new factions, 3 second cities, 허창 6.
# Real WorldMap.tscn, new game as 조선 ("player") - the F6 path. The tables below are typed from order 58 section 2,
# from roster_245_20261128.json (unique officers) and from the 516 workbook (general officers, g255_*), not read back
# from the files the game loads.
#  1. the 15 cities (12 new bases + 3 second cities) and 허창: owner, governor, garrison as the order's table; no hero
#     in two cities; totals (after queue 59) 56 owned / 9 unclaimed / 47 factions / 243 stationed / 243 registered
#  2. 6-hero cities are 전주 / 철원 / 개성 / 한성 / 허창 / 함양 only (the data's exception list and the real garrisons)
#  3. the 62 new officers carry the source numbers; a general officer has no unique skill and no battle role (and is
#     still a valid runtime hero); a unique officer's skill uses an effect type the resolver already maps
#  4. 47 factions have a Korean display name, none is id-shaped
#  5. 47 faction colours, none grey, none temporary since queue 62, neighbours >= 14 apart (OKLab x100; it was 30 degrees of hue)
#  6. start values: 함양 450 / 240 / 200, 하서 고장 410 / 260 / 200, 가고시마 290 / 140 / 120, each of the 15 equals the
#     city of placement A with the same size and type; wood / iron / horses stock = seed x 20
#  7. a general officer in a battle: the battle context carries no skill, the unit has no skill definition, the
#     skill resolver gives no target and no plan (nothing is cast, nothing is spent)
#  8. save -> load keeps the new factions and garrisons

const Placement := preload("res://scripts/worldmap/worldmap_placement_a.gd")
const OldSave := preload("res://tools/make_placement_a_old_save_baseline.gd")
const WORLDMAP_SCENE_PATH := "res://WorldMap.tscn"
const MANUAL_SAVE := "user://worldmap_manual_save.json"
const SAVE_PATHS := ["user://worldmap_manual_save.json", "user://worldmap_autosave.json"]
## city id: [owner, display name of the owner, governor, garrison, same-size-and-type city of placement A]
const CITIES := {
	"xianyang": ["han", "한", "liu_bang", ["liu_bang", "han_xin", "zhang_liang", "xiao_he", "chen_ping", "guan_ying"], "sanggyeong_yongcheonbu"],
	"hexi": ["xiliang", "서량", "ma_teng", ["ma_teng", "ma_chao", "ma_xiu", "ma_tie"], "cheorwon"],
	"jeju": ["tamna", "탐라", "go_mal_ro", ["go_mal_ro", "yang_tang", "go_ja_gyeon", "go_bong_rye", "go_deuk_jong"], "hiroshima"],
	"tosa": ["chosokabe", "조소카베", "chosokabe_kunichika", ["chosokabe_kunichika", "chosokabe_morichika", "chosokabe_chikatada", "kosokabe_chikayasu", "kira_chikasada"], "hiroshima"],
	"huining": ["jurchen_jin", "금", "aguda", ["aguda", "wanyan_zonghan", "wanyan_zongwang", "wanyan_loushi", "g255_170"], "cheorwon"],   # queue 60: 아골타 in, 완안은술가 out
	"shangjing": ["liao", "요", "shuluping", ["shuluping", "han_yan_hui", "xiao_dilie", "g255_187", "g255_245"], "cheorwon"],
	"xingqing": ["xixia", "서하", "li_yuan_hao", ["li_yuan_hao", "li_de_ming", "empress_liang_xia", "mozang_epang", "g255_210"], "cheorwon"],   # queue 60: 이원호 in, 임득경 out
	"ordubaliq": ["uyghur", "위구르", "bogu_khagan", ["bogu_khagan", "baoyi_khagan", "ton_baga", "g255_190"], "cheorwon"],
	"liaodong": ["gongsun_du", "요동 공손", "g255_064", ["g255_064", "g255_065", "g255_066", "g255_067", "g255_068"], "cheorwon"],
	"nanzhong": ["nanman", "남만", "g255_042", ["g255_042", "g255_043", "g255_044", "g255_045", "g255_046"], "jeonju"],
	"wuguo": ["wuge", "오과국", "g255_049", ["g255_049", "g255_050", "g255_051"], "cheorwon"],
	"lingnan": ["southern_han", "남한", "g255_052", ["g255_052", "g255_053", "g255_054", "g255_055", "g255_056"], "hiroshima"],
	"kagoshima": ["kyushu_faction", "큐슈", "hirata_masamoto", ["hirata_masamoto", "kabayama_hisataka"], "bungo"],
	"nagoya": ["oda", "오다", "g255_146", ["g255_146", "g255_156", "g255_164", "g255_167"], "bungo"],
	"yunnan": ["nanman", "남만", "yong_kai", ["yong_kai", "gao_ding", "zhu_bao"], "aizu"],
	"xuchang": ["wei", "위", "cao_ren", ["cao_ren", "xiahou_yuan", "dian_wei", "sima_yi", "jia_chong", "chen_tai"], ""],
}
const NEW_FACTIONS := ["chosokabe", "gongsun_du", "han", "jurchen_jin", "liao", "nanman", "southern_han", "tamna", "uyghur", "wuge", "xiliang", "xixia"]
const SIX_CITIES := ["cheorwon 6", "gaeseong 6", "hanseong 6", "jeonju 6", "xianyang 6", "xuchang 6"]
const UNCLAIMED := ["byeokjin", "changsha", "hitachi", "hizen", "jinju", "kitaomi", "myeongju", "naju", "sangju"]
const OWNED := 56
const FACTIONS := 47
const REGISTERED := 296
const STATIONED := 245
const BEFORE := 180   # registered before queue 58; the 62 are appended after them
## [troops, gold, food] the order names
const START_SAMPLES := {"xianyang": [200, 450, 240], "hexi": [200, 410, 260], "kagoshima": [120, 290, 140]}
## [name, leadership, martial, intelligence, politics, unit_type, land, naval, initial_loyalty] - EASTWAR_장수명단_516명_통합.xlsx, sheet 전체
const GENERALS := {
	"g255_170": ["완안희윤", 58, 52, 60, 41, "mounted_archer", 1.05, 0.55, 90],
	"g255_200": ["완안은술가", 57, 65, 49, 60, "mounted_archer", 1.05, 0.55, 82],
	"g255_187": ["야율사진", 50, 71, 59, 53, "cavalry", 1.05, 0.7, 90],
	"g255_245": ["한덕양", 53, 60, 53, 55, "mounted_archer", 1.05, 0.55, 84],
	"g255_210": ["야리왕영", 46, 57, 58, 44, "mounted_archer", 1.05, 0.55, 91],
	"g255_238": ["임득경", 46, 52, 52, 42, "mounted_archer", 1.05, 0.55, 90],
	"g255_190": ["회신가한", 59, 55, 59, 45, "mounted_archer", 1.05, 0.55, 93],
	"g255_064": ["공손도", 72, 71, 57, 57, "cavalry", 1.05, 0.7, 100],
	"g255_065": ["공손강", 56, 70, 49, 53, "archer", 0.95, 0.75, 99],
	"g255_066": ["공손공", 68, 63, 56, 44, "archer", 0.95, 0.75, 95],
	"g255_067": ["공손연", 65, 56, 60, 45, "infantry", 0.9, 0.75, 95],
	"g255_068": ["유의", 57, 59, 62, 48, "infantry", 0.9, 0.75, 96],
	"g255_042": ["맹획", 76, 76, 55, 59, "cavalry", 1.1, 0.7, 100],
	"g255_043": ["축융", 72, 76, 49, 54, "infantry", 1.05, 0.75, 90],
	"g255_044": ["맹우", 68, 65, 50, 55, "cavalry", 1.05, 0.7, 97],
	"g255_045": ["대래동주", 53, 68, 57, 57, "infantry", 1, 0.75, 91],
	"g255_046": ["아회남", 55, 61, 59, 58, "infantry", 0.95, 0.75, 95],
	"g255_049": ["올돌골", 76, 76, 63, 57, "cavalry", 1.1, 0.7, 100],
	"g255_050": ["타사대왕", 64, 57, 60, 46, "infantry", 0.9, 0.75, 90],
	"g255_051": ["목록대왕", 60, 68, 61, 57, "infantry", 1, 0.75, 98],
	"g255_052": ["유엄", 76, 76, 60, 58, "cavalry", 1.1, 0.7, 100],
	"g255_053": ["유은", 68, 70, 54, 54, "cavalry", 1.05, 0.7, 97],
	"g255_054": ["조광예", 60, 46, 68, 75, "infantry", 0.85, 0.75, 92],
	"g255_055": ["양동잠", 55, 38, 76, 62, "infantry", 0.85, 0.75, 92],
	"g255_056": ["이은형", 51, 40, 68, 62, "infantry", 0.85, 0.75, 92],
	"g255_146": ["가나모리 나가치카", 68, 55, 41, 45, "infantry", 0.9, 0.75, 85],
	"g255_156": ["하라 나가요리", 54, 67, 41, 55, "infantry", 1, 0.75, 91],
	"g255_164": ["사사 나리마사", 60, 57, 47, 41, "infantry", 0.9, 0.75, 88],
	"g255_167": ["가와지리 히데타카", 48, 50, 53, 49, "gunner", 1.05, 0.85, 84],
}
## [name, leadership, martial, intelligence, politics, unit_type, primary_role, secondary_role, land, naval, initial_loyalty,
##  skill name, effect_type, target_mode, range, radius, power, momentum_cost, duration_turns] - roster_245_20261128.json
const UNIQUES := {
	"chen_ping": ["진평", 78, 40, 96, 92, "archer", "tactician", "support", 0.85, 0.75, 94, "육출기모", "prediction_debuff", "single_enemy", 4, 0, 0, 3, 1],
	"guan_ying": ["관영", 84, 84, 70, 68, "cavalry", "mobile", "assault", 1.2, 0.8, 97, "추격 기병", "flank_debuff_attack", "single_enemy", 3, 0, 84, 2, 1],
	"ma_xiu": ["마휴", 74, 78, 62, 50, "cavalry", "vanguard", "mobile", 1.15, 0.65, 88, "서량 왕자", "charge_damage", "single_enemy", 2, 0, 80, 2, 0],
	"ma_tie": ["마철", 73, 80, 58, 46, "cavalry", "assault", "vanguard", 1.15, 0.65, 88, "마씨 기병", "splash_charge", "single_enemy", 2, 1, 80, 3, 0],
	"go_mal_ro": ["고말로", 82, 70, 80, 84, "archer", "commander", "support", 0.9, 1.15, 94, "탐라 입조", "naval_team_buff", "self_area", 0, 2, 0, 3, 2],
	"yang_tang": ["양탕", 76, 68, 74, 78, "archer", "support", "commander", 0.9, 1.1, 92, "탐라 입조", "team_support", "self_area", 0, 2, 0, 2, 2],
	"go_ja_gyeon": ["고자견", 84, 74, 76, 80, "infantry", "commander", "defender", 0.95, 1.15, 90, "탐라왕", "guard_aura", "self_area", 0, 2, 0, 3, 2],
	"go_bong_rye": ["고봉례", 80, 60, 82, 88, "archer", "support", "commander", 0.85, 1.1, 93, "성주 입조", "ally_focus_buff", "ally_area", 3, 2, 0, 3, 2],
	"go_deuk_jong": ["고득종", 74, 48, 86, 90, "archer", "tactician", "support", 0.8, 1.0, 94, "제주 재사", "single_debuff", "single_enemy", 3, 0, 0, 2, 2],
	"chosokabe_kunichika": ["조소카베 구니치카", 84, 80, 78, 80, "infantry", "commander", "defender", 1.1, 0.8, 100, "가문 중흥", "team_buff", "self_area", 0, 2, 0, 3, 2],
	"chosokabe_morichika": ["조소카베 모리치카", 80, 84, 72, 64, "cavalry", "vanguard", "commander", 1.15, 0.85, 90, "후계 당주", "charge_line", "enemy_line", 3, 0, 85, 3, 0],
	"chosokabe_chikatada": ["조소카베 친충", 76, 78, 68, 60, "infantry", "defender", "assault", 1.1, 0.8, 88, "수성 왕자", "guard_aura", "self_area", 0, 2, 0, 3, 2],
	"kosokabe_chikayasu": ["고소카베 지카야스", 82, 80, 76, 72, "infantry", "vanguard", "mobile", 1.15, 1.05, 97, "원정 선봉", "splash_charge", "single_enemy", 3, 1, 86, 3, 0],
	"kira_chikasada": ["기라 지카사다", 78, 82, 70, 60, "infantry", "assault", "vanguard", 1.15, 0.8, 80, "토사 공격", "charge_damage", "single_enemy", 2, 0, 84, 2, 0],
	"wanyan_zonghan": ["완안종한", 92, 88, 84, 70, "cavalry", "commander", "vanguard", 1.25, 0.65, 98, "정강 남정", "charge_line", "enemy_line", 3, 0, 90, 3, 0],
	"wanyan_zongwang": ["완안종망", 88, 86, 76, 62, "cavalry", "vanguard", "mobile", 1.2, 0.65, 97, "개봉 압박", "splash_charge", "single_enemy", 3, 1, 86, 3, 0],
	"wanyan_loushi": ["완안누실열", 84, 88, 70, 52, "cavalry", "assault", "vanguard", 1.25, 0.6, 97, "여진 철기", "charge_damage", "single_enemy", 2, 0, 88, 3, 0],
	"shuluping": ["술률평", 88, 64, 90, 94, "mounted_archer", "commander", "tactician", 1.05, 0.6, 100, "응천태후", "team_command", "self_area", 0, 3, 0, 4, 2],
	"han_yan_hui": ["한연휘", 80, 40, 90, 94, "archer", "support", "tactician", 0.85, 0.7, 93, "한제 도입", "team_support", "self_area", 0, 2, 0, 3, 2],
	"xiao_dilie": ["소적렬", 82, 84, 70, 60, "mounted_archer", "assault", "vanguard", 1.2, 0.65, 95, "소씨 기병", "charge_damage", "single_enemy", 2, 0, 84, 2, 0],
	"li_de_ming": ["이덕명", 86, 70, 86, 90, "archer", "commander", "support", 1.05, 0.65, 100, "흥주 경영", "team_support", "self_area", 0, 2, 0, 3, 2],
	"empress_liang_xia": ["양태후", 84, 40, 90, 92, "archer", "tactician", "commander", 0.85, 0.6, 96, "섭정 태후", "team_command", "self_area", 0, 2, 0, 3, 2],
	"mozang_epang": ["몰장악방", 80, 78, 74, 62, "cavalry", "commander", "tactician", 1.1, 0.6, 75, "섭정 권신", "command_debuff", "single_enemy", 3, 0, 0, 2, 2],
	"bogu_khagan": ["부구가한", 88, 78, 82, 80, "mounted_archer", "commander", "tactician", 1.15, 0.55, 100, "마니의 칸", "team_command", "self_area", 0, 2, 0, 3, 2],
	"baoyi_khagan": ["보의가능", 82, 76, 78, 80, "mounted_archer", "commander", "support", 1.1, 0.55, 100, "회흘 후정", "team_support", "self_area", 0, 2, 0, 2, 2],
	"ton_baga": ["돈막하", 84, 80, 74, 68, "mounted_archer", "assault", "commander", 1.2, 0.55, 90, "칸위 교체", "charge_damage", "single_enemy", 2, 0, 84, 2, 0],
	"hirata_masamoto": ["히라타 마사모토", 76, 74, 76, 78, "infantry", "support", "tactician", 1.05, 0.85, 86, "사쓰마 내정", "team_support", "self_area", 0, 2, 0, 2, 2],
	"kabayama_hisataka": ["가바야마 히사타카", 77, 80, 70, 60, "infantry", "assault", "mobile", 1.15, 0.95, 94, "해외 출병", "charge_damage", "single_enemy", 2, 0, 83, 2, 0],
	"yong_kai": ["옹개", 82, 78, 76, 64, "infantry", "commander", "tactician", 1.1, 0.7, 80, "남중 거병", "team_buff", "self_area", 0, 2, 0, 3, 2],
	"gao_ding": ["고정", 80, 84, 68, 52, "infantry", "assault", "vanguard", 1.15, 0.65, 84, "월수 거병", "charge_damage", "single_enemy", 2, 0, 84, 2, 0],
	"zhu_bao": ["주포", 76, 76, 70, 58, "infantry", "mobile", "tactician", 1.05, 0.7, 82, "장柯 호족", "flank_debuff_attack", "single_enemy", 3, 0, 80, 2, 1],
	"jia_chong": ["가충", 76, 36, 88, 92, "archer", "tactician", "support", 0.8, 0.75, 94, "전각의 모", "command_debuff", "single_enemy", 3, 0, 0, 2, 2],
	"chen_tai": ["진태", 86, 76, 88, 80, "infantry", "commander", "tactician", 1.1, 0.75, 97, "농서 지휘", "team_command", "self_area", 0, 2, 0, 3, 2],
}

var _checks := 0
var _failures: Array[String] = []
var _main: Node
var _session: Node
var _saved_files := {}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	_session = root.get_node("/root/GameSession")
	_backup_saves()
	_session.call("request_new_game", "player")
	change_scene_to_file(WORLDMAP_SCENE_PATH)
	for i in 20:
		await process_frame
	_main = current_scene
	_expect(Placement.start_error(_main).is_empty(), "placement A applied without an error %s" % str(Placement.start_error(_main)))
	_check_world("1. new game")
	_check_six()
	_check_officers()
	_check_names()
	_check_colours()
	_check_start_values()
	_check_general_in_battle()
	_expect(bool(_main.call("_save_worldmap_manual_slot_mvp")), "8. manual slot saved")
	await OldSave.load_through_system_menu(self, FileAccess.get_file_as_string(MANUAL_SAVE))
	_main = current_scene
	_check_world("8. save -> load")
	_restore_saves()
	print("[FACTIONS_211_58] checks=%d failures=%s" % [_checks, str(_failures)])
	quit(0 if _failures.is_empty() else 1)


# ---------------------------------------------------------------- 1 / 8
func _check_world(label: String) -> void:
	var wrong: Array = []
	for city_id in CITIES:
		var want: Array = CITIES[city_id]
		var city: Dictionary = _main.call("_get_city_hud_entry", city_id)
		var have: Array = (city.get("stationed_hero_ids", []) as Array).duplicate()
		var garrison: Array = (want[3] as Array).duplicate()
		have.sort()
		garrison.sort()
		var states_ok := true
		for hero_id in garrison:
			var state: Dictionary = (_main.get("_hero_runtime_states") as Dictionary).get(hero_id, {})
			if str(state.get("current_city_id", "")) != city_id or str(state.get("faction_id", "")) != want[0]:
				states_ok = false
		if str(city.get("owner", "")) != want[0] or str(city.get("governor_id", "")) != want[2] or have != garrison or not states_ok \
				or str(_main.call("_format_faction_label", str(city.get("owner", "")))) != want[1]:
			wrong.append("%s: owner '%s' (%s), governor '%s', %s, states %s" % [city_id, str(city.get("owner", "")), str(_main.call("_format_faction_label", str(city.get("owner", "")))), str(city.get("governor_id", "")), str(have), str(states_ok)])
	_expect(wrong.is_empty(), "%s: the 15 cities and 허창 have the order's owner, owner name, governor and garrison %s" % [label, str(wrong)])
	var seen := {}
	var dup: Array = []
	var owners := {}
	var unclaimed: Array = []
	for city_id in _main.get("CITY_HUD_DATA"):
		var city: Dictionary = _main.call("_get_city_hud_entry", city_id)
		for hero_id in city.get("stationed_hero_ids", []):
			if seen.has(hero_id):
				dup.append(hero_id)
			seen[hero_id] = city_id
		var owner_id := str(city.get("owner", ""))
		if WorldMapUnclaimedCityRules.is_unclaimed_owner(owner_id):
			unclaimed.append(city_id)
		else:
			owners[owner_id] = owners.get(owner_id, 0) + 1
	unclaimed.sort()
	var owned := 0
	for owner_id in owners:
		owned += int(owners[owner_id])
	_expect(owned == OWNED and unclaimed == UNCLAIMED and owners.size() == FACTIONS,
		"%s: 56 owned cities, 47 factions, the 9 unclaimed (queue 59: 안시성 is 고구려's) are 장사 / 강주 / 명주 / 나주 / 벽진 / 상주 / 미토 / 사가 / 오다니 (%d / %d / %s)" % [label, owned, owners.size(), str(unclaimed)])
	_expect(seen.size() == STATIONED and dup.is_empty(), "%s: 245 stationed heroes, no hero in two cities %s (%d)" % [label, str(dup), seen.size()])
	var missing: Array = NEW_FACTIONS.filter(func(f): return not owners.has(f))
	_expect(missing.is_empty() and int(owners.get("nanman", 0)) == 2 and int(owners.get("kyushu_faction", 0)) == 2 and int(owners.get("oda", 0)) == 2 and int(owners.get("wei", 0)) == 2,
		"%s: the 12 new factions own a city; 남만 / 큐슈(시마즈) / 오다 / 위 own 2 each %s" % [label, str(missing)])


# ---------------------------------------------------------------- 2
func _check_six() -> void:
	var six: Array = []
	var over: Array = []
	for city_id in _main.get("CITY_HUD_DATA"):
		var count: int = ((_main.call("_get_city_hud_entry", city_id) as Dictionary).get("stationed_hero_ids", []) as Array).size()
		if count == 6:
			six.append("%s 6" % city_id)
		elif count > 6:
			over.append("%s %d" % [city_id, count])
	six.sort()
	var runtime: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/worldmap/placement_a_runtime.json"))
	var exceptions: Dictionary = (runtime.get("garrison_cap", {}) as Dictionary).get("exceptions", {})
	var keys: Array = exceptions.keys()
	keys.sort()
	_expect(six == SIX_CITIES and over.is_empty(), "2. exactly 전주 / 철원 / 개성 / 한성 / 허창 / 함양 hold 6 heroes, no city more %s %s" % [str(six), str(over)])
	_expect(keys == ["cheorwon", "gaeseong", "hanseong", "jeonju", "xianyang", "xuchang"] and keys.all(func(k): return int(exceptions[k]) == 6) and int(runtime.garrison_cap.default) == 5 and not exceptions.has("sendai"),
		"2. the cap data: default 5, exceptions 6 for those six cities only, 센다이 is not one (%s)" % str(keys))


# ---------------------------------------------------------------- 3
func _check_officers() -> void:
	var all_ids: Array = HeroDefinitionRegistry.HERO_DATA.keys()
	_expect(all_ids.size() == REGISTERED and HeroDesignDataRegistry.ensure_loaded() and HeroDesignDataRegistry.get_load_error().is_empty() and HeroDesignDataRegistry.get_all_hero_ids().size() == REGISTERED,
		"3. 296 registered heroes, the design data loads (%d, '%s')" % [all_ids.size(), HeroDesignDataRegistry.get_load_error()])
	var appended: Array = all_ids.slice(BEFORE, BEFORE + 62)   # later queues append after the 62
	appended.sort()
	var want_ids: Array = GENERALS.keys() + UNIQUES.keys()
	want_ids.sort()
	_expect(GENERALS.size() == 29 and UNIQUES.size() == 33 and appended == want_ids, "3. the 62 appended heroes are the order's 29 general + 33 unique officers (%d)" % appended.size())
	var names := {}
	for hero_id in all_ids:
		names[str(HeroDefinitionRegistry.HERO_DATA[hero_id].get("display_name", ""))] = true
	_expect(names.size() == REGISTERED, "3. display names unique (%d)" % names.size())
	var tables := {}
	for pair in [["hero_base_stats", "heroes"], ["hero_battle_profiles", "profiles"], ["hero_unique_skills", "skills"], ["hero_initial_loyalty", "heroes"]]:
		var rows := {}
		for row in (JSON.parse_string(FileAccess.get_file_as_string("res://data/heroes/generated/%s.json" % pair[0])) as Dictionary)[pair[1]]:
			rows[str(row.hero_id)] = row
		tables[pair[0]] = rows
	_expect((tables.hero_unique_skills as Dictionary).size() == REGISTERED - GENERALS.size(), "3. unique skills = 296 - 29 general officers = 267 (%d)" % (tables.hero_unique_skills as Dictionary).size())
	var bad: Array = []
	for hero_id in GENERALS:
		var want: Array = GENERALS[hero_id]
		var problems := _base_problems(tables, hero_id, want[0], [want[1], want[2], want[3], want[4]], want[5], want[6], want[7], want[8])
		var profile: Dictionary = (tables.hero_battle_profiles as Dictionary).get(hero_id, {})
		if [str(profile.get("primary_role", "x")), str(profile.get("secondary_role", "x")), str(profile.get("unique_skill_id", "x"))] != ["", "", ""]:
			problems.append("profile %s" % str(profile))
		if (tables.hero_unique_skills as Dictionary).has(hero_id) or not HeroDesignDataRegistry.get_unique_skill_for_hero(hero_id).is_empty() or not HeroDesignDataRegistry.is_general_officer(hero_id):
			problems.append("has a unique skill")
		var hero := HeroDefinitionRegistry.get_hero(hero_id)
		if str(hero.get("hero_class", "")) != "general" or not (hero.get("design_unique_skill", null) is Dictionary) or not (hero.get("design_unique_skill", {}) as Dictionary).is_empty() \
				or str(hero.get("unique_skill_id", "x")) != "" or str(hero.get("skill_effect_type", "x")) != "" or str(hero.get("skill_name", "x")) != "":
			problems.append("runtime skill fields")
		if not HeroRuntimeFactory.is_valid_runtime_hero(hero) or not HeroBattleDesignAdapter.has_valid_design_contract(HeroBattleDesignAdapter.build_battle_contract(hero)):
			problems.append("not a valid runtime hero / design contract (%s)" % str(hero.get("runtime_factory_error", "")))
		if not problems.is_empty():
			bad.append("%s %s" % [hero_id, str(problems)])
	_expect(bad.is_empty(), "3. the 29 general officers carry the workbook's numbers, no unique skill, no battle role, stats_approved false, and are valid runtime heroes %s" % str(bad))
	bad = []
	var unmapped: Array = []
	for hero_id in UNIQUES:
		var want: Array = UNIQUES[hero_id]
		var problems := _base_problems(tables, hero_id, want[0], [want[1], want[2], want[3], want[4]], want[5], want[8], want[9], want[10])
		var profile: Dictionary = (tables.hero_battle_profiles as Dictionary).get(hero_id, {})
		var skill: Dictionary = (tables.hero_unique_skills as Dictionary).get(hero_id, {})
		if [str(profile.get("primary_role", "")), str(profile.get("secondary_role", "")), str(profile.get("unique_skill_id", ""))] != [want[6], want[7], "%s_unique" % hero_id]:
			problems.append("profile %s" % str(profile))
		if [str(skill.get("skill_id", "")), str(skill.get("display_name", "")), str(skill.get("effect_type", "")), str(skill.get("target_mode", ""))] != ["%s_unique" % hero_id, want[11], want[12], want[13]] \
				or [int(skill.get("range", -1)), int(skill.get("radius", -1)), int(skill.get("power", -1)), int(skill.get("momentum_cost", -1)), int(skill.get("duration_turns", -1))] != [want[14], want[15], want[16], want[17], want[18]]:
			problems.append("skill %s" % str(skill))
		var hero := HeroDefinitionRegistry.get_hero(hero_id)
		if HeroDesignDataRegistry.is_general_officer(hero_id) or hero.has("hero_class") or str((hero.get("design_unique_skill", {}) as Dictionary).get("effect_type", "")) != want[12] \
				or not HeroBattleDesignAdapter.has_valid_design_contract(HeroBattleDesignAdapter.build_battle_contract(hero)):
			problems.append("runtime definition")
		var effect_type := str(want[12])
		if not BattleSkillResolver.ARCHETYPE_BY_EFFECT_TYPE.has(effect_type) or not bool(BattleSkillResolver.validate_skill(HeroDesignDataRegistry.get_unique_skill("%s_unique" % hero_id)).get("ok", false)) \
				or BattleSkillResolver.get_unimplemented_log_count(effect_type) != 0:
			unmapped.append("%s %s" % [hero_id, effect_type])
		if not problems.is_empty():
			bad.append("%s %s" % [hero_id, str(problems)])
	_expect(bad.is_empty(), "3. the 33 unique officers carry roster_245's numbers and skill, stats_approved false %s" % str(bad))
	_expect(unmapped.is_empty(), "3. every new unique skill uses an effect type the resolver already maps (0 new types) %s" % str(unmapped))
	# a unique officer may not lose its skill: the general rule is by id, not by an empty field
	var others_without := all_ids.filter(func(h): return not GENERALS.has(h) and (HeroDesignDataRegistry.is_general_officer(h) or HeroDesignDataRegistry.get_unique_skill_for_hero(h).is_empty()))
	_expect(others_without.is_empty(), "3. every hero that is not one of the 29 general officers still has its unique skill %s" % str(others_without))


func _base_problems(tables: Dictionary, hero_id: String, display_name: String, numbers: Array, unit_type: String, land: float, naval: float, loyalty: int) -> Array:
	var problems: Array = []
	var base: Dictionary = (tables.hero_base_stats as Dictionary).get(hero_id, {})
	var stats: Dictionary = base.get("stats", {})
	var multipliers: Dictionary = base.get("battle_multipliers", {})
	if str(base.get("display_name", "")) != display_name or [int(stats.get("leadership", -1)), int(stats.get("martial", -1)), int(stats.get("intelligence", -1)), int(stats.get("politics", -1))] != numbers:
		problems.append("base stats %s" % str(stats))
	if not is_equal_approx(float(multipliers.get("land", -1)), land) or not is_equal_approx(float(multipliers.get("naval", -1)), naval):
		problems.append("multipliers %s" % str(multipliers))
	if str(((tables.hero_battle_profiles as Dictionary).get(hero_id, {}) as Dictionary).get("unit_type", "")) != unit_type:
		problems.append("unit type")
	if int(((tables.hero_initial_loyalty as Dictionary).get(hero_id, {}) as Dictionary).get("initial_loyalty", -1)) != loyalty:
		problems.append("loyalty")
	var hero := HeroDefinitionRegistry.get_hero(hero_id)
	if [int(hero.get("leadership", -1)), int(hero.get("martial", -1)), int(hero.get("intelligence", -1)), int(hero.get("politics", -1))] != numbers \
			or str(hero.get("unit_type", "")) != unit_type or int(hero.get("initial_loyalty", -1)) != loyalty or str(hero.get("display_name", "")) != display_name:
		problems.append("runtime numbers")
	if hero.has("runtime_factory_error"):
		problems.append("runtime_factory_error %s" % str(hero.get("runtime_factory_error")))
	if hero.get("stats_approved") != false:
		problems.append("stats_approved %s" % str(hero.get("stats_approved")))
	if not ResourceLoader.exists(str(hero.get("portrait_path", ""))):
		problems.append("portrait %s" % str(hero.get("portrait_path", "")))
	else:
		var texture := load(str(hero.get("portrait_path"))) as Texture2D
		if texture == null or texture.get_width() != 512 or texture.get_height() != 512:
			problems.append("portrait size")
	return problems


# ---------------------------------------------------------------- 4
func _check_names() -> void:
	var names: Dictionary = WorldMapFactionNames.names()
	var placement := Placement.load_placement(HeroDefinitionRegistry.HERO_DATA, _main.get("CITY_HUD_DATA"))
	var id_shaped := RegEx.create_from_string("^[A-Za-z0-9_ ]*$")
	var bad: Array = []
	for faction_id in placement.faction_ids:
		var display := str(names.get(faction_id, ""))
		if display.is_empty() or id_shaped.search(display) != null or str(_main.call("_format_faction_label", faction_id)) != display:
			bad.append("%s '%s'" % [faction_id, display])
	_expect(bool(placement.ok) and placement.city_order.size() == OWNED and placement.faction_ids.size() == FACTIONS and names.size() == FACTIONS and bad.is_empty(),
		"4. 47 factions, each with a Korean display name the map shows, none id-shaped (%d / %d) %s" % [placement.faction_ids.size(), names.size(), str(bad)])
	var want := {}
	for city_id in CITIES:
		want[CITIES[city_id][0]] = CITIES[city_id][1]
	var wrong: Array = want.keys().filter(func(f): return str(names.get(f, "")) != want[f])
	_expect(wrong.is_empty(), "4. the 12 new factions are named 한 / 서량 / 탐라 / 조소카베 / 금 / 요 / 서하 / 위구르 / 요동 공손 / 남만 / 오과국 / 남한 %s" % str(wrong))
	_expect(str(names.get("gongsun_du", "")) == "요동 공손" and str(names.get("gongsun_zan", "")) == "공손찬", "4. gongsun_du (요동 공손) and gongsun_zan (공손찬) are two factions with two names")


# ---------------------------------------------------------------- 5
func _check_colours() -> void:
	var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://worldmap3d/maps/eastasia/map_config.json"))
	var territory: Dictionary = config.territory
	var palette: Dictionary = territory.faction_palette
	var temporary: Array = territory.get("faction_palette_temporary", [])
	var owner_colors: Dictionary = (load("res://scripts/worldmap_city_marker.gd") as Script).get("OWNER_COLORS")
	var placement := Placement.load_placement(HeroDefinitionRegistry.HERO_DATA, _main.get("CITY_HUD_DATA"))
	var bad: Array = []
	for faction_id in placement.faction_ids:
		if not palette.has(faction_id) or Color(str(palette[faction_id])).s < 0.29 or not owner_colors.has(faction_id) or not (owner_colors[faction_id] as Color).is_equal_approx(Color(str(palette[faction_id]))):
			bad.append(faction_id)
	_expect(palette.size() == FACTIONS and bad.is_empty(), "5. 47 faction colours, each saturated (not grey) and the same on the 2D map (%d) %s" % [palette.size(), str(bad)])
	_expect(temporary.is_empty(), "5. queue 62: the 34 colours after the first 13 are confirmed, none is listed as temporary (%d)" % temporary.size())
	var seen := {}
	for faction_id in palette:
		seen[str(palette[faction_id]).to_upper()] = true
	_expect(seen.size() == FACTIONS, "5. no two factions share a colour (%d distinct)" % seen.size())
	# neighbours = the owners of the 4 nearest owned cities of each city (markers.json km). Queue 62 replaced the
	# temporary colours' rule (hues 30 degrees apart) with the coaches' rule: OKLab x100 distance at least 14
	var markers: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://worldmap3d/maps/eastasia/markers.json"))
	var rows: Variant = (markers as Dictionary).get("markers", []) if markers is Dictionary else markers
	var at := {}
	if rows is Dictionary:
		for city_id in rows:
			at[str(city_id)] = Vector2(float(rows[city_id].x_km), float(rows[city_id].z_km))
	else:
		for row in rows:
			at[str(row.id)] = Vector2(float(row.x_km), float(row.z_km))
	var owner_of := {}
	for city_id in placement.city_order:
		if at.has(city_id):
			owner_of[city_id] = str(placement.cities[city_id].faction_id)
	var close: Array = []
	var smallest := 1000.0
	var pairs := 0
	for city_id in owner_of:
		var others: Array = owner_of.keys().filter(func(c): return c != city_id)
		others.sort_custom(func(a, b): return (at[a] as Vector2).distance_to(at[city_id]) < (at[b] as Vector2).distance_to(at[city_id]))
		for other in others.slice(0, 4):
			if owner_of[other] == owner_of[city_id]:
				continue
			var gap := WorldMapFactionColorDistance.distance(Color(str(palette[owner_of[city_id]])), Color(str(palette[owner_of[other]])))
			pairs += 1
			smallest = minf(smallest, gap)
			if gap < WorldMapFactionColorDistance.MIN_NEIGHBOUR:
				close.append("%s / %s %.1f" % [owner_of[city_id], owner_of[other], gap])
	_expect(owner_of.size() == OWNED and pairs > 0 and close.is_empty(), "5. neighbouring factions are at least 14 apart (OKLab x100) (%d cities, %d pairs, smallest %.2f) %s" % [owner_of.size(), pairs, smallest, str(close)])


# ---------------------------------------------------------------- 6
func _city_values(city_id: String) -> Array:
	var city: Dictionary = _main.call("_get_city_hud_entry", city_id)
	var stock: Dictionary = _main.call("_get_city_storage", city_id)
	var seed: Dictionary = city.get("resource_seed", {})
	return [int(city.get("troops", -1)), int(city.get("population", -1)), int(city.get("gold", -1)), int(city.get("food", -1)),
		int(stock.get("rice", -1)), int(stock.get("barley", -1)), int(stock.get("seafood", -1)), int(stock.get("salt", -1)),
		int(city.get("population_rating", -1)), int(city.get("commerce_rating", -1)),
		int(seed.get("rice", -1)), int(seed.get("barley", -1)), int(seed.get("seafood", -1)), int(seed.get("wood", -1)), int(seed.get("iron", -1)), int(seed.get("horses", -1)), int(seed.get("salt", -1))]


func _check_start_values() -> void:
	for city_id in START_SAMPLES:
		var city: Dictionary = _main.call("_get_city_hud_entry", city_id)
		var have := [int(city.get("troops", -1)), int(city.get("gold", -1)), int(city.get("food", -1))]
		_expect(have == START_SAMPLES[city_id], "6. %s troops / gold / food = %s (%s)" % [city_id, str(START_SAMPLES[city_id]), str(have)])
	var differ: Array = []
	var stock_wrong: Array = []
	for city_id in CITIES:
		var like := str(CITIES[city_id][4])
		if like.is_empty():
			continue
		var city: Dictionary = _main.call("_get_city_hud_entry", city_id)
		if str(city.get("type", "")) != str((_main.call("_get_city_hud_entry", like) as Dictionary).get("type", "")) or _city_values(city_id) != _city_values(like):
			differ.append("%s %s vs %s %s" % [city_id, str(_city_values(city_id)), like, str(_city_values(like))])
		var stock: Dictionary = _main.call("_get_city_storage", city_id)
		var seed: Dictionary = city.get("resource_seed", {})
		for key in ["wood", "iron", "horses"]:
			if int(stock.get(key, -1)) != int(seed.get(key, 0)) * 20:
				stock_wrong.append("%s %s %d (seed %d)" % [city_id, key, int(stock.get(key, -1)), int(seed.get(key, 0))])
	_expect(differ.is_empty(), "6. each of the 15 cities has the same city type and the same start values as the city of placement A with that size and type %s" % str(differ))
	_expect(stock_wrong.is_empty(), "6. wood / iron / horses stock = seed x 20 in the 15 cities %s" % str(stock_wrong))


# ---------------------------------------------------------------- 7
func _check_general_in_battle() -> void:
	var general_id := "g255_042"   # 맹획, governor of 운남(남중)
	var unique_id := "yong_kai"    # 옹개, the same faction: the comparison
	var data: Dictionary = _main.call("_get_hero_battle_data_for_battle_context", general_id, "nanzhong")
	var unique_data: Dictionary = _main.call("_get_hero_battle_data_for_battle_context", unique_id, "yunnan")
	_expect(not data.is_empty() and str(data.get("skill_id", "x")) == "" and str(data.get("skill_name", "")) == "고유 특기 없음" and str(data.get("skill_effect_type", "x")) == "" and str(data.get("battle_effect_type", "x")) == ""
			and int(data.get("skill_power", -1)) == 0 and (data.get("design_unique_skill", null) is Dictionary) and (data.get("design_unique_skill", {}) as Dictionary).is_empty() and not str(data.get("skill_desc", "")).contains("임시"),
		"7. 맹획's battle context: no skill id, no effect, power 0, the name says 고유 특기 없음, no placeholder skill text (%s / %s / %s)" % [str(data.get("skill_name", "")), str(data.get("skill_effect_type", "")), str(data.get("skill_desc", ""))])
	_expect(str(unique_data.get("skill_id", "")) == "yong_kai_unique" and str(unique_data.get("skill_effect_type", "")) == "team_buff" and not (unique_data.get("design_unique_skill", {}) as Dictionary).is_empty(),
		"7. 옹개 (unique officer) still carries its skill in the battle context (%s)" % str(unique_data.get("skill_id", "")))
	_expect(int(data.get("leadership", -1)) == 76 and int(data.get("war", -1)) == 76 and str(data.get("unit_type", "")) == "cavalry" and int(data.get("move_range", 0)) > 0 and int(data.get("attack_range", 0)) > 0,
		"7. 맹획 goes to battle with its own numbers and unit type (지휘 %s, 무력 %s, %s)" % [str(data.get("leadership")), str(data.get("war")), str(data.get("unit_type"))])
	# the engine's own unit setup (BattleUnitState.setup builds the authoritative payload from the hero id)
	var caster := BattleUnitState.create({"hero_id": general_id, "unit_id": "general_unit", "side": "ally", "current_hp": 1000, "max_hp": 1000, "current_troops": 1000, "max_troops": 1000, "grid_cell": Vector2i(2, 2)})
	var enemy := BattleUnitState.create({"hero_id": unique_id, "unit_id": "unique_unit", "side": "enemy", "current_hp": 1000, "max_hp": 1000, "current_troops": 1000, "max_troops": 1000, "grid_cell": Vector2i(3, 2)})
	var units: Array[BattleUnitState] = [caster, enemy]
	_expect(caster.is_alive() and caster.unique_skill_id == "" and caster.unique_skill_definition.is_empty() and not enemy.unique_skill_definition.is_empty(),
		"7. the general's battle unit has no skill definition (the engine reads that as no skill action); the unique officer's unit has one")
	var targets := BattleSkillResolver.get_valid_primary_targets(caster, caster.unique_skill_definition, units)
	var plan := BattleSkillResolver.build_plan(caster, caster.unique_skill_definition, units, enemy, 4)
	_expect(targets.is_empty() and not bool(plan.get("ok", false)), "7. the resolver gives a general no skill target and no plan with 4 momentum (%s)" % str(plan.get("reason", plan.get("error", ""))))


# ---------------------------------------------------------------- helpers
func _backup_saves() -> void:
	for path in SAVE_PATHS:
		_saved_files[path] = FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else null


func _restore_saves() -> void:
	for path in _saved_files:
		if _saved_files[path] == null:
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		else:
			var file := FileAccess.open(path, FileAccess.WRITE)
			file.store_string(_saved_files[path])


func _expect(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(label)
		push_error("[FACTIONS_211_58] FAIL: " + label)
