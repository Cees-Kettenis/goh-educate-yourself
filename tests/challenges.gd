extends SceneTree
const Tour = preload("res://game/tour.gd")
const Puzzle = Tour.Challenge
const Race = preload("res://game/race.gd")


func _initialize():
	seed(407)
	var tour = Tour.new("")
	var titles = []
	var prompts = []
	var kinds = {}
	var puzzles = []
	assert(Puzzle.catalog.size() == tour.codes.size())
	for code in tour.codes:
		var item = Puzzle.catalog[code]
		assert(item.title and item.title not in titles, code)
		assert(item.prompt and item.prompt not in prompts, code)
		titles.append(item.title)
		prompts.append(item.prompt)
		kinds[item.kind] = true
		var content = item.get("tiles", item.get("path", item.get("pairs", item.get("items"))))
		assert(content and content not in puzzles, code)
		puzzles.append(content)
		for attempt in 12:
			var p = Puzzle.new(code)
			validate(p)
			p.begin(100)
			assert(p.deadline - p.opens == 15000)
			if p.memory():
				p.choose(p.answer[0], p.opens - 1)
				assert(not p.selected)
			p.choose(p.answer[0], p.opens)
			p.choose(p.answer[0], p.opens)
			assert(p.selected.is_empty())
			p.check(p.opens)
			assert(not p.finished)
			var taps = p.answer.duplicate()
			if attempt == 0:
				if p.ordered:
					taps.reverse()
				else:
					for j in p.choices.size():
						if j not in taps:
							taps[0] = j
							break
			elif not p.ordered:
				taps.reverse()
			for i in taps:
				p.choose(i, p.opens)
			p.check(p.deadline if attempt == 1 else p.deadline - 1)
			assert(p.finished and p.won == (attempt >= 2), code)
			assert(p.solution().length() > 0)
	assert(kinds.size() == Puzzle.RULES.size() and tour.profile.xp == 0)
	cup_events()
	print(
		"Passed 197 unique country puzzles across all ten types, including incorrect answers, timeouts and regional cup events."
	)
	quit()


func validate(p):
	var kind = p.item.kind
	for i in p.answer:
		assert(i >= 0 and i < p.choices.size() and p.answer.count(i) == 1, p.code)
	for tile in p.choices:
		assert(p.choices.count(tile) == 1, p.code)
	assert(p.choices.size() <= 6 or kind in ["mirror", "trail"], p.code)
	var sequence = p.answer.map(func(i): return p.choices[i])
	match kind:
		"order", "spell":
			assert(sequence == p.item.items)
			if p.item.has("solution"):
				assert("".join(sequence) == p.item.solution.replace(" ", ""))
		"pick":
			assert(sequence == p.item.items)
		"trail":
			var prev = int(p.item.path[0])
			assert(prev not in p.answer and prev >= 0 and prev < 9)
			for i in p.answer:
				assert(absi(prev - i) == 3 or (absi(prev - i) == 1 and prev / 3 == i / 3), p.code)
				prev = i
		"mirror":
			assert(p.pattern.size() == p.answer.size())
			for i in p.answer:
				assert(i + 2 - 2 * (i % 3) in p.pattern, p.code)
		"count":
			var values = p.choices.map(func(c): return int(c.get_slice("•", 1)))
			var target = values[p.answer[0]] + values[p.answer[1]]
			assert(" %d " % target in p.hint)
			for i in values.size():
				for j in i:
					assert((values[i] + values[j] == target) == (i in p.answer and j in p.answer))
		"match":
			for i in sequence.size():
				assert(p.item.pairs[p.clues[i]] == sequence[i])
		"queue":
			for i in 2:
				var a = sequence[i]
				var b = sequence[i + 1]
				assert(a + " before " + b in p.hint or b + " after " + a in p.hint)
		"echo", "reverse":
			if kind == "reverse":
				sequence.reverse()
			assert(sequence == p.preview() and sequence.size() == 4)
		_:
			assert(false, "Missing puzzle type " + kind)


func cup_events():
	var path = "user://puzzle-test-%d.cfg" % OS.get_process_id()
	var tour = Tour.new(path)
	tour.profile.origin = "MY"
	for code in tour.codes:
		tour.profile.records[code] = {"stars": [true, false, false], "accuracy": 40, "wins": 1}
	tour.profile.records.MY.stars = [true, true, true]
	tour.profile.look = ["MY", "MY", "MY"]
	for region in tour.routes.size():
		var cup = Race.new()
		assert(tour.start(cup, "MY", region))
		var events = cup.s.tour.events
		assert(events.size() == 4 and cup.s.specials.count("Event") == 4)
		var restored = Tour.new(path)
		var race = Race.new()
		assert(restored.resume(race))
		assert(race.s.tour.events == events and cup.s.specials == race.s.specials)
		for pos in events:
			var c = events[pos]
			assert(c in tour.routes[region] and events.values().count(c) == 1)
			assert(pos > 0 and pos < race.s.length and race.s.specials[pos] == "Event")
			for won in [true, false]:
				race.s.turn = 0
				race.s.phase = "moving"
				race.player().pos = pos
				race.landed()
				assert(race.s.phase == "event" and not race.act(1, "roll", 0, false))
				race.finish_event(won)
				assert(race.s.players[0].pos == mini(pos + (3 if won else 0), race.s.length))
				assert(race.s.players[0].next_sides == 6 and race.s.players[0].total == 0)
				assert(race.s.phase == ("bonus" if won else "roll"))
				if won:
					race.landed()
					if pos + 3 >= race.s.length:
						assert(race.s.phase == "question" and race.s.level == 3)
					else:
						assert(race.s.phase == "roll")
		assert(restored.star_count() == 199 and restored.profile.look == ["MY", "MY", "MY"])
		tour.profile.cups[tour.chapters[region]] = true
	var final = Race.new()
	assert(tour.start(final, "MY", tour.routes.size()))
	assert(not final.s.specials.has("Event"))
	for suffix in ["", ".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
