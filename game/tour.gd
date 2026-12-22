extends RefCounted
## The route and profile use country codes so reordering the picker keeps saves valid.
const Race = preload("res://game/race.gd")
const Clothes = preload("res://game/clothes.gd")
const Places = preload("res://game/destinations.gd")
const ROUTES = {
	"Southeast Asia": "MY SG TH ID BN PH VN KH LA MM TL",
	"East Asia": "JP KR CN TW MN KP",
	"Oceania": "AU NZ PG FJ SB VU WS TO KI FM PW MH NR TV",
	"South Asia": "IN LK NP BT BD MV PK AF",
	"Central Asia": "KZ KG UZ TJ TM AZ GE AM",
	"Middle East": "AE OM SA QA KW BH YE IQ IR JO LB IL PS SY TR CY",
	"North Africa": "EG MA TN DZ LY SD MR",
	"East Africa": "KE TZ UG ET RW BI DJ ER SO SS MG SC KM MU",
	"Southern Africa": "ZA NA BW ZW ZM MZ MW LS SZ AO",
	"Central Africa": "CM GA CG CD CF TD GQ ST",
	"West Africa": "GH SN NG CI BJ TG BF NE ML GN SL GM LR GW CV",
	"Southern Europe": "IT ES PT GR MT AD SM VA MC",
	"Western Europe": "NL BE FR DE GB IE LU CH AT LI",
	"Northern Europe": "NO SE FI DK IS EE LV LT",
	"Eastern Europe": "PL CZ SK HU UA MD RO BG BY RU",
	"The Balkans": "HR SI BA RS ME AL XK MK",
	"North America": "US CA MX GT BZ HN SV NI CR PA",
	"The Caribbean": "CU JM DO HT BS BB TT LC AG KN DM VC GD",
	"South America": "BR AR PE CL CO EC BO PY UY VE GY SR"
}
# Short flights and crossings supplement walkable borders. Every chapter
# must be connected even when its first stop is a small island.
const CROSSINGS = [
	"BNMY",
	"IDMY",
	"IDSG",
	"IDTL",
	"BNPH",
	"IDPH",
	"BNID",
	"JPKR",
	"JPTW",
	"CNTW",
	"AUNZ",
	"AUPG",
	"FJNZ",
	"PGSB",
	"SBVU",
	"FJVU",
	"FJTO",
	"TOWS",
	"FJTV",
	"TVWS",
	"KITV",
	"KINR",
	"KIMH",
	"FMMH",
	"FMPW",
	"FMPG",
	"NRSB",
	"INLK",
	"LKMV",
	"INMV",
	"AZTM",
	"AZKZ",
	"BHSA",
	"BHQA",
	"CYTR",
	"CYLB",
	"CYIL",
	"KMTZ",
	"KMMG",
	"MGMU",
	"MGSC",
	"KESC",
	"GAST",
	"GQST",
	"CVSN",
	"ESMC",
	"ITMC",
	"ITMT",
	"GRIT",
	"GBIE",
	"FRGB",
	"GBNL",
	"DKSE",
	"DKNO",
	"ISNO",
	"EEFI",
	"LVSE",
	"BSCU",
	"CUJM",
	"CUHT",
	"HTJM",
	"DOKN",
	"AGKN",
	"AGDM",
	"DMLC",
	"BBLC",
	"LCVC",
	"GDVC",
	"GDTT",
	"BBTT"
]
const Cup = preload("res://game/cup_route.gd")
const Challenge = preload("res://game/challenge.gd")
const TITLES = {
	1: "Absolutely Clueless",
	5: "Occasionally Correct",
	10: "Village Genius",
	20: "Professional Guesser",
	30: "Walking Wikipedia",
	40: "Professor",
	50: "Goh Educated"
}
const GEAR = [
	"Classic",
	"Trail pack",
	"Round glasses",
	"Ocean scarf",
	"Sunset dice",
	"Victory spin",
	"Scholar cap",
	"Golden graduate"
]
const LEVELS = [1, 2, 5, 10, 20, 30, 40, 50]
const TRAITS = ["Sprinter", "Thinker", "Explorer"]
const WORLD = "World Championship"
var chapters = []
var routes = []
var codes = []
var profile = {
	"avatar": 0,
	"gear": 0,
	"look": ["", "", ""],
	"nickname": "",
	"xp": 0,
	"records": {},
	"journal": {},
	"win_order": [],
	"trips": [],
	"passport_ready": false,
	"cups": {},
	"mistakes": [],
	"topics": {},
	"runs": 0,
	"last": "MY",
	"origin": "",
	"entry": "",
	"checkpoint": {}
}
var path: String
var storage_error = false
var recovered = false
var question = []
var summary = {}
var rng = RandomNumberGenerator.new()


func _init(file := "user://world-tour.cfg"):
	path = file
	rng.randomize()
	codes = Places.all.map(func(d): return d.code)
	chapters = ROUTES.keys()
	for line in ROUTES.values():
		routes.append(Array(line.split(" ")))
	if path.is_empty():
		return
	var cfg = ConfigFile.new()
	# An empty file is valid ConfigFile syntax, but contains no traveller.
	if cfg.load(path) != OK or not cfg.has_section("tour"):
		cfg = ConfigFile.new()
		recovered = cfg.load(path + ".bak") == OK and cfg.has_section("tour")
	if cfg.has_section("tour"):
		for key in profile:
			var value = cfg.get_value("tour", key, profile[key])
			if typeof(value) == typeof(profile[key]):
				profile[key] = value

	# Preserve the existing starting-country fallback for legacy tours.
	if not profile.origin:
		if profile.records:
			profile.origin = profile.records.keys()[0]
		elif profile.runs or profile.checkpoint:
			profile.origin = profile.last
		if profile.checkpoint and profile.checkpoint.tour.cup < 0:
			profile.entry = profile.checkpoint.tour.code
		elif profile.origin and not profile.records:
			profile.entry = profile.origin
	if profile.avatar not in Race.CAST:
		profile.avatar = Race.CAST[0]
	if profile.checkpoint:
		var players = profile.checkpoint.players
		players[0].avatar = profile.avatar
		for i in range(1, players.size()):
			if (
				players[i].avatar not in Race.CAST
				or players.slice(0, i).any(func(p): return p.avatar == players[i].avatar)
			):
				players[i].avatar = (
					Race
					. CAST
					. filter(func(k): return not players.any(func(p): return p.avatar == k))
					. front()
				)
	if not can_wear(profile.look):
		profile.look = Clothes.EMPTY.duplicate()


func can_wear(look):
	if not Clothes.valid(look):
		return false
	for slot in 3:
		if look[slot] and not stars(look[slot])[slot]:
			return false
	return true


func save_traveller(look, avatar, nickname):
	if not can_wear(look) or avatar not in Race.CAST:
		return false
	if look[2] and profile.gear in [6, 7, Clothes.CROWN]:
		profile.gear = 0
	profile.look = look.duplicate()
	profile.avatar = avatar
	profile.nickname = nickname.strip_edges().left(12)
	save()
	return true


func save():
	if not path:
		return
	var cfg = ConfigFile.new()
	for key in profile:
		cfg.set_value("tour", key, profile[key])
	storage_error = cfg.save(path + ".tmp") != OK
	if not storage_error:
		var full = ProjectSettings.globalize_path(path)
		if not recovered and FileAccess.file_exists(path):
			storage_error = DirAccess.rename_absolute(full, full + ".bak") != OK
		if not storage_error:
			storage_error = DirAccess.rename_absolute(full + ".tmp", full) != OK
			if not storage_error:
				recovered = false
	if storage_error:
		push_warning("Could not save your World Tour.")


func chapter(code):
	for i in routes.size():
		if code in routes[i]:
			return i
	return -1


func visited(index):
	return routes[index].filter(func(c): return profile.records.has(c))


func cup_open(index):
	if index == routes.size():
		return chapters.all(func(c): return profile.cups.has(c))
	if index < 0 or index >= routes.size():
		return false
	if profile.cups.has(chapters[index]):
		return true
	return index == active_region() and visited(index).size() == routes[index].size()


func nearby(a, b):
	var pair = Places.route_key(a, b)
	return Places.neighbours.has(pair) or pair in CROSSINGS


func active_region():
	if not profile.origin:
		return -1
	var first = chapter(profile.origin)
	for offset in routes.size():
		var region = (first + offset) % routes.size()
		if not profile.cups.has(chapters[region]):
			return region
	return -1


func can_visit(code):
	if code not in codes:
		return false
	# Won countries stay replayable, including earlier free-travel saves.
	if not profile.origin or profile.records.has(code) or code == profile.entry:
		return true
	var region = chapter(code)
	if profile.cups.has(chapters[region]):
		return true
	if region != active_region():
		return false
	var wins = visited(region)
	if wins.is_empty():
		return not profile.entry or chapter(profile.entry) != region
	return wins.any(func(c): return nearby(c, code))


func suggestion():
	var last = profile.last
	if not profile.origin:
		return last
	var region = active_region()
	if region < 0:
		for c in codes:
			if stars(c).count(true) < 3:
				return c
		return last
	var route = routes[region]
	var first = ""
	for j in route.size():
		var c = route[(route.find(last) + 1 + j) % route.size()]
		if not profile.records.has(c) and can_visit(c):
			if nearby(last, c):
				return c
			if not first:
				first = c
	return first if first else route[0]


func stars(code):
	return profile.records.get(code, {}).get("stars", [false, false, false])


func earlier_wins():
	# ConfigFile sorts dictionary keys. Older saves have no reliable route order.
	return profile.records.keys().filter(func(code): return code not in profile.win_order)


func souvenir_order():
	return earlier_wins() + profile.win_order


func star_count():
	var total = 0
	for c in profile.records:
		total += stars(c).count(true)
	return total


func level():
	return mini(50, 1 + profile.xp / 60)


func title_text():
	var result = TITLES[1]
	for k in TITLES:
		if level() >= k:
			result = TITLES[k]
	return result


func gear_name(item):
	if item == Cup.CROWN:
		return "Atlas regalia"
	if item >= Cup.FIRST_MEDAL:
		return chapters[item - Cup.FIRST_MEDAL] + " medal"
	return GEAR[item]


func can_equip(item):
	if item == Cup.CROWN:
		return star_count() == codes.size() * 3
	if item >= Cup.FIRST_MEDAL:
		var region = item - Cup.FIRST_MEDAL
		return region < chapters.size() and profile.cups.has(chapters[region])
	if item == 7:
		return profile.cups.has(WORLD)
	return item >= 0 and item < GEAR.size() and level() >= LEVELS[item]


func length(code):
	return 50 if routes[chapter(code)].back() == code else 30


func rival(code, offset = 0):
	var avatar = {"MY": 3, "JP": 2, "AU": 4, "NL": 9, "EG": 2, "CA": 1}.get(
		code, Race.CAST[absi(code.hash()) % Race.CAST.size()]
	)
	var others = Race.CAST.duplicate()
	others.erase(profile.avatar)
	if avatar == profile.avatar:
		avatar = others.front()
	return others[(others.find(avatar) + offset) % others.size()]


func traits(code, offset = 0):
	return (absi(code.hash()) + offset) % TRAITS.size()


func cup_length(cup):
	return 70 if cup == routes.size() else Cup.length_for(routes[cup].size())


func start(race, code, cup = -1):
	if cup >= 0:
		if cup > routes.size() or not cup_open(cup):
			return false
		code = "MY" if cup == routes.size() else routes[cup][0]
	elif not can_visit(code):
		return false
	elif not profile.origin or visited(chapter(code)).is_empty():
		if not profile.origin:
			profile.origin = code
		profile.entry = code
	# A confirmed restart ends the saved itinerary without counting a defeat.
	if profile.checkpoint:
		log_trip(profile.checkpoint, "Restarted")
	var s = race.s
	s.country = codes.find(code)
	s.length = length(code) if cup < 0 else cup_length(cup)
	s.tour = {
		"code": code,
		"cup": cup,
		"reviews": 0,
		"mistakes": [],
		"stats": {},
		"seen": [],
		"missed": []
	}
	if cup >= 0 and cup < routes.size():
		s.tour.legs = Cup.build(routes[cup], s.length)
		s.tour.passports = {}
		s.tour.journey = [0]
	race.tour = self
	race.add(1)
	s.players[0].avatar = profile.avatar
	s.players[0].gear = profile.gear
	s.players[0].look = profile.look.duplicate()
	s.players[0].nickname = profile.nickname
	for i in 1 if cup < 0 else 2:
		race.add(-i - 1)
		var p = s.players.back()
		p.avatar = rival(code, i)
		p.trait_id = traits(code, i)
		p.bot = true
	race.start()
	s.phase = "roll"
	s.order = range(s.players.size())
	prepare(race)
	profile.last = code
	checkpoint(s)
	return true


func prepare(race):
	summary = {}
	var t = race.s.tour
	if not t.has("streak"):
		t.streak = 0
		t.best_streak = 0
	if t.cup >= 0 and t.cup < routes.size() and not t.has("events"):
		place_events(race.s)
	# Older cup checkpoints stored a rotation of other countries' decks.
	t.erase("pool")
	race.s.erase("origin_country")
	for id in t.seen:
		race.deck.seen[id] = true


func place_events(s):
	if Cup.travelling(s):
		# One different country from each quarter of the trip.
		s.tour.events = {}
		var legs = s.tour.legs
		for i in 4:
			var index = rng.randi_range(i * legs.size() / 4, (i + 1) * legs.size() / 4 - 1)
			var section = legs[index]
			var options = []
			for pos in range(section.first + 2, section.last):
				if s.specials[pos] or (not s.specials[pos - 1] and not s.specials[pos + 1]):
					options.append(pos)
			var pos = options.pick_random()
			s.specials[pos] = "Event"
			s.tour.events[pos] = section.code
		return
	# Keep the original layout for single-country cups saved before travelling cups.
	# Replace four existing special spaces, one in each stretch of the course.
	var stops = []
	for pos in range(1, s.length):
		if s.specials[pos]:
			stops.append(pos)
	var countries = routes[s.tour.cup].duplicate()
	countries.shuffle()
	s.tour.events = {}
	for i in 4:
		var start = i * stops.size() / 4
		var pos = stops[start + rng.randi_range(0, 2)]
		s.specials[pos] = "Event"
		s.tour.events[pos] = countries[i]


func resume(race):
	if not profile.checkpoint:
		return false
	race.s = profile.checkpoint.duplicate(true)
	race.s.players[0].look = profile.look.duplicate()
	race.s.players[0].gear = profile.gear
	race.s.players[0].nickname = profile.nickname
	race.tour = self
	race.deck = race.make_deck(race.s.country)
	prepare(race)
	# Older saves could continue a solo race after a rival had already finished.
	if race.s.finishers:
		race.pass_turn()
	return true


func arrive(race):
	var s = race.s
	var p = s.players[0]
	var country = Cup.country(s, p.pos)
	if s.tour.has("journey"):
		var stops = s.tour.journey
		var target = Cup.leg(s, p.pos)
		while stops.back() != target:
			stops.append(stops.back() + signi(target - stops.back()))
	if country == s.country:
		return
	var t = s.tour
	t.passports[t.code] = p.stamps
	s.country = country
	t.code = codes[country]
	p.stamps = t.passports.get(t.code, [])
	race.deck = race.make_deck(country)
	for id in t.seen:
		race.deck.seen[id] = true


func checkpoint(s):
	if Cup.travelling(s):
		profile.last = s.tour.code
	profile.checkpoint = s.duplicate(true)
	save()


func rival_right(s):
	var style = s.players[s.turn].trait_id
	# Starting in a later chapter should be just as fair as starting in the first.
	var progress = mini(chapters.size() - 1, profile.records.size() / 4)
	var chance = [0.65, 0.49, 0.33, 0.25][s.level] + 0.012 * progress
	if s.tour.cup >= 0:
		chance += 0.07
	if (
		(style == 0 and s.level == 0)
		or (style == 1 and s.level >= 2)
		or (style == 2 and s.specials[s.players[s.turn].pos] != "")
	):
		chance += 0.1
	return rng.randf() < minf(0.94, chance)


# A teaching note can make a new prompt when it contains a single, unambiguous blank.
# Keep picture and short-answer questions intact, with their alternatives reshuffled.
func comeback(card):
	var q = card.duplicate(true)
	var note = q[6]
	var answer = q[2]
	if (
		q[9].has("picture")
		or answer.length() < 3
		or note.length() > 116
		or note.countn(answer) != 1
	):
		return q
	var first = note.findn(answer)
	var last = first + answer.length()
	if (
		(first > 0 and note[first - 1] != " ")
		or (last < note.length() and note[last] not in [" ", ",", ".", "!"])
	):
		return q
	for other in q.slice(3, 6):
		if note.findn(other) != -1:
			return q
	q[1] = note.substr(0, first) + "____" + note.substr(last)
	return q


func draw(race, level):
	var s = race.s
	var t = s.tour
	var p = s.players[0]
	s.redemption = false
	if p.pos != s.length and p.total >= 2 and t.reviews == 0:
		for old in profile.mistakes:
			if old.level != level or old.due > profile.runs:
				continue
			var meta = old.card[9]
			if Cup.travelling(s) and meta.has("general"):
				continue
			if old.code != t.code and not meta.has("general"):
				continue
			if race.deck.seen.has(meta.id):
				continue
			# Resolve the ID against today's board, never a saved copy of a
			# question that may since have been corrected, moved or retired.
			var cards = race.deck.piles[level]
			var index = cards.find_custom(func(card): return card[9].id == meta.id)
			if index >= 0:
				s.redemption = true
				question = comeback(cards[index])
				race.deck.seen[meta.id] = true
				break
	if not s.redemption:
		question = race.deck.draw(
			level, p.total == 0 or t.cup >= 0 or p.pos == s.length, Cup.travelling(s)
		)
	t.seen.append(question[9].id)
	return question


func record(s):
	var t = s.tour
	var p = s.players[0]
	var right = s.correct == s.chosen
	t.streak = t.streak + 1 if right else 0
	t.best_streak = maxi(t.best_streak, t.streak)
	var stats = t.stats.get(s.topic, [0, 0])
	stats[1] += 1
	if right:
		stats[0] += 1
	t.stats[s.topic] = stats
	if s.redemption:
		t.reviews += 1
	if right:
		if s.redemption:
			p.points += 2
	else:
		t.missed.append([s.prompt, Race.solution(s), s.fact])
		t.mistakes.append(
			{"level": s.level, "card": question, "code": t.code, "due": profile.runs + 2}
		)


func trip_entry(s, result):
	var t = s.tour
	var stops = [t.code]
	if Cup.travelling(s) and t.has("journey"):
		stops = t.journey.map(func(i): return t.legs[i].code)
	var player = s.players[0]
	return {
		"stops": stops, "cup": t.cup, "result": result,
		"right": player.right, "total": player.total, "turn": s.round
	}


func log_trip(s, result):
	profile.trips.append(trip_entry(s, result))


func finish(s):
	if summary:
		return
	var t = s.tour
	var p = s.players[0]
	var won = s.turn == 0
	if Cup.travelling(s):
		profile.last = t.code
	var accuracy = 100 * p.right / maxi(1, p.total)
	var prev_level = level()
	var before = profile.records.size()
	var new_gear = []
	var name = Places.names[s.country]
	var next = ""
	var rewards = []
	var opened_region = -1
	if t.cup >= 0:
		name = WORLD if t.cup == routes.size() else chapters[t.cup]
	if not won:
		next = "Answer the final question first to win."
	elif t.cup < 0:
		var earned = [true, accuracy >= 60, t.best_streak >= 3]
		var best = profile.records.get(
			t.code, {"accuracy": 0, "stars": [false, false, false], "wins": 0}
		)
		for i in earned.size():
			if earned[i] and not best.stars[i]:
				rewards.append(i)
			best.stars[i] = best.stars[i] or earned[i]
		best.accuracy = maxi(best.accuracy, accuracy)
		best.wins += 1
		if not profile.records.has(t.code):
			profile.win_order.append(t.code)
		profile.records[t.code] = best
		if profile.entry == t.code:
			profile.entry = ""
		var region = chapter(t.code)
		if before < profile.records.size() and cup_open(region):
			next = chapters[region] + " Cup unlocked"
		elif before < profile.records.size():
			var others = visited(region)
			others.erase(t.code)
			var opened = 0
			for c in routes[region]:
				if profile.records.has(c) or not nearby(t.code, c):
					continue
				if not others.any(func(prev): return nearby(prev, c)):
					opened += 1
			if opened:
				next = "%d new stop%s unlocked" % [opened, "" if opened == 1 else "s"]
	else:
		var first_cup = not profile.cups.has(name)
		profile.cups[name] = true
		if name == WORLD:
			next = "Golden graduate unlocked!"
		elif first_cup and cup_open(routes.size()):
			next = "World Championship unlocked!"
		elif first_cup:
			opened_region = active_region()
			next = chapters[opened_region] + " unlocked"
		else:
			next = "Cup won!"
	for topic in t.stats:
		var stats = profile.topics.get(topic, [0, 0])
		for j in 2:
			stats[j] += t.stats[topic][j]
		profile.topics[topic] = stats
	profile.mistakes = profile.mistakes.filter(func(m): return m.card[9].id not in t.seen)
	profile.mistakes.append_array(t.mistakes)
	profile.mistakes = profile.mistakes.slice(-40)
	log_trip(s, "Won" if won else "Lost")
	var journal = profile.journal
	journal.current_wins = journal.get("current_wins", 0) + 1 if won else 0
	journal.best_wins = maxi(journal.get("best_wins", 0), journal.current_wins)
	journal.streak = maxi(journal.get("streak", 0), t.best_streak)
	if p.get("worst_drop", 0) > journal.get("drop", 0):
		journal.drop = p.worst_drop
		journal.setback = name
	if won and t.cup >= 0:
		var gap = s.length
		for rival in s.players.slice(1):
			gap = mini(gap, s.length - rival.pos)
		if gap < journal.get("gap", 999):
			journal.gap = gap
			journal.cup = name if name == WORLD else name + " Cup"
	if t.cup < 0 and (not profile.records.has(t.code) or before < profile.records.size()):
		var attempts = journal.get("attempts", {})
		attempts[t.code] = attempts.get(t.code, 0) + 1
		if won and attempts[t.code] > journal.get("tries", 0):
			journal.tries = attempts[t.code]
			journal.hardest = name
		journal.attempts = attempts
	if rewards and can_equip(Cup.CROWN):
		next = "All %d stars! Atlas regalia unlocked" % star_count()
	profile.runs += 1
	profile.xp += p.points
	for i in range(1, GEAR.size() - 1):
		if prev_level < LEVELS[i] and level() >= LEVELS[i]:
			new_gear.append(GEAR[i])
	profile.checkpoint = {}
	summary = {
		"opened_region": opened_region,
		"rewards": rewards,
		"gear": new_gear,
		"accuracy": accuracy,
		"first": before < profile.records.size(),
		"level_up": level() > prev_level,
		"won": won,
		"next": next,
		"name": name
	}
	save()
