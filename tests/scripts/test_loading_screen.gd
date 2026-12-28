extends SceneTree
## The loading screen: a random general with the picture and the text, the scene change behind it, and nothing left over.
var checks := 0
var failed := 0

func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		print("[LOADING] FAIL ", what)

func _initialize() -> void: call_deferred("_run")

func _run() -> void:
	var curtain := root.get_node("LoadingScreen")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(curtain.INTROS)).heroes
	var ruler := Label.new()
	ruler.autowrap_mode = TextServer.AUTOWRAP_WORD
	ruler.add_theme_font_override("font", curtain.BODY)
	ruler.add_theme_font_size_override("font_size", curtain.STORY_SIZE)
	ruler.size = curtain.STORY
	root.add_child(ruler)
	for id in data:
		var text := str(data[id].text)
		ruler.text = curtain.by_words(text, curtain.BODY, curtain.STORY_SIZE, curtain.STORY.x)
		expect(ruler.text.replace("\n", " ") == text, data[id].name + ": every word is there")
		ruler.size = curtain.STORY
		expect(ruler.get_line_count() >= 5 and ruler.get_line_count() <= 7, "%s: %d lines, not 5 to 7" % [data[id].name, ruler.get_line_count()])
		expect(str(data[id].name) != "" and str(data[id].faction) != "", id + " has a name and a country")
	ruler.queue_free()
	for i in curtain.PLACE_COUNT: expect(ResourceLoader.exists(curtain.PLACES % i), "place %d" % i)
	# A headless run changes scenes at once: the older tests keep their timing.
	var called := [0]
	curtain.travel([], func(): called[0] += 1)
	expect(called[0] == 1 and not curtain.active, "headless: called at once, no curtain")
	# Nobody twice until all have come.
	var seen := {}
	var people: int = curtain._people_ready().size()
	expect(people >= 100, "generals with a picture and an introduction: %d" % people)
	for i in people: seen[curtain.pick()] = true
	expect(seen.size() == people, "every general once before anybody comes again")
	# The real way: over the first screen into another scene.
	curtain.allow_headless = true
	change_scene_to_file("res://NewGameFactionSelect.tscn")
	for i in 5: await process_frame
	var old := current_scene
	curtain.travel(["res://scenes/battle3d/Battle3D_TopHud.tscn"], func():
		called[0] += 1
		change_scene_to_file("res://scenes/battle3d/Battle3D_TopHud.tscn"))
	expect(curtain.active and old.process_mode == Node.PROCESS_MODE_DISABLED, "the old scene stands still behind the curtain")
	curtain.travel([], func(): called[0] += 100)
	expect(called[0] == 1, "a second journey is refused while one is under way")
	for i in 40: await process_frame
	var story: Label = null
	for label in curtain.find_children("*", "Label", true, false):
		if label.autowrap_mode != TextServer.AUTOWRAP_OFF: story = label
	expect(story != null and story.size.x == curtain.STORY.x, "the introduction stays inside its column")
	expect(story != null and story.get_line_count() >= 5 and story.get_line_count() <= 7, "5 to 7 lines: %d" % (story.get_line_count() if story != null else 0))
	expect(root.get_child(root.get_child_count() - 1) == curtain, "the curtain sees the input first")
	await curtain.lifted
	expect(called[0] == 2 and current_scene != null and current_scene.scene_file_path.ends_with("Battle3D_TopHud.tscn"), "the new scene is there")
	for i in 3: await process_frame
	expect(curtain.get_child_count() == 0 and not curtain.active, "nothing left over")
	# A refused change lifts the curtain and wakes the old scene.
	old = current_scene
	curtain.travel([], func(): pass)
	await curtain.lifted
	expect(current_scene == old and old.process_mode == Node.PROCESS_MODE_INHERIT, "a refused change gives the old scene back")
	print("[LOADING] checks=%d failed=%d" % [checks, failed])
	quit(1 if failed else 0)
