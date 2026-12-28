extends SceneTree
## 인사 > 장수 보기: finding a general, reading about him, and the introduction beside the recruit list.
var Book: GDScript # loaded in _run, when the autoloads are there
var checks := 0
var failed := 0

func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		print("[HERO_BOOK] FAIL ", what)

func _initialize() -> void: call_deferred("_run")

func frames(count: int) -> void:
	for i in count: await process_frame

func key(code: Key, letter := "") -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		if letter != "": event.unicode = letter.unicode_at(0)
		root.push_input(event)
		await frames(2)

func _run() -> void:
	Book = load("res://scripts/worldmap/ui/worldmap_hero_book.gd")
	expect(Book.initials("이순신") == "ㅇㅅㅅ" and Book.initials("다케다 신겐") == "ㄷㅋㄷㅅㄱ", "first consonants")
	expect(Book.find("이순신").front() == "yi_sun_sin" and Book.find("이순신").size() == 2, "by name: two generals are called so, the shorter name first")
	expect(Book.find("ㅇㅅㅅ").has("yi_sun_sin"), "by first consonants")
	expect(Book.find("李舜臣") == ["yi_sun_sin"], "by Chinese letters")
	expect(Book.find("王建").has("wang_geon") and Book.people().values().all(func(row): return str(row.hanja) != ""), "everybody has Chinese letters")
	expect(Book.find("학익진").has("yi_sun_sin"), "by skill")
	expect(Book.find("다케다 신겐") == Book.find("다케다신겐") and Book.find("다케다신겐").size() == 1, "with or without the space")
	expect(Book.find("촉").has("zhuge_liang"), "by country")
	expect(Book.find("없는장수이름").is_empty(), "nobody of that name")
	var parts := 0
	for area in Book.REGIONS.slice(1): parts += Book.find("", area).size()
	expect(parts == Book.people().size() and Book.find("").size() == parts, "every general is in one region: %d" % parts)
	expect(Book.find("", "북방").has("subutai") and not Book.find("", "중국").has("subutai"), "the north apart from China")

	root.size = Vector2i(1920, 1080)
	root.get_node("GameSession").request_new_game("player")
	change_scene_to_file("res://WorldMap.tscn")
	await frames(30)
	var hud = current_scene.get_node("TopNavCanvas/TopNav/Hud623")
	hud.set_process(false) # the CI shards leave the 3D map out, and over the 2D map this bar hides itself
	hud.show()
	hud.menus[2].pressed.emit()
	await frames(20)
	var window = hud.personnel_window
	expect(window.is_visible_in_tree() and window.tab == 0 and not window.book.visible, "the window opens on recruiting")
	var target: String = window.selected_hero_id
	expect(target != "" and window.hero_story.text.replace("\n", " ") == Book.intro(target) and Book.intro(target) != "", "recruiting: the introduction of the chosen general")
	expect(window.hero_story.get_line_count() >= 4 and window.hero_story.position.y + window.hero_story.get_line_count() * 31.0 <= 1080.0, "it stays on the screen")
	window._switch_tab(3)
	await frames(6)
	var book = window.book
	expect(book.visible and not window._left.visible and not window._right.visible and not window._footer.visible, "the book takes the page")
	expect(book.selected == target, "it opens on the general who was being read about")
	expect(book.buttons.size() < 20, "only the rows in sight exist: %d" % book.buttons.size())
	book.search.grab_focus()
	for letter in "이순신": await key(KEY_UNKNOWN, letter)
	expect(book.search.text == "이순신" and book.shown.front() == "yi_sun_sin" and book.name_label.text == "이순신", "typing finds him")
	expect(book.story.text.replace("\n", " ") == Book.intro("yi_sun_sin") and book.line.text != "" and book.stats[0].text == "99", "introduction, line and numbers")
	await frames(20)
	expect(book.visible and book.shown.size() == 2, "the window's own refresh leaves the search alone")
	book._pick_region(4)
	expect(book.shown.is_empty() and book.empty.visible and not book._right.visible, "nobody: said in words, no old picture left")
	book.search.text = ""
	book.search.text_changed.emit("")
	expect(book.shown.size() == Book.find("", "일본").size() and book._right.visible, "the region alone")
	await frames(3)
	book.scroll.scroll_vertical = 100000
	await frames(6)
	expect(book.buttons.has(book.shown.back()) and book.buttons.size() < 20, "the last row at the end")
	book.buttons[book.shown.back()].pressed.emit()
	expect(book.selected == book.shown.back() and book.name_label.text == str(Book.people()[book.selected].name), "a click shows that general")
	window._switch_tab(1)
	await frames(4)
	expect(not book.visible and window._left.visible and window._footer.visible, "back to the other pages")
	await key(KEY_ESCAPE)
	expect(not window.visible, "Esc closes")
	print("[HERO_BOOK] checks=%d failed=%d" % [checks, failed])
	quit(1 if failed else 0)
