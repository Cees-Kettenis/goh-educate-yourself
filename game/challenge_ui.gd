extends Control
## One timed attempt when a traveller lands on a golden regional cup space.
const Race = preload("res://game/race.gd")
const Puzzle = preload("res://game/challenge.gd")
const Clothes = preload("res://game/clothes.gd")
const Pet = preload("res://game/pet.gd")
const Places = preload("res://game/destinations.gd")
const SWATCHES = {
	"Amber": "ffad18",
	"Black": "151728",
	"Blue": "3598ed",
	"Cobalt": "1742a0",
	"Gold": "ffcd31",
	"Green": "1caa61",
	"Indigo": "432b93",
	"Ochre": "be7928",
	"Olive": "85912a",
	"Red": "e42c3b",
	"Rose": "ff83a3",
	"Ruby": "a80741",
	"Rust": "a94324",
	"Sand": "e9cda0",
	"White": "ffffff",
	"Yellow": "ffed53"
}
var g
var puzzle
var code
var area
var clock
var timer_bar
var tiles = []
var check_button
var progress
var show_memory = false
var memory_panel
var pattern_colour


func open(game, target):
	g = game
	code = target
	# The event is part of the race. Keep it intact underneath the Esc menu.
	var dim = g.frame(g.ui, Color("0e314c99"), 0, 0, 1440, 810, 0)
	var container = g.frame(dim, g.PAPER, 265, 73, 910, 664, 33, 10)
	name = "CupEvent"
	container.add_child(self)
	size = container.size
	pattern_colour = Color(Clothes.catalog[code].colors[0])
	if pattern_colour.get_luminance() > .56:
		pattern_colour = pattern_colour.darkened(.42)
	var idx = g.tour.codes.find(code)
	g.flag(self, idx, 32, 25, 74)
	g.txt(self, Places.names[idx], 126, 14, 566, 36, 20, g.BLUE, 0)
	g.txt(self, Puzzle.catalog[code].title, 125, 44, 589, 53, 34, g.INK, 0)
	g.frame(self, g.GOLD, 725, 33, 150, 48, 24)
	g.txt(self, "+%d spaces" % Race.EVENT_BONUS, 725, 33, 150, 48, 22)
	g.frame(self, Color("dedfce"), 32, 107, 846, 2, 1)
	intro()


func reset():
	if is_instance_valid(area):
		area.hide()
		area.queue_free()
	tiles.clear()
	area = g.frame(self, Color.TRANSPARENT, 0, 115, 910, 545, 0)


func intro():
	reset()
	var item = Puzzle.catalog[code]
	g.txt(area, item.prompt, 50, 0, 810, 95, 28, g.INK, 1, true)
	g.frame(area, g.SKY, 41, 110, 307, 302, 62)
	var player = g.s.players[0]
	g.animated_pet(
		area,
		player.avatar,
		Pet.Mood.THINKING,
		player.cap,
		Vector2(40, 69),
		1.,
		player.gear,
		player.look
	)
	g.txt(area, "Regional cup event", 364, 132, 499, 52, 30, g.BLUE)
	g.txt(area, Puzzle.RULES[item.kind], 390, 195, 450, 96, 25, g.INK, 1, true)
	g.txt(area, "15 seconds   •   No penalty for a miss", 367, 308, 494, 44, 21, g.BLUE)
	g.btn(area, "Pass", 87, 447, 329, 65, leave, g.SKY, 26)
	g.btn(area, "Play event", 436, 447, 387, 65, begin, g.GOLD, 28)


func begin():
	reset()
	puzzle = Puzzle.new(code)
	show_memory = puzzle.memory()
	g.txt(area, puzzle.item.prompt, 37, 3, 836, 78, 25, g.INK, 1, true)
	clock = g.txt(area, "", 729, 430, 175, 40, 24, g.INK)
	g.frame(area, g.SKY, 62, 86, 786, 9, 5)
	timer_bar = g.frame(area, g.MINT, 62, 86, 786, 9, 5)
	draw_task()
	puzzle.begin(g.net.match_time_ms())
	tick(g.net.match_time_ms())


func draw_task():
	var kind = puzzle.item.kind
	if show_memory:
		memory_panel = g.frame(area, Color.TRANSPARENT, 0, 0, 910, 411, 0)
		g.txt(memory_panel, "Remember this sequence", 30, 123, 850, 58, 29, g.BLUE)
		for i in 4:
			var block = g.frame(memory_panel, g.INK, 40 + i * 210, 205, 195, 103, 22)
			var word = puzzle.preview()[i]
			g.txt(block, word, 5, 0, 185, 103, 25, g.PAPER)
			add_swatch(block, word)
		g.txt(memory_panel, puzzle.hint, 32, 324, 846, 64, 25, g.BLUE)
		return
	var hint = puzzle.hint
	if kind == "match":
		for i in 3:
			var label = g.frame(area, g.INK, 43 + i * 278, 110, 269, 71, 19)
			g.txt(label, "%d. %s" % [i + 1, puzzle.clues[i]], 6, 0, 257, 71, 20, g.PAPER, 1, true)
	else:
		g.txt(area, hint, 20, 99, 870, 81, 23, g.BLUE, 1, true)
	if kind == "mirror":
		for i in 12:
			var colour = pattern_colour if i in puzzle.pattern else g.SKY
			g.frame(area, colour, 207 + (i % 3) * 74, 183 + (i / 3) * 57, 66, 48, 12)
		g.frame(area, g.BLUE, 452, 182, 5, 218, 2)
		for i in 12:
			tile(i, 489 + (i % 3) * 74, 183 + (i / 3) * 57, 66, 46)
	elif kind == "trail":
		for i in 9:
			tile(i, 111 + (i % 3) * 233, 183 + (i / 3) * 75, 220, 60)
	else:
		var columns = 2 if puzzle.choices.size() == 4 else 3
		var w = 384 if columns == 2 else 255
		var shift = 53 if puzzle.choices.size() == 3 else 0
		for i in puzzle.choices.size():
			tile(i, 49 + (i % columns) * (w + 16), 196 + shift + (i / columns) * 107, w, 88)
	progress = g.txt(area, "", 45, 425, 683, 49, 20, g.BLUE, 0, true)
	g.btn(area, "Undo", 48, 475, 217, 51, undo, g.SKY, 21)
	check_button = g.btn(area, "Check", 539, 470, 322, 57, submit, g.GOLD, 24)
	update_tiles()


func add_swatch(parent, word):
	if SWATCHES.has(word):
		var swatch = g.frame(
			parent, Color(SWATCHES[word]), (parent.size.x - 99) / 2, parent.size.y - 24, 99, 12, 6
		)
		swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE


func tile(i, x, y, w, h):
	var button = g.btn(area, "", x, y, w, h, choose.bind(i), g.SKY, 22)
	tiles.append(button)
	if puzzle.memory() or puzzle.item.kind == "queue":
		add_swatch(button, puzzle.choices[i])


func update_tiles():
	for i in tiles.size():
		var b = tiles[i]
		var index = puzzle.selected.find(i)
		var colour = g.MINT if index >= 0 else g.SKY
		if puzzle.item.kind == "trail" and i == int(puzzle.item.path[0]):
			colour = g.GOLD
		if puzzle.item.kind == "mirror":
			if index >= 0:
				colour = pattern_colour
		else:
			var text = puzzle.choices[i]
			if index >= 0 and puzzle.ordered:
				text = "%d.  %s" % [index + 1, text]
			b.text = text
			b.add_theme_font_size_override(
				"font_size", mini(23, int((b.size.x - 20) * 1.62 / text.length()))
			)
		b.add_theme_stylebox_override("normal", g.style(colour, 15, 3))
		b.add_theme_stylebox_override("hover", g.style(colour.lightened(.06), 15, 3, 2, g.BLUE))
	check_button.disabled = puzzle.selected.size() != puzzle.answer.size()
	progress.text = "%d / %d selected" % [puzzle.selected.size(), puzzle.answer.size()]
	if puzzle.item.kind == "spell":
		progress.text += "     " + "".join(puzzle.selected.map(func(i): return puzzle.choices[i]))


func choose(i):
	puzzle.choose(i, g.net.match_time_ms())
	g.audio.play("click", -19.0)
	update_tiles()


func undo():
	if puzzle.can_select(g.net.match_time_ms()) and puzzle.selected:
		puzzle.selected.pop_back()
		update_tiles()


func submit():
	tick(g.net.match_time_ms(), true)


func _process(_delta):
	if puzzle and not puzzle.finished and is_visible_in_tree():
		tick(g.net.match_time_ms())


func tick(now, checking = false):
	if puzzle.finished:
		return
	if show_memory and now >= puzzle.opens:
		show_memory = false
		memory_panel.hide()
		memory_panel.queue_free()
		draw_task()
	var remaining = maxi(0, (puzzle.opens if show_memory else puzzle.deadline) - now)
	var duration = Puzzle.MEMORY_MS if show_memory else Puzzle.LIMIT_MS
	clock.text = "%d s" % ceili(remaining / 1000.)
	timer_bar.size.x = 786. * remaining / duration
	timer_bar.modulate = g.ROSE if remaining < 3000 and not show_memory else Color.WHITE
	if checking or now >= puzzle.deadline:
		puzzle.check(now)
		if puzzle.finished:
			result(now >= puzzle.deadline)


func result(timeout):
	g.audio.play("right" if puzzle.won else "wrong")
	reset()
	var headline = (
		"Challenge complete!" if puzzle.won else ("Time’s up!" if timeout else "Not quite!")
	)
	g.txt(area, headline, 25, 7, 860, 71, 38, g.INK)
	if puzzle.item.kind == "mirror":
		for i in 12:
			for j in 2:
				var on = i in puzzle.pattern if j == 0 else i in puzzle.answer
				g.frame(
					area,
					pattern_colour if on else g.SKY,
					220 + 253 * j + (i % 3) * 73,
					88 + (i / 3) * 48,
					65,
					41,
					10
				)
	else:
		var block = g.frame(area, g.SKY, 40, 82, 830, 188, 25)
		g.txt(block, "Solution", 20, 11, 790, 50, 21, g.BLUE)
		if puzzle.item.kind == "match":
			for i in 3:
				g.txt(block, puzzle.clues[i], 22, 55 + i * 38, 361, 38, 22, g.INK, 2)
				g.txt(block, "=", 390, 55 + i * 38, 50, 38, 20, g.BLUE)
				g.txt(
					block, puzzle.choices[puzzle.answer[i]], 447, 55 + i * 38, 361, 38, 22, g.INK, 0
				)
		else:
			g.txt(block, puzzle.solution(), 23, 55, 784, 113, 24, g.INK, 1, true)
	var message = (
		"Move ahead %d spaces!" % Race.EVENT_BONUS
		if puzzle.won
		else "Stay on this space. No penalty."
	)
	g.txt(area, message, 36, 292, 838, 95, 25, g.BLUE, 1, true)
	g.btn(area, "Continue", 210, 424, 490, 65, leave, g.GOLD, 25)


func leave():
	g.net.race.finish_event(puzzle != null and puzzle.won)
	g.net.publish()
