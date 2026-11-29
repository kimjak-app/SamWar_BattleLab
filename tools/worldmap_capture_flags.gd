extends RefCounted
## Queue 52 (order sections 4 and 7): the 3D map's city flags on screen. Read-only: the flags' own nodes are projected
## with the map's camera, and a "click" is answered by the same two queries the map's own click uses
## (screen_to_ground + region_at -> the region's city); nothing is selected and nothing is changed.
##   flag parts  body = banner_body.png, emblem = crest_emblem.png, name = the vertical name label, troops = troop_plate.png
##   overlaps    pairs of flags whose bodies overlap on screen, with the overlapped area (px^2)
##   name_cover  the share of a flag's name rect that lies inside other flags' body rects (who is drawn on top is not
##               decided here: every flag part ignores depth)
##   clicks      for each flag: the city a click on the middle of its body selects; for each overlapping pair: the
##               city a click on the middle of the overlap selects

const PARTS := {"banner_body.png": "body", "crest_emblem.png": "emblem", "troop_plate.png": "troops"}


static func project_rect(camera: Camera3D, node: Node3D, local: AABB) -> Rect2:
	var rect := Rect2()
	var first := true
	for i in 8:
		var corner := node.global_transform * local.get_endpoint(i)
		var point := camera.unproject_position(corner)
		if first:
			rect = Rect2(point, Vector2.ZERO)
			first = false
		else:
			rect = rect.expand(point)
	return rect


static func rect_list(rect: Rect2) -> Array:
	return [snappedf(rect.position.x, 0.1), snappedf(rect.position.y, 0.1), snappedf(rect.size.x, 0.1), snappedf(rect.size.y, 0.1)]


static func flag_rects(camera: Camera3D, banner: Node3D) -> Dictionary:
	var out := {}
	for child in banner.get_children():
		if child is Sprite3D and (child as Sprite3D).texture != null:
			var key: String = PARTS.get((child as Sprite3D).texture.resource_path.get_file(), "")
			if not key.is_empty(): out[key] = project_rect(camera, child, (child as Sprite3D).get_aabb())
		elif child is Label3D and not (child as Label3D).text.replace(",", "").is_valid_int():
			out["name"] = project_rect(camera, child, (child as Label3D).get_aabb())
	return out


static func city_at(root3d: Node, point: Vector2) -> String:
	# Queue 53: the map's click asks the banners first (banner_at), then the ground - the same order here.
	if root3d.has_method("banner_at"):
		var flag := str(root3d.call("banner_at", point))
		if not flag.is_empty(): return flag
	var xz: Vector2 = root3d.call("screen_to_ground", point)
	var region: int = root3d.call("region_at", xz)
	return str((root3d.get("regions").city_by_index as Dictionary).get(region, ""))


static func describe(root3d: Node, camera: Camera3D, screen_size: Vector2, only: Array = []) -> Dictionary:
	var screen := Rect2(Vector2.ZERO, screen_size)
	var flags := {}
	var banners: Dictionary = root3d.get("banners")
	var castles: Dictionary = root3d.get("markers")
	for city_id in banners:
		if not only.is_empty() and not only.has(city_id): continue
		var banner := banners[city_id] as Node3D
		if banner == null or not banner.is_visible_in_tree() or camera.is_position_behind(banner.global_position): continue
		var rects := flag_rects(camera, banner)
		if not rects.has("body") or not screen.intersects(rects.body): continue
		var castle := castles.get(city_id) as Node3D
		var entry := {"rects": {}, "body": rects.body, "name": rects.get("name", Rect2())}
		for key in rects: entry.rects[key] = rect_list(rects[key])
		entry["castle_screen"] = [snappedf(camera.unproject_position(castle.global_position).x, 0.1), snappedf(camera.unproject_position(castle.global_position).y, 0.1)] if castle != null else []
		var centre: Vector2 = (rects.body as Rect2).get_center()
		entry["click_on_body_centre"] = {"point": [snappedf(centre.x, 0.1), snappedf(centre.y, 0.1)], "selects": city_at(root3d, centre) if screen.has_point(centre) else "(off screen)"}
		flags[city_id] = entry
	var overlaps := []
	var ids: Array = flags.keys()
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var a: Rect2 = flags[ids[i]].body
			var b: Rect2 = flags[ids[j]].body
			if not a.intersects(b): continue
			var cut := a.intersection(b)
			var middle := cut.get_center()
			overlaps.append({"a": ids[i], "b": ids[j], "area_px": int(cut.size.x * cut.size.y), "share_of_smaller_body": snappedf(cut.get_area() / maxf(minf(a.get_area(), b.get_area()), 1.0), 0.001),
				"click_on_overlap_centre": {"point": [snappedf(middle.x, 0.1), snappedf(middle.y, 0.1)], "selects": city_at(root3d, middle) if screen.has_point(middle) else "(off screen)"}})
	overlaps.sort_custom(func(x, y): return int(x.area_px) > int(y.area_px))
	var out_flags := {}
	for city_id in ids:
		var name_rect: Rect2 = flags[city_id].name
		var covered := 0
		var samples := 0
		if name_rect.get_area() > 1.0:
			for sx in 10:
				for sy in 10:
					var point := name_rect.position + name_rect.size * Vector2((sx + 0.5) / 10.0, (sy + 0.5) / 10.0)
					samples += 1
					for other in ids:
						if other != city_id and (flags[other].body as Rect2).has_point(point):
							covered += 1
							break
		var entry: Dictionary = flags[city_id]
		out_flags[city_id] = {"rects": entry.rects, "castle_screen": entry.castle_screen, "click_on_body_centre": entry.click_on_body_centre,
			"clicks_own_city": str(entry.click_on_body_centre.selects) == city_id, "name_cover_share": snappedf(float(covered) / float(maxi(samples, 1)), 0.01)}
	return {"flags": out_flags, "overlapping_pairs": overlaps, "flags_on_screen": ids.size(),
		"click_rule": "a left click on a flag (body, name, troop plate) selects that flag's city, the nearest flag to the camera where flags overlap; elsewhere the territory region under the cursor (worldmap3d_root.gd _on_select: banner_at, then screen_to_ground + region_at)"}


## The cities nearest to a seed city (the seed first), by map distance.
static func nearest(root3d: Node, seed_id: String, count: int) -> Array:
	var xz: Dictionary = root3d.get("marker_xz")
	if not xz.has(seed_id): return []
	var ids: Array = xz.keys()
	ids.sort_custom(func(a, b): return (xz[a] as Vector2).distance_to(xz[seed_id]) < (xz[b] as Vector2).distance_to(xz[seed_id]))
	return ids.slice(0, count)


static func centre_of(root3d: Node, ids: Array) -> Vector2:
	var xz: Dictionary = root3d.get("marker_xz")
	var sum := Vector2.ZERO
	for city_id in ids: sum += xz[city_id]
	return sum / float(maxi(ids.size(), 1))
