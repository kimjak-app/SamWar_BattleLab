extends SceneTree

# Queue 61 [PORTRAITS_516_61]: the official 512 portraits (록비서, Drive 253 / 254) for every registered hero.
# data/heroes/source/portrait_official_512_61_20261208.csv lists, per registered hero, the folder, the file name and
# the sha256 of the official picture taken from the Drive bundle (게임용_512_516명_part*.zip, 게임용_512_추가6명.zip).
#  1. every registered hero has a row; the file assets/heroes/portraits/<folder>/<folder>_<hero_id>.png exists,
#     is 512x512 RGB and <= 1 MB
#  2. the file's sha256 equals the official picture's (all rows; the 42 replaced ones are counted)
#  3. no picture in the 7 region folders of assets/heroes/portraits is wider or taller than 512 (no 2K original)
#  4. what the hero panel resolves (WorldMapHeroPortraitHelper): the canonical file
#     assets/heroes/portraits/<folder>/<folder>_<hero_id>.png for every registered hero, no exception.
#     Queue 61b (Drive 289 ㉮): the 9 heroes whose own portrait fields named an older file (8 x portrait_image ->
#     assets/web_battle/portraits/*_portrait.png, 권율 portrait_path -> korea_gwon_yul.png) were fixed in the registry.

const TABLE := "res://data/heroes/source/portrait_official_512_61_20261208.csv"
const ROOT := "res://assets/heroes/portraits"
const REPLACED := 42
const ADDED := ["kwon_yul", "tokugawa_ieyasu"]
const FOLDERS := ["china", "japan", "korea", "manchuria", "mongol", "steppe", "tibet"]
## heroes whose own portrait fields point at an older picture (none since queue 61b)
const OLD_FIELD_HEROES: Array = []
## queue 61b: the 9 heroes that read an older file until then - the panel must now resolve the official file
const FIXED_61B := ["dorim", "guan_yu", "gwanggaeto", "jeong_do_jeon", "kenshin", "kwon_yul", "nobunaga", "yi_sun_sin", "zhang_fei"]

var _checks := 0
var _failures: Array[String] = []


func _initialize() -> void:
	var rows := _rows()
	var registered: Array = HeroDefinitionRegistry.HERO_DATA.keys()
	var listed: Array = rows.keys()
	_expect(listed == registered, "1. the table lists exactly the registered heroes, in order (%d / %d)" % [listed.size(), registered.size()])
	var bad_file: Array = []
	var bad_hash: Array = []
	var replaced := 0
	var added: Array = []
	for hero_id in rows:
		var row: Dictionary = rows[hero_id]
		var folder := str(row.folder)
		var path := "%s/%s/%s_%s.png" % [ROOT, folder, folder, hero_id]
		if not FOLDERS.has(folder) or str(row.file) != "%s_%s.png" % [folder, hero_id] or not FileAccess.file_exists(path):
			bad_file.append("%s (%s)" % [hero_id, path])
			continue
		var bytes := FileAccess.get_file_as_bytes(path)
		var image := Image.new()
		if image.load_png_from_buffer(bytes) != OK or image.get_size() != Vector2i(512, 512) or image.get_format() != Image.FORMAT_RGB8 or bytes.size() > 1000000:
			bad_file.append("%s %s %d bytes" % [hero_id, str(image.get_size()), bytes.size()])
		var context := HashingContext.new()
		context.start(HashingContext.HASH_SHA256)
		context.update(bytes)
		if context.finish().hex_encode() != str(row.sha256):
			bad_hash.append(hero_id)
		if str(row.status) == "replaced":
			replaced += 1
		elif str(row.status) == "new":
			added.append(hero_id)
	_expect(bad_file.is_empty(), "1. every registered hero has assets/heroes/portraits/<folder>/<folder>_<hero_id>.png, 512x512 RGB, <= 1 MB %s" % str(bad_file.slice(0, 6)))
	_expect(bad_hash.is_empty(), "2. every file is the official picture (sha256 of the Drive bundle) %s" % str(bad_hash.slice(0, 6)))
	_expect(replaced == REPLACED and added == ADDED, "2. 42 pictures replaced, 권율 and 도쿠가와 이에야스 added (%d, %s)" % [replaced, str(added)])
	var big: Array = []
	var files: Array[String] = []
	for folder in FOLDERS:   # the 7 region folders; current_actor/ holds the battle HUD's own older pictures, not touched here
		files.append_array(_png_files("%s/%s" % [ROOT, folder]))
	for path in files:
		var image := Image.load_from_file(ProjectSettings.globalize_path(path))
		if image == null or image.get_width() > 512 or image.get_height() > 512:
			big.append(path)
	_expect(files.size() >= registered.size() and big.is_empty(), "3. no picture in the 7 region folders under %s is larger than 512 (%d pictures) %s" % [ROOT, files.size(), str(big.slice(0, 6))])
	var not_canonical: Array = []
	var empty: Array = []
	for hero_id in rows:
		var hero := HeroDefinitionRegistry.get_hero(hero_id)
		var resolved := WorldMapHeroPortraitHelper.get_hero_portrait_path(hero)
		if resolved.is_empty() or WorldMapHeroPortraitHelper.load_hero_portrait_texture(hero) == null:
			empty.append(hero_id)
		elif resolved != "%s/%s/%s_%s.png" % [ROOT, rows[hero_id].folder, rows[hero_id].folder, hero_id]:
			not_canonical.append(hero_id)
	not_canonical.sort()
	_expect(empty.is_empty(), "4. the hero panel resolves a picture for every registered hero %s" % str(empty))
	_expect(not_canonical == OLD_FIELD_HEROES, "4. the panel shows the official file for every registered hero (not canonical: %s)" % str(not_canonical))
	var still_old := FIXED_61B.filter(func(h): return not str(HeroDefinitionRegistry.get_hero(h).get("portrait_image", "")).is_empty() or str(HeroDefinitionRegistry.get_hero(h).get("portrait_path", "")).contains("gwon_yul"))
	var wrong_hash := FIXED_61B.filter(func(h): return FileAccess.get_sha256(WorldMapHeroPortraitHelper.get_hero_portrait_path(HeroDefinitionRegistry.get_hero(h))) != str(rows[h].sha256))
	_expect(still_old.is_empty() and wrong_hash.is_empty(), "5. queue 61b: the 9 heroes have no old portrait field and the panel's file is the official picture (old field %s, wrong picture %s)" % [str(still_old), str(wrong_hash)])
	print("[PORTRAITS_516_61] heroes=%d replaced=%d added=%s old-field=%s" % [rows.size(), replaced, str(added), str(not_canonical)])
	print("[PORTRAITS_516_61] checks=%d failures=%s" % [_checks, str(_failures)])
	quit(0 if _failures.is_empty() else 1)


func _rows() -> Dictionary:
	var rows := {}
	var lines := FileAccess.get_file_as_string(TABLE).strip_edges().split("\n")
	var header := lines[0].split(",")
	for i in range(1, lines.size()):
		var cells := lines[i].split(",")
		var row := {}
		for c in header.size():
			row[header[c]] = cells[c] if c < cells.size() else ""
		rows[str(row.hero_id)] = row
	return rows


func _png_files(folder: String) -> Array[String]:
	var out: Array[String] = []
	for name in DirAccess.get_files_at(folder):
		if name.ends_with(".png"):
			out.append("%s/%s" % [folder, name])
	for sub in DirAccess.get_directories_at(folder):
		out.append_array(_png_files("%s/%s" % [folder, sub]))
	return out


func _expect(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(label)
		push_error("[PORTRAITS_516_61] FAIL: " + label)
