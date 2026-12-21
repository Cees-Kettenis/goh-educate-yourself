extends SceneTree
const Pet = preload("res://game/pet.gd")


## Smoke-test the actual interface, including starting a second game.
func _initialize():
	run.call_deferred()


func run():
	seed(924)
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	var net = game.net
	net.persist = false
	game.help()
	press(game.overlay, "Credits")
	press(game.overlay, "Back")
	press(game.overlay, "Got it")
	press(game.overlay, "Back")
	press(game.ui, "Multiplayer")
	press(game.overlay, "Join LAN")
	assert(game.screen == "browse" and not game.overlay)
	press(game.ui, "Back")
	press(game.ui, "Multiplayer")
	press(game.overlay, "Play on one PC")
	press(game.ui, "Change")
	press(game.overlay, "Africa")
	assert(game.matches.size() >= 54)
	game.search_country.text = "nether"
	game.search_country.text_changed.emit("nether")
	assert(game.matches == [3])
	game.search_country.text_submitted.emit("nether")
	assert(game.s.country == 3)
	press(game.ui, "50 spaces")
	for i in 4:
		press(game.ui, "+  Add player")
	assert(game.s.players.size() == 6)
	game.pick(5)
	game.dismiss()
	press(game.ui, "Start game")
	for i in 6:
		assert(game.s.phase == "order" and game.s.turn == i)
		press(game.ui, "Roll for order")
		assert(net.advance > 0)
		net.advance = 0.001
		await process_frame
		await process_frame
	assert(game.s.phase == "roll" and game.s.round == 1)
	var wheel = InputEventMouseButton.new()
	wheel.pressed = true
	wheel.position = Vector2(720, 450)
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	root.push_input(wheel, true)
	assert(game.world.follow_width < game.world.FOLLOW_WIDTH)
	var minus = InputEventKey.new()
	minus.pressed = true
	minus.keycode = KEY_MINUS
	root.push_input(minus, true)
	assert(is_equal_approx(game.world.follow_width, game.world.FOLLOW_WIDTH))
	var buttons = game.ui.find_children("*", "Button", true, false)
	assert(
		(
			buttons.size() == 2
			and buttons.all(func(b): return b.text.strip_edges() in ["Roll dice", "Esc"])
		)
	)
	key(KEY_ESCAPE)
	assert(game.overlay and not game.ui.visible)
	root.push_input(wheel, true)
	key(KEY_M)
	assert(
		game.world.following and is_equal_approx(game.world.follow_width, game.world.FOLLOW_WIDTH)
	)
	press(game.overlay, "Music on")
	press(game.overlay, "Effects on")
	assert(not game.audio.effects_on and not game.audio.music_on)
	press(game.overlay, "Music off")
	press(game.overlay, "Effects off")
	press(game.overlay, "How to play")
	key(KEY_ESCAPE)
	press(game.overlay, "Passport  %d/12" % game.collected().size())
	press(game.overlay, "Close")
	press(game.overlay, "Leave game")
	press(game.overlay, "Stay")
	key(KEY_ESCAPE)
	assert(not game.overlay and game.ui.visible)
	press(game.ui, "Esc")
	press(game.overlay, "Full map")
	assert(not game.world.following and not game.overlay)
	key(KEY_ESCAPE)
	press(game.overlay, "Follow")
	assert(game.world.following)
	key(KEY_M)
	assert(not game.world.following)
	key(KEY_M)
	assert(game.world.following)
	# A player can inspect any kind of space from the full map without taking an action.
	key(KEY_M)
	await game.world.camera_move.finished
	for special in ["Shield", "Lucky", "Passport"]:
		var index = game.s.specials.find(special)
		var motion = InputEventMouseMotion.new()
		motion.position = game.world.cam.unproject_position(game.world.spots[index])
		root.push_input(motion, true)
		game.update_space_tip(0.3)
		assert(game.hovered_space == index and game.space_tip != null)
		var lines = game.space_tip.find_children("*", "Label", true, false)
		assert(lines.any(func(l): return l.text == game.space_effect(index)))
		assert(lines.any(func(l): return l.text == game.miss_rule(index)))
	key(KEY_M)
	var setback = false
	var plays = 0
	for turn in 400:
		await process_frame
		match game.s.phase:
			"roll":
				var seat = plays % 6
				assert(
					game.s.turn == game.s.order[seat] and game.s.round == 1 + floori(plays / 6.0)
				)
				var announcement = "Turn %d" % game.s.round
				var labels = game.ui.find_children("*", "Label", true, false)
				assert(labels.any(func(label): return label.text == announcement) == (seat == 0))
				plays += 1
				var sides = game.s.players[game.s.turn].next_sides
				press(game.ui, "Roll  1 – %d" % sides if sides < 6 else "Roll dice")
			"moving", "bonus", "setback":
				if game.s.phase == "setback":
					setback = true
				if plays == 1 and game.s.phase == "moving":
					key(KEY_ESCAPE)
					var step = game.world.movement.get_total_elapsed_time()
					var advance = net.advance
					await process_frame
					await process_frame
					assert(
						(
							net.advance == advance
							and game.world.movement.get_total_elapsed_time() == step
						)
					)
					key(KEY_ESCAPE)
				net.advance = 0.00001
			"question":
				if plays == 1:
					var deadline = net.phase_end_ms
					key(KEY_ESCAPE)
					assert(game.menu_clock and game.menu_clock.text.contains("s left"))
					var actions = game.overlay.find_children("*", "Button", true, false)
					assert(
						actions.any(func(b): return b.text.begins_with("Passport") and b.disabled)
					)
					var remaining = net.time_left_ms()
					press(game.overlay, "How to play")
					OS.delay_msec(25)
					await process_frame
					assert(net.time_left_ms() == remaining)
					key(KEY_ESCAPE)
					net.command("answer", 0)
					assert(game.s.phase == "question")
					net.publish()
					assert(game.overlay and not game.ui.visible and net.phase_end_ms == deadline)
					key(KEY_ESCAPE)
					assert(game.ui.visible and not game.overlay and net.phase_end_ms == deadline)
				var pawn = game.world.pawns[game.s.turn]
				assert(pawn.mood == Pet.Mood.THINKING and pawn.chin_paw.visible)
				assert(pawn.cap.get_parent() == pawn.head)
				assert(pawn.cap.visible == game.s.players[game.s.turn].cap)
				assert(
					(
						game.ui.find_children("*", "SubViewport", true, false).size()
						== (
							1
							if (
								game.s.picture.is_empty()
								or game.s.picture == "coast"
								or game.s.picture.begins_with("sound-")
								or game.s.picture.begins_with("item-")
								or game.s.picture.begins_with("flag-")
							)
							else 2
						)
					)
				)
				var answer = game.s.options.find(net.race.answer)
				var at_end = game.s.players[game.s.turn].pos == game.s.length
				var miss = (at_end and not setback) or game.missed.size() < 2
				net.command("answer", (answer + 1) % 4 if miss else answer)
			"reveal":
				var expected = Pet.Mood.HAPPY if game.s.chosen == game.s.correct else Pet.Mood.SAD
				assert(game.world.pawns[game.s.turn].mood == expected)
				assert(not game.world.pawns[game.s.turn].chin_paw.visible)
				assert(game.world.pawns[game.s.turn].cap.visible == game.s.players[game.s.turn].cap)
				var failed_final = (
					game.s.players[game.s.turn].pos == game.s.length
					and game.s.chosen != game.s.correct
				)
				press(game.ui, "Roll 2 dice" if failed_final else "Continue")
				if failed_final:
					assert(game.s.phase == "setback" and game.world.dice.get_child_count() == 2)
			"over":
				assert(setback and game.missed.size() == 3 and plays == game.s.round * 6)
				press(game.ui, "Review misses")
				press(game.overlay, "Next")
				press(game.overlay, "Close")
				press(game.ui, "Play again")
				assert(game.s.phase == "lobby")
				press(game.ui, "Back")
				assert(game.screen == "home")
				check_lan_menu(game)
				print("Completed a six-player game, reviewed missed answers and checked LAN menus.")
				quit()
				return
	printerr("Local match did not finish")
	quit(1)


func check_lan_menu(game):
	var net = game.net
	net.host(false)
	net.command("start")
	var race = net.race
	net.mode = "guest"
	key(KEY_ESCAPE)
	press(game.overlay, "Leave game")
	var confirm = game.overlay
	race.player().pos = 1
	race.s.specials[1] = ""
	race.ask(0)
	net.sync(net.PROTOCOL, race.s.duplicate(true), 12000)
	game.update_menu_clock()
	assert(game.overlay == confirm and not game.ui.visible)
	assert(game.menu_clock.text.contains("LAN") and net.paused_at < 0)
	press(game.overlay, "Stay")
	race.resolve_answer(-1)
	net.sync(net.PROTOCOL, race.s.duplicate(true), 5000)
	assert(game.overlay and not game.ui.visible)
	key(KEY_ESCAPE)
	assert(game.ui.visible and game.s.phase == "reveal")
	net.close()


func key(code):
	var event = InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


func press(parent, caption):
	for b in parent.find_children("*", "Button", true, false):
		if not b.disabled and b.text.strip_edges() == caption:
			b.pressed.emit()
			return
	printerr("Missing button ", caption)
	quit(1)
