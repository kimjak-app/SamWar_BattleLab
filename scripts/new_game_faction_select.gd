extends Control

const WORLD_MAP_SCENE := "res://WorldMap.tscn"
const TITLE_MENU := preload("res://scripts/ui/title_menu_640.gd")
var title_menu:Control
var back_button:Button
var _picking:=false

@onready var continue_button: Button = $Panel/Margin/VBox/ContinueButton
@onready var status_label: Label = $Panel/Margin/VBox/StatusLabel

func _get_game_session() -> Node:
	return get_node_or_null("/root/GameSession")

func _ready() -> void:
	continue_button.disabled = not _get_game_session().has_valid_save()
	if continue_button.disabled:
		status_label.text = "저장 데이터가 없습니다. 새 게임에서 시작 세력을 선택하세요."
	back_button=Button.new();back_button.name="ReturnTitle";back_button.text="처음 화면";back_button.custom_minimum_size.y=48
	$Panel/Margin/VBox.add_child(back_button);back_button.pressed.connect(_show_title)
	title_menu=TITLE_MENU.new();title_menu.host=self;add_child(title_menu)
	resized.connect(_layout_title);_show_title()

func _layout_title()->void:
	var design:=Vector2(1920,1080);var viewport_size:=get_viewport_rect().size
	var scale_factor:=minf(viewport_size.x/design.x,viewport_size.y/design.y)
	title_menu.scale=Vector2.ONE*scale_factor;title_menu.position=(viewport_size-design*scale_factor)*.5
	# The existing faction panel keeps every original button/path and fits small displays.
	$Panel.size=Vector2(780,maxf(700,$Panel.get_combined_minimum_size().y))
	$Panel.scale=Vector2.ONE*scale_factor
	$Panel.position=(viewport_size-$Panel.size*scale_factor)*.5

func _show_title()->void:
	_picking=false;$Panel.hide();$BackgroundTexture.hide();$Backdrop.hide();title_menu.show();title_menu.refresh_save();_layout_title()

func _show_faction_pick()->void:
	_picking=true;title_menu.hide();$BackgroundTexture.show();$Backdrop.show();$Panel.show();_layout_title();call_deferred("_layout_title")
	$Panel/Margin/VBox/HanseongButton.grab_focus()

func _unhandled_key_input(event:InputEvent)->void:
	if _picking and event.is_action_pressed("ui_cancel"):
		_show_title();get_viewport().set_input_as_handled()

func _start(faction_id: String) -> void:
	if _get_game_session().request_new_game(faction_id):
		get_tree().change_scene_to_file(WORLD_MAP_SCENE)

func _on_hanseong_pressed() -> void:
	_start("player")
func _on_pyongyang_pressed() -> void:
	_start("goguryeo")
func _on_gyeongju_pressed() -> void:
	_start("silla")
func _on_sabi_pressed() -> void:
	_start("baekje_faction")
func _on_continue_pressed() -> void:
	if not _get_game_session().has_valid_save():return
	_get_game_session().request_load()
	get_tree().change_scene_to_file(WORLD_MAP_SCENE)
