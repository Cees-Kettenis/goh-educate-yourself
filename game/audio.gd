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


func set_level(bus, percent):
	var index = AudioServer.get_bus_index(bus)
	AudioServer.set_bus_mute(index, percent == 0)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(percent, 1.) / 100.))


func _ready():
	for bus in ["Music", "Effects"]:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	music.bus = "Music"
	rain.bus = "Effects"
	add_child(music)
	add_child(rain)
	for i in 5:
		var voice = AudioStreamPlayer.new()
		voice.bus = "Effects"
		add_child(voice)
		voices.append(voice)


func select(country := -1):
	if country == -1:
		finish_stretch(false)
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
	shower(shower_active)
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
	rain.stop()
	if fade:
		fade.kill()
	music.stop()
	for voice in voices:
		voice.stop()


# Short original imitations. A text clue remains available with effects muted.
var calls = {}


func call_sound(which):
	if not enabled or not effects_on:
		return
	if not calls.has(which):
		var samples = PackedByteArray()
		var rate = 22050
		samples.resize(rate * 3)
		var knock = which == "woodpecker"
		for i in samples.size() / 2:
			var t = float(i) / rate
			var x = fmod(t, .75)
			var b = fmod(x, .061 if knock else .32)
			var hz = 645. if knock else (650. if x < .32 else 516.)
			var sample = sin(TAU * b * hz) + .26 * sin(TAU * b * hz * 2.)
			if knock:
				sample += .4 * sin(TAU * b * 1761.)
			var envelope = minf(1, b * 190.) * exp(-b * (150. if knock else 8.))
			if x > .54 or (not knock and b > .21):
				envelope = 0.
			samples.encode_s16(i * 2, int(14000 * sample * envelope))
		var stream = AudioStreamWAV.new()
		stream.format = AudioStreamWAV.FORMAT_16_BITS
		stream.mix_rate = rate
		stream.data = samples
		calls[which] = stream
	var voice = voices.back()
	voice.stream = calls[which]
	voice.pitch_scale = 1.
	voice.volume_db = -7.
	voice.play()


var tension: Tween


func finish_stretch(close):
	var tempo = 1.075 if close else 1.
	if tension:
		tension.kill()
	if not is_equal_approx(tempo, music.pitch_scale):
		tension = create_tween()
		tension.tween_property(music, "pitch_scale", tempo, .7)


# Low, filtered noise under the local music during a passing shower.
var rain = AudioStreamPlayer.new()
var shower_active = false


func shower(wet):
	shower_active = wet
	if not enabled:
		return

	if not wet or not effects_on:
		rain.stop()
		return
	if not rain.stream:
		var stream = AudioStreamWAV.new()
		stream.format = AudioStreamWAV.FORMAT_16_BITS
		stream.mix_rate = 22050
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = 44100
		var rng = RandomNumberGenerator.new()
		rng.seed = 3934
		var samples = PackedByteArray()
		samples.resize(stream.loop_end * 2)
		var value = 0.
		for i in stream.loop_end:
			value = lerpf(value, rng.randf_range(-1, 1), .28)
			samples.encode_s16(i * 2, int(value * 20500))
		stream.data = samples
		rain.stream = stream
	rain.volume_db = -29.
	rain.play()
