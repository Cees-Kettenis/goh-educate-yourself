extends RefCounted
const Race = preload("res://game/race.gd")
const Pet = preload("res://game/pet.gd")


static func winners(players, stat):
	var best = 0
	var names = []
	for person in players:
		var score = person.get(stat, 0)
		if score > best:
			best = score
			names.clear()
		if score == best and score > 0:
			names.append(Race.display(person))
	return [best, ", ".join(names)]


static func open(g):
	var players = g.s.players
	var p = g.dialog(1200, 664)
	g.txt(p, "Class photo", 34, 18, 660, 65, 40, g.INK, 0)
	g.txt(
		p,
		Race.COUNTRIES[g.s.country] + "   •   Turn %d" % g.s.round,
		36,
		79,
		820,
		42,
		22,
		g.BLUE,
		0
	)
	g.btn(p, "Back", 1010, 27, 153, 52, g.dismiss, g.SKY, 22)
	var stage = g.frame(p, g.SKY, 33, 132, 1134, 245, 28)
	for i in players.size():
		var person = players[i]
		var x = 567 + (i - (players.size() - 1) * .5) * 185
		var pet = g.animated_pet(
			stage,
			person.avatar,
			Pet.Mood.HAPPY,
			false,
			Vector2(x - 87, 4),
			.56,
			person.get("gear", 0),
			person.get("look", [])
		)
		pet.elapsed = i * .23
		g.txt(stage, Race.display(person), x - 91, 193, 182, 44, 21, g.INK)
	var row = 0
	for entry in [
		["Walking encyclopedia", "right", "correct"],
		["Lucky duck", "sixes", "sixes"],
		["Professional backtracker", "backtracked", "spaces back"],
		["Most educated", "points", "points"]
	]:
		var result = winners(players, entry[1])
		if not result[0]:
			continue
		var y = 393 + row * 62
		g.txt(p, entry[0], 40, y, 318, 54, 22, g.BLUE, 0)
		g.txt(p, result[1], 362, y, 584, 54, 19 if result[1].length() > 40 else 22, g.INK, 0, true)
		g.txt(p, "%d %s" % [result[0], entry[2]], 957, y, 200, 54, 20, g.BLUE, 2)
		row += 1
