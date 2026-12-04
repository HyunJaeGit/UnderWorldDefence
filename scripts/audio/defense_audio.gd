class_name DefenseAudio
extends Node

const SOUND_CUES = {
	&"select": [preload("res://assets/audio/select_001.ogg"), -18.0, 75, 1],
	&"deploy": [preload("res://assets/audio/weapon_equip.wav"), -14.0, 70, 1],
	&"move": [preload("res://assets/audio/weapon_drop.wav"), -17.0, 80, 1],
	&"upgrade": [preload("res://assets/audio/weapon_upgrade.wav"), -14.0, 100, 1],
	&"coin": [preload("res://assets/audio/coin_4.wav"), -16.0, 150, 1],
	&"swipe": [preload("res://assets/audio/swipe.wav"), -23.0, 115, 2],
	&"impact": [preload("res://assets/audio/pop_1.wav"), -23.0, 85, 2],
	&"jab": [preload("res://assets/audio/slap.wav"), -19.0, 75, 2],
	&"cross": [preload("res://assets/audio/punch.wav"), -14.0, 85, 2],
	&"defeat_enemy": [preload("res://assets/audio/retro-game-enemy-death-14.mp3"), -22.0, 220, 1],
	&"bounty_ready": [preload("res://assets/audio/coin_4.wav"), -12.0, 0, 1],
	&"lose": [preload("res://assets/audio/lose.wav"), -13.0, 0, 1],
}

var sound_players: Dictionary = {}
var sound_last_played: Dictionary = {}

func build_sound_players() -> void:
	for cue in SOUND_CUES:
		var settings: Array = SOUND_CUES[cue]
		var player := AudioStreamPlayer.new()
		player.stream = settings[0]
		player.bus = DefenseSettings.EFFECTS_BUS
		player.volume_db = settings[1]
		player.max_polyphony = settings[3]
		add_child(player)
		sound_players[cue] = player


func play_sound(cue: StringName) -> void:
	var now := Time.get_ticks_msec()
	var interval: int = SOUND_CUES[cue][2]
	if now - int(sound_last_played.get(cue, -interval)) < interval:
		return
	sound_last_played[cue] = now
	var player: AudioStreamPlayer = sound_players[cue]
	player.play()
