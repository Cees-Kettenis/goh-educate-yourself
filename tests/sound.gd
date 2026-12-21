extends SceneTree
## Exercise the audio mixer without sending samples to a speaker.
const Sound = preload("res://game/audio.gd")
var capture = AudioEffectCapture.new()


func _initialize():
	run.call_deferred()


func run():
	var sound = Sound.new()
	sound.enabled = true
	root.add_child(sound)
	AudioServer.add_bus_effect(0, capture)
	for i in Sound.TRACKS.size():
		sound.select(i)
		await sound.fade.finished
		assert(sound.music.playing and sound.music.stream == Sound.TRACKS[i])
		assert(sound.music.stream.loop)
		assert(await audible())
		var time = sound.music.get_playback_position()
		sound.select(i)
		assert(sound.music.get_playback_position() >= time)
	sound.toggle_music()
	await sound.fade.finished
	assert(not sound.music.playing)
	for cue in Sound.EFFECTS:
		sound.play(cue)
		assert(not Sound.EFFECTS[cue].loop)
		assert(await audible())
		for voice in sound.voices:
			voice.stop()
		await create_timer(.12).timeout
	for cue in ["cuckoo", "woodpecker"]:
		sound.call_sound(cue)
		assert(await audible())
		sound.voices.back().stop()
	sound.shower(true)
	assert(sound.rain.playing and await audible())
	sound.toggle_effects()
	assert(not sound.rain.playing)
	await create_timer(.2).timeout
	sound.play("wrong")
	assert(not await audible())
	sound.select()
	sound.toggle_music()
	await sound.fade.finished
	assert(sound.music.stream == Sound.MENU and sound.music.playing)
	sound.shutdown()
	AudioServer.remove_bus_effect(0, 0)
	await create_timer(.24).timeout
	print(
		"Verified all country loops, bird calls, rain, eight effects, music transitions and separate mute switches."
	)
	quit()


func audible():
	capture.clear_buffer()
	await create_timer(0.18).timeout
	for frame in capture.get_buffer(capture.get_frames_available()):
		if frame.length_squared() > 0.000001:
			return true
	return false
