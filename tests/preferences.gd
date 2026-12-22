extends SceneTree


func _initialize():
	run.call_deferred()


func press(parent, caption):
	for b in parent.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and caption in [b.text, b.accessibility_name]:
			b.pressed.emit()
			return
	assert(false, "Missing button " + caption)


func key(code):
	var event = InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event, true)


func run():
	var game = load("res://main.tscn").instantiate()
	game.tour = preload("res://game/tour.gd").new("")
	game.travel.tour = game.tour
	var prefs = game.preferences
	prefs.path = "user://preferences-test-%d.cfg" % OS.get_process_id()
	var net = game.net
	net.persist = false
	root.add_child(game)
	press(game.ui, "Settings")
	press(game.overlay, "Play settings")
	for caption in ["Reduce motion", "Start with full map", "Question timer", "Fast travel", "Quick rival turns"]:
		press(game.overlay, caption)
	var sliders = game.overlay.find_children("*", "HSlider", true, false)
	sliders[0].value = 35
	sliders[1].value = 0
	await create_timer(.3).timeout
	prefs.config.clear()
	prefs.load_settings()
	assert(game.world.reduced_motion)
	assert(prefs.level("Music") == 35 and prefs.level("Effects") == 0)
	assert(AudioServer.is_bus_mute(AudioServer.get_bus_index("Effects")))
	assert(net.relaxed and net.quick_rivals and net.fast_travel)
	DirAccess.remove_absolute(prefs.path)
	press(game.overlay, "Back")
	press(game.overlay, "Back")
	net.travel(game.tour, "NL")
	var layout = net.s.layout_seed
	net.close()
	game.home()
	press(game.ui, "Continue journey")
	assert(net.s.layout_seed == layout and net.s.tour.code == "NL")
	assert(not game.world.following)
	assert(game.world.sea.material_override.get_shader_parameter("reduced_motion"))
	assert(not game.world.scenery.can_process())
	game.world.toggle_view()
	assert(game.world.following and not game.world.camera_move.is_running())
	assert(game.world.camera_center.is_equal_approx(game.world.follow_target()))
	game.world.toggle_view()
	assert(net.movement_speed() > 1.0)
	key(KEY_SPACE)
	assert(net.s.phase == "moving" and game.world.roll_speed == net.movement_speed())
	net.advance = .001
	await process_frame
	await process_frame
	assert(net.s.phase == "question" and net.time_left_ms() > 29000)
	game.game_menu()
	key(KEY_B)
	assert(net.s.phase == "question")
	game.dismiss()
	key(KEY_A + net.s.options.find(net.race.answer))
	assert(net.s.phase == "reveal" and net.s.chosen == net.s.correct)
	key(KEY_SPACE)
	assert(net.s.phase != "reveal")
	net.host(false)
	assert(net.question_ms() == 15000 and net.movement_speed() == 1.0)
	print("Verified saved settings, tour resume, timing, keyboard controls and local defaults.")
	quit()
