extends SceneTree
const Race = preload("res://game/race.gd")
const Atlas = preload("res://game/atlas.gd")


func _initialize():
	seed(184)
	for country in Race.COUNTRIES.size():
		for length in Race.LENGTHS:
			check_board(country, length)
			check_finish(country, length)
	for level in 4:
		check_answer(level, true, 1)
		check_answer(level, false, 1)
		check_answer(level, false, 3)
		check_answer(level, true, 4)
		check_answer(level, false, 4)
	check_cap()
	check_travel()
	check_final_turn()
	check_rematch()
	print("All race checks passed")
	quit()


func check_board(country, length):
	var r = Race.new()
	for j in Race.MAX_PLAYERS:
		assert(r.add(j + 1))
	assert(not r.add(9))
	assert(not r.act(1, "start", 0, true))
	assert(r.act(1, "country", country, true))
	assert(r.act(1, "length", length, true))
	assert(not r.act(2, "country", 0, true))
	assert(not r.act(2, "pick", 2, true))
	for j in range(2, 7):
		assert(r.act(j, "ready", 0, true))
	assert(r.act(1, "start", 0, true))
	assert(r.s.tiles.size() == length + 1)
	assert(
		(
			r.s.specials.size() == length + 1
			and r.s.specials[0] == "Gate"
			and r.s.specials[-1] == "Gate"
		)
	)
	for i in range(2, length):
		assert(r.s.specials[i] == "" or r.s.specials[i - 1] == "")
	for i in range(1, length):
		if r.s.specials[i] == "Shield":
			assert(r.s.tiles[i] > 0)
	for item in ["Shield", "Passport", "Lucky"]:
		assert(item in r.s.specials)
	for slot in r.s.players.size():
		assert(r.s.phase == "order" and r.s.turn == slot)
		assert(not r.act((slot + 1) % 6 + 1, "opening_roll", 0, true))
		assert(not r.act(slot + 1, "roll", 0, true))
		assert(r.act(slot + 1, "opening_roll", 0, true))
		assert(r.s.phase == "order_die" and r.s.die in range(1, 7))
		assert(not r.act(slot + 1, "opening_roll", 0, true))
		r.finish_opening_roll()
	assert(r.s.phase == "roll" and r.s.turn == r.s.order[0] and r.s.round == 1)
	for i in range(1, 6):
		assert(r.s.opening[r.s.order[i - 1]] >= r.s.opening[r.s.order[i]])
	for p in r.s.players:
		assert(p.pos == 0 and p.total == 0)
	for deck in r.deck.piles:
		assert(deck.size() >= 5)
		for row in deck:
			assert(row.size() in [9, 10])
			for i in range(2, 6):
				assert(row.count(row[i]) == 1)
	var atlas = Atlas.new(country)
	var pts = atlas.spaced_route(length, r.s.layout_seed)
	var unit = atlas.route_unit(pts, Atlas.board_factor(country))
	assert(unit > 0.04)
	for i in length:
		var forward = pts[i + 1] - pts[i]
		assert(forward.length() > unit * 2.3)
		if i:
			assert(forward.angle_to(pts[i] - pts[i - 1]) < deg_to_rad(70))
		for j in range(i + 2, length):
			var closest = Geometry3D.get_closest_points_between_segments(
				pts[i], pts[i + 1], pts[j], pts[j + 1]
			)
			assert(closest[0].distance_to(closest[1]) > unit * 2.3)
	for i in 360:
		assert(r.s.round == 1 + i / 6 and r.s.turn == r.s.order[i % 6])
		var p = r.player()
		var sides = p.next_sides
		assert(not r.act(p.id % 6 + 1, "roll", 0, true))
		assert(r.act(p.id, "roll", 0, true))
		assert(r.s.sides == sides and r.s.die > 0 and r.s.die <= sides)
		assert(p.next_sides == 6)
		r.landed()
		while r.s.phase == "question":
			assert(not r.s.has("correct"))
			assert(not r.act(p.id, "answer", -1, true))
			var choice = r.s.options.find(r.answer) if p.pos == length else i % 4
			assert(r.act(p.id, "answer", choice, true))
			assert(not r.act(p.id, "answer", 2, true))
			assert(r.act(p.id, "next", 0, true))
			if r.s.phase == "bonus":
				r.landed()
		if r.s.phase == "over":
			break
		assert(r.s.phase == "roll")
	assert(r.s.phase == "over" and r.player().pos == length)
	assert(r.act(1, "again", 0, true))
	assert(r.s.phase == "lobby" and not r.can_start(true))


func check_answer(level, right, pos):
	var r = Race.new()
	r.add(1)
	r.start()
	r.s.tiles[pos] = level
	r.s.specials[pos] = {1: "", 3: "Shield", 4: "Lucky"}[pos]
	r.move(pos, "moving")
	r.landed()
	var answer = r.s.options.find(r.answer)
	assert(r.act(1, "answer", answer if right else (answer + 1) % 4, false))
	var expected_sides = 6 if right or pos == 3 else [6, 5, 4, 3][level]
	assert(r.player().next_sides == expected_sides)
	assert(r.player().cap == (level == 3 and not right and pos != 3))
	assert(r.player().points == ([1, 3, 5, 8][level] if right else 0))
	assert(r.act(1, "next", 0, false))
	if right:
		assert(r.player().pos == pos + [1, 2, 4, 6][level] + (2 if pos == 4 else 0))
		r.landed()
	assert(r.s.phase == "roll")
	assert(r.act(1, "roll", 0, false))
	assert(r.s.sides == expected_sides and r.player().next_sides == 6)


func check_finish(country, length):
	var r = Race.new()
	r.add(1)
	r.add(2)
	r.s.country = country
	r.s.length = length
	r.start()
	fixed_opening(r, [6, 1])
	r.player().pos = length - 1
	assert(r.act(1, "roll", 0, true))
	r.landed()
	assert(r.s.phase == "question" and r.s.level == 3 and r.player().pos == length)
	var first = r.s.prompt
	assert(not r.act(2, "answer", r.s.options.find(r.answer), true))
	assert(r.act(1, "answer", (r.s.options.find(r.answer) + 1) % 4, true))
	assert(r.s.phase == "reveal" and r.s.bonus == 0 and r.player().next_sides == 6)
	assert(r.act(1, "next", 0, true))
	assert(r.s.phase == "setback" and r.s.setback_dice.size() == 2)
	assert(r.s.setback_dice.all(func(d): return d in range(1, 7)))
	assert(r.player().pos == length - (r.s.setback_dice[0] + r.s.setback_dice[1]))
	assert(not r.act(1, "next", 0, true))
	r.landed()
	assert(r.s.turn == 1 and r.s.phase == "roll")
	# A bonus crossing END must draw another top-tier card for the same player.
	r.s.tiles[length - 2] = 2
	r.move(length - 2, "moving")
	r.landed()
	assert(r.act(2, "answer", r.s.options.find(r.answer), true))
	assert(r.act(2, "next", 0, true))
	assert(r.s.phase == "bonus" and r.s.origin == length - 2)
	r.landed()
	assert(r.s.phase == "question" and r.s.turn == 1 and r.s.level == 3 and r.s.prompt != first)
	assert(r.act(2, "answer", r.s.options.find(r.answer), true))
	assert(
		(
			r.s.phase == "reveal"
			and r.s.bonus == 0
			and r.player().right == 2
			and r.player().points == 13
		)
	)
	assert(r.act(2, "next", 0, true))
	assert(r.s.phase == "over" and r.s.turn == 1)


func check_cap():
	var race = Race.new()
	race.add(1)
	race.start()
	race.s.specials[3] = ""
	race.s.specials[4] = "Shield"
	for i in 4:
		# A shield prevents new penalties but cannot remove an existing cap.
		var pos = [3, 4, 6, 8][i]
		race.s.tiles[pos] = [3, 1, 0, 2][i]
		assert(race.act(1, "roll", 0, false))
		race.player().pos = pos
		race.landed()
		var correct = race.s.options.find(race.answer)
		assert(race.act(1, "answer", correct if i == 2 else (correct + 1) % 4, false))
		assert(race.player().cap == (i < 2))
		if i == 1:
			assert(race.player().next_sides == 6)
		assert(race.act(1, "next", 0, false))
		if race.s.phase == "bonus":
			race.landed()
	race.player().cap = true
	race.start()
	assert(not race.player().cap)


func check_travel():
	for country in Race.COUNTRIES.size():
		var r = Race.new()
		r.add(1)
		r.s.country = country
		r.start()
		r.s.specials[5] = "Passport"
		r.s.specials[6] = ""
		r.s.specials[13] = ""
		r.s.specials[9] = "Lucky"
		r.s.tiles[5] = 0
		r.s.tiles[9] = 1
		r.move(5, "moving")
		r.landed()
		assert(r.s.stamp == -1)
		r.resolve_answer(r.s.options.find(r.answer))
		assert(r.deck.stamps[r.s.stamp].has("stamp"))
		assert(r.player().stamps == [r.s.stamp])
		r.finish_reveal()
		r.landed()
		assert(r.s.phase == "roll" and r.s.stamp == -1)
		r.move(3, "moving")
		r.landed()
		r.resolve_answer(r.s.options.find(r.answer))
		assert(r.s.bonus == 4)
		r.finish_reveal()
		r.landed()
		assert(r.player().pos == 13)
		r.move(r.s.length - 13, "moving")
		r.landed()
		assert(r.s.level == 3 and r.deck.unused[3].size() == Race.Deck.COUNTS[3] - 1)
		var first_prompt = r.s.prompt
		assert(not r.s.has("fact") and not r.s.has("correct"))
		r.resolve_answer(-1)
		assert(not r.s.fact.is_empty())
		r.finish_reveal()
		var penalty = r.s.setback_dice[0] + r.s.setback_dice[1]
		r.landed()
		assert(r.player().pos == r.s.length - penalty and r.player().cap)
		r.s.specials[r.s.length - 1] = "Passport"
		r.move(penalty - 1, "bonus")
		r.landed()
		assert(r.player().stamps.size() == 2 and r.s.stamp >= 0)
		r.move(1, "moving")
		r.landed()
		assert(
			(
				r.s.level == 3
				and r.s.prompt != first_prompt
				and r.deck.unused[3].size() == Race.Deck.COUNTS[3] - 2
			)
		)
		r.resolve_answer(r.s.options.find(r.answer))
		r.finish_reveal()
		assert(r.s.phase == "over")


func fixed_opening(r, rolls):
	for result in rolls:
		assert(r.act(r.player().id, "opening_roll", 0, true))
		r.s.die = result
		r.finish_opening_roll()


func check_final_turn():
	# The highest score outside the finishers never wins. A remaining
	# player may also fail at END and must complete the setback first.
	for later_score in [1, 3, 5]:
		var r = Race.new()
		for id in range(1, 5):
			r.add(id)
		r.start()
		fixed_opening(r, [3, 2, 6, 5])
		assert(r.s.order == [2, 3, 0, 1])
		var penalty = 0
		for slot in r.s.order:
			assert(r.s.turn == slot and r.s.phase == "roll" and r.s.round == 1)
			r.player().right = [1, 8, 3, 10][slot]
			r.player().points = [later_score, 18, 3, 14][slot]
			r.player().total = 10
			r.move(1 if slot == 3 else r.s.length, "moving")
			r.landed()
			r.resolve_answer(-1 if slot == 1 else r.s.options.find(r.answer))
			r.finish_reveal()
			if r.s.phase == "setback":
				penalty = (r.s.setback_dice[0] + r.s.setback_dice[1])
			if r.s.phase in ["bonus", "setback"]:
				r.landed()
		assert(r.s.phase == "over" and r.s.finishers == [2, 0])
		assert(r.s.turn == (2 if later_score < 3 else 0))
		assert(penalty >= 2 and penalty <= 12 and r.s.players[1].pos == r.s.length - penalty)


func check_rematch():
	var r = Race.new()
	r.add(1)
	r.add(2)
	assert(r.s.length == 50)
	var leaders = []
	for i in 16:
		var old = r.s.duplicate(true)
		r.start()
		if i:
			assert(
				(
					old.layout_seed != r.s.layout_seed
					and old.tiles != r.s.tiles
					and old.specials != r.s.specials
				)
			)
		assert(r.s.opening.is_empty() and r.s.finishers.is_empty())
		fixed_opening(r, [4, 4])
		if r.s.turn not in leaders:
			leaders.append(r.s.turn)
	assert(leaders.size() == 2)
