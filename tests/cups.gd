extends SceneTree
## Exercise every border, including the turn after arriving in a new country.
const Tour = preload("res://game/tour.gd")
const Race = preload("res://game/race.gd")
const World = preload("res://game/world.gd")
const Cup = Race.Cup


func _initialize():
	run.call_deferred()


func run():
	seed(8245)
	var world = World.new()
	root.add_child(world)
	var tour = Tour.new("")
	tour.profile.origin = "MY"
	tour.rng.seed = 87
	for code in tour.codes:
		tour.profile.records[code] = {"accuracy": 50, "stars": [true, false, false], "wins": 1}
	var countries = []
	assert(tour.routes.size() == Cup.ENAMEL.size())
	for region in tour.routes.size():
		var race = Race.new()
		assert(tour.start(race, "MY", region))
		var state = race.s
		assert(state.length == maxi(70, 7 * tour.routes[region].size()))
		assert(state.specials.count("Event") == 4)
		world.board(state)
		assert(world.spots.size() == state.length + 1 and world.stops.size() == world.spots.size())
		assert(world.sections.size() == tour.routes[region].size())
		var last = 0
		for leg in state.tour.legs:
			assert(leg.first == last + 1 and leg.last - leg.first >= 6)
			last = leg.last
			assert(leg.code not in countries)
			countries.append(leg.code)
			var idx = tour.codes.find(leg.code)
			for pos in range(leg.first, leg.last + 1):
				assert(Cup.country(state, pos) == idx)
				assert(world.spots[pos].distance_to(world.spots[pos - 1]) > 1.25, leg.code)
				if state.specials[pos] == "Event":
					assert(state.tour.events[pos] == leg.code)
			# The first numbered space of a section always takes a normal card.
			race.move(leg.first - race.player().pos, "moving")
			assert(Cup.flight_time(state) == (0. if leg.first == 1 else Cup.FLIGHT_SECONDS))
			race.landed()
			world.place(state)
			assert(
				world.atlas.index == idx and state.country == idx and state.tour.code == leg.code
			)
			assert(world.scenery.houses_built == 0)
			assert(state.phase == "question" and not state.general)
			var expected = Race.Deck.new(Race.COUNTRIES[idx], false)
			assert(tour.question in expected.piles[state.level])
			assert(race.deck.stamps == expected.stamps)
			race.resolve_answer(-1)
			assert(state.tour.mistakes.back().code == leg.code)
		assert(last == state.length)
		race.move(last - race.player().pos, "moving")
		race.landed()
		assert(state.phase == "question" and state.level == 3)
		assert(not tour.can_equip(Cup.FIRST_MEDAL + region))
		race.resolve_answer(state.options.find(race.answer))
		race.finish_reveal()
		assert(tour.can_equip(Cup.FIRST_MEDAL + region))
		await process_frame
	assert(countries.size() == 197)
	var final = Race.new()
	assert(tour.start(final, "MY", 19))
	assert(final.s.length == 70 and not Cup.travelling(final.s))
	check_legacy(tour)
	check_resume()
	print(
		"All 19 regional maps, 197 local decks, border transitions, medals and world final passed."
	)
	quit()


func check_legacy(tour):
	var old = Race.new()
	assert(tour.start(old, "MY", 0))
	old.s.tour.erase("legs")
	old.s.tour.erase("passports")
	old.s.length = 50
	old.start()
	old.s.phase = "roll"
	tour.place_events(old.s)
	tour.checkpoint(old.s)
	var loaded = Race.new()
	assert(tour.resume(loaded))
	assert(not Cup.travelling(loaded.s) and loaded.s.length == 50)
	assert(loaded.s.specials == old.s.specials and loaded.s.tour.events == old.s.tour.events)
	assert(tour.start(Race.new(), "MY", 0) and tour.profile.checkpoint.length == 77)


func check_resume():
	var path = "user://cup-resume-%d.cfg" % OS.get_process_id()
	var t = Tour.new(path)
	t.profile.origin = "MY"
	for c in t.routes[0]:
		t.profile.records[c] = {"accuracy": 50, "stars": [true, false, false], "wins": 1}
	var r = Race.new()
	assert(t.start(r, "MY", 0) and r.s.length == 77)
	# Simulate a previous visit that used up the local cards at this tier.
	var cards = r.deck.piles[0]
	r.deck.unused[0] = range(cards.size()).filter(func(i): return cards[i][9].has("general"))
	assert(not r.deck.unused[0].is_empty())
	assert(not t.draw(r, 0)[9].has("general"))
	r.player().stamps = [5]
	r.move(8, "bonus")
	r.landed()
	assert(r.s.country == t.codes.find("SG") and r.s.turn == 1)
	assert(5 not in r.s.players[0].stamps or r.s.specials[8] == "Passport")
	r.s.players[0].stamps = [1, 2]
	r.pass_turn()
	r.pass_turn()
	assert(t.profile.last == "SG")
	var loaded = Tour.new(path)
	var resume = Race.new()
	assert(loaded.resume(resume))
	assert(resume.s.tour.legs == r.s.tour.legs and resume.s.tour.events == r.s.tour.events)
	assert(resume.player().stamps == [1, 2] and resume.s.tour.code == "SG")
	resume.move(-2, "setback")
	resume.landed()
	assert(resume.s.tour.journey == [0, 1, 0])
	assert(resume.s.tour.code == "MY" and resume.s.players[0].stamps == [5])
	resume.pass_turn()
	resume.pass_turn()
	resume.move(2, "moving")
	resume.landed()
	assert(resume.player().stamps == [1, 2] and resume.s.tour.code == "SG")
	for suffix in ["", ".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
