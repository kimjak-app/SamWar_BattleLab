extends Control

const WORLD_MAP_SCENE := "res://WorldMap.tscn"
const TITLE_MENU := preload("res://scripts/ui/title_menu_640.gd")
var title_menu:Control
var _picking:=false

const NATION_PICK := preload("res://scripts/ui/nation_pick.gd")
var nation_pick: Control

func _get_game_session() -> Node:
	return get_node_or_null("/root/GameSession")

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_build_pick()
	title_menu=TITLE_MENU.new();title_menu.host=self;add_child(title_menu)
	resized.connect(_layout_title);_show_title()

## The page of the countries (design 636): any country of the placement can be led.
func _build_pick() -> void:
	nation_pick = NATION_PICK.new()
	$Panel/Margin/VBox.add_child(nation_pick)
	nation_pick.chosen.connect(_start)
	nation_pick.back.connect(_show_title)

func _layout_title()->void:
	var design:=Vector2(1920,1080);var viewport_size:=get_viewport_rect().size
	var scale_factor:=minf(viewport_size.x/design.x,viewport_size.y/design.y)
	title_menu.scale=Vector2.ONE*scale_factor;title_menu.position=(viewport_size-design*scale_factor)*.5
	# Text and frames are laid out for 1080p; draw the letters at the screen's own size.
	get_viewport().oversampling_override=maxf(scale_factor,1.0)
	$Panel.size=design
	$Panel.scale=Vector2.ONE*scale_factor
	$Panel.position=(viewport_size-design*scale_factor)*.5

func _show_title()->void:
	_picking=false;$Panel.hide();$BackgroundTexture.hide();$Backdrop.hide();title_menu.show();title_menu.refresh_save();_layout_title()

func _show_faction_pick()->void:
	_picking=true;title_menu.hide();$BackgroundTexture.show();$Backdrop.color=Color(.02,.055,.07,.80);$Backdrop.show();$Panel.show();_layout_title();call_deferred("_layout_title")

func _unhandled_key_input(event:InputEvent)->void:
	if _picking and event.is_action_pressed("ui_cancel"):
		_show_title();get_viewport().set_input_as_handled()

func _start(faction_id: String, war_from := 0) -> void:
	if _get_game_session().request_new_game(faction_id, war_from):
		_enter_worldmap()

## The curtain covers the change; without it (tests) the scene changes at once.
func _enter_worldmap() -> void:
	var tree := get_tree()
	var go := func(): tree.change_scene_to_file(WORLD_MAP_SCENE)
	var curtain := get_node_or_null("/root/LoadingScreen")
	if curtain == null: go.call()
	else: curtain.travel([WORLD_MAP_SCENE], go, "천하를 펼치는 중")

func _on_continue_pressed() -> void:
	if not _get_game_session().has_valid_save():return
	_get_game_session().request_load()
	_enter_worldmap()
