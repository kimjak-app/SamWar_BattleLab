extends SceneTree
## 668: every registered hero's displayed line must match the approved JSON,
## including ordinary officers (no legacy skill-name fallback).
const PERSONNEL=preload("res://scripts/worldmap/ui/worldmap_personnel_window_640.gd")
var checks:=0
var failures:Array[String]=[]
func _initialize()->void:call_deferred("_run")
func _check(ok:bool,tag:String)->void:
	checks+=1
	if not ok:failures.append(tag);printerr("[SKILL668] FAIL ",tag)
func _run()->void:
	var panel:=PERSONNEL.new()
	var profiles:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/heroes/generated/hero_battle_profiles.json"))
	var skills:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/heroes/generated/hero_unique_skills.json"))
	var rules:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/heroes/generated/unit_type_rules.json"))
	var by_hero:Dictionary={};var unit_names:Dictionary={}
	for row in skills.skills:by_hero[str(row.hero_id)]=str(row.display_name)
	for row in rules.unit_types:unit_names[str(row.unit_type)]=str(row.display_name)
	var seen:Dictionary={};var ordinary:=0;var skilled:=0;var missing_legacy:=0;var outdated_legacy:=0
	for row in profiles.profiles:
		var id:=str(row.hero_id);var hero:=HeroDefinitionRegistry.get_hero(id)
		_check(not hero.is_empty() and not seen.has(id),"registered unique id "+id);seen[id]=true
		var unit:=str(row.unit_type);var expected_unit:=str(unit_names.get(unit,""))
		var skill:=str(by_hero.get(id,""));var expected:=expected_unit+(" · "+skill if not skill.is_empty() else "")
		_check(str(hero.get("unit_type",""))==unit and not expected_unit.is_empty(),"approved unit type "+id)
		_check(panel.call("_unit_skill",hero)==expected,"actual displayed approved line "+id)
		_check(str(HeroDesignDataRegistry.get_unique_skill_for_hero(id).get("display_name",""))==skill,"registry agrees with raw approved skill JSON "+id)
		if skill.is_empty():ordinary+=1
		else:
			skilled+=1
			var old:=str(hero.get("skill_name",""))
			if old.is_empty():missing_legacy+=1
			elif old!=skill:outdated_legacy+=1
		hero["skill_name"]="__WRONG_LEGACY_SKILL__"
		_check(panel.call("_unit_skill",hero)==expected,"no old name fallback even if populated "+id)
		var icon:Texture2D=panel.call("_unit_icon",hero)
		_check(icon!=null and icon.get_width()==128 and icon.get_height()==128,"actual unit icon "+id)
	_check(seen.size()==296 and HeroDefinitionRegistry.get_all_heroes().size()==296,"every registered hero covered")
	_check(skilled==267 and ordinary==29,"267 unique and 29 ordinary")
	_check(missing_legacy==39 and outdated_legacy==2,"known missing/old legacy values reproduced")
	for id in ["yi_sun_sin","jeong_do_jeon","gwak_jae_u","kwon_yul","liu_bei"]:
		var expected:=""
		match id:
			"yi_sun_sin":expected="학익진"
			"jeong_do_jeon":expected="개혁령"
			"gwak_jae_u":expected="홍의장군"
			"kwon_yul":expected="행주대첩"
			"liu_bei":expected="인의지덕"
		_check(str(panel.call("_unit_skill",HeroDefinitionRegistry.get_hero(id))).ends_with(" · "+expected),"named correction "+id)
	var textures:Dictionary={}
	for kind in ["infantry","archer","gunner","cavalry"]:
		var t:Texture2D=panel.call("_unit_icon",{"unit_type":kind})
		var im:=t.get_image()
		_check(im.detect_alpha()!=Image.ALPHA_NONE and im.get_used_rect().has_area(),"visible alpha icon "+kind)
		textures[kind]=t
	_check(textures.values().all(func(t):return textures.values().count(t)==1),"four distinct reference symbols")
	_check(panel.call("_unit_icon",{"unit_type":"mounted_archer"})==textures.archer,"mounted archer uses supplied bow symbol with distinct text")
	_check(panel.call("_unit_icon",{})==null and panel.call("_unit_skill",{})=="","empty portrait has no fake skill or icon")
	panel.free()
	print("[SKILL668] checks=",checks," skilled=",skilled," ordinary=",ordinary," failures=",failures);quit(0 if failures.is_empty() else 1)
