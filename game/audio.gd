extends Node
## Sound is local. The shared snapshots provide the cues, never playback settings.
const MENU = preload("res://art/lagoon.ogg")
const TRACKS = [
	preload("res://art/audio/malaysia.ogg"),
	preload("res://art/audio/japan.ogg"),
	preload("res://art/audio/australia.ogg"),
	preload("res://art/audio/netherlands.ogg")
]
const EFFECTS = {
	"click": preload("res://art/audio/click.ogg"),
	"roll": preload("res://art/audio/roll.ogg"),
	"hop": preload("res://art/audio/hop.ogg"),
	"flip": preload("res://art/audio/flip.ogg"),
	"right": preload("res://art/audio/right.ogg"),
	"wrong": preload("res://art/audio/wrong.ogg"),
	"tick": preload("res://art/audio/tick.ogg"),
	"win": preload("res://art/audio/win.ogg")
}
var music = AudioStreamPlayer.new()
var voices: Array[AudioStreamPlayer] = []
var music_on = true
var effects_on = true
var track: AudioStream
var fade: Tween
var enabled = DisplayServer.get_name() != "headless"


func _ready():
	add_child(music)
	for i in 5:
		var voice = AudioStreamPlayer.new()
		add_child(voice)
		voices.append(voice)


func select(country := -1):
	var next = (
		MENU
		if country == -1
		else TRACKS[int(preload("res://game/destinations.gd").all[country].theme)]
	)
	if next != track:
		track = next
		update_music()


func update_music():
	if not enabled:
		return
	if fade:
		fade.kill()
	fade = create_tween()
	if music.playing:
		fade.tween_property(music, "volume_db", -55.0, 0.24)
		fade.tween_callback(music.stop)
	if music_on:
		fade.tween_callback(
			func():
				music.stream = track
				music.volume_db = -55.0
				music.play()
		)
		(
			fade
			. tween_property(music, "volume_db", -13.0 if track == MENU else -16.0, 0.52)
			. set_trans(Tween.TRANS_SINE)
			. set_ease(Tween.EASE_OUT)
		)


func toggle_music():
	music_on = not music_on
	update_music()


func toggle_effects():
	effects_on = not effects_on
	if effects_on:
		play("click")
	else:
		for voice in voices:
			voice.stop()


func play(cue: String, db := -10.0, pitch := 1.0):
	if not enabled or not effects_on:
		return
	for voice in voices:
		if not voice.playing:
			voice.stream = EFFECTS[cue]
			voice.pitch_scale = pitch
			voice.volume_db = db
			voice.play()
			return


func landed(index: int, direction: int):
	play("hop", -16.0, pow(2.0, direction * index / 15.0))


func shutdown():
	enabled = false
	if fade:
		fade.kill()
	music.stop()
	for voice in voices:
		voice.stop()
