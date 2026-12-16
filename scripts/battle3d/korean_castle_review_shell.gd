extends "res://scripts/battle3d/battle3d_scenario_shell.gd"

const Profile = preload("res://scripts/battle3d/battle3d_board_profile.gd")
const ReviewLab = preload("res://scripts/battle3d/korean_castle_review_lab.gd")
var _previous_profile := ""

func _enter_tree() -> void:
	_previous_profile = Profile.override
	Profile.override = Profile.KOREAN_CASTLE_REVIEW

func _ready() -> void:
	super._ready()
	start_scenario("default")

func _exit_tree() -> void:
	if Profile.override == Profile.KOREAN_CASTLE_REVIEW:
		Profile.override = _previous_profile

func create_lab() -> Node:
	return ReviewLab.new()

func _refresh_camera_center() -> void:
	# Let the player compare the castle and select troops without per-turn camera jumps.
	pass
