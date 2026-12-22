extends SceneTree
## Exercise the real menu, session timers and scene transitions without writing a profile.
const Tour = preload("res://game/tour.gd")
const Pet = preload("res://game/pet.gd")


func _initialize():
	run.call_deferred()


func run():
	seed(842)
	var game = load("res://main.tscn").instantiate()
	game.tour = Tour.new("")
	game.tour.rng.seed = 524
	game.travel.tour = game.tour
	root.add_child(game)
	var net = game.net
	net.persist = false
	press(game.ui, "Wardrobe")
	assert(game.wardrobe.owned and game.wardrobe.filtered().is_empty())
	press(game.overlay, "Cancel")
	press(game.ui, "World Tour")
	press(game.overlay, "Back")
	assert(game.screen == "home" and not game.overlay)
	press(game.ui, "World Tour")
	press(game.overlay, "Save %d" % game.saves.active)
	assert(game.screen == "tour" and not game.overlay)
	press(game.ui, "Esc")
	press(game.overlay, "Chapters")
	press(game.overlay, "Back")
	press(game.overlay, "Back")
	press(game.ui, "Goals and rewards")
	press(game.overlay, "Try outfit")
	assert(not game.tour.can_wear(game.wardrobe.look))
	press(game.overlay, "End preview")
	assert(game.wardrobe.look == game.tour.profile.look)
	press(game.overlay, "Cancel")
	check_pins(game.travel.globe)
	check_travel(game.travel.globe)
	press(game.ui, "Find country")
	game.search_country.text = "NL"
	game.search_country.text_changed.emit("NL")
	game.search_country.text_submitted.emit("NL")
	assert(game.travel.code == "NL")
	assert(not game.travel.globe.travel and not game.tour.profile.records)
	press(game.ui, "Find country")
	press(game.overlay, "Next stop")
	assert(game.travel.code == "MY")
	press(game.ui, "Start race")
	assert(net.s.phase == "roll" and net.s.players[1].bot)
	var first_layout = net.s.layout_seed
	var race = net.race
	race.s.turn = 1
	race.player().pos = race.s.length
	race.s.level = 3
	race.s.phase = "reveal"
	race.s.correct = 0
	race.s.chosen = 0
	net.publish()
	net.advance = .001
	press(game.ui, "Esc")
	press(game.overlay, "Leave game")
	await process_frame
	await process_frame
	assert(game.overlay and net.s.phase == "reveal" and net.advance == .001)
	press(game.overlay, "Stay")
	press(game.overlay, "Back to game")
	await process_frame
	await process_frame
	assert(net.s.phase == "over" and not game.tour.profile.checkpoint)
	assert(not game.tour.profile.records and not game.tour.summary.won)
	press(game.ui, "Retry")
	assert(net.s.phase == "roll" and net.s.tour.code == "MY" and net.s.round == 1)
	assert(net.s.layout_seed != first_layout and not game.tour.summary)
	press(game.ui, "Roll dice")
	var layout = net.s.tiles.duplicate()
	var resumed = false
	for ticks in 600:
		await process_frame
		var s = net.s
		if net.advance > 0:
			net.advance = .001
			continue
		match s.phase:
			"roll":
				if not resumed and s.round == 2:
					press(game.ui, "Esc")
					press(game.overlay, "Leave game")
					press(game.overlay, "Leave")
					assert(game.screen == "tour")
					press(game.ui, "Find country")
					game.search_country.text = "NL"
					game.search_country.text_changed.emit("NL")
					game.search_country.text_submitted.emit("NL")
					assert(game.travel.code == "MY" and not game.travel.globe.travel)
					press(game.overlay, "Show next stop")
					assert(game.travel.code == "MY")
					press(game.ui, "Goals and rewards")
					press(game.overlay, "Back")
					press(game.travel.ticket, "New game")
					assert(game.tour.profile.checkpoint.round == 2)
					game.dismiss()
					press(game.travel.ticket, "Resume")
					assert(net.s.tiles == layout and net.s.round == 2)
					resumed = true
				net.command("roll")
			"question":
				assert(s.turn == 0 and net.time_left_ms() > 0)
				net.command("answer", s.options.find(net.race.answer))
			"reveal":
				net.command("next")
			"over":
				assert(resumed and game.tour.stars("MY") == [true, true, true])
				assert(game.tour.summary.rewards == [0, 1, 2])
				press(game.ui, "Try outfit")
				assert(game.wardrobe.look == ["MY", "MY", "MY"])
				press(game.overlay, "Cancel")
				press(game.ui, "Continue travelling")
				assert(game.screen == "tour" and not game.overlay)
				assert(game.travel.code == "SG")
				assert(game.tour.star_count() == 3)
				game.travel.select("MY")
				press(game.ui, "Goals and rewards")
				press(game.overlay, "Try outfit")
				assert(game.wardrobe.look == ["MY", "MY", "MY"])
				check_traveller_card(game)
				check_finish_choices(game)
				await check_region_unlock(game)
				press(game.ui, "Esc")
				press(game.overlay, "My collection")
				press(game.ui, "Trophy case")
				press(game.overlay, "Remove medal")
				assert(game.tour.profile.gear == 0)
				press(game.ui, ">")  # The first souvenir is now on the second shelf.
				press(game.ui, "Malaysia")
				press(game.overlay, "Close")
				game.tour.profile.xp = 60
				press(game.ui, "Gear   •   Classic")
				game.travel.equip(1)
				press(game.ui, "My traveller   •   Jia Ren")
				var w = game.wardrobe
				assert(w.owned and "NL" not in w.filtered())
				press(game.overlay, "Show locked")
				w.select("NL")
				assert(not game.tour.can_wear(w.look))
				press(game.overlay, "End preview")
				press(game.overlay, "Save traveller")
				assert(game.tour.profile.look == ["", "", ""])
				press(game.ui, "My traveller   •   Jia Ren")
				w.change_pet(1)
				w.nickname.text = "Mochi"
				press(game.overlay, "Shoes")
				w.search.text = "slippers"
				w.search.text_changed.emit("slippers")
				assert("MY" in w.filtered())
				w.select("MY")
				press(game.overlay, "Show locked")
				w.select("NL")
				press(game.overlay, "End preview")
				assert(w.look == ["MY", "", ""])
				press(game.overlay, "Save traveller")
				press(game.ui, "Home")
				press(game.ui, "Multiplayer")
				press(game.overlay, "Play on one PC")
				assert(net.s.players[0].gear == 1 and not net.race.tour)
				assert(
					net.s.players[0].look == ["MY", "", ""] and net.s.players[0].nickname == "Mochi"
				)
				assert(net.s.players[0].avatar == 1 and net.s.players[1].avatar != 1)
				net.command("country", 3)
				assert(net.s.country == 3 and not game.tour.profile.records.has("NL"))
				print(
					"Tour UI passed. Search, resume, rivals, souvenirs, gear and unrestricted local play."
				)
				quit()
				return
	printerr("Tour did not finish")
	quit(1)


func check_restart(game):
	var previous = game.net.s
	var stars = game.tour.star_count()
	press(game.ui, "Esc")
	press(game.overlay, "Leave game")
	press(game.overlay, "Leave")
	press(game.travel.ticket, "New game")
	assert(game.tour.profile.checkpoint.layout_seed == previous.layout_seed)
	press(game.overlay, "Start new game")
	var fresh = game.net.s
	assert(fresh.tour.code == previous.tour.code and fresh.tour.cup == previous.tour.cup)
	assert(fresh.layout_seed != previous.layout_seed and fresh.round == 1)
	assert(fresh.players[0].total == 0 and game.tour.star_count() == stars)


func check_region_unlock(game):
	game.travel.select("MY")
	game.travel.select("JP")
	assert(game.overlay and game.travel.code == "MY")
	press(game.overlay, "Back")
	for code in game.tour.routes[0]:
		if not game.tour.profile.records.has(code):
			game.tour.profile.win_order.append(code)
			game.tour.profile.records[code] = {
				"stars": [true, false, false], "accuracy": 50, "wins": 1
			}
	game.travel.open("MY")
	assert(not game.tour.can_visit("JP"))
	press(game.ui, "Race in the Southeast Asia Cup")
	check_restart(game)
	var race = game.net.race
	assert(race.s.tour.cup == 0 and race.s.players.size() == 3)
	var events = race.s.tour.events
	var stars = game.tour.star_count()
	for i in 3:
		var pos = events.keys()[i]
		race.s.turn = 0
		race.player().pos = pos
		race.s.phase = "moving" if i == 0 else "bonus"
		race.landed()
		game.net.publish()
		assert(game.s.phase == "event")
		var event = game.ui.find_child("CupEvent", true, false)
		assert(event.code == events[pos])
		if i == 2:
			press(event, "Pass")
		else:
			press(event, "Play event")
			press(game.ui, "Esc")
			var frozen = game.net.match_time_ms()
			await process_frame
			await process_frame
			assert(game.net.match_time_ms() == frozen and game.s.phase == "event")
			press(game.overlay, "Back to game")
			assert(event.is_visible_in_tree() and not event.puzzle.finished)
			if i == 0:
				event.puzzle.opens = game.net.match_time_ms()
				event.tick(event.puzzle.opens)
				for tile in event.puzzle.answer:
					event.tiles[tile].pressed.emit()
				press(event, "Check")
				assert(event.puzzle.won)
			else:
				event.tick(event.puzzle.deadline)
				assert(not event.puzzle.won)
			press(event, "Continue")
		assert(not game.overlay and game.tour.star_count() == stars)
		assert(race.s.players[0].pos == pos + (3 if i == 0 else 0))
		assert(race.s.phase == ("bonus" if i == 0 else "roll"))
		game.net.advance = 0
	race.s.turn = 0
	race.player().pos = race.s.length
	race.s.chosen = 0
	race.s.correct = 0
	race.finish_reveal()
	game.net.publish()
	assert(game.tour.summary.next == "East Asia unlocked")
	press(game.ui, "View medal")
	press(game.overlay, "Wear medal")
	assert(game.tour.profile.gear == Tour.Cup.FIRST_MEDAL and game.net.gear == Tour.Cup.FIRST_MEDAL)
	press(game.ui, "World Tour")
	assert(game.travel.code == "JP" and game.tour.can_visit("KR"))
	assert(not game.tour.can_visit("AU"))


func check_finish_choices(game):
	for attempt in 3:
		game.travel.select("SG")
		game.travel.launch()
		if attempt == 1:
			check_restart(game)
		var race = game.net.race
		if attempt == 2:
			# An earlier streak still qualifies after a miss resets the active streak.
			race.s.tour.best_streak = 3
			race.s.tour.streak = 0
			game.net.publish()
			var labels = game.ui.find_children("*", "Label", true, false)
			assert(labels.any(func(l): return l.text == "Streak complete! Win for the star"))
		race.player().pos = race.s.length
		race.player().total = 4
		race.player().right = 3 if attempt == 2 else 2
		race.s.phase = "moving"
		race.landed()
		race.resolve_answer(race.s.options.find(race.answer))
		race.finish_reveal()
		game.net.publish()
		assert(game.tour.summary.rewards == [[0, 1], [], [2]][attempt])
		assert(game.tour.stars("SG") == [true, true, attempt == 2])
		press(game.ui, "World Tour" if attempt == 1 else "Continue travelling")
		assert(game.screen == "tour" and not game.overlay)


func check_traveller_card(game):
	game.wardrobe.change_pet(1)
	press(game.overlay, "Save traveller")
	var ticket = game.travel.wardrobe_button
	var pets = ticket.find_children("*", "Node3D", true, false).filter(
		func(node): return node is Pet
	)
	assert(pets.size() == 1)
	var cees = pets[0]
	assert(cees.kind == Pet.Kind.BEAR and cees.headwear.visible)
	assert(not cees.collar.visible and not cees.feet[0].get_child(0).visible)
	var card = cees.get_viewport().get_parent()
	var image = card.find_children("*", "TextureRect", false, false)[0]
	assert(card is Button and image.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	assert(image.texture == cees.get_viewport().get_texture())
	card.pressed.emit()
	assert(game.wardrobe.avatar == Pet.Kind.BEAR)
	game.wardrobe.clear()
	game.wardrobe.change_pet(-1)
	press(game.overlay, "Save traveller")
	assert(game.travel.wardrobe_button.find_children("*", "SubViewport", true, false).is_empty())


func press(parent, caption):
	for b in parent.find_children("*", "Button", true, false):
		if (
			b.is_visible_in_tree()
			and not b.disabled
			and caption in [b.text.strip_edges(), b.accessibility_name]
		):
			b.pressed.emit()
			return
	printerr("Missing button ", caption)
	quit(1)


func check_pins(globe):
	var hit = []
	var click = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = globe.size * .5
	# Keep this test independent of the travel animation and destination ticket.
	var select = globe.selected.get_connections()[0].callable
	globe.selected.disconnect(select)
	var record = func(code): hit.append(code)
	globe.selected.connect(record)
	for code in globe.tour.codes:
		globe.fly(code, false)
		hit.clear()
		click.pressed = true
		globe._gui_input(click)
		click.pressed = false
		globe._gui_input(click)
		assert(hit == [code], code + " pin selected " + str(hit))
	globe.selected.disconnect(record)
	globe.selected.connect(select)
	globe.fly("MY", false)


func check_travel(globe):
	var tour = globe.tour
	var look = tour.profile.look
	tour.profile.look = ["TH", "MY", "MY"]
	globe.cam.size = .57
	for pair in ["MYTH", "THMY", "MYSG", "NLBE", "BENL", "USCA"]:
		var start = pair.left(2)
		var finish = pair.right(2)
		globe.fly(start, false)
		var at = globe.pin.position
		globe.fly(finish)
		assert(globe.walker and globe.walker.kind == tour.profile.avatar)
		assert(globe.walker.hem and globe.walker.headwear)
		assert(globe.route_position(0.).distance_to(at) < .001)
		globe.travel.custom_step(.87)
		assert(globe.walker.visible and not globe.plane.visible)
		assert(globe.route_position(1.).distance_to(globe.destination) < .001)
		globe.travel.custom_step(3.)
		assert(not globe.walker and globe.pin.visible)
		assert(is_equal_approx(globe.cam.size, .57))
	tour.profile.look = look

	# Test westbound, trans-Pacific, polar and short island flights.
	for pair in ["MYJP", "JPNL", "FJWS", "USIN", "MYSK", "MYID"]:
		globe.fly(pair.left(2), false)
		var at = globe.pin.position
		globe.longitude += .8
		globe.rotate_map()
		globe.fly(pair.right(2))
		assert(not globe.walker and globe.pin.position.is_equal_approx(at))
		assert(globe.route_position(0.).distance_to(at) < .001)
		assert(globe.route_position(1.).distance_to(globe.destination) < .001)
		globe.travel.custom_step(1.)
		assert(globe.plane.visible and globe.plane.position.z > 0.)
		assert(globe.plane.position.length() > 1.)
		globe.travel.custom_step(3.)
		assert(not globe.travel and not globe.plane.visible and globe.pin.visible)
		assert((globe.planet.basis * globe.pin.position).distance_to(Vector3.BACK) < .001)

	globe.fly("MY", false)
	globe.fly("MY")
	assert(not globe.travel)
	globe.fly("TH")
	globe.travel.custom_step(.8)
	globe.fly("JP")
	assert(not globe.walker and globe.origin.is_equal_approx(globe.surface(globe.centres.TH)))
	globe.travel.custom_step(1.)
	var drag = InputEventMouseMotion.new()
	drag.relative = Vector2(35, 0)
	globe.down = true
	globe._gui_input(drag)
	globe.down = false
	assert(not globe.travel and not globe.plane.visible and globe.pin.visible)
	assert(globe.dots.all(func(dot): return not dot.visible))
	globe.cam.size = globe.SIZE
	globe.fly("MY", false)
