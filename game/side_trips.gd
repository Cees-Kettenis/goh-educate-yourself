extends RefCounted
## Optional actions. The host owns the rules and the timer, including on LAN.
const Race = preload("res://game/race.gd")
const KEYS = ["1234", "QWER", "ASDF", "ZXCV", "7890", "UIOP"]
const RULES = {
	"Everyone": "Each correct player scores 2 extra points.",
	"Duel": "Be the only one right for 2 extra points.",
	"Team up": "Both right? You each get 2 extra points.",
	"Steal": "If the roller misses, the first correct rival gets 2 points."
}
var g


func _init(game):
	g = game


func roll():
	var s = g.s
	if Race.can_branch(s):
		g.btn(g.ui, "Choose route", 1136, 631, 280, 53, branches, g.SKY, 23)
	if s.stamp < 0 and (s.round == 1 or s.round % 3 == 0):
		postcard()


func branches():
	var panel = g.dialog(705, 405)
	g.txt(panel, "A fork in the road", 0, 20, 705, 58, 37)
	g.txt(panel, "Once per race, choose a path instead of rolling.", 0, 82, 705, 44, 22, g.BLUE)
	for i in 2:
		var steps = 3 + i * 2
		var pos = g.s.players[g.s.turn].pos + steps
		var b = g.btn(
			panel,
			"",
			32 + i * 330,
			149,
			311,
			144,
			take_path.bind(steps),
			g.MINT if not i else Color("e1cfff")
		)
		g.txt(b, "Scenic path" if not i else "Express shortcut", 0, 11, 311, 38, 26)
		g.txt(b, "Walk 3   •   Easy" if not i else "Fly 5   •   Impossible", 0, 52, 311, 36, 22)
		g.txt(b, "Space %d   %s" % [pos, g.s.specials[pos]], 0, 94, 311, 32, 18, g.BLUE)
	g.btn(panel, "Keep my die", 202, 320, 301, 56, g.dismiss, g.SKY, 23)


func take_path(steps):
	g.dismiss()
	g.net.command("route", steps)


func postcard():
	var s = g.s
	var name = Race.COUNTRIES[s.country]
	var deck = g.net.race.deck if g.net.race.deck else Race.Deck.new(name, false)
	var notes = []
	for pile in deck.piles:
		for q in pile:
			if not q[9].has("general") and not q[9].has("language") and q[6].length() <= 118:
				if q[9].format == "silhouette" or q[0] == 3:
					continue
				var context = q[2] + "   •   " if q[2].to_lower() not in q[6].to_lower() else ""
				if len(context + q[6]) <= 118:
					notes.append(context + q[6])
	if not notes:
		return
	# Selecting a note does not draw, queue, or change the odds of any card.
	var seen = g.passport.get_value("postcards", name, [])
	var start = (s.layout_seed + s.round + s.turn) % notes.size()
	var fact = notes[start]
	for i in notes.size():
		var candidate = notes[(start + i) % notes.size()]
		if candidate not in seen:
			fact = candidate
			break
	if fact not in seen:
		seen.append(fact)
		g.passport.set_value("postcards", name, seen)
		if g.net.persist:
			g.passport.save(g.passport_path)
	var panel = g.frame(g.ui, g.PAPER, 1026, 96, 383, 164, 24, 5)
	g.flag(panel, s.country, 21, 16, 48)
	g.txt(panel, name, 82, 10, 286, 48, 22 if name.length() < 23 else 16, g.BLUE, 0, true)
	g.txt(panel, fact, 21, 54, 344, 102, 19, g.INK, 0, true)
	var tw = panel.create_tween()
	if not g.world.reduced_motion:
		(
			tw
			. tween_property(panel, "position:x", 1026., .35)
			. from(1455.)
			. set_trans(Tween.TRANS_CUBIC)
			. set_ease(Tween.EASE_OUT)
		)
	tw.tween_interval(7.)
	tw.tween_property(panel, "modulate:a", 0., .55)
	tw.tween_callback(panel.queue_free)


func voters():
	return g.s.get("participants", []).filter(
		func(i): return g.s.players[i].id == g.net.local_id and i not in g.s.locked
	)


func keyboard(event):
	if (
		not event is InputEventKey
		or not event.pressed
		or event.echo
		or not g.s.get("party_kind", "")
	):
		return false
	for slot in voters():
		var index = KEYS[slot].find(OS.get_keycode_string(event.keycode).to_upper())
		if index >= 0:
			g.net.command("vote", slot * 4 + index)
			return true
	return false


func submit(index):
	if g.s.party_kind:
		var slots = voters()
		if slots:
			g.net.command("vote", slots.front() * 4 + index)
	else:
		g.net.command("answer", index)


func party(parent, reveal):
	var s = g.s
	var p = g.frame(parent, g.INK, 15, 155, 254, 121 + 59 * s.participants.size(), 23, 6)
	g.txt(p, s.party_kind, 0, 9, 254, 42, 27, g.GOLD)
	g.txt(p, RULES[s.party_kind], 13, 51, 228, 61, 17, g.PAPER, 1, true)
	var local = voters()
	for j in s.participants.size():
		var i = s.participants[j]
		var name = Race.display(s.players[i])
		var row = g.frame(
			p, g.MINT if not reveal and i in s.locked else g.SKY, 10, 116 + j * 59, 234, 52, 16
		)
		g.txt(row, name, 6, 0, 222, 26, 18)
		var hint = "Locked in" if i in s.locked else "Thinking..."
		if i in local:
			hint = ("Click or " if i == local.front() else "") + KEYS[i] + " for ABCD"
		if reveal:
			hint = "+2 pts" if i in s.party_prizes else "No extra points"
		g.txt(row, hint, 5, 24, 224, 24, 16, g.BLUE)


func rules():
	var p = g.dialog(754, 645, g.help)
	g.txt(p, "Extra rules", 20, 24, 714, 55, 34)
	var notes = [
		[
			"Postcards",
			"A local fact appears as you travel. It never selects your next question. Read it again in My collection > Travel room."
		],
		[
			"Choose route",
			"After space 5, trade one regular roll for an Easy walk of 3 or an Impossible flight of 5 when both paths are clear."
		],
		[
			"50 / 50",
			"Once each race, hide two wrong answers. The timer keeps running. Save it for END if you like."
		],
		[
			"Risk it",
			"Once per race, risk a bonus of up to 4 on a harder card. Double it or lose the movement. Accuracy and streaks still count."
		],
		[
			"Party rounds",
			"Turn these on in the lobby. Starting on turn 2, every third turn brings shared questions. Use the four keys beside your name in ABCD order."
		]
	]
	for i in notes.size():
		var y = 96 + 91 * i
		g.txt(p, notes[i][0], 32, y, 176, 80, 21, g.BLUE, 0, true)
		g.txt(p, notes[i][1], 209, y, 505, 80, 19, g.INK, 0, true)
	g.btn(p, "Back", 247, 565, 260, 55, g.help, g.GOLD)
