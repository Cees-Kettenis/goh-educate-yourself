extends Control
## First wins stay in place. The race log includes replays and cup detours.
const Globe = preload("res://game/globe.gd")
const Race = preload("res://game/race.gd")
var route = []


func map(parent, codes, ordered):
	parent.add_child(self)
	position = Vector2(32, 113)
	size = Vector2(740, 370)
	clip_contents = true
	var paper = ColorRect.new()
	add_child(paper)
	paper.size = size
	paper.material = ShaderMaterial.new()
	paper.material.shader = preload("res://art/journal.gdshader")
	paper.material.set_shader_parameter("borders", Globe.IDs)
	for code in codes:
		var ll = Globe.centres[code]
		route.append(size * Vector2(.5 + ll[0] / 360., .5 - ll[1] / 180.))
	var ink = Control.new()
	add_child(ink)
	ink.draw.connect(draw_route.bind(ink, ordered))


func draw_route(ink, ordered):
	for i in range(1, route.size() if ordered else 0):
		var a = route[i - 1]
		var b = route[i]
		# Wrap Pacific crossings at the date line.
		if absf(b.x - a.x) > size.x / 2:
			var shift = Vector2.RIGHT * size.x * signf(a.x - b.x)
			ink.draw_line(a - shift, b, Color("185276"), 2, true)
			b += shift
		ink.draw_line(a, b, Color("185276"), 2, true)
	for point in route:
		ink.draw_circle(point, 4, Color("103653"))
		ink.draw_circle(point, 2.5, Color("fff9e9"))
	if ordered and route:
		ink.draw_circle(route.back(), 7, Color("103653"))
		ink.draw_circle(route.back(), 5, Color("ff725b"))


static func highlights(tour):
	var profile = tour.profile
	var j = profile.journal
	var rows = []
	if profile.win_order and not tour.earlier_wins():
		rows.append(["First victory", Race.COUNTRIES[tour.codes.find(profile.win_order[0])]])
	elif profile.origin:
		rows.append(["Starting country", Race.COUNTRIES[tour.codes.find(profile.origin)]])
	if j.get("streak", 0):
		rows.append(["Answer streak", "%d correct in a row" % j.streak])
	if j.get("best_wins", 0):
		rows.append(
			["Race wins in a row", "%d best   •   %d current" % [j.best_wins, j.current_wins]]
		)
	if j.get("tries", 0) > 1:
		rows.append(["Most tries to win", "%s   •   %d" % [j.hardest, j.tries]])
	if j.has("gap"):
		rows.append(["Closest cup", "%s   •   %d ahead" % [j.cup, j.gap]])
	if j.has("drop"):
		rows.append(["Biggest setback", "%s   •   −%d" % [j.setback, j.drop]])
	var topics = profile.topics
	var ranked = topics.keys().filter(func(k): return topics[k][1] >= 5)
	var score = func(k): return float(topics[k][0]) / topics[k][1]
	ranked.sort_custom(func(a, b): return score.call(a) > score.call(b))
	if ranked:
		rows.append(["Strongest topic", ranked.front()])
		if score.call(ranked.back()) < score.call(ranked.front()):
			rows.append(["Worth another look", ranked.back()])
	return rows


static func open(g, ending = false, page = -1):
	var t = g.tour
	var profile = t.profile
	var earlier = t.earlier_wins()
	var codes = profile.win_order
	var p = g.dialog(1210, 663)
	var gold = t.can_equip(t.Cup.CROWN)
	var heading = "Golden passport" if gold else "Travel journal"
	if ending:
		heading = "Welcome home, %s!" % Race.display(profile)
	g.txt(p, heading, 32, 18, 891, 64, 39, g.INK, 0)
	g.btn(p, "Race log", 817, 26, 181, 50, race_log.bind(g, ending, page), g.MINT, 23)
	g.btn(p, "Back", 1024, 26, 150, 50, g.dismiss, g.SKY, 23)
	var legacy_pages = ceili(earlier.size() / 10.)
	var last = maxi(0, legacy_pages + ceili(codes.size() / 10.) - 1)
	var current = last if page < 0 else page
	var ordered = current >= legacy_pages
	var start = (current - legacy_pages if ordered else current) * 10
	var stops = (codes if ordered else earlier).slice(start, start + 10)
	var caption = "Your first win will appear here."
	if not ordered:
		caption = "Earlier wins   •   This save did not record their order."
	elif stops:
		caption = (
			"Recorded wins %d to %d   •   Red pin marks the last stop"
			% [start + 1, start + stops.size()]
		)
	g.txt(p, caption, 34, 76, 738, 32, 19, g.BLUE, 0)
	new().map(p, stops, ordered)
	var rows = highlights(t)
	if not rows:
		g.txt(
			p,
			"Finish your first race to start your journal.",
			808,
			157,
			355,
			128,
			25,
			g.BLUE,
			1,
			true
		)
	for i in rows.size():
		var y = 88 + i * 59
		g.txt(p, rows[i][0], 805, y, 370, 27, 18, g.BLUE, 0)
		var value = rows[i][1]
		g.txt(p, value, 805, y + 21, 382, 37, 22 if value.length() < 30 else 17, g.INK, 0, true)
	var total = (
		"%d countries   •   %d stars   •   %d cups   •   %d XP"
		% [profile.records.size(), t.star_count(), profile.cups.size(), profile.xp]
	)
	g.txt(p, total, 32, 490, 740, 52, 24, g.INK, 0)
	if profile.cups.has(t.WORLD):
		g.btn(p, "World champions", 807, 574, 365, 55, homecoming.bind(g), g.GOLD, 23)
	if last:
		g.btn(p, "<", 32, 568, 55, 58, open.bind(g, ending, current - 1), g.SKY, 23).disabled = (
			current == 0
		)
		g.btn(p, ">", 716, 568, 55, 58, open.bind(g, ending, current + 1), g.SKY, 23).disabled = (
			current == last
		)
	for i in stops.size():
		var index = t.codes.find(stops[i])
		g.flag(p, index, 102 + i * 61, 578, 50)
		var flag = p.get_child(-1)
		flag.mouse_filter = Control.MOUSE_FILTER_STOP
		flag.tooltip_text = Race.COUNTRIES[index]


static func trip_name(t, trip):
	if trip.cup == t.routes.size():
		return t.WORLD
	if trip.cup >= 0:
		return t.chapters[trip.cup] + " Cup"
	return Race.COUNTRIES[t.codes.find(trip.stops.front())]


static func race_log(g, ending = false, page = -1, selected = -1, leg = 0):
	var t = g.tour
	var trips = t.profile.trips.duplicate()
	if t.profile.checkpoint:
		trips.append(t.trip_entry(t.profile.checkpoint, "In progress"))
	var back = open.bind(g, ending, page)
	var p = g.dialog(1210, 663, back)
	g.txt(p, "Race log", 32, 18, 405, 64, 39, g.INK, 0)
	g.btn(p, "Back", 1024, 26, 150, 50, back, g.SKY, 23)
	if trips.is_empty():
		g.txt(p, "Start a race to record your next trip.", 55, 235, 1100, 115, 30)
		return
	var i = trips.size() - 1 if selected < 0 else selected
	var trip = trips[i]
	var label = "%s   •   %s   •   Turn %d" % [trip_name(t, trip), trip.result, trip.turn]
	g.txt(p, label, 34, 72, 744, 38, 22, g.BLUE, 0)
	var stops = trip.stops
	# Include the previous leg so the connection across pages stays visible.
	var path = stops.slice(maxi(0, leg - 1), leg + 10)
	if leg == 0 and i > 0:
		path.push_front(trips[i - 1].stops.back())
	new().map(p, path, true)
	var subtitle = (
		"Race %d of %d   •   %d / %d correct" % [i + 1, trips.size(), trip.right, trip.total]
	)
	g.txt(p, subtitle, 35, 493, 740, 48, 23, g.BLUE, 0)
	var go = race_log.bind(g, ending, page)
	g.btn(p, "Previous race", 32, 565, 225, 59, race_log.bind(g, ending, page, i - 1), g.SKY, 22).disabled = (
		i == 0
	)
	g.btn(p, "Next race", 274, 565, 224, 59, race_log.bind(g, ending, page, i + 1), g.SKY, 22).disabled = (
		i + 1 == trips.size()
	)
	g.btn(p, "Latest", 516, 565, 250, 59, go, g.GOLD, 22).disabled = i + 1 == trips.size()
	g.txt(p, "Stops in order", 807, 75, 365, 38, 24, g.BLUE, 0)
	for n in mini(10, stops.size() - leg):
		var index = t.codes.find(stops[leg + n])
		var y = 124 + 42 * n
		g.flag(p, index, 807, y, 40)
		g.txt(
			p,
			"%d.  %s" % [leg + n + 1, Race.COUNTRIES[index]],
			860,
			y - 5,
			322,
			40,
			18,
			g.INK,
			0,
			true
		)
	if stops.size() > 10:
		g.btn(p, "<", 808, 565, 98, 59, race_log.bind(g, ending, page, i, leg - 10), g.SKY, 22).disabled = (
			leg == 0
		)
		g.btn(p, ">", 1070, 565, 98, 59, race_log.bind(g, ending, page, i, leg + 10), g.SKY, 22).disabled = (
			leg + 10 >= stops.size()
		)


static func homecoming(g, animate = true):
	var back = open.bind(g, true)
	var p = g.dialog(1200, 596, back)
	var profile = g.tour.profile
	var origin = g.tour.codes.find(profile.origin if profile.origin else "MY")
	g.txt(p, "Welcome home, %s!" % Race.display(profile), 0, 8, 1200, 65, 44)
	var signboard = g.frame(p, g.INK, 243, 69, 714, 45, 13)
	g.flag(signboard, origin, 21, 6, 44)
	g.txt(
		signboard,
		"Arrivals   •   " + Race.COUNTRIES[origin] + "   •   World Champion",
		74,
		0,
		625,
		45,
		21,
		g.GOLD
	)
	g.btn(p, "Travel journal", 100, 507, 306, 59, back, g.SKY, 23)
	g.btn(p, "Journey recap", 447, 507, 306, 59, recap.bind(g), g.MINT, 23)
	g.btn(p, "Credits", 794, 507, 306, 59, roll.bind(g), g.GOLD, 23)
	var skip = g.btn(p, "Skip", 1014, 53, 142, 49, homecoming.bind(g, false), g.SKY, 22)
	preload("res://game/homecoming.gd").new().arrive(g, p, skip, animate)


static func recap(g, page = 0):
	var t = g.tour
	var trips = t.profile.trips
	var back = homecoming.bind(g, false)
	var p = g.dialog(1210, 663, back)
	g.txt(p, "Your journey around the world", 32, 18, 945, 64, 39, g.INK, 0)
	g.btn(p, "Back", 1024, 26, 150, 50, back, g.SKY, 23)
	var stats = (
		"%d countries won   •   %d races   •   %d stars"
		% [t.profile.records.size(), t.profile.runs, t.star_count()]
	)
	g.txt(p, stats, 34, 74, 744, 38, 22, g.BLUE, 0)
	var path = []
	var earlier = t.earlier_wins()
	# Restarts have a log entry but are not completed races.
	var completed = trips.filter(func(trip): return trip.result != "Restarted").size()
	var legacy = (
		int(not earlier.is_empty())
		+ int(not t.profile.win_order.is_empty() and t.profile.runs > completed)
	)
	var index = page - legacy
	var pages = maxi(1, legacy + ceili(trips.size() / 8.))
	var ordered = true
	var caption
	if index < 0:
		ordered = not (earlier and page == 0)
		path = t.profile.win_order if ordered else earlier
		caption = "First wins in order" if ordered else "Earlier wins without recorded dates"
		g.txt(
			p,
			"Your older save kept these wins without a full race log.",
			800,
			156,
			370,
			140,
			24,
			g.BLUE,
			1,
			true
		)
	else:
		var start = index * 8
		if start:
			path.append(trips[start - 1].stops.back())
		for i in mini(8, trips.size() - start):
			var trip = trips[start + i]
			path.append_array(trip.stops)
			var y = 94 + i * 55
			g.flag(p, t.codes.find(trip.stops.back()), 800, y + 5, 48)
			g.txt(p, "%d. %s" % [start + i + 1, trip_name(t, trip)], 861, y, 325, 28, 18, g.INK, 0)
			g.txt(
				p,
				"%s   •   %d / %d correct" % [trip.result, trip.right, trip.total],
				861,
				y + 25,
				322,
				24,
				16,
				g.BLUE,
				0
			)
		caption = "Recorded races   •   Every crossing, including return trips"
	new().map(p, path, ordered)
	g.txt(p, caption, 32, 494, 745, 42, 21, g.BLUE, 0)
	g.btn(p, "Previous", 32, 565, 200, 59, recap.bind(g, page - 1), g.SKY, 22).disabled = page == 0
	g.txt(p, "%d / %d" % [page + 1, pages], 233, 565, 175, 59, 23)
	g.btn(p, "Next", 410, 565, 200, 59, recap.bind(g, page + 1), g.SKY, 22).disabled = (
		page + 1 >= pages
	)
	g.btn(p, "Credits", 802, 565, 362, 59, roll.bind(g), g.GOLD, 22)


static func roll(g):
	var back = homecoming.bind(g, false)
	var p = g.dialog(1000, 680, back)
	var t = g.tour
	var profile = t.profile
	var rows = [
		["World Champion", Race.display(profile)],
		["Your adventure", "%d races   •   %d stars" % [profile.runs, t.star_count()]]
	]
	rows.append_array(highlights(t))
	var cast = []
	for avatar in Race.CAST:
		if avatar != profile.avatar:
			cast.append(Race.NAMES[avatar])
	rows.append(["Travelling with you", "   •   ".join(cast)])
	for chapter in t.chapters:
		if profile.cups.has(chapter):
			rows.append([chapter + " Cup", Race.display(profile)])
	rows.append(["World Championship", Race.display(profile)])
	rows.append(["GOH   •   Educate Yourself", "Thanks for travelling with us!"])
	var viewer = ScrollContainer.new()
	viewer.position = Vector2(28, 24)
	viewer.size = Vector2(944, 516)
	viewer.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(viewer)
	var content = Control.new()
	content.custom_minimum_size = Vector2(915, rows.size() * 129)
	viewer.add_child(content)
	for i in rows.size():
		g.txt(content, rows[i][0], 0, i * 129 + 10, 915, 44, 22, g.BLUE)
		g.txt(content, rows[i][1], 0, i * 129 + 48, 915, 65, 32)
	g.btn(p, "Back", 38, 579, 191, 61, back, g.SKY, 23)
	g.btn(p, "Game credits", 704, 579, 257, 61, g.credits.bind(roll.bind(g)), g.GOLD, 23)
	if g.world.reduced_motion:
		for d in [-1, 1]:
			g.btn(
				p,
				"Previous" if d < 0 else "Next",
				260 if d < 0 else 481,
				579,
				200,
				61,
				func(): viewer.scroll_vertical += d * 516,
				g.MINT,
				22
			)
		return
	var bottom = (rows.size() - 4) * 129
	var play = g.btn(p, "Pause", 348, 579, 300, 61, func(): pass, g.MINT, 23)
	var scroll = p.create_tween()
	scroll.tween_interval(2.)
	scroll.tween_property(viewer, "scroll_vertical", bottom, bottom / 41.)
	scroll.tween_callback(func(): play.text = "Replay")
	play.pressed.connect(
		func():
			if not scroll.is_valid():
				roll(g)
			elif scroll.is_running():
				scroll.pause()
				play.text = "Resume"
			else:
				scroll.play()
				play.text = "Pause"
	)
