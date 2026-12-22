extends SceneTree
const Tour = preload("res://game/tour.gd")
const Race = preload("res://game/race.gd")


func _initialize():
	seed(1781)
	save_and_resume()
	rival_first()
	streaks()
	journey()
	question_scope()
	quit()


func play(r):
	for i in 1000:
		match r.s.phase:
			"roll":
				assert(r.act(r.player().id, "roll", 0, false))
			"moving", "bonus", "setback":
				r.landed()
			"question":
				assert(not r.player_is_bot() and r.answer in r.s.options)
				r.resolve_answer(r.s.options.find(r.answer))
			"event":
				r.finish_event(r.s.event_won if r.player_is_bot() else true)
			"reveal":
				r.finish_reveal()
			"over":
				return
	assert(false, "Race never ended")


func save_and_resume():
	var path = "user://tour-test-%d.cfg" % OS.get_process_id()
	var tour = Tour.new(path)
	tour.rng.seed = 747
	var r = Race.new()
	assert(tour.start(r, "MY"))
	r.s.tiles[2] = 0
	r.move(2, "moving")
	r.landed()
	var id = tour.question[9].id
	r.resolve_answer(-1)
	r.finish_reveal()
	r.move(1, "moving")
	r.landed()
	r.s.chosen = 1
	r.s.bonus = 0
	r.finish_reveal()
	assert(r.s.round == 2 and not tour.storage_error)
	var next = Tour.new(path)
	next.rng.seed = 747
	var saved = Race.new()
	assert(next.resume(saved))
	assert(saved.s == r.s and saved.deck.seen.has(id))
	assert(saved.s.tour.missed.size() == 1)
	play(saved)
	var after = Tour.new(path)
	after.rng.seed = 747
	assert(after.profile.records.has("MY") and not after.profile.checkpoint)
	assert(after.profile.mistakes.size() == 1)
	assert(after.profile.trips.size() == 1 and after.profile.trips.front().stops == ["MY"])
	assert(after.profile.journal.best_wins == 1)
	var trip = Race.new()
	assert(after.start(trip, "SG"))
	play(trip)
	assert(trip.s.tour.reviews == 0)
	var review = Race.new()
	assert(after.start(review, "MY"))
	review.player().total = 2
	review.s.tiles[2] = 0
	review.move(2, "moving")
	review.landed()
	assert(review.s.redemption and after.question[9].id == id)
	review.resolve_answer(review.s.options.find(review.answer))
	assert(review.player().points == 3)
	play(review)
	assert(not after.profile.mistakes)
	var fourth = Race.new()
	assert(after.start(fourth, "ID"))
	play(fourth)
	assert(not after.start(Race.new(), "JP"))
	for code in after.routes[0]:
		if not after.profile.records.has(code):
			after.profile.records[code] = {"stars": [true, false, false]}
	assert(not after.can_visit("JP") and after.cup_open(0))
	var cup = Race.new()
	assert(after.start(cup, "MY", 0))
	finish_on(cup, 0)
	assert(after.suggestion() == "JP")
	var japan = Race.new()
	assert(after.start(japan, "JP"))
	play(japan)
	assert(after.suggestion() == "KR")
	var replay = Race.new()
	assert(after.start(replay, "JP"))
	replay.s.players[0].total = 100
	play(replay)
	assert(after.stars("JP")[1] and after.profile.records.JP.accuracy == 100)
	for suffix in ["", ".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))


func streaks():
	var tour = Tour.new("")
	var race = Race.new()
	assert(tour.start(race, "MY"))
	for i in 5:
		race.move(1, "moving")
		race.landed()
		var correct = race.s.options.find(race.answer)
		race.resolve_answer([correct, correct, correct, -1, (correct + 1) % 4][i])
		assert(race.s.tour.streak == [1, 2, 3, 0, 0][i])
		assert(race.s.tour.best_streak == mini(i + 1, 3))
		if i == 1:
			race.s.phase = "roll"
			tour.checkpoint(race.s)
			race = Race.new()
			assert(tour.resume(race))
	# Win at END after a timeout and a miss broke the early streak.
	race.move(race.s.length - race.player().pos, "moving")
	race.landed()
	race.resolve_answer(race.s.options.find(race.answer))
	assert(race.s.tour.streak == 1)
	race.finish_reveal()
	assert(race.s.phase == "over" and tour.summary.won)
	assert(tour.stars("MY") == [true, true, true])
	assert(tour.summary.accuracy == 66)
	var retry = Race.new()
	assert(tour.start(retry, "MY"))
	assert(retry.s.tour.streak == 0 and retry.s.tour.best_streak == 0)
	finish_on(retry, 0)
	assert(tour.stars("MY") == [true, true, true] and not tour.summary.rewards)


func rival_first():
	var t = Tour.new("")
	var r = Race.new()
	assert(t.start(r, "MY"))
	r.s.players[0].points = 18
	r.s.players[0].total = 4
	r.s.players[0].right = 4
	finish_on(r, 1)
	assert(r.s.turn == 1 and not t.summary.won and not t.cup_open(0))
	assert(not t.profile.records and not t.profile.checkpoint and not t.summary.rewards)
	assert(t.profile.xp == 18 and not t.resume(Race.new()))
	t.finish(r.s)
	assert(t.profile.xp == 18)

	var retry = Race.new()
	assert(not t.start(Race.new(), "SG"))
	assert(t.start(retry, "MY"))
	assert(retry.s.round == 1 and retry.s.turn == 0 and retry.player().pos == 0)
	finish_on(retry, 0)
	assert(t.summary.won and t.suggestion() == "SG")
	assert(t.stars("MY") == [true, false, false])
	for c in ["BN", "TH", "ID", "SG"]:
		assert(t.can_visit(c))
	for c in ["JP", "VN", "PH", "NL"]:
		assert(not t.can_visit(c) and not t.start(Race.new(), c))
	var saved = t.profile.records.duplicate(true)
	var replay = Race.new()
	assert(t.start(replay, "MY"))
	finish_on(replay, 1)
	assert(t.profile.records == saved)
	assert(t.profile.journal.current_wins == 0 and t.profile.journal.best_wins == 1)
	assert(t.profile.trips.map(func(trip): return trip.result) == ["Lost", "Won", "Lost"])
	assert(t.start(Race.new(), "MY"))
	assert(t.start(Race.new(), "SG"))
	assert(t.profile.trips.back().result == "Restarted" and t.profile.trips.back().stops == ["MY"])
	assert(t.profile.runs == 3)
	for c in ["SG", "ID", "TH"]:
		t.profile.records[c] = saved.MY.duplicate(true)
	assert(not t.cup_open(0))
	for c in t.routes[0]:
		t.profile.records[c] = saved.MY.duplicate(true)
	var cup = Race.new()
	assert(t.start(cup, "MY", 0))
	finish_on(cup, 1)
	assert(not t.profile.cups and not t.summary.won and not t.profile.checkpoint)
	assert(t.cup_open(0) and not t.can_visit("JP"))
	assert(cup.s.players[2].total == 0)

	# Before sudden finishes, saves could contain a rival already across the line.
	var legacy = Tour.new("")
	assert(legacy.start(Race.new(), "MY"))
	legacy.profile.checkpoint.finishers = [1]
	legacy.profile.checkpoint.players[1].pos = legacy.profile.checkpoint.length
	var restored = Race.new()
	assert(legacy.resume(restored))
	assert(restored.s.phase == "over" and restored.s.turn == 1)
	assert(not legacy.profile.checkpoint and not legacy.profile.records)


func finish_on(r, slot):
	r.s.turn = slot
	r.player().pos = r.s.length
	r.s.chosen = 0
	r.s.correct = 0
	r.finish_reveal()
	assert(r.s.phase == "over" and r.s.finishers == [slot])


func journey():
	var t = Tour.new("")
	t.rng.seed = 579
	assert(t.codes.size() == 197 and t.suggestion() == "MY")
	assert(not t.start(Race.new(), "??") and not t.start(Race.new(), "MY", 0))
	for country in t.codes:
		var fresh = Tour.new("")
		var first = Race.new()
		assert(fresh.start(first, country) and first.s.tour.code == country)
		assert(first.s.country == t.codes.find(country))
		assert(not fresh.cup_open(fresh.chapter(country)))
		assert(fresh.codes.filter(fresh.can_visit) == [country])
		finish_on(first, 0)
		var region = fresh.chapter(country)
		var route = fresh.routes[region]
		for step in route.size() - 1:
			var next = fresh.suggestion()
			assert(
				next in route and fresh.can_visit(next) and not fresh.profile.records.has(next),
				country
			)
			assert(not fresh.cup_open(region))
			fresh.profile.records[next] = {"stars": [true, false, false]}
			fresh.profile.last = next
		assert(fresh.cup_open(region))
		var following = (region + 1) % fresh.routes.size()
		assert(not fresh.can_visit(fresh.routes[following][0]))
		var cup = Race.new()
		assert(fresh.start(cup, country, region))
		finish_on(cup, 0)
		assert(fresh.active_region() == following)
		assert(fresh.routes[following].all(fresh.can_visit))
		assert(not fresh.can_visit(fresh.routes[(region + 2) % fresh.routes.size()][0]))
		var entry = fresh.routes[following].back()
		var trip = Race.new()
		assert(fresh.start(trip, entry))
		finish_on(trip, 1)
		assert(fresh.routes[following].filter(fresh.can_visit) == [entry])
	assert(not t.can_equip(7))
	for i in t.routes.size():
		for stop in t.routes[i].size():
			var code = t.suggestion()
			assert(code in t.routes[i] and not t.profile.records.has(code))
			for attempt in 20:
				var r = Race.new()
				assert(t.start(r, code) and r.s.players.size() == 2)
				assert(r.s.length == (50 if code == t.routes[i].back() else 30))
				play(r)
				if t.summary.won:
					break
				assert(not t.profile.records.has(code))
			assert(t.stars(code)[0] and t.stars(code)[1])
			assert(t.cup_open(i) == (t.visited(i).size() == t.routes[i].size()))
		assert(not t.cup_open(t.routes.size()))
		win_cup(t, i, t.chapters[i])
	assert(t.profile.records.size() == 197 and t.star_count() >= 394)
	assert(t.level() == 50 and t.cup_open(t.routes.size()))
	win_cup(t, t.routes.size(), t.WORLD)
	assert(t.can_equip(7) and t.profile.cups.size() == 20)
	print("World Tour passed for all 197 starting countries, 19 cups and the world final.")


func win_cup(t, i, title):
	for attempt in 20:
		var race = Race.new()
		assert(t.start(race, "MY", i))
		assert(race.s.players.size() == 3 and race.s.length == t.cup_length(i))
		play(race)
		if t.profile.cups.has(title):
			return
	assert(false, "Unable to win cup")


func question_scope():
	var tour = Tour.new("")
	var thai = Race.Deck.new("Thailand", false).piles[1].filter(func(c): return c[9].has("language"))[0]
	var trip = Race.new()
	tour.profile.mistakes = [{"level": 1, "due": 0, "code": "TH", "card": thai}]
	assert(tour.start(trip, "BN"))
	trip.player().total = 2
	# A pre-update checkpoint could point at a different country's deck.
	tour.checkpoint(trip.s)
	tour.profile.checkpoint.tour.pool = ["TH"]
	tour.profile.checkpoint.origin_country = tour.codes.find("TH")
	var resumed = Race.new()
	assert(tour.resume(resumed))
	assert(not resumed.s.tour.has("pool") and not resumed.s.has("origin_country"))
	var first = tour.draw(resumed, 1)
	assert(not resumed.s.redemption and first in resumed.deck.piles[1])
	assert(first[9].id != thai[9].id)
	# A general review is still eligible, but the prompt must come from the current bank.
	var shared = resumed.deck.piles[1].filter(func(c): return c[9].has("general") and c != first)[0]
	var old = shared.duplicate(true)
	old[1] = "Retired question"
	tour.profile.mistakes.append({"level": 1, "due": 0, "code": "TH", "card": old})
	var review = tour.draw(resumed, 1)
	assert(resumed.s.redemption and review[9].id == shared[9].id and review[1] != old[1])
	var home = Race.new()
	finish_on(resumed, 0)
	assert(not tour.can_visit("TH"))
	var connection = Race.new()
	assert(tour.start(connection, "MY"))
	finish_on(connection, 0)
	assert(tour.start(home, "TH"))
	home.player().total = 2
	var local = tour.draw(home, 1)
	assert(home.s.redemption and local[9].id == thai[9].id)
	# Both cup formats must draw only from the board being played.
	tour.profile.mistakes.pop_back()  # Leave just the Thai vocabulary card due.
	for c in tour.codes:
		tour.profile.records[c] = {"stars": [true, false, false]}
	for chapter in tour.chapters:
		tour.profile.cups[chapter] = true
	for cup in tour.routes.size() + 1:
		var race = Race.new()
		assert(tour.start(race, "BN", cup))
		for i in 12:
			race.player().total = i
			var card = tour.draw(race, i % 4)
			assert(card in race.deck.piles[i % 4] and not race.s.redemption)
