extends SceneTree

const SETTINGS_TEST := "user://samwar_worldmap3d_castle614_test.cfg"
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	WorldMap3DSettings.path = SETTINGS_TEST
	WorldMap3DSettings.set_wants_3d(true)
	var world := (load("res://WorldMap.tscn") as PackedScene).instantiate()
	root.add_child(world)
	await process_frame
	await process_frame
	var host = world.get_node("WorldMap3DHost")
	_expect(host.active, "real production WorldMap scene builds")
	if not host.active:
		quit(1)
		return
	var map = host.adapter.root3d
	_expect(map.markers.size() == 65, "65 cities with models")
	var counts := {}
	for cid in map.cities:
		var city: Dictionary = map.cities[cid]
		var expected := "res://worldmap3d/models/castles/castle_%s_%d.glb" % [city.building_style, city.grade]
		var marker: Node3D = map.markers[cid]
		_expect(marker.get_meta("castle_model_path", "") == expected, "existing city chooses correct model: " + cid)
		counts[expected] = counts.get(expected, 0) + 1
		_expect(marker.get_child_count() == 1 and is_equal_approx(marker.get_child(0).scale.x, map.castle_model_scale), "child stays scaled: " + cid)
	for style in ["kr","cn","jp"]:
		for grade in [1,2,3]:
			var path: String = map.castle_model_path({"building_style": style, "grade": grade})
			_expect(ResourceLoader.exists(path), "model imports: " + path)
			var marker: Node3D = map._make_marker("test", {"building_style": style, "grade": grade}, Color.WHITE)
			_expect(marker.get_meta("castle_model_path", "") == path, "all nine variants instantiate")
			marker.free()
	for c in [{}, {"building_style":"zz","grade":1}, {"building_style":"kr","grade":0}, {"building_style":"jp","grade":4}]:
		var fallback: Node3D = map._make_marker("test", c, Color.WHITE)
		_expect(fallback is WorldMapCastleMarker, "legacy or invalid row uses placeholder")
		fallback.free()
	var original: Node3D = map.markers["hanseong"]
	var oldpath: String = original.get_meta("castle_model_path")
	_expect(map.set_city_owner("hanseong", "wei"), "capture owner update works")
	_expect(map.markers["hanseong"] == original and original.get_meta("castle_model_path") == oldpath, "capture retains regional style and grade")
	_expect(map.cities["hanseong"].owner == "wei", "capture updates actual faction data")
	print("614 city model counts: ", counts)
	print("614 build_ms: ", map.stats.get("build_ms"))
	print("614 CHECKS=", checks, " FAIL=", failures.size())
	for failure in failures:
		push_error(failure)
	quit(0 if failures.is_empty() else 1)

func _expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
