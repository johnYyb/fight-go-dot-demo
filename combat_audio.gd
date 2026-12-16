extends Node

const MUSIC = preload("res://assets/audio/battle.wav")
const UI = preload("res://assets/audio/ui.wav")
const SWING = preload("res://assets/audio/swing.wav")
const HIT = preload("res://assets/audio/hit.wav")
const HEAVY = preload("res://assets/audio/heavy.wav")
const GUARD = preload("res://assets/audio/guard.wav")
const PARRY = preload("res://assets/audio/parry.wav")
const DODGE = preload("res://assets/audio/dodge.wav")
const SKILL = preload("res://assets/audio/skill.wav")
const ULTIMATE = preload("res://assets/audio/ultimate.wav")
const HURT = preload("res://assets/audio/hurt.wav")
const FALL = preload("res://assets/audio/fall.wav")

var music := AudioStreamPlayer.new()
var voices: Array[AudioStreamPlayer] = []
var cursor := 0
var output_enabled := true

func _ready() -> void:
	# 无窗口且没有音频设备时，不向空混音器排队播放。
	output_enabled = DisplayServer.get_name() != "headless" or AudioServer.get_driver_name() != "Dummy"
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(music)
	for i in 8:
		var voice := AudioStreamPlayer.new()
		voice.volume_db = -8
		add_child(voice)
		voices.append(voice)

func start_music() -> void:
	var track := MUSIC.duplicate() as AudioStreamWAV
	track.loop_mode = AudioStreamWAV.LOOP_FORWARD
	track.loop_end = roundi(track.get_length() * track.mix_rate)
	music.stream = track
	music.volume_db = -15
	if output_enabled:
		music.play()

func play(stream: AudioStream) -> void:
	var voice := voices[cursor]
	cursor = (cursor + 1) % voices.size()
	voice.stream = stream
	if output_enabled:
		voice.play()

func _exit_tree() -> void:
	music.stop()
	for voice in voices:
		voice.stop()
