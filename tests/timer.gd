extends SceneTree
const Session = preload("res://game/session.gd")
var net = Session.new()


func _initialize():
	run.call_deferred()


func run():
	root.add_child(net)
	net.persist = false
	for pos in [1, 3, 50]:
		net.host(false)
		net.command("start")
		var race = net.race
		for result in [5, 1]:
			net.command("opening_roll")
			race.s.die = result
			net.advance = 0.001
			await process_frame
			await process_frame
		assert(net.s.phase == "roll" and net.s.order == [0, 1])
		race.s.specials[1] = ""
		race.s.specials[3] = "Shield"
		race.move(pos, "moving")
		race.landed()
		net.publish()
		var deadline = net.phase_end_ms
		assert(net.time_left_ms() > 14900 and net.time_left_ms() <= 15000)
		var correct = net.s.options.find(race.answer)
		net.publish()
		assert(deadline == net.phase_end_ms)
		# A correct click after the deadline must lose even before the next frame.
		net.phase_end_ms = Time.get_ticks_msec() - 1
		net.command("answer", correct)
		assert(net.s.phase == "reveal" and net.s.chosen == -1 and net.s.correct == correct)
		assert(net.s.bonus == 0 and race.player().pos == pos)
		assert(race.player().total == 1 and race.player().right == 0)
		assert(race.player().next_sides == (6 - net.s.level if pos == 1 else 6))
		assert(net.time_left_ms() > 4900 and net.time_left_ms() <= 5000)
		net.command("next")
		assert(net.s.phase == "reveal")
		net.phase_end_ms = Time.get_ticks_msec() - 1
		await process_frame
		await process_frame
		if pos == 50:
			assert(net.s.phase == "setback" and net.s.turn == 0 and net.advance > 0)
			var distance = net.s.setback_dice[0] + net.s.setback_dice[1]
			assert(distance >= 2 and distance <= 12 and race.player().pos == pos - distance)
			assert(net.advance >= net.Race.SETBACK_SECONDS + distance * net.Race.STEP_SECONDS)
			net.advance = 0.001
			await process_frame
			await process_frame
		assert(net.s.phase == "roll" and net.s.turn == 1 and net.phase_end_ms == 0)
		race.move(2, "moving")
		race.landed()
		net.publish()
		net.command("answer", net.s.options.find(race.answer))
		assert(net.s.phase == "reveal" and net.s.bonus > 0 and net.phase_end_ms == 0)
	print("Verified late answers, shield protection, automatic turn change and on-time answers.")
	quit()
