extends Node
const Race = preload("res://game/race.gd")
const Pet = preload("res://game/pet.gd")
const Clothes = preload("res://game/clothes.gd")
const FONT = preload("res://art/Fredoka.ttf")
const PETS = preload("res://art/portraits.png")
const INK = Color("123651")
const BLUE = Color("125272")
const PAPER = Color("fff9e9")
const GOLD = Color("ffcb3d")
const MINT = Color("a4f1ce")
const SKY = Color("d9f3f4")
const ROSE = Color("ffafa8")
var trips = preload("res://game/side_trips.gd").new(self)
var saves = preload("res://game/saves.gd").new()
var tour = saves.read(saves.active)
var wardrobe = preload("res://game/wardrobe.gd").new(self)
var travel = preload("res://game/tour_ui.gd").new(self, tour)
var world = preload("res://game/world.gd").new()
var net = preload("res://game/session.gd").new()
var audio = preload("res://game/audio.gd").new()
var preferences = preload("res://game/preferences.gd").new(self)
var layer = CanvasLayer.new()
var ui: Control
var overlay: Control
var dialog_back: Callable
var menu_clock: Label
var in_game_menu := false
var pointer := Vector2(-1, -1)
var space_tip: Control
var hovered_space := -1
var hover_time := 0.0
var room_list: Control
var screen := ""
var last_tick := 0
var s = {}
var last_phase = ""
var turn_heading: Label
var active = false
var missed = []
var passport = ConfigFile.new()
var stamps = []
var destination = -1
var passport_path: String
var countdown: Label
var time_bar: Panel


func _notification(what):
	if what == NOTIFICATION_WM_MOUSE_EXIT:
		pointer = Vector2(-1, -1)
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		shutdown()


func shutdown():
	net.close()
	if audio.enabled:
		audio.shutdown()
		# Let the mixer release the looping stream before the scene is torn down.
		var until = Time.get_ticks_msec() + 160
		while Time.get_ticks_msec() < until:
			await get_tree().process_frame
	get_tree().quit()


func _ready():
	get_tree().auto_accept_quit = false
	add_child(world)
	net.name = "Session"
	load_traveller()
	add_child(net)
	add_child(layer)
	add_child(audio)
	preferences.load_settings()
	world.step_landed.connect(audio.landed)
	world.shower.connect(audio.shower)
	world.entering_country.connect(welcome)
	net.changed.connect(refresh)
	net.rooms_changed.connect(render_rooms)
	net.left.connect(home)
	home()
	if audio.enabled and not world.reduced_motion and not preferences.enabled("arrived"):
		preload("res://game/arrival.gd").intro(self)


func wipe(where):
	screen = where
	hovered_space = -1
	space_tip = null
	countdown = null
	time_bar = null
	if ui:
		ui.queue_free()
		ui.visible = false
	ui = Control.new()
	layer.add_child(ui)
	ui.size = Vector2(1440, 810)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if screen == "match" and is_instance_valid(overlay):
		# LAN updates can rebuild the board while a local dialog is open.
		ui.hide()
		if net.paused_at >= 0:
			ui.process_mode = Node.PROCESS_MODE_DISABLED


func style(color, radius = 22, depth = 0, border = 0, edge = INK):
	var st = StyleBoxFlat.new()
	st.bg_color = color
	st.set_corner_radius_all(radius)
	st.border_color = edge
	st.set_border_width_all(border)
	st.shadow_color = Color("10365855")
	st.shadow_offset = Vector2(0, depth)
	st.shadow_size = depth
	st.content_margin_left = 3
	st.content_margin_right = 3
	st.content_margin_top = 0
	st.content_margin_bottom = 0
	return st


func frame(parent, c, x, y, w, h, r = 26, depth = 0):
	var node = Panel.new()
	parent.add_child(node)
	node.position = Vector2(x, y)
	node.size = Vector2(w, h)
	node.add_theme_stylebox_override("panel", style(c, r, depth))
	return node


func txt(parent, message, x, y, w, h, px, ink = INK, align = 1, wrap = false):
	var l = Label.new()
	parent.add_child(l)
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", ink)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.position = Vector2(x, y)
	l.size = Vector2(w, h)
	l.text = str(message)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func btn(parent, word, x, y, w, h, fn, color = PAPER, px = 26, ink = INK):
	var b = Button.new()
	parent.add_child(b)
	b.text = word
	b.position = Vector2(x, y)
	b.size = Vector2(w, h)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", FONT)
	b.add_theme_font_size_override("font_size", px)
	for key in [
		"font_color",
		"font_pressed_color",
		"font_hover_color",
		"font_focus_color",
		"font_hover_pressed_color"
	]:
		b.add_theme_color_override(key, ink)
	b.add_theme_color_override("font_disabled_color", Color("517081"))
	var radius = mini(24, h / 2)
	b.add_theme_stylebox_override("normal", style(color, radius, 4))
	b.add_theme_stylebox_override(
		"hover", style(color.lightened(.12), radius, 5, 3, Color("ffffff"))
	)
	b.add_theme_stylebox_override("pressed", style(color.darkened(.1), radius, 1))
	b.add_theme_stylebox_override("disabled", style(Color("d6e2e3"), radius))
	b.add_theme_stylebox_override("focus", style(Color.TRANSPARENT, radius, 0, 2, Color("37b5dc")))
	if word != "" and not word.begins_with("Effects "):
		b.pressed.connect(audio.play.bind("click", -19.0))
	b.pressed.connect(fn)
	return b


func player_portrait(parent, person, x, y, d):
	var look = person.get("look", Clothes.EMPTY)
	var gear = person.get("gear", 0)
	var cap = person.get("cap", false)
	if not gear and look == Clothes.EMPTY:
		portrait(parent, person.avatar, x, y, d)
		return
	var view = world.portrait_view(256, cap)
	parent.add_child(view)
	world.portrait_model(view, person.avatar, gear, look, cap)
	portrait_image(parent, view.get_texture(), x, y, d)


func portrait(parent, index, x, y, d):
	var tile = AtlasTexture.new()
	tile.atlas = PETS
	tile.region = Rect2(index * 320, 0, 320, 320)
	portrait_image(parent, tile, x, y, d)


func portrait_image(parent, texture, x, y, d):
	var pic = TextureRect.new()
	pic.texture = texture
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.size = Vector2.ONE * d
	pic.position = Vector2(x, y)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(pic)


func controls():
	sound_buttons(ui, 1042, 24, 135)
	btn(ui, "?", 1330, 24, 49, 48, help, INK, 28, PAPER)


func sound_buttons(parent, x, y, width):
	var fx = btn(
		parent,
		"Effects on" if audio.effects_on else "Effects off",
		x,
		y,
		width,
		48,
		audio.toggle_effects,
		INK,
		21,
		PAPER
	)
	fx.pressed.connect(func(): fx.text = "Effects on" if audio.effects_on else "Effects off")
	var tune = btn(
		parent,
		"Music on" if audio.music_on else "Music off",
		x + width + 12,
		y,
		width,
		48,
		audio.toggle_music,
		INK,
		21,
		PAPER
	)
	tune.pressed.connect(func(): tune.text = "Music on" if audio.music_on else "Music off")


func logo(word, y, px, color):
	for d in [10, 0]:
		var label = txt(ui, word, 24, y + d, 469, px + 18, px, BLUE if d else color)
		label.pivot_offset = label.size * 0.5
		label.rotation_degrees = -5
		label.add_theme_color_override("font_outline_color", INK)
		label.add_theme_constant_override("outline_size", 22 if d else 18)


func load_traveller():
	net.save_dir = saves.directory(saves.active)
	net.traveller(tour.profile)
	passport_path = net.save_dir.path_join("passport.cfg")
	passport = ConfigFile.new()
	passport.load(passport_path)
	stamps.clear()
	destination = -1
	missed.clear()
	s = {}


func save_picker(enter_tour = false):
	var back = dismiss if enter_tour else navigation
	var p = dialog(784, 568, back)
	txt(p, "Choose a save", 36, 14, 510, 67, 39, INK, 0)
	btn(p, "Back", 622, 24, 124, 50, back, INK, 21, PAPER)
	txt(
		p, "Each save has its own traveller, collection and progress.", 38, 80, 710, 38, 22, BLUE, 0
	)
	for slot in range(1, saves.COUNT + 1):
		var active_slot = slot == saves.active
		var saved = tour if active_slot else saves.read(slot)
		var profile = saved.profile
		var exists = saves.has_data(slot)
		var y = 134 + (slot - 1) * 139
		var row = btn(
			p, "", 35, y, 714, 121, switch_save.bind(slot, enter_tour), MINT if active_slot else SKY
		)
		var title = "Save %d" % slot
		row.accessibility_name = title
		var detail = "Start anywhere"
		if exists:
			player_portrait(row, profile, 12, 10, 100)
			title += "    •    " + Race.display(profile)
			detail = (
				"%d countries    •    %d stars    •    Level %d"
				% [profile.records.size(), saved.star_count(), saved.level()]
			)
			if profile.checkpoint:
				var run = profile.checkpoint
				detail = (
					"%s    •    Turn %d    •    %d stars"
					% [Destinations.names[run.country], run.round, saved.star_count()]
				)
		else:
			txt(row, "+", 17, 6, 89, 102, 54, BLUE)
			title += "    •    New journey"
		txt(row, title, 123, 12, 447, 49, 27, INK, 0)
		txt(row, detail, 123, 61, 456, 46, 18 if detail.length() > 40 else 20, BLUE, 0, true)
		var action = "Active" if active_slot else "Select  >"
		if enter_tour:
			action = "Continue" if exists else "Start"
		txt(row, action, 577, 5 if exists else 32, 116, 56, 21, BLUE)
		if exists:
			var remove = btn(
				p,
				"Delete",
				615,
				y + 61,
				110,
				44,
				confirm_delete.bind(slot, saved, enter_tour),
				ROSE,
				19
			)
			remove.accessibility_name = "Delete Save %d" % slot


func confirm_delete(slot, saved, enter_tour):
	var cancel = save_picker.bind(enter_tour)
	var p = dialog(634, 350, cancel)
	txt(p, "Delete Save %d?" % slot, 25, 20, 584, 60, 38)
	var summary = (
		"%s    •    %d stars    •    Level %d"
		% [Race.display(saved.profile), saved.star_count(), saved.level()]
	)
	txt(p, summary, 25, 83, 584, 42, 23, BLUE)
	txt(
		p,
		"You'll lose this traveller, their unlocks, race progress and question history. This can't be undone.",
		45,
		132,
		544,
		104,
		22,
		INK,
		1,
		true
	)
	# Keep confirmation away from the row's Delete button in case of a double click.
	btn(p, "Delete Save %d" % slot, 38, 254, 262, 60, delete_save.bind(slot, enter_tour), ROSE, 24)
	btn(p, "Cancel", 334, 254, 262, 60, cancel, SKY, 24).grab_focus()


func delete_save(slot, enter_tour):
	var deleted = saves.delete_slot(slot)
	if slot == saves.active:
		reload_save()
	if deleted:
		save_picker(enter_tour)
		return
	var back = save_picker.bind(enter_tour)
	var p = dialog(600, 226, back)
	txt(
		p,
		"Could not clear all files for Save %d. Check folder permissions and try again." % slot,
		36,
		24,
		528,
		100,
		25,
		INK,
		1,
		true
	)
	btn(p, "Back", 202, 143, 196, 55, back, GOLD, 24)


func switch_save(slot, enter_tour = false):
	if slot == saves.active:
		if enter_tour:
			travel.open()
		else:
			dismiss()
		return
	if not saves.select(slot):
		var retry = save_picker.bind(enter_tour)
		var p = dialog(600, 226, retry)
		txt(
			p,
			"Could not open this save. Check disk space and permissions.",
			36,
			24,
			528,
			100,
			25,
			INK,
			1,
			true
		)
		btn(p, "Back", 202, 143, 196, 55, retry, GOLD, 24)
		return
	reload_save(enter_tour)


func reload_save(enter_tour = false):
	net.close()
	tour = saves.read(saves.active)
	travel.tour = tour
	travel.collection_page = 0
	load_traveller()
	if enter_tour or screen == "tour":
		travel.open()
	else:
		home()


func home(reason = ""):
	dismiss()
	wipe("home")
	world.show()
	audio.select()
	last_phase = ""
	world.menu(0, [tour.profile.avatar], [tour.profile])
	logo("GOH", 68, 172, GOLD)
	logo("Educate", 228, 99, PAPER)
	logo("Yourself", 319, 103, PAPER)
	if tour.profile.checkpoint:
		btn(ui, "Continue journey", 68, 454, 385, 61, travel.launch.bind(-1, true), GOLD, 30)
		btn(ui, "World Tour", 68, 525, 385, 52, save_picker.bind(true), PAPER, 25)
		btn(ui, "Multiplayer", 68, 588, 385, 52, multiplayer_menu, PAPER, 25)
		btn(ui, "Wardrobe", 68, 651, 385, 52, wardrobe.open, PAPER, 25)
	else:
		btn(ui, "World Tour", 68, 465, 385, 77, save_picker.bind(true), GOLD, 35)
		btn(ui, "Multiplayer", 68, 559, 385, 62, multiplayer_menu, PAPER, 27)
		btn(ui, "Wardrobe", 68, 638, 385, 62, wardrobe.open, PAPER, 27)
	btn(ui, "Settings", 68, 718, 216, 47, navigation, INK, 22, PAPER)
	btn(ui, "Quit", 299, 718, 154, 47, shutdown, INK, 22, PAPER)
	txt(ui, "v" + ProjectSettings.get_setting("application/config/version", "1.0"), 1280, 752, 130, 38, 19, PAPER, 2)
	if reason:
		var note = dialog(620, 263)
		txt(note, reason, 33, 29, 554, 122, 28, INK, 1, true)
		btn(note, "OK", 201, 173, 218, 56, dismiss, GOLD)


func multiplayer_menu():
	var p = dialog(538, 406)
	txt(p, "Multiplayer", 36, 24, 346, 58, 40, INK, 0)
	btn(p, "Back", 387, 27, 116, 49, dismiss, SKY, 22)
	btn(p, "Play on one PC", 36, 114, 466, 72, net.host.bind(false), SKY, 28)
	btn(p, "Host LAN", 36, 206, 466, 72, net.host.bind(true), SKY, 28)
	btn(p, "Join LAN", 36, 298, 466, 72, browse, SKY, 28)


func navigation():
	var on_tour = screen == "tour"
	var p = dialog(734, 597 if on_tour else 461)
	txt(p, "Tour menu" if on_tour else "Settings", 36, 22, 418, 60, 39, INK, 0)
	btn(p, "Back", 562, 26, 136, 51, dismiss, SKY, 23)
	var totals = (
		"%d countries visited    •    %d stars" % [tour.profile.records.size(), tour.star_count()]
	)
	txt(p, totals, 38, 82, 656, 40, 22, BLUE, 0)
	btn(p, "Save %d   •   Switch" % saves.active, 36, 141, 321, 60, save_picker, SKY, 23)
	btn(p, "My collection", 377, 141, 321, 60, travel.collection, SKY, 23)
	var y = 218
	if on_tour:
		btn(p, "Chapters", 36, y, 321, 56, travel.chapters, SKY, 23)
		btn(p, "Championships", 377, y, 321, 56, travel.cups, SKY, 23)
		y += 72
	btn(p, "Study notes", 36, y, 321, 56, travel.study, SKY, 23)
	btn(p, "Tour guide", 377, y, 321, 56, travel.guide, SKY, 23)
	btn(p, "Play settings", 36, y + 76, 321, 48, preferences.open, SKY, 21)
	btn(p, "How to play", 377, y + 76, 321, 48, help, INK, 21, PAPER)
	sound_buttons(p, 36, y + 142, 154)
	if on_tour:
		btn(p, "Home", 377, y + 142, 321, 48, home, INK, 22, PAPER)
	else:
		btn(p, "Replay intro", 377, y + 142, 321, 48, replay_intro, SKY, 21)


func replay_intro():
	dismiss()
	preload("res://game/arrival.gd").intro(self)


func dialog(w, h, back: Callable = dismiss):
	if ui and ui.has_node("Arrival"):
		ui.get_node("Arrival").queue_free()
	# Switching between menu pages must not resume the race.
	clear_dialog()
	dialog_back = back
	if screen == "match":
		ui.hide()
	overlay = frame(layer, Color("0e314c99"), 0, 0, 1440, 810, 0)
	if in_game_menu and (s.phase == "question" or net.mode != "local"):
		var clock_face = frame(overlay, INK, 574, maxi(2, (810 - h) / 2 - 48), 292, 35, 17)
		menu_clock = txt(clock_face, "", 0, 0, 292, 35, 20, GOLD)
		update_menu_clock()
	return frame(overlay, PAPER, (1440 - w) / 2, (810 - h) / 2, w, h, 33, 10)


func clear_dialog():
	if is_instance_valid(overlay):
		overlay.hide()
		overlay.queue_free()
		overlay = null
		menu_clock = null
		dialog_back = Callable()


func dismiss():
	clear_dialog()
	if in_game_menu:
		in_game_menu = false
		net.pause_local(false)
		world.process_mode = Node.PROCESS_MODE_INHERIT
		ui.process_mode = Node.PROCESS_MODE_INHERIT
	if ui:
		ui.show()


func menu_button():
	var action = navigation if screen == "tour" else game_menu
	var button = btn(ui, "     Esc", 1316, 29, 100, 48, action, INK, 20, PAPER)
	button.tooltip_text = "Game menu"
	for i in 3:
		frame(button, PAPER, 17, 15 + i * 7, 21, 3, 1).mouse_filter = Control.MOUSE_FILTER_IGNORE


func game_menu():
	in_game_menu = true
	net.pause_local(true)
	if net.mode == "local":
		world.process_mode = Node.PROCESS_MODE_DISABLED
		ui.process_mode = Node.PROCESS_MODE_DISABLED
	var p = dialog(858, 558)
	txt(
		p,
		"Paused" if net.mode == "local" and s.phase != "over" else "Game menu",
		36,
		21,
		340,
		57,
		39,
		INK,
		0
	)
	var location = Race.COUNTRIES[Race.Cup.country(s, s.players[s.turn].pos)]
	if s.phase == "roll":
		var city = world.nearby_city(s)
		if city != "":
			location += "  •  Near " + city
	txt(p, location, 38, 76, 340, 30, mini(20, int(555.0 / location.length())), BLUE, 0)
	btn(p, "Back to game", 36, 125, 340, 61, dismiss, GOLD, 27)
	btn(p, "Full map" if world.following else "Follow", 36, 202, 340, 50, toggle_view, SKY, 23).disabled = not camera_available()
	btn(p, "Passport  %d/12" % collected().size(), 36, 265, 340, 50, open_passport.bind(game_menu), SKY, 23).disabled = (
		s.phase not in ["roll", "over"]
	)
	btn(p, "How to play", 36, 328, 340, 50, help, SKY, 23)
	sound_buttons(p, 36, 394, 164)
	btn(p, "Leave game", 36, 473, 340, 50, confirm_exit, ROSE, 22)

	var guide = frame(p, INK, 410, 26, 422, 506, 26)
	txt(guide, "Knowledge points", 24, 12, 374, 43, 29, PAPER, 0)
	txt(
		guide,
		(
			"First to finish wins the race."
			if net.race.tour
			else "Highest score among finishers wins."
		),
		24,
		54,
		374,
		28,
		19,
		MINT,
		0
	)
	score_table(guide, 22, 93, 378, true)
	frame(guide, BLUE, 28, 300, 366, 2, 1)
	var spaces = [
		["Shield", "No penalty for a miss."],
		["Star", "+2 more spaces if correct."],
		["Book", "Earn a passport stamp."]
	]
	for i in spaces.size():
		txt(guide, spaces[i][0], 28, 316 + i * 35, 84, 35, 21, GOLD, 0)
		txt(guide, spaces[i][1], 112, 316 + i * 35, 286, 35, 20, PAPER, 0)
	txt(guide, "Scroll to zoom. Press M to switch views.", 24, 441, 374, 44, 19, MINT)


func score_table(parent, x, y, width, dark):
	var ink = PAPER if dark else INK
	var columns = [width - 196, width - 132, width - 68]
	for j in 3:
		txt(parent, ["Move", "Pts", "Miss"][j], x + columns[j], y, 65, 29, 18, ink)
	txt(parent, "Difficulty", x, y, width - 196, 29, 18, ink, 0)
	for i in Race.LEVELS.size():
		var top = y + 34 + 42 * i
		var badge = frame(parent, Race.COLORS[i], x, top, width - 201, 36, 14)
		txt(
			badge, Race.LEVELS[i], 0, 0, width - 201, 36, 16 if dark and i == 3 else 19, Color.WHITE
		)
		var values = [
			"+%d" % Race.EXTRA_SPACES[i], str(Race.POINTS[i]), "1–%d" % Race.MISS_SIDES[i]
		]
		for j in 3:
			txt(parent, values[j], x + columns[j], top, 65, 36, 19, ink)


func help():
	var back = (
		game_menu if screen == "match" else (navigation if screen in ["home", "tour"] else dismiss)
	)
	var note = dialog(748, 732, back)
	txt(note, "How to play", 0, 16, 748, 57, 41)
	txt(
		note,
		(
			"You go first. You have %d seconds to answer. A miss limits your next roll as shown below."
			% (30 if net.relaxed else 15)
			if screen == "tour" or (screen == "match" and net.race.tour)
			else "Highest roll starts in multiplayer. You have 15 seconds to answer. A miss limits your next roll as shown below."
		),
		37,
		77,
		674,
		79,
		21,
		INK,
		1,
		true
	)
	score_table(note, 90, 164, 568, false)
	txt(
		note,
		"Shields prevent penalties. Stars add 2 spaces for a correct answer. Books give passport clues. Miss a Goh card and wear the cap until your next correct answer.",
		38,
		377,
		672,
		86,
		20,
		INK,
		1,
		true
	)
	txt(
		note,
		(
			"At END, answer a Goh card to finish. Miss and move back by the sum of two dice. "
			+ (
				"The first finisher wins. If a rival wins, retry the race from GO."
				if net.race.tour
				else "Everyone finishes the turn. The finisher with the most points wins. Ties go to the later player."
			)
		),
		38,
		467,
		672,
		90,
		20,
		INK,
		1,
		true
	)
	txt(
		note,
		"Hover over a space to see its rules. Scroll to zoom.\nPress M for the full map, drag to pan and press M to follow.\nPress Esc for the game menu.",
		32,
		562,
		684,
		81,
		19,
		BLUE
	)
	btn(note, "Credits", 31, 649, 171, 59, credits, SKY, 23)
	btn(note, "Extra rules", 222, 649, 265, 59, trips.rules, SKY, 23)
	btn(note, "Got it", 507, 649, 210, 59, back, GOLD)


func credits(back = help):
	var note = dialog(895, 704, back)
	var viewer = TextEdit.new()
	note.add_child(viewer)
	viewer.position = Vector2(30, 25)
	viewer.size = Vector2(835, 572)
	viewer.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	viewer.editable = false
	viewer.add_theme_font_size_override("font_size", 18)
	var content = FileAccess.get_file_as_string("res://NOTICE.md")
	content += "\n" + FileAccess.get_file_as_string("res://art/Fredoka-OFL.txt")
	content += "\nGodot Engine\n" + Engine.get_license_text()
	for component in Engine.get_copyright_info():
		content += "\n" + component.name + "\n"
		for part in component.parts:
			content += "\n".join(part.copyright) + "\n" + part.license + "\n"
	var licenses = Engine.get_license_info()
	for key in licenses:
		content += "\n" + key + "\n" + licenses[key] + "\n"
	viewer.text = content
	btn(note, "Back", 300, 619, 295, 57, back, GOLD)


func browse():
	dismiss()
	net.browse()
	wipe("browse")
	var panel = frame(ui, PAPER, 60, 65, 602, 677, 35, 8)
	btn(panel, "Back", 24, 26, 98, 45, exit_room, SKY, 21)
	txt(panel, "Join LAN", 125, 13, 360, 65, 42)
	txt(panel, "Nearby games", 37, 108, 495, 46, 28, INK, 0)
	room_list = Control.new()
	panel.add_child(room_list)
	room_list.position = Vector2(33, 168)
	render_rooms()
	txt(panel, "Or enter the host's IP address", 36, 489, 520, 43, 24, BLUE, 0)
	var addr = LineEdit.new()
	panel.add_child(addr)
	addr.placeholder_text = "192.168.1.10"
	addr.add_theme_font_override("font", FONT)
	addr.add_theme_font_size_override("font_size", 25)
	addr.position = Vector2(34, 553)
	addr.size = Vector2(343, 68)
	addr.max_length = 15
	addr.text_submitted.connect(join)
	btn(panel, "Join", 392, 553, 176, 68, func(): join(addr.text), GOLD)


func join(address):
	wipe("joining")
	var p = frame(ui, PAPER, 100, 280, 467, 248, 28, 6)
	txt(p, "Joining game...", 10, 31, 447, 78, 37)
	btn(p, "Cancel", 100, 138, 267, 62, exit_room, GOLD)
	net.join(address.strip_edges())


func render_rooms():
	if screen != "browse":
		return
	for c in room_list.get_children():
		c.queue_free()
	if net.rooms.is_empty():
		txt(room_list, "Searching the local network...", 0, 20, 530, 58, 24, BLUE)
	var n = 0
	for ip in net.rooms:
		if n == 4:
			break
		btn(
			room_list,
			net.rooms[ip].desc + "     " + ip,
			0,
			n * 76,
			535,
			63,
			join.bind(ip),
			MINT,
			19
		)
		n += 1


func exit_room():
	dismiss()
	if net.race.tour:
		travel.open()
		return
	net.close()
	home()


func confirm_exit():
	var p = dialog(580, 239, game_menu)
	txt(
		p,
		(
			"Return to your last saved turn?"
			if net.race.tour
			else ("End the game for everyone?" if net.mode == "host" else "Leave this game?")
		),
		0,
		29,
		580,
		79,
		32
	)
	btn(p, "Stay", 49, 137, 228, 62, game_menu, SKY)
	btn(p, "Leave", 301, 137, 228, 62, exit_room, ROSE)


func refresh():
	var previous = last_phase
	var old_round = s.get("round", 0)
	s = net.s
	last_phase = s.phase
	if s.phase == "lobby":
		if not (is_instance_valid(country_grid) and country_grid.is_visible_in_tree()):
			dismiss()
		lobby()
		if is_instance_valid(overlay):
			layer.move_child(overlay, -1)
		return
	if previous == "lobby" or world.title:
		missed.clear()
		if s.has("tour"):
			audio.select(s.country)
			missed.assign(s.tour.missed)
		world.board(s)
	if destination != s.country:
		destination = s.country
		if net.race.tour:
			stamps = net.race.deck.stamps
			audio.select(s.country)
		else:
			stamps = Race.Deck.new(Race.COUNTRIES[s.country], false).stamps
	if s.phase != previous:
		if not in_game_menu:
			dismiss()
		elif dialog_back == dismiss or (s.phase == "question" and overlay.has_meta("passport")):
			# Refresh the available actions on LAN. Keep Help and Leave open.
			game_menu()
		if s.phase in ["roll", "reveal"]:
			record_stamps()
		match s.phase:
			"moving", "order_die", "setback":
				if s.phase == "moving" and s.get("route", 0):
					audio.play("flip", -13.)
				else:
					audio.play("roll", -12.0)
			"question":
				last_tick = 0
				audio.play("flip", -14.0)
				if s.picture.begins_with("sound-"):
					audio.call_sound(s.picture.trim_prefix("sound-"))
			"reveal":
				if s.get("party_kind", "") and s.locked.size() == s.participants.size():
					audio.play("flip", -10., 1.45)
				audio.play("right" if s.chosen == s.correct else "wrong")
				if s.chosen != s.correct and not s.players[s.turn].get("bot", false):
					missed.append([s.prompt, Race.solution(s), s.fact])
			"over":
				audio.play("wrong" if s.has("tour") and s.turn != 0 else "win", -8.0)
	audio.finish_stretch(
		s.phase != "over" and s.players.any(func(who): return who.pos >= s.length - 6)
	)
	if s.phase in Race.MOVE_PHASES:
		if previous != s.phase:
			world.move(s, net.movement_speed())
	else:
		world.place(s)
	wipe("match")
	active = s.players[s.turn].id == net.local_id
	if s.phase in ["order", "order_die"]:
		order_screen()
		menu_button()
		if s.phase == "order_die" and previous != "order_die":
			world.special_dice = s.players[s.turn].get("gear", 0) == 4
			world.roll([s.die])
		return
	if (
		s.phase not in ["over", "question", "reveal", "event"]
		or (s.phase == "reveal" and s.players[s.turn].get("bot", false))
		or (s.phase == "event" and s.players[s.turn].get("bot", false))
	):
		hud()
	if s.phase == "reveal" and s.players[s.turn].get("bot", false):
		var verdict = "got it right!" if s.correct == s.chosen else "missed!"
		banner(Race.display(s.players[s.turn]) + " " + verdict)
		menu_button()
		return
	match s.phase:
		"event":
			var racer = s.players[s.turn]
			if racer.get("bot", false):
				banner(
					(
						Race.display(racer)
						+ (" won the event!" if s.event_won else " missed the event!")
					)
				)
			else:
				audio.play("flip", -14.0)
				var event = preload("res://game/challenge_ui.gd").new()
				event.open(self, s.tour.events[racer.pos])
		"question", "reveal":
			card(previous != s.phase)
		"over":
			finish()
		"roll":
			var p = s.players[s.turn]
			if old_round != s.round or previous in ["lobby", "order_die"]:
				announce_turn()
			elif not s.has("tour") and s.players.size() > 1:
				var prompt = frame(ui, INK, 501, 95, 438, 59, 26, 5)
				var turn = Race.display(p) + " to roll"
				txt(prompt, turn, 8, 0, 422, 59, 30 if turn.length() < 19 else 25, GOLD)

			if s.stamp >= 0 and active:
				stamp_note(ui, s.stamp)
			if active:
				trips.roll()
				if net.race.tour:
					travel.tracker()
				btn(
					ui,
					"Roll  1 – %d" % p.next_sides if p.next_sides < 6 else "Roll dice",
					1136,
					701,
					280,
					77,
					net.command.bind("roll"),
					GOLD,
					33
				)
			else:
				banner("Waiting for " + Race.display(p))
		"moving":
			banner(
				(
					("Scenic path" if s.route == 3 else "Express shortcut")
					if s.get("route", 0)
					else "Rolled a %d" % s.die
				)
			)
		"bonus":
			banner("+1 space!" if s.bonus == 1 else "+%d spaces!" % s.bonus)
		"setback":
			var label = banner("Rolling two dice…")
			var distance = s.origin - s.players[s.turn].pos
			var result = (
				"%d + %d  •  Back %d spaces!" % [s.setback_dice[0], s.setback_dice[1], distance]
			)
			if distance >= 10:
				label.add_theme_font_size_override("font_size", 21)
				result += "\n" + Race.SETBACK_LINES[s.players[s.turn].avatar]
			var reveal = label.create_tween()
			reveal.set_speed_scale(net.movement_speed())
			reveal.tween_interval(Race.SETBACK_SPIN)
			reveal.tween_callback(label.set.bind("text", result))
	if s.phase != "over":
		menu_button()


func order_screen():
	frame(ui, Color("11334c62"), 0, 0, 1440, 810, 0)
	var board = frame(
		ui, PAPER, 65, 355 - 40 * s.players.size(), 405, 116 + s.players.size() * 80, 28, 6
	)
	txt(board, "Opening rolls", 24, 16, 357, 62, 35)
	for i in s.players.size():
		var person = s.players[i]
		var row = frame(board, GOLD if i == s.turn else SKY, 20, 88 + 80 * i, 365, 70, 19)
		player_portrait(row, person, 6, 1, 67)
		txt(row, Race.display(person), 82, 0, 203, 70, 24, INK, 0)
		var score = str(s.opening[i]) if i < s.opening.size() else "?"
		var tag = frame(row, INK, 300, 10, 50, 50, 15)
		txt(tag, score, 0, 0, 50, 50, 26, PAPER)
	var nameplate = frame(ui, INK, 494, 155, 452, 76, 30, 6)
	var who = Race.display(s.players[s.turn])
	txt(nameplate, who, 0, 0, 452, 76, 36, GOLD)
	if s.phase == "order":
		var halo = frame(ui, INK, 552, 245, 336, 328, 161, 7)
		frame(halo, MINT, 9, 9, 318, 310, 155)
		animated_pet(
			ui,
			s.players[s.turn].avatar,
			Pet.Mood.IDLE,
			false,
			Vector2(553, 221),
			1.08,
			s.players[s.turn].get("gear", 0),
			s.players[s.turn].get("look", [])
		)
	if active and s.phase == "order":
		btn(ui, "Roll for order", 541, 597, 358, 83, net.command.bind("opening_roll"), GOLD, 32)
	else:
		var msg = who + " is rolling..." if s.phase == "order_die" else "Waiting for " + who
		txt(frame(ui, INK, 514, 600, 412, 69, 26), msg, 0, 0, 412, 69, 25, PAPER)
	var tip = frame(ui, INK, 326, 712, 788, 57, 24)
	txt(tip, "Highest roll goes first. Tied players are shuffled.", 0, 0, 788, 57, 24, PAPER)


func announce_turn():
	var label = frame(ui, INK, 532, 179, 376, 100, 36, 7)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	txt(label, "Turn %d" % s.round, 0, 2, 376, 54, 37, GOLD)
	txt(
		label,
		Race.display(s.players[s.turn]) + (" goes first" if s.players.size() > 1 else " to roll"),
		0,
		54,
		376,
		32,
		21,
		PAPER
	)
	var tween = label.create_tween()
	if not world.reduced_motion:
		(
			tween
			. tween_property(label, "position:y", 139.0, 0.3)
			. from(106.0)
			. set_trans(Tween.TRANS_BACK)
			. set_ease(Tween.EASE_OUT)
		)
	tween.tween_interval(1.25)
	tween.tween_property(label, "modulate:a", 0.0, 0.25)
	tween.tween_callback(label.queue_free)


const Destinations = preload("res://game/destinations.gd")
const REGIONS = ["All", "Europe", "Asia", "North America", "Latin America", "Africa", "Oceania"]
const PAGE_SIZE = 16
var country_grid: Control
var region_filter = "All"
var search_country: LineEdit
var current_page = 0
var matches = []


func flag(parent, id, x, y, width):
	var img = TextureRect.new()
	img.texture = Destinations.flag(id)
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.size = Vector2(width, width * 0.75)
	img.position = Vector2(x, y)
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(img)


func choice_style(button, selected):
	var shade = Color("e2f8ef") if selected else Color("fffefa")
	var edge = Color("15967e") if selected else Color("dce8e4")
	button.add_theme_stylebox_override("normal", style(shade, 18, 0, 3 if selected else 2, edge))
	button.add_theme_stylebox_override("hover", style(SKY, 18, 0, 2, BLUE))


func destination_tile(p, id, x, y, large = false):
	var d = Destinations.all[id]
	var guest = net.mode == "guest"
	var tile = btn(
		p,
		"",
		x,
		y,
		459 if large else 260,
		84,
		open_countries if large else choose_country.bind(id),
		SKY if large else Color("fffefa")
	)
	tile.tooltip_text = d.name
	flag(tile, id, 15, 15 if large else 21, 72 if large else 56)
	var left = 102 if large else 84
	var width = (333 if guest else 228) if large else 166
	var px = 25 if large else 20
	if d.name.length() > 15:
		px -= 2
	if d.name.length() > 25:
		px = 20 if large else 15
	if not large:
		choice_style(tile, id == s.country)
	var status = d.regions[0] if large else ""
	if screen == "tour":
		var count = tour.stars(d.code).count(true)
		status = (
			["Open", "1 / 3 stars", "2 / 3 stars", "Complete"][count]
			if tour.can_visit(d.code)
			else "Locked"
		)
		var dot = frame(tile, travel.globe.country_color(d.code), left, 60, 13, 13, 7)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	txt(tile, d.name, left, 4, width, 51 if status else 76, px, INK, 0, true)
	if status:
		var pad = 20 if screen == "tour" else 0
		txt(tile, status, left + pad, 53, width - pad, 23, 16, BLUE, 0)
	if large and not guest:
		btn(tile, "Change", 337, 17, 108, 48, open_countries, GOLD, 20)
	if guest:
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.focus_mode = Control.FOCUS_NONE


func open_countries(first_stop = false):
	if net.mode == "guest":
		return
	var p = dialog(1140, 706)
	txt(p, "Start anywhere" if first_stop else "Choose a country", 32, 16, 401, 64, 38, INK, 0)
	search_country = LineEdit.new()
	p.add_child(search_country)
	search_country.placeholder_text = "Search by country or code"
	search_country.clear_button_enabled = true
	search_country.position = Vector2(429, 24)
	search_country.size = Vector2(385, 51)
	search_country.add_theme_font_override("font", FONT)
	search_country.add_theme_font_size_override("font_size", 21)
	for key in ["font_color", "font_placeholder_color", "caret_color", "clear_button_color"]:
		search_country.add_theme_color_override(key, BLUE)
	for key in ["normal", "focus"]:
		var bg = style(Color.WHITE, 22, 0, 2, BLUE if key == "focus" else SKY)
		bg.content_margin_left = 18
		bg.content_margin_right = 14
		search_country.add_theme_stylebox_override(key, bg)
	search_country.text_changed.connect(func(_q): filter_countries("All"))
	search_country.text_submitted.connect(
		func(_q):
			if matches:
				choose_country(matches[current_page * PAGE_SIZE])
	)
	btn(
		p,
		"Next stop" if screen == "tour" and not first_stop else "Surprise me",
		830,
		24,
		165,
		50,
		random_country.bind(first_stop),
		GOLD,
		22
	)
	btn(p, "Globe" if first_stop else "Back", 1011, 24, 98, 50, dismiss, INK, 21, PAPER)
	country_grid = frame(p, Color.TRANSPARENT, 30, 101, 1080, 589)
	filter_countries("All")
	search_country.grab_focus()


func random_country(first_stop = false):
	if screen == "tour" and not first_stop:
		travel.select(tour.suggestion())
	elif matches:
		choose_country(matches.pick_random())


func choose_country(id):
	audio.play("click", -19.0)
	dismiss()
	if screen == "tour":
		travel.select(Destinations.all[id].code)
	else:
		net.command("country", id)


func filter_countries(region):
	if region != "All":
		search_country.text = ""
	matches = Destinations.matches(region, search_country.text)
	if screen == "tour" and search_country.text.strip_edges().is_empty() and tour.profile.origin:
		var available = []
		var locked = []
		for id in matches:
			if tour.can_visit(Destinations.all[id].code):
				available.append(id)
			else:
				locked.append(id)
		matches = available + locked
	region_filter = region
	show_page(0)


func show_page(page):
	var pages = maxi(1, ceili(float(matches.size()) / PAGE_SIZE))
	current_page = clampi(page, 0, pages - 1)
	for child in country_grid.get_children():
		country_grid.remove_child(child)
		child.queue_free()
	var x = 0
	for i in REGIONS.size():
		var name = REGIONS[i]
		var w = [88, 139, 113, 198, 192, 129, 148][i]
		var selected = region_filter == name
		btn(
			country_grid,
			name,
			x,
			0,
			w,
			48,
			filter_countries.bind(name),
			INK if selected else SKY,
			21,
			PAPER if selected else INK
		)
		x += w + 12
	var start = current_page * PAGE_SIZE
	for j in mini(PAGE_SIZE, matches.size() - start):
		destination_tile(country_grid, matches[start + j], (j % 4) * 273, 72 + (j / 4) * 105)
	if matches.is_empty():
		txt(
			country_grid,
			"No matches. Try a country name or a two-letter code.",
			30,
			217,
			1020,
			56,
			26
		)
	var total = "%d countries" % matches.size() if matches.size() != 1 else "1 country"
	txt(country_grid, total, 4, 508, 306, 53, 22, BLUE, 0)
	if pages > 1:
		btn(country_grid, "Previous", 336, 507, 136, 50, show_page.bind(current_page - 1), SKY, 21).disabled = (
			current_page == 0
		)
		txt(country_grid, "%d / %d" % [current_page + 1, pages], 472, 507, 136, 50, 24)
		btn(country_grid, "Next", 608, 507, 136, 50, show_page.bind(current_page + 1), SKY, 21).disabled = (
			current_page == pages - 1
		)


func lobby():
	wipe("lobby")
	world.menu(s.country, s.players.map(func(player): return player.avatar), s.players)
	audio.select(s.country)
	controls()
	var local = net.mode == "local"
	var guest = net.mode == "guest"
	var p = frame(ui, PAPER, 35, 24, 513, 758, 33, 9)
	btn(p, "Back", 20, 21, 92, 42, exit_room, SKY, 20)
	txt(p, "One PC" if local else "LAN lobby", 120, 8, 280, 65, 37)
	txt(p, "Destination", 27, 77, 458, 34, 21, BLUE, 0)
	destination_tile(p, s.country, 26, 115, true)
	txt(p, "Board length", 27, 210, 458, 33, 21, BLUE, 0)
	for i in Race.LENGTHS.size():
		var n = Race.LENGTHS[i]
		var b = btn(
			p,
			str(n) + " spaces",
			26 + i * 157,
			247,
			146,
			43,
			net.command.bind("length", n),
			GOLD if s.length == n else SKY,
			21
		)
		if guest:
			b.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.focus_mode = Control.FOCUS_NONE
	txt(p, "Characters", 28, 300, 230, 36, 23, BLUE, 0)
	var party = s.get("party", false)
	var toggle = btn(
		p,
		"Party rounds " + ("on" if party else "off"),
		260,
		298,
		224,
		38,
		net.command.bind("party"),
		MINT if party else SKY,
		19
	)
	toggle.disabled = guest
	toggle.tooltip_text = "Play together every third round for extra points. On one PC, use the keys beside your name."
	var mine = 0
	for i in s.players.size():
		var person = s.players[i]
		var own = person.id == net.local_id
		if own:
			mine = i
		var x = 26 + i % 2 * 235
		var y = 346 + (i / 2) * 85
		var b = btn(
			p,
			"",
			x,
			y,
			223,
			73,
			pick.bind(i),
			SKY if own else (MINT if person.ready else Color("e7e7df"))
		)
		if not own:
			b.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.focus_mode = Control.FOCUS_NONE
		player_portrait(b, person, 1, 3, 65)
		txt(b, Race.display(person), 65, 6, 155, 32, 21, INK, 0)
		var tag = (
			"Player %d" % (i + 1)
			if local
			else ("Host" if i == 0 else ("Ready" if person.ready else "Choosing"))
		)
		txt(b, tag + ("  •  You" if not local and own else ""), 65, 36, 143, 27, 17, BLUE, 0)
	var count = s.players.size()
	if local and count < Race.MAX_PLAYERS:
		btn(
			p,
			"+  Add player",
			26 + count % 2 * 235,
			346 + (count / 2) * 85,
			223,
			73,
			net.command.bind("add"),
			MINT,
			23
		)
	if not local:
		var ip = (
			"Host IP   " + net.addresses()
			if not guest
			else "The host chooses the country and length."
		)
		txt(p, ip, 18, 594, 477, 57, 17, BLUE, 1, true)
	if guest:
		btn(
			p,
			"Ready!" if not s.players[mine].ready else "Cancel ready",
			27,
			660,
			458,
			69,
			net.command.bind("ready"),
			GOLD,
			28
		)
	else:
		var can = net.race.can_start(not local)
		var go = btn(
			p,
			"Start game" if can else "Waiting for players...",
			27,
			660,
			458,
			69,
			net.command.bind("start"),
			GOLD,
			28
		)
		go.disabled = not can


func pick(slot):
	var p = dialog(970, 562)
	txt(p, "Choose a character", 0, 16, 970, 65, 40)
	for index in Race.CAST.size():
		var j = Race.CAST[index]
		var b = btn(
			p,
			"",
			32 + (index % 3) * 305,
			92 + (index / 3) * 178,
			290,
			163,
			net.command.bind("pick", slot * 10 + j),
			SKY
		)
		portrait(b, j, 8, 4, 87)
		txt(b, Race.NAMES[j], 93, 13, 186, 35, 25)
		txt(b, Race.SPECIES[j], 93, 48, 186, 25, 18, BLUE)
		txt(b, Race.BIO[j], 12, 86, 266, 70, 17, INK, 1, true)
		for other in s.players:
			if other.avatar == j:
				if net.mode == "local" and s.players[slot] != other:
					b.tooltip_text = "Swap with " + Race.display(other)
					continue
				b.disabled = true
				b.modulate = Color("ffffff77")
	btn(p, "Cancel", 367, 465, 237, 60, dismiss, GOLD)
	if net.mode == "local" and s.players.size() > 1:
		btn(p, "Remove player", 39, 465, 236, 60, net.command.bind("remove", slot), ROSE, 22)


func banner(message):
	var p = frame(ui, INK, 485, 702, 470, 70, 31, 5)
	return txt(p, message, 0, 0, 470, 70, 29, PAPER)


func welcome(country):
	if not is_instance_valid(turn_heading):
		return
	var message = "Welcome to " + Race.COUNTRIES[country]
	if s.turn == 0:
		audio.select(country)
	else:
		message = Race.COUNTRIES[country]
	turn_heading.text = message
	turn_heading.add_theme_font_size_override("font_size", mini(25, int(590.0 / message.length())))
	turn_heading.add_theme_color_override("font_color", GOLD)
	var bar = turn_heading.get_parent()
	if bar.get_child_count() > 1:
		bar.get_child(1).free()
	flag(bar, country, -76, 4, 64)


func hud():
	var bar = frame(ui, INK, 537, 22, 366, 56, 28, 5)
	var pos = s.origin if s.phase in Race.MOVE_PHASES else s.players[s.turn].pos
	var heading = "%s    •    Turn %d" % [Race.COUNTRIES[Race.Cup.country(s, pos)], s.round]
	if s.finishers:
		heading = "Turn %d  •  Final" % s.round
	turn_heading = txt(
		bar,
		heading,
		0,
		0,
		366,
		56,
		mini(26, int(565.0 / heading.length())),
		GOLD if s.finishers else PAPER
	)
	for i in s.players.size():
		var person = s.players[i]
		var rank = s.order.find(i)
		var color = MINT if i == s.turn else PAPER
		var row = frame(ui, color, 24, 23 + rank * 70, 222, 62, 20, 2)
		player_portrait(row, person, 5, 2, 57)
		if s.players.size() > 1:
			var rank_badge = frame(row, INK, -4, -3, 28, 28, 14)
			txt(rank_badge, rank + 1, 0, 0, 28, 28, 17, PAPER)
		if person.cap:
			var badge = frame(row, Color("b41b35"), 39, 36, 26, 26, 13)
			txt(badge, "D", 0, 0, 26, 26, 18, GOLD)
		var name_text = Race.display(person)
		var name_size = mini(
			20,
			int(
				(
					20
					* 146
					/ maxf(FONT.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x, 1)
				)
			)
		)
		txt(row, name_text, 67, 3, 150, 29, name_size, INK, 0)
		var status = (
			"%d/%d" % [person.pos, s.length]
			+ ("  D%d" % person.next_sides if person.next_sides < 6 else "")
		)
		if i in s.finishers:
			status = "Finished"
		elif s.phase == "setback" and i == s.turn:
			status = "Setback"
		elif s.round == 1 and s.opening and person.total == 0:
			status = "Rolled %d" % s.opening[i]
		txt(row, points_text(person.points), 150, 30, 63, 26, 17, BLUE, 2)
		txt(row, status, 68, 30, 82, 26, 17, BLUE, 0)


func camera_available():
	return s.phase in ["roll", "moving", "bonus", "setback"]


func toggle_view():
	dismiss()
	world.toggle_view()


func _input(event):
	if screen == "match" and s.phase == "question" and not overlay and trips.keyboard(event):
		get_viewport().set_input_as_handled()
		return
	if (
		is_instance_valid(overlay)
		and is_instance_valid(country_grid)
		and country_grid.is_visible_in_tree()
	):
		if (
			event is InputEventMouseButton
			and event.pressed
			and event.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP]
		):
			show_page(current_page + (1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1))
			get_viewport().set_input_as_handled()
		if event.is_action_pressed("ui_cancel"):
			dismiss()
			get_viewport().set_input_as_handled()
	if event is InputEventMouseMotion:
		pointer = event.position


func _process(delta):
	if menu_clock:
		update_menu_clock()
	if net.paused_at >= 0:
		return
	if countdown:
		update_clock()
	if screen == "match" and s.phase == "roll":
		update_space_tip(delta)


func update_space_tip(delta):
	var viewport = get_viewport()
	var pos = -1
	if (
		not overlay
		and ui.get_rect().has_point(pointer)
		and not viewport.gui_get_hovered_control()
		and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	):
		pos = world.space_at(pointer)
	if pos != hovered_space:
		if space_tip:
			space_tip.queue_free()
			space_tip = null
		hovered_space = pos
		hover_time = 0
	if pos < 0:
		return
	hover_time += delta
	if hover_time < 0.24:
		return
	if not space_tip:
		space_tip = space_preview(pos)
	var above = pointer.y - space_tip.size.y - 25
	space_tip.position = Vector2(
		clampf(pointer.x - 200, 12, 1028), above if above > 10 else pointer.y + 25
	)


func space_preview(pos):
	if s.specials[pos] == "Event":
		var code = s.tour.events[pos]
		var panel = frame(ui, INK, 0, 0, 400, 138, 20, 6)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		txt(
			panel,
			Destinations.names[tour.codes.find(code)] + "   •   Cup event",
			10,
			6,
			380,
			43,
			20,
			GOLD,
			1,
			true
		)
		txt(panel, tour.Challenge.catalog[code].title, 10, 50, 380, 36, 22, PAPER)
		txt(
			panel,
			"+%d spaces   •   No penalty for a miss" % Race.EVENT_BONUS,
			10,
			90,
			380,
			33,
			19,
			MINT
		)
		return panel
	var final = pos == s.length
	var level = s.tiles[pos]
	var effect = space_effect(pos)
	var detail = "Finish the race"
	if not final:
		var steps = Race.reward(s, pos)
		detail = "+%d %s" % [steps, "space" if steps == 1 else "spaces"]
	var title = "END" if final else str(pos)
	var tip = frame(ui, INK, 0, 0, 400, 148 if effect else 118, 20, 6)
	tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var heading = "%s   •   %s" % [title, Race.LEVELS[level]]
	if Race.Cup.travelling(s):
		heading = Race.COUNTRIES[Race.Cup.country(s, pos)] + "   •   " + heading
	txt(tip, heading, 10, 7, 380, 31, mini(22, int(665.0 / heading.length())), GOLD)
	txt(tip, "%s   •   %s" % [detail, points_text(Race.POINTS[level])], 10, 39, 380, 26, 20, PAPER)
	if effect:
		txt(tip, effect, 10, 66, 380, 28, 19, MINT)
	txt(tip, miss_rule(pos), 15, tip.size.y - 52, 370, 44, 17, PAPER, 1, true)
	return tip


func update_menu_clock():
	var status = "Paused" if net.mode == "local" else "LAN game continues"
	if s.phase == "question":
		status += "  •  %d s left" % ceili(net.time_left_ms() / 1000.0)
	elif s.phase == "over":
		status = "Race finished"
	menu_clock.text = status


func update_clock():
	var left = net.time_left_ms()
	var seconds = ceili(left / 1000.0)
	if time_bar:
		if seconds in [1, 2, 3] and seconds != last_tick:
			last_tick = seconds
			audio.play("tick", -17.0, 1.0 + (3 - seconds) * 0.13)
		countdown.text = "%d s" % seconds
		time_bar.size.x = time_bar.get_parent().size.x * left / net.question_ms()
		var tint = Color("ce3045") if seconds <= 5 else INK
		time_bar.modulate = tint
		countdown.add_theme_color_override("font_color", tint)
	else:
		var label = "Rolling two dice" if s.players[s.turn].pos == s.length else "Continuing"
		countdown.text = "%s in %d s" % [label, seconds]


func points_text(n):
	return "%d pt" % n if n == 1 else "%d pts" % n


func space_effect(pos):
	match s.specials[pos]:
		"Shield":
			return "Shield  •  No penalty if you miss"
		"Lucky":
			return (
				"Star  •  %d base + %d extra" % [Race.EXTRA_SPACES[s.tiles[pos]], Race.STAR_BONUS]
			)
		"Passport":
			return "Book  •  Earn a passport stamp"
	return ""


func miss_rule(pos):
	if pos == s.length:
		return "Miss or time out? Roll two dice and move back by their total."
	if s.specials[pos] == "Shield":
		return "Keep your regular die, even on a timeout."
	var sides = Race.MISS_SIDES[s.tiles[pos]]
	if sides == 6:
		return "Miss and you keep your regular die."
	return "Miss or time out and your next roll is 1 to %d." % sides


func card(entering = true):
	var reveal = s.phase == "reveal"
	var person = s.players[s.turn]
	var final = person.pos == s.length
	var dim = frame(ui, Color("0e324ba0"), 0, 0, 1440, 810, 0)
	var height = 674 if reveal else 550
	var p = frame(dim, PAPER, 285, (810 - height) / 2, 870, height, 40, 7)
	var place = "General" if s.general else Race.COUNTRIES[s.country]
	var tagline = place + "   •   " + Race.LEVELS[s.level]
	if not s.has("tour"):
		tagline = Race.display(person) + "   •   " + tagline
	var value = points_text(Race.POINTS[s.level] + (2 if s.get("redemption", false) else 0))
	frame(p, Race.COLORS[s.level], 43, 46, 20, 20, 10)
	txt(p, tagline, 77, 22, 552, 66, 25 if tagline.length() < 40 else 21, BLUE, 0, true)
	if s.picture != "":
		var image_area = Control.new()
		p.add_child(image_area)
		image_area.position = Vector2(7, -48)
		picture(image_area, s.picture)
		txt(p, s.prompt, 303, 87, 521, 143, 27 if s.prompt.length() < 85 else 23, INK, 0, true)
	else:
		txt(p, s.prompt, 43, 89, 785, 143, 34 if s.prompt.length() < 84 else 28, INK, 0, true)
	for i in 4:
		var shade = SKY
		if reveal:
			if i == s.correct:
				shade = MINT
			elif i == s.chosen:
				shade = ROSE
			else:
				shade = Color("e7e7e2")
		var b = btn(p, "", 42 + i % 2 * 402, 250 + i / 2 * 99, 384, 83, trips.submit.bind(i), shade)
		b.add_theme_stylebox_override("normal", style(shade, 21))
		txt(b, "ABCD"[i], 9, 0, 49, 82, 22, BLUE)
		if s.options[i].begins_with("outline-"):
			var idx = tour.codes.find(s.options[i].trim_prefix("outline-"))
			preload("res://game/outline.gd").new().setup(
				b, idx, Rect2(61, 6, 290 if not reveal else 108, 70)
			)
			if reveal:
				txt(b, Race.COUNTRIES[idx], 175, 0, 190, 82, 20, INK, 0, true)
		else:
			var size = 25 if s.options[i].length() < 21 else 20
			txt(b, s.options[i], 62, 0, 305, 82, size, INK, 0, true)
		if not reveal and i in s.hidden:
			b.modulate.a = .2
		if reveal or i in s.hidden or (trips.voters().is_empty() if s.party_kind else not active):
			b.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.focus_mode = Control.FOCUS_NONE
	show_reaction(dim, person)
	if s.party_kind:
		trips.party(dim, reveal)
	if reveal:
		if s.stamp >= 0 and not s.party_kind:
			stamp_note(dim, s.stamp)
		var line = (
			"Correct!  +%s  •  +%d %s" % [value, s.bonus, "space" if s.bonus == 1 else "spaces"]
		)
		if s.chosen != s.correct:
			line = "Time's up! " if s.chosen == -1 else ""
			line += "The answer was %s. " % "ABCD"[s.correct]
			if s.stake:
				line += "Bonus lost. Keep your regular die."
			elif final:
				line += "Move back by the sum of both dice."
			else:
				if s.specials[person.pos] == "Shield":
					line += "Shield blocked the penalty."
				elif person.next_sides == 6:
					line += "No bonus. Keep your die."
				else:
					line += "Next roll is 1 to %d." % person.next_sides
		elif final:
			line = ("%s finished!  +%s" % [Race.display(person), value])
		txt(p, line, 25, 457, 820, 43, 24, INK)
		txt(p, s.fact, 40, 502, 790, 85, 19 if s.fact.length() > 107 else 21, BLUE, 1, true)
		if s.chosen == -1:
			countdown = txt(p, "", 0, 588, 870, 66, 23, BLUE)
			update_clock()
		elif active:
			var action = "Roll 2 dice" if final and s.chosen != s.correct else "Continue"
			if Race.can_risk(s):
				btn(p, "Continue", 44, 593, 290, 60, net.command.bind("next"), GOLD, 24)
				btn(
					p,
					"Risk it   •   %s for +%d or 0" % [Race.LEVELS[s.level + 1], s.bonus * 2],
					349,
					593,
					478,
					60,
					net.command.bind("risk"),
					SKY,
					20
				)
			else:
				btn(p, action, 260, 593, 350, 60, net.command.bind("next"), GOLD, 24)
		else:
			txt(p, "Waiting for " + Race.display(person), 0, 588, 870, 66, 22)
	else:
		countdown = txt(p, "", 673, 24, 104, 52, 30)
		var track = frame(p, SKY, 673, 78, 104, 7, 4)
		time_bar = frame(track, Color.WHITE, 0, 0, 104, 7, 4)
		update_clock()
		var reward = Race.prize(s)
		var action = "Correct answer earns %d %s" % [reward, "space" if reward == 1 else "spaces"]
		if s.party_kind:
			action = "Only %s moves. Everyone else plays for points." % Race.display(person)
		elif not active:
			action = "Waiting for " + Race.display(person)
		elif s.stake:
			action = "Double or nothing   •   Get +%d or lose the bonus." % reward
		elif final:
			action = "Answer correctly to finish. Miss and move back by the sum of two dice."
		elif s.specials[person.pos] != "":
			var effect = {
				"Shield": "Shield protects your next roll",
				"Lucky": "Star bonus included",
				"Passport": "Book earns a stamp"
			}
			action = (
				"+%d %s   •   %s"
				% [reward, "space" if reward == 1 else "spaces", effect[s.specials[person.pos]]]
			)
		elif s.get("redemption", false):
			action = (
				"Comeback   •   +%d %s and 2 extra points"
				% [reward, "space" if reward == 1 else "spaces"]
			)
		var help_ready = active and not person.get("help_used", false) and not s.party_kind
		if help_ready:
			btn(p, "50 / 50", 680, 466, 144, 48, net.command.bind("help"), MINT, 21).tooltip_text = "Remove two wrong answers once per race."
		txt(p, action, 43, 459, 615 if help_ready else 784, 63, 21, BLUE, 0, true)
		if not entering or world.reduced_motion:
			return
		p.pivot_offset = p.size * 0.5
		(
			p
			. create_tween()
			. tween_property(p, "scale", Vector2.ONE, .19)
			. from(Vector2(.96, .96))
			. set_trans(Tween.TRANS_QUAD)
			. set_ease(Tween.EASE_OUT)
		)


func finish():
	var dim = frame(ui, Color("0e324b77"), 0, 0, 1440, 810, 0)
	if not s.has("tour") or s.turn == 0:
		celebrate(dim)
	if s.has("tour"):
		travel.results(dim)
		return
	multiplayer_results(dim)


func celebrate(dim):
	if world.reduced_motion:
		return
	for i in 100:
		var confetti = ColorRect.new()
		confetti.mouse_filter = Control.MOUSE_FILTER_IGNORE
		confetti.color = Race.COLORS[i % 4] if i % 5 else GOLD
		confetti.size = Vector2(11, 18)
		confetti.position = Vector2(randf_range(0, 1440), randf_range(-520, -30))
		dim.add_child(confetti)
		var fall = confetti.create_tween().set_parallel()
		var duration = randf_range(2.0, 4.2)
		(
			fall
			. tween_property(confetti, "position:y", 860.0, duration)
			. set_trans(Tween.TRANS_QUAD)
			. set_ease(Tween.EASE_IN)
		)
		fall.tween_property(
			confetti, "position:x", confetti.position.x + randf_range(-190, 190), duration
		)
		fall.tween_property(confetti, "rotation", randf_range(-12, 12), duration)


func multiplayer_results(dim):
	var p = frame(dim, PAPER, 390, 57, 660, 693, 36, 10)
	btn(dim, "Passport", 25, 24, 199, 48, open_passport, GOLD, 22)
	btn(dim, "Class awards", 25, 89, 199, 48, preload("res://game/awards.gd").open.bind(self), MINT, 22)
	if net.mode != "guest":
		btn(dim, "Random rematch", 25, 154, 245, 48, net.command.bind("surprise"), SKY, 22)
	var winner = s.players[s.turn]
	animated_pet(
		p,
		winner.avatar,
		Pet.Mood.HAPPY,
		false,
		Vector2(231, -13),
		0.64,
		winner.get("gear", 0),
		winner.get("look", [])
	)
	txt(p, Race.display(winner) + " wins!", 0, 186, 660, 66, 43)
	var reason = "Finished on turn %d" % s.round
	if s.finishers.size() > 1:
		var tied = s.finishers.filter(func(i): return s.players[i].points == winner.points)
		reason = (
			"Equal points. Later player wins the tie."
			if tied.size() > 1
			else "Most knowledge points among finishers"
		)
	txt(p, reason, 0, 250, 660, 47, 23, BLUE)
	for i in s.players.size():
		var slot = s.order[i]
		var person = s.players[slot]
		if slot in s.finishers:
			frame(p, GOLD if slot == s.turn else MINT, 25, 311 + i * 44, 610, 40, 16)
		txt(p, "%d.  %s" % [i + 1, Race.display(person)], 45, 311 + i * 44, 261, 42, 23, INK, 0)
		if slot in s.finishers:
			txt(p, "END", 233, 311 + i * 44, 62, 42, 17, BLUE)
		txt(
			p,
			"%d / %d correct" % [person.right, person.total],
			299,
			311 + i * 44,
			184,
			42,
			20,
			BLUE,
			2
		)
		txt(p, points_text(person.points), 493, 311 + i * 44, 112, 42, 24, INK, 2)
	if net.mode != "guest":
		btn(p, "Play again", 27, 596, 185, 66, net.command.bind("again"), GOLD, 22)
	if missed.size() > 0:
		btn(p, "Review misses", 226, 596, 207, 66, review.bind(0), MINT, 22)
	btn(p, "Leave game", 447, 596, 185, 66, exit_room, SKY, 22)


func review(page):
	var p = dialog(720, 500)
	var entry = missed[page]
	txt(p, "Review    •    %d of %d" % [page + 1, missed.size()], 0, 24, 720, 45, 28, BLUE)
	txt(p, entry[0], 34, 78, 652, 122, 27, INK, 1, true)
	var answer = frame(p, MINT, 34, 217, 652, 62, 23)
	txt(answer, entry[1], 0, 0, 652, 62, 28)
	txt(p, entry[2], 38, 293, 644, 95, 22, BLUE, 1, true)
	btn(p, "Previous", 39, 410, 194, 57, review.bind(page - 1), SKY, 22).disabled = page == 0
	btn(p, "Close", 264, 410, 194, 57, dismiss, PAPER, 22)
	btn(p, "Next", 488, 410, 194, 57, review.bind(page + 1), GOLD, 22).disabled = (
		page == missed.size() - 1
	)


func _unhandled_input(event):
	if screen != "match" or is_instance_valid(overlay) or not camera_available():
		return
	var viewport_size = get_viewport().get_visible_rect().size
	if (
		event is InputEventMouseButton
		and event.pressed
		and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
	):
		var direction = 1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1
		world.zoom(direction, event.position / viewport_size)
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		world.drag_map(event.relative / viewport_size.x)
	elif event is InputEventKey and event.pressed:
		if event.keycode == KEY_M and not event.echo:
			world.toggle_view()
		elif event.keycode in [KEY_EQUAL, KEY_PLUS, KEY_KP_ADD]:
			world.zoom(1)
		elif event.keycode in [KEY_MINUS, KEY_KP_SUBTRACT]:
			world.zoom(-1)


func _unhandled_key_input(event):
	if (
		screen == "match" and active and not overlay
		and event.pressed and not event.echo and not event.get_modifiers_mask()
	):
		if s.phase == "question" and not s.party_kind and event.keycode in [KEY_A, KEY_B, KEY_C, KEY_D]:
			var answer = event.keycode - KEY_A
			if answer not in s.hidden:
				trips.submit(answer)
		elif event.keycode == KEY_SPACE:
			if s.phase == "order":
				net.command("opening_roll")
			elif s.phase == "roll":
				net.command("roll")
			elif s.phase == "reveal" and s.chosen != -1:
				net.command("next")
	if event.is_action_pressed("ui_cancel"):
		if is_instance_valid(overlay):
			dialog_back.call()
		elif screen == "match":
			game_menu()
		elif screen in ["home", "tour"]:
			navigation()
		elif screen == "room":
			travel.collection()
		elif screen == "collection":
			travel.open()
		elif screen != "home":
			exit_room()


func streak_burst(panel):
	var star = txt(panel, "★", 110, -38, 90, 96, 78, GOLD)
	star.add_theme_font_override("font", ThemeDB.fallback_font)
	star.add_theme_color_override("font_outline_color", INK)
	star.add_theme_constant_override("outline_size", 9)
	star.pivot_offset = star.size / 2
	(
		star
		. create_tween()
		. tween_property(star, "scale", Vector2.ONE, .45)
		. from(Vector2.ZERO)
		. set_trans(Tween.TRANS_BACK)
		. set_ease(Tween.EASE_OUT)
	)
	for i in 26:
		var bit = ColorRect.new()
		panel.add_child(bit)
		bit.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bit.color = GOLD if i % 2 else Race.COLORS[i % 3]
		bit.size = Vector2(8, 14)
		bit.position = Vector2(155, 12)
		var burst = bit.create_tween().set_parallel()
		(
			burst
			. tween_property(bit, "position:x", 26.0 + i * 10, .72)
			. set_trans(Tween.TRANS_QUAD)
			. set_ease(Tween.EASE_OUT)
		)
		(
			burst
			. tween_property(bit, "position:y", 75.0 + i % 5 * 32, .85)
			. set_trans(Tween.TRANS_QUAD)
			. set_ease(Tween.EASE_IN)
		)
		burst.tween_property(bit, "rotation", float(i), .85)
		burst.tween_property(bit, "modulate:a", 0., .36).set_delay(.49)


func show_reaction(parent, person):
	# The card covers the pawn, so show the same animated model beside it.
	var mood = Pet.card_mood(s)
	var happy = mood == Pet.Mood.HAPPY
	var thinking = mood == Pet.Mood.THINKING
	var panel = Control.new()
	parent.add_child(panel)
	panel.position = Vector2(1013, -62) if thinking else Vector2(1143, 173)
	panel.size = Vector2(310, 440)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var streak = s.tour.streak if happy and s.has("tour") and s.tour.cup < 0 else 0
	var shade = GOLD if streak >= 2 else (MINT if happy else Color("baddeb"))
	var glow = frame(panel, shade, 31, 70, 248, 248, 124, 7)
	frame(glow, Color("fff9e980"), 11, 11, 226, 226, 113)
	if thinking:
		glow.add_theme_stylebox_override("panel", style(Color("d5eff1"), 124, 3, 10, PAPER))
	if streak >= 2 and not world.reduced_motion:
		var pulse = glow.create_tween().set_loops()
		pulse.tween_property(glow, "modulate", Color(1.18, 1.16, 1), .45)
		pulse.tween_property(glow, "modulate", Color.WHITE, .45)
	if streak == 3 and not world.reduced_motion:
		streak_burst(panel)
	if happy:
		for i in 7:
			var star = txt(panel, "★", 0, 0, 44, 44, 30 + i % 3 * 6, GOLD)
			star.add_theme_font_override("font", ThemeDB.fallback_font)
			star.add_theme_color_override("font_outline_color", INK)
			star.add_theme_constant_override("outline_size", 6)
			star.pivot_offset = star.size * 0.5
			var dir = Vector2.from_angle(PI * (0.89 + i * 0.2))
			star.position = Vector2(133, 151) + dir * 127
			if world.reduced_motion:
				continue
			var tw = star.create_tween().set_loops()
			tw.tween_property(star, "scale", Vector2.ONE * 0.35, 0.36 + i * 0.035)
			tw.tween_property(star, "scale", Vector2.ONE, 0.4)
	animated_pet(
		panel,
		person.avatar,
		mood,
		person.cap,
		Vector2.ZERO,
		1.0,
		person.get("gear", 0),
		person.get("look", [])
	)
	if thinking:
		panel.pivot_offset = Vector2(155, 200)
		panel.scale = Vector2.ONE * .67
		return
	var show_cap = person.cap
	var plate = frame(panel, INK, 17, 315, 276, 93 if show_cap else 54, 25, 4)
	txt(
		plate,
		(
			"Dunce cap"
			if show_cap
			else ("%d in a row!" % streak if streak >= 2 else Race.display(person))
		),
		0,
		0,
		276,
		54,
		27,
		GOLD if show_cap or streak >= 2 else PAPER
	)
	if not show_cap:
		var lines = Race.QUIPS[person.avatar][0 if happy else 1]
		var quote = frame(panel, PAPER, 23, 383, 264, 86, 22, 4)
		txt(
			quote,
			lines[(person.total + s.layout_seed) % lines.size()],
			10,
			4,
			244,
			78,
			19,
			INK,
			1,
			true
		)
	if show_cap:
		txt(plate, "Get one right to take it off!", 0, 45, 276, 34, 19, PAPER)
	if world.reduced_motion:
		return
	panel.pivot_offset = Vector2(155, 240)
	panel.scale = Vector2(0.35, 0.35)
	(
		panel
		. create_tween()
		. tween_property(panel, "scale", Vector2.ONE, 0.31)
		. set_trans(Tween.TRANS_BACK)
		. set_ease(Tween.EASE_OUT)
	)


func animated_pet(parent, avatar, mood, wearing, pos, factor, gear = 0, look = []):
	var view = SubViewport.new()
	view.transparent_bg = true
	view.own_world_3d = true
	view.size = Vector2i(620, 660)
	view.msaa_3d = Viewport.MSAA_2X
	parent.add_child(view)
	var camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	var hat = wearing or gear in [6, 7, Clothes.CROWN] or (look and look[2] != "")
	camera.size = 3.35 if hat else 3.02
	camera.position = Vector3(0, 1.5 if hat else 1.32, 5)
	view.add_child(camera)
	var lamp = DirectionalLight3D.new()
	lamp.rotation_degrees = Vector3(-32, -29, 0)
	lamp.light_energy = 0.76
	view.add_child(lamp)
	var fill = DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(20, 39, 0)
	fill.light_energy = 0.33
	view.add_child(fill)
	var pet = world.animal(view, avatar)
	world.outfit(pet, gear, look)
	pet.pose(mood, wearing)
	if world.reduced_motion:
		pet._process(0.)
		pet.set_process(false)
	var image = TextureRect.new()
	parent.add_child(image)
	image.texture = view.get_texture()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.position = pos
	image.size = Vector2(310, 330) * factor
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return pet


func collected():
	return passport.get_value("stamps", Race.COUNTRIES[s.country], [])


func record_stamps():
	var ids = collected()
	var changed = false
	for person in s.players:
		if person.get("bot", false) or (net.mode != "local" and person.id != net.local_id):
			continue
		for i in person.stamps:
			if i not in ids:
				ids.append(i)
				changed = true
	if changed:
		passport.set_value("stamps", Race.COUNTRIES[s.country], ids)
		if net.persist:
			passport.save(passport_path)


func seal(parent, x, y, width, earned):
	var mark = preload("res://game/stamp.gd").new()
	mark.country = s.country
	mark.collected = earned
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(mark)
	mark.position = Vector2(x, y)
	mark.size = Vector2.ONE * width
	return mark


func stamp_note(parent, index):
	var note = frame(parent, PAPER, 1140 if parent == ui else 10, 338, 266, 308, 23, 5)
	var mark = seal(note, 86, 8, 94, true)
	mark.pivot_offset = mark.size * 0.5
	if not world.reduced_motion:
		mark.scale = Vector2.ONE * 1.7
		(
			mark
			. create_tween()
			. tween_property(mark, "scale", Vector2.ONE, 0.28)
			. set_trans(Tween.TRANS_BACK)
			. set_ease(Tween.EASE_OUT)
		)
	txt(note, "Passport clue", 7, 104, 252, 32, 24)
	txt(note, stamps[index].note, 14, 139, 238, 156, 20, BLUE, 1, true)


func open_passport(back: Callable = dismiss):
	var ids = collected()
	var p = dialog(1050, 675, back)
	overlay.set_meta("passport", true)
	txt(
		p,
		Race.COUNTRIES[s.country] + "   /   Travel passport",
		34,
		24,
		800,
		50,
		29 if Race.COUNTRIES[s.country].length() > 19 else 36,
		INK,
		0
	)
	btn(p, "Close", 857, 25, 157, 51, back, GOLD, 23)
	txt(
		p,
		"Your first question and book spaces earn stamps. These clues can help you answer questions.",
		36,
		78,
		996,
		44,
		21,
		BLUE,
		0
	)
	var detail = frame(p, INK, 34, 519, 982, 123, 23)
	var fact = txt(detail, "Select a stamp to read its clue.", 32, 7, 922, 108, 25, PAPER, 1, true)
	for i in stamps.size():
		var entry = stamps[i]
		var earned = i in ids
		var b = btn(
			p,
			"",
			34 + i % 4 * 248,
			139 + i / 4 * 125,
			235,
			111,
			func(): fact.text = entry.note,
			SKY if earned else Color("eeeadd")
		)
		b.disabled = not earned
		seal(b, 8, 14, 82, earned)
		txt(
			b,
			entry.stamp if earned else "Locked",
			94,
			12,
			135,
			83,
			19,
			INK if earned else Color("717b80"),
			1,
			true
		)
	if ids:
		fact.text = stamps[ids.back()].note


func picture(panel, id):
	if id == "coast":
		preload("res://game/outline.gd").new().setup(panel, s.country, Rect2(45, 141, 205, 124))
		return
	if id.begins_with("sound-"):
		var cue = id.trim_prefix("sound-")
		btn(panel, "Play sound", 59, 180, 211, 61, audio.call_sound.bind(cue), GOLD, 23)
		return
	if id.begins_with("item-"):
		var index = int(id.trim_prefix("item-"))
		var icon = AtlasTexture.new()
		icon.atlas = preload("res://art/vocabulary.png")
		icon.region = Rect2(128 * (index % 16), 128 * (index / 16), 128, 128)
		icon.filter_clip = true
		var item = TextureRect.new()
		item.texture = icon
		panel.add_child(item)
		item.position = Vector2(98, 140)
		return
	if id.begins_with("flag-"):
		flag(panel, int(id.trim_prefix("flag-")), 75, 139, 165)
		return
	var view = SubViewport.new()
	panel.add_child(view)
	view.transparent_bg = true
	view.own_world_3d = true
	view.size = Vector2i(512, 266)
	var camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.46
	camera.rotation_degrees = Vector3(-17, 0, 0)
	camera.position = Vector3.UP * 0.91 + camera.basis.z * 6
	view.add_child(camera)
	var lamp = DirectionalLight3D.new()
	lamp.rotation_degrees = Vector3(-36, -31, 0)
	lamp.light_energy = 0.82
	view.add_child(lamp)
	var fill = DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(18, 37, 0)
	fill.light_energy = 0.32
	view.add_child(fill)
	var model = world.group(view)
	model.rotation.y = -0.37
	match id:
		"rice", "skewers":
			world.scenery.hawker_plate(model, id == "rice")
			camera.rotation_degrees.x = -56
			camera.size = 3.63
			camera.position = camera.basis.z * 6
		"landmark":
			var location = s.country
			world.landmark(model, Vector3.ZERO, location, [0.35, 0.36, 0.45, 0.35][location])
		"house":
			world.scenery.house(model)
		"tulips":
			world.scenery.tulips(model)
		"gate":
			world.scenery.gate(model)
		"market":
			world.scenery.market(model)
		"canyon":
			world.scenery.canyon(model)
		"kangaroo":
			world.scenery.kangaroo(model)
		"pagoda":
			world.scenery.pagoda(model)
		_ when id.begins_with("dish-"):
			preload("res://game/dishes.gd").new(world).serve(
				model, id.trim_prefix("dish-"), s.country
			)
			camera.rotation_degrees.x = -52
			view.msaa_3d = Viewport.MSAA_4X
			view.render_target_update_mode = SubViewport.UPDATE_ONCE
			camera.size = 2.52
			camera.position = Vector3.UP * .24 + camera.basis.z * 6
		_:
			world.animal(model, int(id))
	if (
		not id.begins_with("dish-")
		and id not in ["landmark", "rice", "skewers"]
		and not id.is_valid_int()
	):
		model.scale = Vector3.ONE * (2.7 if id == "tulips" else 1.39)
	var img = TextureRect.new()
	panel.add_child(img)
	img.texture = view.get_texture()
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.position = Vector2(32, 136)
	img.size = Vector2(256, 133)
