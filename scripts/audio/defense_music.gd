extends Node

const MUSIC_STREAM = preload("res://assets/audio/저세상 디펜스.mp3")
const SETTINGS_FILE := "user://defense_settings.cfg"
const MUSIC_BUS := &"Music"
const AUDIO_OUTPUT_GAIN := 0.5

var enabled := false
var player: AudioStreamPlayer
var config := ConfigFile.new()

func _ready() -> void:
	config.load(SETTINGS_FILE)
	if AudioServer.get_bus_index(MUSIC_BUS) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, MUSIC_BUS)
	enabled = bool(config.get_value("audio", "music_enabled", false))
	apply_volume()
	if enabled:
		start_music()

func toggle_music() -> void:
	config.load(SETTINGS_FILE)
	enabled = not enabled
	config.set_value("audio", "music_enabled", enabled)
	config.save(SETTINGS_FILE)
	apply_volume()
	if enabled and player == null:
		start_music()
	elif player != null:
		player.stream_paused = not enabled

func apply_volume() -> void:
	config.load(SETTINGS_FILE)
	var index := AudioServer.get_bus_index(MUSIC_BUS)
	var value := clampf(float(config.get_value("audio", "music", 30.0)), 0.0, 100.0)
	AudioServer.set_bus_mute(index, value <= 0.0 or not enabled)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(0.001, value / 100.0) * AUDIO_OUTPUT_GAIN))

func start_music() -> void:
	player = AudioStreamPlayer.new()
	var music := MUSIC_STREAM.duplicate() as AudioStreamMP3
	music.loop = true
	player.stream = music
	player.bus = MUSIC_BUS
	add_child(player)
	player.play()
