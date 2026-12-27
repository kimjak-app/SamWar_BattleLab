extends Node

# Presentation only: never use the gameplay random generator.
# Every event has its own takes: [sound, volume in dB]. The volumes put all of them on one loudness scale (measured on the
# loudest 0.12 s), so a new take only needs its own number. These sounds are layered from CC0 field recordings and may
# be public (assets/audio/sfx/README.md).
const STREAMS := {
	"archer_volley": [["res://assets/audio/sfx/archer_volley_1.wav", -1.3], ["res://assets/audio/sfx/archer_volley_2.wav", -2.0], ["res://assets/audio/sfx/archer_volley_3.wav", -2.6], ["res://assets/audio/sfx/arrow.wav", -2.4]],
	"arrow_hit": [["res://assets/audio/sfx/arrow_hit_1.wav", -3.1], ["res://assets/audio/sfx/arrow_hit_2.wav", -2.9], ["res://assets/audio/sfx/arrow_hit_3.wav", -4.1]],
	"bullet_hit": [["res://assets/audio/sfx/bullet_hit_1.wav", -2.3], ["res://assets/audio/sfx/bullet_hit_2.wav", -0.6], ["res://assets/audio/sfx/bullet_hit_3.wav", -3.0]],
	"burn": [["res://assets/audio/sfx/burn_1.wav", -5.2], ["res://assets/audio/sfx/burn_2.wav", -4.0]],
	"cavalry_attack": [["res://assets/audio/sfx/cavalry_attack_1.wav", -1.3], ["res://assets/audio/sfx/cavalry_attack_2.wav", 1.9], ["res://assets/audio/sfx/cavalry_attack_3.wav", 0.5]],
	"cavalry_move": [["res://assets/audio/sfx/cavalry_move_1.wav", -3.4], ["res://assets/audio/sfx/cavalry_move_2.wav", -4.7], ["res://assets/audio/sfx/cavalry_move_3.wav", -3.2]],
	"city_select": [["res://assets/audio/sfx/city_select.wav", -13.0]],
	"confusion": [["res://assets/audio/sfx/confusion_1.wav", 1.3]],
	"cutin_in": [["res://assets/audio/sfx/cutin_in.wav", -1.0]],
	"cutin_out": [["res://assets/audio/sfx/cutin_out.wav", 0.0]],
	"defeat": [["res://assets/audio/sfx/defeat.wav", -4.3]],
	"diplomacy": [["res://assets/audio/sfx/diplomacy.wav", -6.5]],
	"failure": [["res://assets/audio/sfx/failure.wav", -6.9]],
	"guard": [["res://assets/audio/sfx/guard.wav", -6.8]],
	"gunner_volley": [["res://assets/audio/sfx/gunner_volley_1.wav", 0.0], ["res://assets/audio/sfx/gunner_volley_2.wav", 2.5], ["res://assets/audio/sfx/gunner_volley_3.wav", 2.0], ["res://assets/audio/sfx/gunshot.wav", -1.1]],
	"infantry_attack": [["res://assets/audio/sfx/infantry_attack_1.wav", -4.4], ["res://assets/audio/sfx/infantry_attack_2.wav", -0.5], ["res://assets/audio/sfx/infantry_attack_3.wav", -1.6], ["res://assets/audio/sfx/sword.wav", 1.0]],
	"infantry_move": [["res://assets/audio/sfx/infantry_move_1.wav", -2.7], ["res://assets/audio/sfx/infantry_move_2.wav", -2.2], ["res://assets/audio/sfx/infantry_move_3.wav", -0.6], ["res://assets/audio/sfx/march.wav", -6.3]],
	"melee_hit": [["res://assets/audio/sfx/melee_hit_1.wav", -1.5], ["res://assets/audio/sfx/melee_hit_2.wav", -1.7], ["res://assets/audio/sfx/melee_hit_3.wav", -2.1], ["res://assets/audio/sfx/impact.wav", -4.9]],
	"reinforcement": [["res://assets/audio/sfx/reinforcement.wav", -3.7]],
	"research": [["res://assets/audio/sfx/research.wav", -5.9]],
	"round_start": [["res://assets/audio/sfx/round_start.wav", -3.0]],
	"scroll": [["res://assets/audio/sfx/scroll.wav", -8.3]],
	"shake": [["res://assets/audio/sfx/shake_1.wav", 0.1]],
	"shield_block": [["res://assets/audio/sfx/shield_block_1.wav", 0.0], ["res://assets/audio/sfx/shield_block_2.wav", -1.8], ["res://assets/audio/sfx/shield_block_3.wav", -0.7]],
	"skill": [["res://assets/audio/sfx/skill.wav", -3.7]],
	"skill_strike": [["res://assets/audio/sfx/skill_strike_1.wav", -2.0], ["res://assets/audio/sfx/skill_strike_2.wav", -1.1], ["res://assets/audio/sfx/skill_strike_3.wav", -1.6]],   # the blow of a unique skill in the 3D battle: low and heavy, no ringing metal
	"spy": [["res://assets/audio/sfx/spy.wav", -5.6]],
	"success": [["res://assets/audio/sfx/success.wav", -11.1]],
	"trade": [["res://assets/audio/sfx/trade.wav", -8.8]],
	"turn_end": [["res://assets/audio/sfx/turn_end.wav", -6.3]],
	"ui_click": [["res://assets/audio/sfx/ui_click.wav", -15.6]],
	"unit_rout": [["res://assets/audio/sfx/unit_rout_1.wav", -0.5], ["res://assets/audio/sfx/unit_rout_2.wav", 0.5], ["res://assets/audio/sfx/unit_rout_3.wav", -0.2]],
	"victory": [["res://assets/audio/sfx/victory.wav", -5.0]],
}

# An event without a public take of its own uses the nearest one.
const SAME_AS := {
	"open_diplomacy": "diplomacy", "open_spy": "spy", "open_trade": "trade", "open_domestic": "scroll", "open_personnel": "scroll",
	"command_confirm": "city_select", "battle_order": "city_select", "nation_tech": "research", "city_tech": "research",
}

# The chosen ElevenLabs / Suno sounds are not public, so they are not in the repository. A folder `sound_pack` next to
# project.godot (or next to the game) holds them with pack.json: {"events": {event: [{"file": ..., "db": ...}]}}.
# An event in the pack replaces the one above; without the folder everything above is used.
const PACK_DIRS := ["res://sound_pack", "exe://sound_pack"]

# Fighting sounds of the 2D battle engine. A 3D battle shows the same action later, so it plays its own and these rest.
const ENGINE_ACTIONS := ["infantry_attack", "cavalry_attack", "archer_volley", "gunner_volley", "melee_hit", "shield_block", "infantry_move", "cavalry_move", "skill"]
const OFTEN := ["infantry_attack", "cavalry_attack", "archer_volley", "gunner_volley", "melee_hit", "arrow_hit", "bullet_hit", "shield_block", "infantry_move", "cavalry_move"]
const ONCE := ["skill", "skill_strike", "round_start", "reinforcement", "battle_shout", "unit_rout"]   # two screens may announce the same one
const PACK_ONLY := ["battle_shout"]   # quiet without the private folder
const MUSIC := ["victory", "defeat"]   # a result tune: one at a time, faded out when the battle closes

const SFX_BUS := "SamWarSFX"
const VIDEO_BUS := "SamWarVideo"
const MAX_VOICES := 12
const SETTINGS_PATH := "user://samwar_audio.cfg"
var _voices: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer = null
var _music_fade: Tween = null
var _pack: Dictionary = {}
var _own: Dictionary = {}   # STREAMS with the sounds loaded
var _last_take: Dictionary = {}
var _stage: Node = null   # the 3D battle that is on, if any
var _quiet := false
var _down := 0   # the button that went down last
signal played(event_id: String)
var _last_played: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _volume := 0.65
var _enabled := true
var _duplicate_limit_enabled := true
var _video_enabled := false
var _video_volume := 0.65

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_ensure_bus(SFX_BUS)
	_ensure_bus(VIDEO_BUS)
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index(SFX_BUS), limiter)
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) == OK:
		_volume = clampf(float(config.get_value("sfx", "volume", 0.65)), 0.0, 1.0)
		_enabled = bool(config.get_value("sfx", "enabled", true))
		_duplicate_limit_enabled = bool(config.get_value("sfx", "duplicate_limit", true))
		_video_enabled = bool(config.get_value("video", "enabled", false))
		_video_volume = clampf(float(config.get_value("video", "volume", 0.65)), 0.0, 1.0)
	_apply_settings()
	for index in range(MAX_VOICES):
		var voice := AudioStreamPlayer.new()
		voice.name = "SFXVoice%d" % index
		voice.bus = SFX_BUS
		add_child(voice)
		_voices.append(voice)
	_music = AudioStreamPlayer.new()
	_music.name = "ResultMusic"
	_music.bus = SFX_BUS
	add_child(_music)
	for event_id in STREAMS:   # loaded here, not preloaded: a fresh copy of the project has not imported them yet
		_own[event_id] = STREAMS[event_id].filter(func(take): return ResourceLoader.exists(take[0])).map(func(take): return [load(take[0]), take[1]])
	_load_pack()
	get_tree().node_added.connect(_on_node_added)
	_scan(get_tree().root)

func _ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) >= 0:
		return
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.bus_count - 1, bus_name)

func _scan(node: Node) -> void:
	_on_node_added(node)
	for child in node.get_children():
		_scan(child)

func _on_node_added(node: Node) -> void:
	if node is VideoStreamPlayer:
		# All video players share the system-menu volume and mute state.
		node.bus = VIDEO_BUS
		node.volume_db = 0.0
	elif node is BaseButton:
		var callback := Callable(self, "_on_button_pressed").bind(node)
		if not node.pressed.is_connected(callback):
			node.pressed.connect(callback)
			node.button_down.connect(func() -> void: _down = node.get_instance_id())

func _load_pack() -> void:
	_pack.clear()
	for place in PACK_DIRS:
		var folder: String = place
		if folder.begins_with("exe://"):
			if OS.has_feature("editor"): continue
			folder = OS.get_executable_path().get_base_dir().path_join(folder.trim_prefix("exe://"))
		else:
			folder = ProjectSettings.globalize_path(folder)
		read_pack(folder)
		if not _pack.is_empty():
			return

## Reads one sound_pack folder; a missing or broken file leaves that event to the public sound.
func read_pack(folder: String) -> int:
	_pack.clear()
	var path := folder.path_join("pack.json")
	if not FileAccess.file_exists(path):
		return 0
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or not (data as Dictionary).get("events") is Dictionary:
		push_warning("sound_pack: pack.json is not readable")
		return 0
	for event_id in data.events:
		var takes: Array = []
		for item in data.events[event_id]:
			var file := folder.path_join(str(item.get("file", "")).get_file())
			var stream: AudioStream = AudioStreamWAV.load_from_file(file) if FileAccess.file_exists(file) else null
			if stream == null:
				push_warning("sound_pack: %s is missing" % file.get_file())
				continue
			takes.append([stream, float(item.get("db", 0.0))])
		if not takes.is_empty():
			_pack[str(event_id)] = takes
	return _pack.size()

func has_event(event_id: String) -> bool:
	return not _takes(event_id).is_empty()

func _takes(event_id: String) -> Array:
	if _pack.has(event_id):
		return _pack[event_id]
	return _own.get(event_id, _own.get(SAME_AS.get(event_id, ""), []))

## A button plays the common click, unless it is silent (meta sfx_silent) or has its own sound (meta sfx_id: an event, or
## a Callable that is asked after the press; "" = the common click). Never two sounds for one press.
func _on_button_pressed(button: BaseButton) -> void:
	if not is_instance_valid(button) or bool(button.get_meta("sfx_silent", false)):
		return
	var own: Variant = button.get_meta("sfx_id", "")
	if own is Callable:
		own = own.call() if own.is_valid() else ""
	if not str(own).is_empty():
		play_sfx(str(own))
	elif _down == button.get_instance_id() or (not button.disabled and button.is_visible_in_tree()):
		play_sfx("ui_click")   # also when the press closed the window the button is in
	_down = 0

## Something done as part of a press that has its own sound (a window that picks a city by itself) stays quiet.
func quietly(action: Callable) -> void:
	_quiet = true
	action.call()
	_quiet = false

func play_sfx(event_id: String, from_stage := false) -> void:
	if _quiet or not _enabled or _volume <= 0.0:
		return
	if not from_stage and event_id in ENGINE_ACTIONS and is_instance_valid(_stage):
		return
	var takes := _takes(event_id)
	if takes.is_empty():
		return
	var now := Time.get_ticks_msec()
	var interval := 160 if event_id in OFTEN else (900 if event_id in ONCE else 70)
	if _duplicate_limit_enabled and now - int(_last_played.get(event_id, -10000)) < interval:
		return
	var chosen: AudioStreamPlayer = null
	if event_id in MUSIC:
		chosen = _music
		if _music_fade != null:
			_music_fade.kill()
			_music_fade = null
	else:
		for voice in _voices:
			if not voice.playing:
				chosen = voice
				break
		if chosen == null and event_id not in OFTEN:   # all are busy: the oldest of the many fighting sounds makes room
			for voice in _voices:
				if str(voice.get_meta("event", "")) in OFTEN and (chosen == null or voice.get_playback_position() > chosen.get_playback_position()):
					chosen = voice
	if chosen == null:
		return
	_last_played[event_id] = now
	var take := 0
	if takes.size() > 1:   # never the same take twice in a row
		take = _rng.randi_range(0, takes.size() - 2)
		if take >= int(_last_take.get(event_id, takes.size())):
			take += 1
	_last_take[event_id] = take
	chosen.stream = takes[take][0]
	chosen.volume_db = takes[take][1]
	chosen.pitch_scale = _rng.randf_range(0.96, 1.04) if event_id in OFTEN or event_id == "ui_click" else 1.0
	chosen.set_meta("event", event_id)
	chosen.play()
	played.emit(event_id)

## A 3D battle plays the fighting sounds itself while it is on.
func enter_battle_stage(stage: Node) -> void:
	_stage = stage

func leave_battle_stage(stage: Node) -> void:
	if _stage == stage:
		_stage = null

## The result tune goes out with the battle, not in the middle of a note.
func fade_result_music(seconds := 1.2) -> void:
	if _music == null or not _music.playing or _music_fade != null:
		return
	_music_fade = create_tween()
	_music_fade.tween_property(_music, "volume_db", -60.0, seconds)
	_music_fade.tween_callback(func() -> void:
		_music.stop()
		_music.stream = null
		_music_fade = null)

func set_sfx_volume(value: float) -> void:
	_volume = clampf(value, 0.0, 1.0)
	_apply_settings()
	_save_settings()

func set_sfx_enabled(value: bool) -> void:
	_enabled = value
	_apply_settings()
	_save_settings()

func _apply_settings() -> void:
	var video_index := AudioServer.get_bus_index(VIDEO_BUS)
	AudioServer.set_bus_volume_db(video_index, linear_to_db(maxf(_video_volume, 0.0001)))
	AudioServer.set_bus_mute(video_index, not _video_enabled or _video_volume <= 0.0)
	var index := AudioServer.get_bus_index(SFX_BUS)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(_volume, 0.0001)))
	AudioServer.set_bus_mute(index, not _enabled or _volume <= 0.0)
	if not _enabled or _volume <= 0.0:
		for voice in _voices:
			voice.stop()
		if _music != null:
			_music.stop()

func _save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("sfx", "volume", _volume)
	config.set_value("sfx", "enabled", _enabled)
	config.set_value("sfx", "duplicate_limit", _duplicate_limit_enabled)
	config.set_value("video", "enabled", _video_enabled)
	config.set_value("video", "volume", _video_volume)
	config.save(SETTINGS_PATH)

func is_sfx_enabled() -> bool:
	return _enabled

func get_sfx_volume() -> float:
	return _volume

func set_duplicate_limit_enabled(value: bool) -> void:
	_duplicate_limit_enabled = value
	_last_played.clear()
	_save_settings()

func is_duplicate_limit_enabled() -> bool:
	return _duplicate_limit_enabled

func set_video_enabled(value: bool) -> void:
	_video_enabled = value
	_apply_settings()
	_save_settings()

func is_video_enabled() -> bool:
	return _video_enabled

func set_video_volume(value: float) -> void:
	_video_volume = clampf(value, 0.0, 1.0)
	_apply_settings()
	_save_settings()

func get_video_volume() -> float:
	return _video_volume
