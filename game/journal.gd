extends Control
## Wins are inserted once in the profile. Replays keep their original position.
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
		rows.append(["Best streak", "%d correct in a row" % j.streak])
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
		var y = 99 + i * 66
		g.txt(p, rows[i][0], 805, y, 370, 27, 18, g.BLUE, 0)
		var value = rows[i][1]
		g.txt(p, value, 805, y + 24, 382, 39, 22 if value.length() < 30 else 17, g.INK, 0, true)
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


static func homecoming(g):
	var back = open.bind(g, true)
	var p = g.dialog(1200, 596, back)
	var profile = g.tour.profile
	var origin = profile.origin if profile.origin else "MY"
	var city = Race.COUNTRIES[g.tour.codes.find(origin)]
	g.txt(p, "World Champion", 0, 12, 1200, 68, 48)
	var signboard = g.frame(p, g.INK, 243, 133, 714, 47, 13)
	g.flag(signboard, g.tour.codes.find(origin), 21, 7, 44)
	g.txt(signboard, "Arrivals   •   " + city + "   •   Welcome home!", 74, 0, 625, 47, 22, g.GOLD)
	g.txt(
		p,
		(
			"Starring %s   •   %d races   •   %d stars"
			% [Race.display(profile), profile.runs, g.tour.star_count()]
		),
		0,
		74,
		1200,
		54,
		27,
		g.BLUE
	)
	var cast = Race.CAST.duplicate()
	cast.erase(profile.avatar)
	cast.insert(2, profile.avatar)
	for i in cast.size():
		var hero = cast[i] == profile.avatar
		var name = Race.display(profile) if hero else Race.NAMES[cast[i]]
		var actor = g.animated_pet(
			p,
			cast[i],
			g.Pet.Mood.HAPPY,
			false,
			Vector2(30 + i * 192, 185),
			.60,
			7 if hero else 0,
			profile.look if hero else []
		)
		actor.elapsed = .19 * i
		g.txt(p, name, 24 + i * 192, 380, 192, 42, 22, g.BLUE)
	g.txt(
		p,
		"All 19 regional cups and the World Championship. Thanks for travelling with us!",
		20,
		429,
		1160,
		47,
		23
	)
	g.btn(p, "Travel journal", 276, 501, 309, 59, back, g.SKY, 23)
	g.btn(p, "Credits", 611, 501, 309, 59, g.credits.bind(homecoming.bind(g)), g.GOLD, 23)
	g.celebrate(p)
