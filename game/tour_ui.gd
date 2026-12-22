extends RefCounted
## Campaign screens share the game's buttons, type and card colours.
const Journal = preload("res://game/journal.gd")
const Clothes = preload("res://game/clothes.gd")
const Race = preload("res://game/race.gd")
const Pet = preload("res://game/pet.gd")
const Globe = preload("res://game/globe.gd")
const Keepsakes = preload("res://game/keepsakes.gd")
const Vistas = preload("res://game/vistas.gd")
const Places = preload("res://game/destinations.gd")
const INK = Color("123651")
const PAPER = Color("fff9e9")
const GOLD = Color("ffcb3d")
const MINT = Color("a3f0cd")
const SKY = Color("daf2f4")
const BLUE = Color("16547a")
var g
var tour
var globe
var ticket
var code = "MY"
var choosing_start = false
var legend
var wardrobe_button
var collection_page = 0


func _init(game, progress):
	g = game
	tour = progress


func sky():
	var back = g.frame(g.ui, INK, 0, 0, 1440, 810, 0)
	var fill = GradientTexture2D.new()
	fill.fill_from = Vector2(.45, 0)
	fill.fill_to = Vector2(.58, 1)
	fill.gradient = Gradient.new()
	fill.gradient.colors = PackedColorArray([Color("103258"), Color("167396"), Color("34bfc1")])
	fill.gradient.offsets = PackedFloat32Array([0, .63, 1])
	var art = TextureRect.new()
	art.texture = fill
	art.size = back.size
	back.add_child(art)
	var rng = RandomNumberGenerator.new()
	rng.seed = 3992
	for i in 124:
		var x = rng.randi_range(0, 1440)
		var y = rng.randi_range(0, 790)
		var r = rng.randi_range(2, 5)
		g.frame(art, Color("ffffed66"), x, y, r, r, 3)
		if i % 9 == 0:
			g.frame(art, Color("ffffff88"), x + 1, y - 4, 2, 12, 1)
			g.frame(art, Color("ffffff88"), x - 4, y + 1, 12, 2, 1)


func open(target = ""):
	g.dismiss()
	g.net.close()
	g.last_phase = ""
	g.world.menu()
	g.world.hide()
	g.audio.select()
	g.wipe("tour")
	sky()
	choosing_start = (
		not tour.profile.runs and not tour.profile.records and not tour.profile.checkpoint
	)
	if target == "":
		target = tour.profile.last
		if not tour.profile.checkpoint and tour.profile.records.has(target):
			target = tour.suggestion()
	if not tour.can_visit(target) and not tour.profile.checkpoint:
		target = tour.suggestion()
	code = target
	globe = Globe.new()
	globe.reduced_motion = g.world.reduced_motion
	globe.create(g.ui, tour, code)
	globe.selected.connect(select)
	g.txt(g.ui, "World Tour", 55, 14, 460, 72, 45, PAPER, 0)
	g.btn(
		g.ui,
		"Find country",
		834,
		24,
		210,
		58,
		func(): g.open_countries(choosing_start),
		INK,
		24,
		PAPER
	)
	g.menu_button()
	update_patterns()
	if tour.storage_error:
		g.txt(g.ui, "Save failed. Check available disk space.", 852, 737, 490, 43, 20, GOLD)
	draw_ticket()


func update_patterns():
	var enabled = g.preferences.enabled("patterns")
	globe.skin.set_shader_parameter("patterns", enabled)
	if is_instance_valid(legend):
		legend.queue_free()
	legend = g.frame(g.ui, Color("103653dd"), 34, 747, 692, 46, 23)
	var swatches = [Globe.UNAVAILABLE, Globe.OPEN, Globe.PARTIAL, Globe.COMPLETE]
	var labels = ["Locked", "Open", "In progress", "Complete"]
	for i in swatches.size():
		var x = [30, 195, 332, 521][i]
		g.frame(legend, swatches[i], x, 13, 20, 20, 10)
		if enabled:
			g.txt(legend, ["", "•", "/", "+"][i], x, 8, 20, 30, 22, INK)
		g.txt(legend, labels[i], x + 30, 0, 155, 46, 20, PAPER, 0)


func guide():
	var p = g.dialog(740, 564, g.navigation)
	g.txt(p, "Your first trip", 20, 20, 700, 64, 40)
	var lines = [
		[
			"01",
			"Start anywhere. Win a race to open nearby countries in that region. Use Find country to see your choices."
		],
		[
			"02",
			"Roll and answer in 15 seconds. At END, get a Goh question right. A miss sends you back two dice."
		],
		[
			"03",
			"Win for one star. Get a bonus star for 60% correct and another for 3 in a row at any point in that race."
		],
		[
			"04",
			"Win every country to reach the regional cup. Gold events give +3 spaces. Win the cup to open the next region."
		]
	]
	for i in lines.size():
		g.txt(p, lines[i][0], 30, 93 + 94 * i, 80, 79, 29, BLUE)
		g.txt(p, lines[i][1], 117, 89 + 94 * i, 585, 87, 21, INK, 0, true)
	g.btn(p, "Back", 238, 475, 264, 59, g.navigation, GOLD, 25)


func select(target):
	if not tour.can_visit(target):
		show_lock(target)
		return
	g.dismiss()
	code = target
	globe.fly(code, not choosing_start)
	choosing_start = false
	draw_ticket()


func show_lock(target):
	var region = tour.active_region()
	var destination = tour.chapter(target)
	var previous = posmod(destination - 1, tour.routes.size())
	var next_stop = tour.suggestion()
	var tip = "Win the %s Cup to open %s." % [tour.chapters[previous], tour.chapters[destination]]
	if destination == region:
		tip = "Win nearby races in %s to reach this stop." % tour.chapters[region]
		for c in tour.routes[region]:
			if tour.nearby(target, c) and tour.can_visit(c):
				next_stop = c
				tip = "Win a race in %s to unlock this stop." % Places.names[tour.codes.find(c)]
				break
	elif previous == region and not tour.cup_open(region):
		tip += " Earn a star in each country to qualify."
	elif previous != region:
		tip += " Your current region is %s." % tour.chapters[region]
	var p = g.dialog(683, 328)
	g.txt(
		p, Places.names[tour.codes.find(target)] + " is locked", 25, 19, 633, 83, 32, INK, 1, true
	)
	g.txt(p, tip, 37, 108, 609, 98, 24, BLUE, 1, true)
	g.btn(p, "Back", 45, 232, 217, 61, g.dismiss, SKY, 23)
	if tour.cup_open(region):
		g.btn(p, "Regional cup", 282, 232, 355, 61, launch.bind(region), GOLD, 24)
	else:
		g.btn(p, "Show next stop", 282, 232, 355, 61, select.bind(next_stop), GOLD, 24)


func stops(region):
	return tour.routes[region].filter(tour.can_visit)


func draw_ticket():
	if is_instance_valid(wardrobe_button):
		wardrobe_button.hide()
		wardrobe_button.queue_free()
	wardrobe_button = g.btn(
		g.ui, "        Wardrobe", 1063, 24, 226, 58, g.wardrobe.open, INK, 24, PAPER
	)
	g.player_portrait(wardrobe_button, tour.profile, 9, 1, 56)
	if is_instance_valid(ticket):
		ticket.hide()
		ticket.queue_free()
	var idx = tour.codes.find(code)
	var record = tour.profile.records.get(code, {})
	var run = tour.profile.checkpoint
	var resume = not run.is_empty() and run.tour.code == code
	g.s = {"country": idx}
	ticket = g.frame(g.ui, PAPER, 774, 153, 616, 534, 40, 7)
	var region = tour.chapter(code)
	var status = tour.chapters[region]
	if resume:
		status = "In progress   •   Turn %d" % run.round
	elif choosing_start:
		status = "Choose any country"
	elif record:
		status = "Complete" if tour.stars(code).count(true) == 3 else "In progress"
	elif code == tour.suggestion():
		status = "Suggested stop"
	g.txt(ticket, status, 47, 34, 358, 66, 26, BLUE, 0)
	if stops(region).size() > 1:
		g.btn(ticket, "<", 419, 34, 64, 62, step.bind(-1), SKY, 30)
		g.btn(ticket, ">", 502, 34, 64, 62, step.bind(1), SKY, 30)
	var place = Places.names[idx]
	var sub = "%d spaces" % (run.length if resume else tour.length(code))
	if resume and run.tour.cup >= 0:
		var cup = run.tour.cup
		sub += (
			"   •   " + (tour.WORLD if cup == tour.routes.size() else tour.chapters[cup] + " Cup")
		)
	elif record:
		sub += "   •   Best %d%%" % record.accuracy
	g.txt(ticket, place, 46, 123, 526, 112, 63 if place.length() < 15 else 41, INK, 0, true)
	g.txt(ticket, sub, 49, 233, 520, 44, 25, BLUE, 0)
	g.frame(ticket, Color("d8e2da"), 47, 301, 522, 2, 1)
	var link = g.btn(ticket, "", 36, 316, 544, 72, goals, PAPER)
	link.accessibility_name = "Goals and rewards"
	link.add_theme_stylebox_override("normal", g.style(PAPER, 18))
	for j in 3:
		star(link, 6 + j * 47, 7, j)
	g.txt(link, "Goals & rewards  >", 183, 4, 351, 63, 26, BLUE, 2)
	if resume:
		g.btn(ticket, "Resume", 46, 414, 254, 80, launch.bind(-1, true), GOLD, 30)
		g.btn(ticket, "New game", 316, 414, 254, 80, launch.bind(run.tour.cup), SKY, 30)
	else:
		var action = "Race again" if record else "Start race"
		g.btn(ticket, action, 46, 414, 524, 80, launch, GOLD, 33)
	if not tour.storage_error:
		var hint = (
			"%s    •    %d / %d countries won"
			% [tour.chapters[region], tour.visited(region).size(), tour.routes[region].size()]
		)
		if not tour.profile.origin:
			hint = "Your first race sets your starting country."
		elif not tour.visited(region):
			hint = "Win here to open nearby countries in " + tour.chapters[region] + "."
			if not tour.profile.entry:
				hint = "Choose any first stop in " + tour.chapters[region] + "."
		var current = tour.active_region()
		if not tour.profile.origin and not tour.profile.get("passport_ready", false):
			g.btn(ticket, "Create your passport", 46, 551, 524, 54, preload("res://game/arrival.gd").passport.bind(g), MINT, 23)
		elif current >= 0 and tour.cup_open(current) and not resume:
			g.btn(
				ticket,
				"Race in the %s Cup" % tour.chapters[current],
				46,
				551,
				524,
				54,
				launch.bind(current),
				MINT,
				22
			)
		elif (
			tour.cup_open(tour.routes.size())
			and not tour.profile.cups.has(tour.WORLD)
			and not resume
		):
			g.btn(ticket, tour.WORLD, 46, 551, 524, 54, launch.bind(tour.routes.size()), MINT, 22)
		else:
			g.txt(ticket, hint, 0, 551, 616, 54, 21, PAPER, 1, true)
	if g.world.reduced_motion:
		return
	var pop = ticket.create_tween()
	(
		pop
		. tween_property(ticket, "position:x", 774., .2)
		. from(797.)
		. set_trans(Tween.TRANS_CUBIC)
		. set_ease(Tween.EASE_OUT)
	)


func star(parent, x, y, slot):
	var color = Color("eea419") if tour.stars(code)[slot] else Color("b9cbd0")
	var label = g.txt(parent, "★", x, y, 48, 56, 41, color)
	label.add_theme_font_override("font", ThemeDB.fallback_font)


func goals():
	var p = g.dialog(756, 630)
	var idx = tour.codes.find(code)
	g.flag(p, idx, 35, 30, 76)
	g.txt(
		p,
		Places.names[idx],
		132,
		16,
		434,
		76,
		32 if Places.names[idx].length() < 21 else 23,
		INK,
		0,
		true
	)
	g.btn(p, "Back", 593, 32, 126, 48, g.dismiss, SKY, 22)
	var rival = tour.rival(code)
	g.txt(
		p,
		"Race against %s   •   %s" % [Race.NAMES[rival], tour.TRAITS[tour.traits(code)]],
		38,
		104,
		679,
		42,
		23,
		BLUE,
		0
	)
	for slot in 3:
		var y = 165 + slot * 112
		var row = g.frame(p, Color("e5f3ef"), 36, y, 684, 102, 20)
		star(row, 15, 21, slot)
		g.wardrobe.thumbnail(row, code, slot, 75, 5, 92)
		g.txt(row, Clothes.name_of(code, slot), 190, 8, 478, 44, 26, INK, 0)
		var rule = g.wardrobe.RULES[slot]
		g.txt(row, rule, 190, 51, 478, 39, 21, BLUE, 0)
	g.btn(p, "Try outfit", 178, 530, 400, 62, g.wardrobe.open.bind(code), GOLD, 24)


func step(by):
	var route = stops(tour.chapter(code))
	if route:
		select(route[posmod(route.find(code) + by, route.size())])


func chapters():
	list_routes(false)


func cups():
	list_routes(true)


func list_routes(championship):
	var p = g.dialog(1150, 742, g.navigation)
	g.txt(p, "Championships" if championship else "Travel chapters", 32, 14, 890, 64, 37, INK, 0)
	g.btn(p, "Back", 975, 22, 142, 51, g.navigation, INK, 21, PAPER)
	var first = tour.chapter(tour.profile.origin) if tour.profile.origin else 0
	for slot in tour.routes.size() + int(championship):
		var final = slot == tour.routes.size()
		var i = slot if final else (first + slot) % tour.routes.size()
		var name = tour.WORLD if final else tour.chapters[i]
		var ready = tour.cup_open(i) if championship else not stops(i).is_empty()
		var done = (
			tour.profile.cups.has(name)
			if championship
			else tour.visited(i).size() == tour.routes[i].size()
		)
		var b = g.btn(
			p,
			"",
			31 + (slot % 4) * 275,
			92 + (slot / 4) * 112,
			260,
			97,
			route_action.bind(i, championship),
			GOLD if done else (MINT if ready else SKY)
		)
		g.txt(b, name, 6, 8, 248, 38, 22)
		var status = ""
		if championship:
			status = (
				"Winner"
				if done
				else (
					("%d spaces" % tour.cup_length(i))
					if ready
					else ("Win all regional cups" if final else "Win in every country")
				)
			)
		else:
			status = (
				"%d / %d won" % [tour.visited(i).size(), tour.routes[i].size()]
				if ready
				else "Locked"
			)
		g.txt(b, status, 8, 49, 244, 33, 19, BLUE)
		b.disabled = not ready
	g.txt(
		p,
		(
			"Race through each region. Questions and gold events follow the country you land in."
			if championship
			else "Earn a star in every country, then win the cup to open the next region."
		),
		27,
		661,
		1096,
		58,
		21,
		BLUE
	)


func route_action(i, championship):
	if championship:
		launch(i)
	else:
		var route = stops(i)
		if not route:
			return
		for c in route:
			if not tour.profile.records.has(c):
				select(c)
				return
		select(route[0])


func launch(cup = -1, restore = false, replace = false):
	if not restore and cup >= 0 and not tour.cup_open(cup):
		return
	if not restore and cup < 0 and not tour.can_visit(code):
		show_lock(code)
		return
	if tour.profile.checkpoint and not restore and not replace:
		var p = g.dialog(620, 266)
		g.txt(p, "Start a new game?", 20, 20, 580, 58, 32)
		g.txt(p, "This replaces your current race.\nYou keep your stars and rewards.", 26, 81, 568, 65, 22, BLUE)
		g.btn(p, "Resume", 37, 169, 263, 59, launch.bind(-1, true), GOLD, 23)
		g.btn(p, "Start new game", 319, 169, 263, 59, launch.bind(cup, false, true), SKY, 23)
		return
	g.dismiss()
	g.last_phase = "lobby"
	g.world.show()
	g.net.travel(tour, code, cup, restore)


func tracker():
	var t = g.s.tour
	var label
	var tint = MINT
	if t.cup < 0:
		if tour.stars(t.code)[2]:
			return
		if t.best_streak >= 3:
			label = "Streak complete! Win for the star"
		elif t.streak:
			label = "%d / 3 in a row" % t.streak
		else:
			return
		tint = GOLD
	else:
		label = tour.WORLD if t.cup == tour.routes.size() else tour.chapters[t.cup] + " Cup"
		if Race.Cup.travelling(g.s):
			var leg = Race.Cup.leg(g.s, g.s.players[0].pos)
			label += "   •   %d / %d" % [leg + 1, t.legs.size()]
	var chip = g.frame(g.ui, INK, 537, 87, 366, 38, 19)
	g.txt(chip, label, 6, 0, 354, 38, mini(20, int(610.0 / label.length())), tint)


func results(dim):
	var t = g.s.tour
	var r = tour.summary
	var person = g.s.players[0]
	var stats = (
		"%d / %d correct    •    %d%%    •    +%d XP"
		% [person.right, person.total, r.accuracy, person.points]
	)
	if t.cup < 0:
		stats += "    •    Best streak %d" % t.best_streak
	var p = g.frame(dim, PAPER, 357, 134, 726, 542, 36, 10)
	var show_items = r.won and t.cup < 0 and (r.rewards or r.first)
	var headline = "You won!" if r.won else Race.display(g.s.players[g.s.turn]) + " won"
	var world_win = r.won and t.cup == tour.routes.size()
	if world_win:
		headline = "World Champion!"
	elif r.won and t.cup < 0 and (r.first or r.rewards):
		var complete = tour.stars(t.code).count(true) == 3
		headline = "Three stars!" if complete else ("First victory!" if tour.profile.records.size() == 1 and r.first else "You won!")
		if r.first and tour.profile.records.size() == 1:
			preload("res://game/arrival.gd").victory_passport(g, dim, complete)
		else:
			var mark = g.seal(dim, 132, 271, 173, true)
			mark.golden = complete
			if not g.world.reduced_motion:
				mark.pivot_offset = mark.size / 2
				mark.scale = Vector2.ONE * 2.5
				mark.modulate.a = 0
				var stamp = mark.create_tween().set_parallel()
				stamp.tween_property(mark, "modulate:a", 1., .22)
				stamp.tween_property(mark, "scale", Vector2.ONE, .35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		g.animated_pet(dim, person.avatar, Pet.Mood.HAPPY, false, Vector2(1092, 251), .95, person.gear, person.look)
	g.txt(p, headline, 18, 14, 690, 65, 42)
	var subtitle = r.name + ("   •   Things unlocked" if show_items else "")
	if t.cup >= 0 and t.cup < tour.routes.size():
		subtitle += " Cup"
	g.txt(p, subtitle, 20, 78, 686, 42, 26 if subtitle.length() < 38 else 21, BLUE)
	if r.won and t.cup < 0:
		for i in 3:
			var x = 80 + 194 * i
			star(p, x, 113, i)
			g.txt(p, ["Victory", "60% right", "3 in a row"][i], x + 52, 119, 145, 48, 21, BLUE, 0)
	var champion = r.won and t.cup >= 0 and t.cup < tour.routes.size()
	if champion:
		Keepsakes.new().podium(g, p, t.cup)
		var route = tour.routes[t.cup]
		var flags = []
		var width = mini(48, 634 / route.size() - 6)
		for i in route.size():
			var x = 363 + (i - (route.size() - 1) * .5) * (width + 6) - width / 2
			g.flag(p, tour.codes.find(route[i]), x, 332 - width * .375, width)
			var icon = p.get_child(-1)
			flags.append(icon)
			if g.world.reduced_motion:
				continue
			icon.modulate.a = 0.
			icon.create_tween().tween_property(icon, "modulate:a", 1., .18).set_delay(i * .08)
		# Replay every crossing, including detours after a failed finish.
		var journey = t.get("journey", range(route.size()))
		if not g.world.reduced_motion:
			var dot = g.frame(p, GOLD, flags.front().position.x, 357, width, 6, 3)
			var replay = dot.create_tween().set_trans(Tween.TRANS_SINE)
			replay.tween_interval(.33)
			for i in journey:
				replay.tween_property(
					dot, "position:x", flags[i].position.x, clampf(2.7 / journey.size(), .07, .34)
				)
	elif r.won and t.cup == tour.routes.size():
		Keepsakes.new().podium(g, p, -1)
	elif show_items:
		unlocked_items(p, t.code, r)
	else:
		g.animated_pet(
			p,
			person.avatar,
			Pet.Mood.HAPPY if r.won else Pet.Mood.SAD,
			false,
			Vector2(268, 137) if r.won and t.cup < 0 else Vector2(253, 94),
			.61 if r.won and t.cup < 0 else .71,
			person.get("gear", 0),
			person.get("look", [])
		)
	var note = r.next if r.won else ""
	if r.gear:
		note += "   " + "  •  ".join(r.gear)
	elif r.level_up:
		note += "   Level %d" % tour.level()
	g.txt(p, stats, 22, 366 if note else 384, 682, 38, 22, BLUE)
	if note:
		g.txt(p, note.strip_edges(), 22, 401, 682, 39, 19, INK, 1, true)
	if not r.won:
		g.btn(p, "World Tour", 42, 451, 268, 61, open.bind(t.code), SKY, 23)
		g.btn(p, "Retry", 326, 451, 358, 61, retry.bind(t.code, t.cup), GOLD, 26)
	elif world_win:
		g.btn(p, "World Tour", 40, 451, 249, 61, return_to_tour, SKY, 23)
		g.btn(p, "Homecoming", 308, 451, 376, 61, Journal.homecoming.bind(g), GOLD, 26)
	elif champion:
		g.btn(p, "View medal", 42, 451, 240, 61, medal_case.bind(t.cup), SKY, 23)
		g.btn(p, "World Tour", 300, 451, 384, 61, return_to_tour, GOLD, 25)
	elif show_items:
		g.btn(p, "Try outfit", 42, 451, 240, 61, g.wardrobe.open.bind(t.code, true), SKY, 23)
		g.btn(p, "Continue travelling", 300, 451, 384, 61, return_to_tour, GOLD, 25)
	else:
		g.btn(p, "World Tour", 150, 451, 426, 61, return_to_tour, GOLD, 26)
	if g.missed:
		g.btn(dim, "Review misses", 596, 700, 248, 46, g.review.bind(0), INK, 20, PAPER)


func unlocked_items(panel, target, result):
	var slots = result.rewards.duplicate()
	if result.first:
		slots.append(-1)
	var width = 156 if slots.size() == 4 else 204
	for i in slots.size():
		var slot = slots[i]
		var x = 363 + (i - (slots.size() - 1) * .5) * (width + 12) - width / 2
		var tile = g.frame(panel, SKY, x, 177, width, 179, 22)
		tile.pivot_offset = tile.size / 2
		if not g.world.reduced_motion:
			var appear = tile.create_tween()
			appear.tween_interval(0.10 * (i + 1))
			tile.scale = Vector2.ZERO
			(
				appear
				. tween_property(tile, "scale", Vector2.ONE, 0.27)
				. set_trans(Tween.TRANS_BACK)
				. set_ease(Tween.EASE_OUT)
			)
		var caption = "Souvenir"
		if slot < 0:
			souvenir(tile, tour.codes.find(target), (width - 154) / 2, 10, .62)
		else:
			g.wardrobe.thumbnail(tile, target, slot, (width - 116) / 2, 4, 116)
			caption = Clothes.name_of(target, slot)
		g.txt(tile, caption, 6, 118, width - 12, 56, 17 if width == 156 else 19, INK, 1, true)


func retry(target, cup):
	code = target
	launch(cup)


func return_to_tour():
	var previous = tour.profile.last
	open(previous)
	if tour.profile.records.has(previous) or tour.summary.get("won", false):
		var target = tour.suggestion()
		if previous != target:
			select(target)
		var opened = tour.summary.get("opened_region", -1)
		if opened >= 0:
			globe.reveal_region(tour.routes[opened])


func room():
	Keepsakes.new().room(g)


func collection(page = 0):
	g.dismiss()
	g.net.close()
	g.last_phase = ""
	g.world.menu()
	g.world.hide()
	g.wipe("collection")
	g.audio.select()
	sky()
	g.btn(g.ui, "World Tour", 38, 29, 197, 54, open, INK, 22, PAPER)
	g.btn(g.ui, "Travel journal", 258, 29, 292, 54, Journal.open.bind(g), GOLD, 22)
	g.btn(g.ui, "Travel room", 573, 29, 216, 54, room, GOLD, 22)
	g.btn(g.ui, "Study notes", 1030, 29, 201, 54, study, MINT, 22)
	g.btn(g.ui, "Home", 1251, 29, 146, 54, g.home, INK, 22, PAPER)
	var profile = tour.profile
	var p = g.frame(g.ui, PAPER, 47, 114, 446, 643, 35, 9)
	g.txt(p, "Level %d   •   %s" % [tour.level(), tour.title_text()], 8, 16, 430, 46, 24)
	var track = g.frame(p, SKY, 37, 72, 372, 13, 6)
	g.frame(
		track,
		Color("24bb98"),
		0,
		0,
		372 if tour.level() == 50 else maxi(6, 372 * (profile.xp % 60) / 60),
		13,
		6
	)
	g.txt(p, "%d knowledge points" % profile.xp, 26, 91, 394, 34, 19, BLUE)
	g.animated_pet(
		p,
		profile.avatar,
		Pet.Mood.HAPPY if profile.gear == 5 else Pet.Mood.IDLE,
		false,
		Vector2(66, 131),
		1.0,
		profile.gear,
		profile.look
	)
	g.btn(
		p,
		"My traveller   •   " + Race.display(profile),
		40,
		444,
		366,
		56,
		g.wardrobe.open,
		GOLD,
		22
	)
	var gear = "Gear   •   " + tour.gear_name(profile.gear)
	g.btn(p, gear, 40, 520, 366, 60, gear_menu, SKY, 23 if gear.length() < 24 else 19)
	if profile.cups:
		g.btn(g.ui, "Trophy case", 810, 29, 200, 54, medal_case, GOLD, 22)
	g.txt(
		p,
		"%d souvenirs   •   %d cups" % [profile.records.size(), profile.cups.size()],
		14,
		595,
		418,
		34,
		20,
		BLUE
	)
	var shelf = g.frame(g.ui, Color("103653"), 525, 114, 870, 643, 33, 9)
	var keys = tour.souvenir_order()
	keys.reverse()
	collection_page = clampi(page, 0, maxi(0, (keys.size() - 1) / 6))
	g.txt(shelf, "Souvenir shelf", 30, 18, 510, 56, 33, PAPER, 0)
	g.btn(shelf, "<", 650, 23, 75, 49, collection.bind(collection_page - 1), BLUE, 23, PAPER).disabled = (
		collection_page == 0
	)
	g.btn(shelf, ">", 749, 23, 75, 49, collection.bind(collection_page + 1), BLUE, 23, PAPER).disabled = (
		(collection_page + 1) * 6 >= keys.size()
	)
	for i in 2:
		g.frame(shelf, Color("ca7850"), 29, 307 + i * 252, 812, 21, 8, 6)
		g.frame(shelf, Color("ffd694"), 29, 306 + i * 252, 812, 9, 5)
	if not keys:
		g.txt(shelf, "Win in any country to earn your first souvenir.", 45, 136, 780, 93, 30, MINT)
		g.btn(shelf, "Start journey", 268, 231, 334, 58, open, GOLD, 25)
	for i in mini(6, keys.size() - 6 * collection_page):
		var c = keys[collection_page * 6 + i]
		var idx = tour.codes.find(c)
		var x = 45 + (i % 3) * 263
		var y = 80 + (i / 3) * 252
		souvenir(shelf, idx, x, y)
		g.btn(
			shelf,
			Places.names[idx],
			x,
			y + 171,
			249,
			49,
			passport.bind(idx),
			GOLD if tour.stars(c).count(true) == 3 else PAPER,
			20 if Places.names[idx].length() < 19 else 14
		)
	if keys:
		g.txt(shelf, "Select a souvenir to read your passport clues.", 21, 589, 827, 35, 20, MINT)


func passport(idx):
	g.s = {"country": idx, "phase": "collection"}
	g.destination = idx
	g.stamps = Race.Deck.new(Places.names[idx], false).stamps
	g.open_passport()


func souvenir(panel, id, x, y, factor = 1.0, region = -1):
	var view = SubViewport.new()
	view.size = Vector2i(498, 340)
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_2X
	panel.add_child(view)
	var cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 4.35
	cam.rotation_degrees.x = -14
	cam.position = cam.basis.z * 10 + Vector3.UP * 1.46
	view.add_child(cam)
	for d in [-1, 1]:
		var lamp = DirectionalLight3D.new()
		lamp.rotation_degrees = Vector3(-43, 52 * d, 0)
		lamp.light_energy = .67 if d < 0 else .45
		view.add_child(lamp)
	var toys = Vistas.new()
	view.add_child(toys)
	var item = toys.group(toys)
	if region >= 0:
		toys.trophy(item, region)
	else:
		toys.cone(item, Vector3(0, -.18, 0), 2.04, 1.94, .36, "c87837", 40)
		toys.cone(item, Vector3.ZERO, 1.97, 1.97, .12, "ffca41", 40)
		var model = toys.group(item, Vector3(-.45, .07, 0))
		if id < 4:
			g.world.landmark(model, Vector3.ZERO, id, [.53, .58, .70, .58][id])
		else:
			var d = Places.all[id]
			toys.monument(model, {"style": d, "theme": int(d.theme)})
		toys.flagpole(toys.group(item, Vector3(1.05, .09, -.42)), id)
	if g.world.reduced_motion:
		toys.process_mode = Node.PROCESS_MODE_DISABLED
	else:
		var turn = item.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		turn.tween_property(item, "rotation:y", .36, 2.6)
		turn.tween_property(item, "rotation:y", -.36, 2.6)
	var image = TextureRect.new()
	image.texture = view.get_texture()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.position = Vector2(x, y)
	image.size = Vector2(249, 170) * factor
	panel.add_child(image)


func study():
	var back = g.dismiss if g.screen == "collection" else g.navigation
	var p = g.dialog(756, 640, back)
	g.txt(p, "Study notes", 34, 18, 530, 56, 36, INK, 0)
	g.btn(p, "Back", 574, 23, 148, 49, back, SKY, 22)
	var topics = tour.profile.topics.keys()
	topics.sort_custom(func(a, b): return tour.profile.topics[a][1] > tour.profile.topics[b][1])
	g.txt(p, "Most played topics   •   Correct answers", 34, 85, 684, 43, 22, BLUE, 0)
	for j in mini(7, topics.size()):
		var stats = tour.profile.topics[topics[j]]
		var row = g.frame(p, SKY, 34, 136 + j * 55, 688, 45, 20)
		g.txt(row, topics[j], 17, 0, 299, 45, 20, INK, 0)
		g.frame(row, Color("1abb95"), 320, 16, maxi(4, 212 * stats[0] / stats[1]), 13, 6)
		g.txt(row, "%d / %d" % [stats[0], stats[1]], 535, 0, 128, 45, 20, INK, 2)
	if not topics:
		g.txt(p, "Finish a trip to see your results here.", 40, 187, 676, 87, 25)
	g.txt(
		p,
		(
			"%d facts to revisit. A correct comeback earns 2 extra points."
			% tour.profile.mistakes.size()
		),
		32,
		537,
		692,
		72,
		22,
		BLUE,
		1,
		true
	)


func medal_case(region = -1):
	var earned = range(tour.chapters.size()).filter(
		func(i): return tour.can_equip(tour.Cup.FIRST_MEDAL + i)
	)
	if earned.is_empty():
		return
	if region == -1:
		region = earned.back()
	var index = earned.find(region)
	var item = tour.Cup.FIRST_MEDAL + region
	var p = g.dialog(746, 514)
	g.txt(p, tour.chapters[region] + " Cup", 15, 18, 716, 56, 35)
	g.txt(
		p,
		"Regional champion    •    %d / %d" % [index + 1, earned.size()],
		15,
		73,
		716,
		40,
		21,
		BLUE
	)
	souvenir(p, -1, 86, 149, 1.14, region)
	var profile = tour.profile
	g.animated_pet(
		p, profile.avatar, Pet.Mood.HAPPY, false, Vector2(398, 92), .84, item, profile.look
	)
	if earned.size() > 1:
		g.btn(p, "<", 25, 210, 60, 58, medal_case.bind(earned[index - 1]), SKY, 25)
		g.btn(
			p, ">", 661, 210, 60, 58, medal_case.bind(earned[(index + 1) % earned.size()]), SKY, 25
		)
	g.txt(p, tour.gear_name(item), 15, 357, 716, 42, 24, BLUE)
	g.btn(p, "Back", 43, 423, 275, 59, g.dismiss, SKY, 23)
	var worn = profile.gear == item
	g.btn(
		p,
		"Remove medal" if worn else "Wear medal",
		336,
		423,
		367,
		59,
		equip.bind(0 if worn else item),
		GOLD,
		24
	)


func gear_menu():
	var p = g.dialog(790, 622)
	g.txt(p, "Travel gear", 35, 18, 500, 63, 34, INK, 0)
	g.btn(p, "Back", 612, 23, 141, 51, g.dismiss, SKY, 22)
	for i in tour.GEAR.size():
		var ready = tour.can_equip(i)
		var b = g.btn(
			p,
			"",
			32 + (i % 2) * 370,
			103 + (i / 2) * 102,
			354,
			83,
			equip.bind(i),
			GOLD if tour.profile.gear == i else MINT
		)
		g.txt(b, tour.GEAR[i], 4, 6, 346, 37, 24)
		var note = (
			"Equipped"
			if tour.profile.gear == i
			else (
				"Equip"
				if ready
				else ("Win the world final" if i == 7 else "Level %d" % tour.LEVELS[i])
			)
		)
		g.txt(b, note, 5, 43, 344, 32, 18, BLUE)
		b.disabled = not ready


	var crown = tour.Cup.CROWN
	var earned = tour.can_equip(crown)
	var caption = "Atlas regalia   •   %d / %d stars" % [tour.star_count(), tour.codes.size() * 3]
	if earned:
		caption = "Atlas regalia equipped" if tour.profile.gear == crown else "Equip Atlas regalia"
	g.btn(p, caption, 32, 514, 724, 69, equip.bind(crown), GOLD, 24).disabled = not earned


func equip(item):
	if not tour.can_equip(item):
		return
	tour.profile.gear = item
	if item in [6, 7, tour.Cup.CROWN]:
		tour.profile.look[2] = ""
	g.net.traveller(tour.profile)
	tour.save()
	if g.screen == "match":
		g.dismiss()
	elif g.screen == "room":
		room()
	else:
		collection(collection_page)
