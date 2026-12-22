extends RefCounted
## Machine preferences are shared across save slots and stay out of network snapshots.
var path = "user://preferences.cfg"
var g
var config = ConfigFile.new()


func _init(game):
	g = game


func load_settings():
	config.load(path)
	for bus in ["Music", "Effects"]:
		g.audio.set_level(bus, level(bus))
	apply_motion()
	g.world.start_full_map = enabled("start_full_map")
	g.net.relaxed = enabled("relaxed")
	g.net.fast_travel = enabled("fast_travel")
	g.net.quick_rivals = enabled("quick_rivals")
	if enabled("fullscreen"):
		set_fullscreen(true)


func apply_motion():
	var reduced = enabled("reduced_motion")
	g.world.reduced_motion = reduced
	g.world.sea.material_override.set_shader_parameter("reduced_motion", reduced)
	if is_instance_valid(g.world.plane):
		g.world.plane.visible = not reduced
	if g.world.title and is_instance_valid(g.world.map_root):
		g.world.map_root.process_mode = Node.PROCESS_MODE_DISABLED if reduced else Node.PROCESS_MODE_INHERIT
	for pet in g.world.pawns:
		pet.set_process(not reduced)
	if g.screen == "tour":
		g.travel.globe.reduced_motion = reduced
		if reduced:
			g.travel.globe.stop_travel()


func level(bus):
	var value = config.get_value("audio", bus, 100)
	return clampi(value, 0, 100) if value is int else 100


func enabled(key):
	return config.get_value("options", key, false) == true


func set_fullscreen(on):
	if DisplayServer.get_name() != "headless":
		g.get_window().mode = Window.MODE_FULLSCREEN if on else Window.MODE_WINDOWED


func save():
	if config.save(path) != OK:
		push_warning("Could not save game preferences.")


func open():
	var p = g.dialog(690, 752, g.navigation)
	g.txt(p, "Play settings", 36, 25, 425, 50, 36, g.INK, 0)
	g.btn(p, "Back", 516, 25, 140, 50, g.navigation, g.SKY, 22)
	volume(p, "Music", 99)
	volume(p, "Effects", 157)
	option(p, "Fullscreen", "fullscreen", 222)
	option(p, "Start with full map", "start_full_map", 287)
	option(p, "Globe patterns", "patterns", 352)
	option(p, "Reduce motion", "reduced_motion", 410)
	g.txt(p, "World Tour", 36, 464, 610, 42, 26, g.BLUE, 0)
	option(p, "Question timer", "relaxed", 509, ["15 seconds", "30 seconds"])
	option(p, "Fast travel", "fast_travel", 566)
	option(p, "Quick rival turns", "quick_rivals", 623)
	g.txt(p, "Space to roll or continue   •   A, B, C, D to answer", 20, 681, 650, 44, 21, g.BLUE)


func volume(p, bus, y):
	g.txt(p, bus, 36, y, 185, 46, 24, g.INK, 0)
	var slider = HSlider.new()
	p.add_child(slider)
	slider.accessibility_name = bus + " volume"
	slider.position = Vector2(228, y)
	slider.size = Vector2(324, 46)
	for part in ["slider", "grabber_area", "grabber_area_highlight"]:
		var track = g.style(g.SKY if part == "slider" else g.BLUE, 5)
		track.content_margin_top = 5
		track.content_margin_bottom = 5
		slider.add_theme_stylebox_override(part, track)
	slider.value = level(bus)
	var label = g.txt(p, "%d%%" % slider.value, 558, y, 98, 46, 22, g.BLUE, 2)
	var delayed_save = Timer.new()
	slider.add_child(delayed_save)
	delayed_save.one_shot = true
	delayed_save.timeout.connect(save)
	slider.tree_exiting.connect(
		func():
			if not delayed_save.is_stopped():
				save()
	)
	slider.value_changed.connect(
		func(value):
			label.text = "%d%%" % value
			g.audio.set_level(bus, value)
			config.set_value("audio", bus, int(value))
			delayed_save.start(.2)
	)
	slider.drag_ended.connect(
		func(changed):
			if changed and bus == "Effects":
				g.audio.play("click")
	)


func option(p, title, key, y, labels = ["Off", "On"]):
	g.txt(p, title, 36, y, 350, 50, 24, g.INK, 0)
	var button = g.btn(p, labels[int(enabled(key))], 439, y, 215, 50, toggle.bind(key), g.SKY, 22)
	button.accessibility_name = title
	button.pressed.connect(func(): button.text = labels[int(enabled(key))])


func toggle(key):
	var on = not enabled(key)
	config.set_value("options", key, on)
	if key == "fullscreen":
		set_fullscreen(on)
	elif key == "reduced_motion":
		apply_motion()
	elif key == "patterns":
		if g.screen == "tour":
			g.travel.update_patterns()
	elif key == "start_full_map":
		g.world.start_full_map = on
	else:
		g.net.set(key, on)
	save()
