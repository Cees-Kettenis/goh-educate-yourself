extends SceneTree
const Session = preload("res://game/session.gd")
const Tour = preload("res://game/tour.gd")
const Race = Session.Race


func _initialize():
	run.call_deferred()


func run():
	seed(48371)
	check_cast()
	check_party()
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.net.persist = false
	scene.tour = Tour.new("")
	scene.travel.tour = scene.tour
	scene.travel.open("MY")
	scene.travel.launch()
	var net = scene.net
	var race = net.race
	var s = race.s
	assert(scene.passport.get_value("postcards", "Malaysia", []).size() >= 1)
	assert(race.deck.seen.is_empty())
	race.player().pos = 5
	s.specials[8] = ""
	s.specials[10] = ""
	net.publish()
	assert(Race.can_branch(s))
	scene.trips.branches()
	scene.trips.take_path(5)
	assert(s.phase == "moving" and race.player().pos == 10)
	await scene.world.movement.finished
	while s.phase == "moving":
		await process_frame
	assert(s.phase == "question" and s.level == 2 and not scene.world.aircraft.visible)
	var deadline = net.phase_end_ms
	net.command("help")
	assert(net.phase_end_ms == deadline and s.hidden.size() == 2)
	var correct = s.options.find(race.answer)
	assert(correct not in s.hidden)
	net.command("answer", s.hidden.front())
	assert(s.phase == "question")
	net.command("answer", correct)
	assert(s.bonus == 4 and Race.can_risk(s))
	net.command("risk")
	assert(s.level == 3 and s.stake == 4 and s.hidden.is_empty())
	net.command("help")
	assert(s.hidden.is_empty())
	net.command("answer", (s.options.find(race.answer) + 1) % 4)
	assert(not race.player().cap and race.player().next_sides == 6 and s.bonus == 0)
	net.command("next")
	assert(s.turn == 1 and s.stake == 0)
	net.advance = 0
	race.pass_turn()
	assert(not Race.can_branch(s))
	assert(scene.tour.profile.checkpoint.players[0].risk_used)
	scene.travel.collection()
	scene.travel.room()
	for button in scene.ui.find_children("*", "Button", true, false):
		if button.text == "Postcards":
			button.pressed.emit()
	assert(scene.overlay)
	scene.dismiss()
	scene.home()
	await process_frame
	print(
		"Traveller migration, bonus choices, shared answers, clock, discovery album and shortcut flight passed."
	)
	quit()


func check_cast():
	var t = Tour.new("")
	var r = Race.new()
	assert(t.start(r, "MY"))
	t.profile.avatar = 6
	t.profile.checkpoint.players[0].avatar = 6
	t.profile.checkpoint.players[1].avatar = 7
	t.path = "user://old-cast-%s.cfg" % OS.get_process_id()
	t.save()
	var restored = Tour.new(t.path)
	assert(restored.profile.avatar == 0)
	assert(restored.resume(Race.new()))
	assert(restored.profile.checkpoint.players[1].avatar in Race.CAST)
	assert(restored.profile.checkpoint.players[1].avatar != restored.profile.avatar)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(t.path))
	var game = Race.new()
	for i in 6:
		assert(game.add(1))
	assert(not game.setup(1, "pick", 7, false))
	assert(game.setup(1, "pick", 9, false))
	assert(game.s.players[5].avatar == 0)
	game.start()
	game.s.phase = "roll"
	game.player().pos = 6
	game.s.specials[9] = ""
	game.s.specials[11] = ""
	assert(game.act(1, "route", 3, false))
	game.landed()
	assert(game.s.level == 0)
	game.resolve_answer(game.s.options.find(game.answer))
	assert(game.act(1, "risk", 0, false))
	game.resolve_answer(game.s.options.find(game.answer))
	assert(game.s.bonus == 2)


func check_party():
	for turn in 4:
		var r = Race.new()
		for id in [1, 2, 3]:
			assert(r.add(id))
		assert(r.setup(1, "party", 0, true))
		r.start()
		r.s.round = 2 + turn * 3
		r.ask(1)
		var correct = r.s.options.find(r.answer)
		var wrong = (correct + 1) % 4
		var players = r.s.participants.duplicate()
		assert(not r.act(1, "vote", 4 + correct, true))
		assert(not r.act(1, "help", 0, true))
		assert(r.act(2, "vote", 4 + correct, true))
		assert(not r.act(2, "vote", 4 + correct, true))
		assert(not r.s.has("correct") and not r.s.has("votes"))
		if 2 in players:
			assert(r.act(3, "vote", 8 + wrong, true))
		if turn == 3:
			r.expire_question()
		else:
			assert(r.act(1, "vote", wrong if turn == 1 else correct, true))
		assert(r.s.phase == "reveal")
		assert(r.s.players[1].points == 2 and r.s.players[2].points == 0)
		assert(r.player().points == (5 if turn in [0, 2] else 0))
		assert(r.s.players[1].total == 0)
