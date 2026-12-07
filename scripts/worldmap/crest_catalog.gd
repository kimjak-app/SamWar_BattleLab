class_name WorldMapCrestCatalog
extends RefCounted

## Queue 67: faction crests (Drive 157 / 158). Two data files:
##   data/worldmap/crest_catalog.json            crest id -> picture (white silhouette, transparent background)
##   data/worldmap/faction_crest_assignment.json faction id -> crest id
## A faction without a row (and an unclaimed city, faction "") gets the catalog's default, the neutral crest every
## faction used before. The assignment is data only - nothing of it is saved, so every save opens as before and a
## crest changes by editing one line. The world map's banners (worldmap3d/scripts/worldmap_city_banner.gd) and
## anything else that shows a crest read it here.

const CATALOG_PATH := "res://data/worldmap/crest_catalog.json"
const ASSIGNMENT_PATH := "res://data/worldmap/faction_crest_assignment.json"
const FALLBACK_ID := "neutral_default"

static var _catalog: Dictionary = {}
static var _assignments: Dictionary = {}
static var _loaded := false
static var _textures: Dictionary = {}


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var catalog: Variant = JSON.parse_string(FileAccess.get_file_as_string(CATALOG_PATH))
	if catalog is Dictionary:
		_catalog = catalog
	var assignment: Variant = JSON.parse_string(FileAccess.get_file_as_string(ASSIGNMENT_PATH))
	if assignment is Dictionary and (assignment as Dictionary).get("assignments") is Dictionary:
		_assignments = (assignment as Dictionary).assignments


## For tests: read the files again.
static func reload() -> void:
	_loaded = false
	_catalog = {}
	_assignments = {}
	_textures = {}


static func default_id() -> String:
	_load()
	return str(_catalog.get("default", FALLBACK_ID))


static func crests() -> Dictionary:
	_load()
	var rows: Variant = _catalog.get("crests", {})
	return rows if rows is Dictionary else {}


## faction id -> crest id, as written in the assignment file.
static func assignments() -> Dictionary:
	_load()
	return _assignments


## The crest a faction shows. Unknown faction, "" (unclaimed) or a crest id the catalog does not list -> the default.
static func crest_id_for(faction_id: String) -> String:
	_load()
	var crest_id := str(_assignments.get(faction_id, ""))
	return crest_id if crests().has(crest_id) else default_id()


static func image_path(crest_id: String, small := false) -> String:
	var row: Variant = crests().get(crest_id, crests().get(default_id(), {}))
	if not row is Dictionary:
		return ""
	return str((row as Dictionary).get("image_small" if small else "image", ""))


## The crest's picture; a picture that is missing falls back to the default crest's.
static func texture(crest_id: String, small := false) -> Texture2D:
	var key := "%s|%s" % [crest_id, str(small)]
	if _textures.has(key):
		return _textures[key]
	var path := image_path(crest_id, small)
	var loaded: Texture2D = load(path) as Texture2D if not path.is_empty() and ResourceLoader.exists(path) else null
	if loaded == null and crest_id != default_id():
		loaded = texture(default_id(), small)
	_textures[key] = loaded
	return loaded


static func texture_for_faction(faction_id: String, small := false) -> Texture2D:
	return texture(crest_id_for(faction_id), small)
