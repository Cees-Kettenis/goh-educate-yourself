extends RefCounted
## A puzzle lives for one attempt. Answers use tile indices, never button text.
static var catalog = JSON.parse_string(FileAccess.get_file_as_string("res://data/challenges.json"))
const RULES = {
	"match": "Match the clues from left to right.",
	"order": "Select the steps from first to last.",
	"spell": "Tap the fragments to build the name.",
	"echo": "Memorise four tiles, then tap them in order.",
	"reverse": "Memorise four tiles, then tap them backwards.",
	"queue": "Read both clues and put the three tiles in order.",
	"count": "Choose two amounts that add up to the target.",
	"pick": "Select all the correct tiles, in any order.",
	"trail": "Start on gold. Tap each stop along the route.",
	"mirror": "Copy the left side onto the right as a mirror image."
}
const LIMIT_MS = 15000
const MEMORY_MS = 3500
var code
var item
var choices = []
var answer = []
var clues = []
var pattern = []
var selected = []
var hint = ""
var ordered = true
var started = false
var finished = false
var won = false
var opens = 0
var deadline = 0


func _init(country):
	code = country
	item = catalog[code]
	hint = RULES[item.kind]
	ordered = item.kind not in ["pick", "count", "mirror"]
	match item.kind:
		"match":
			clues = item.pairs.keys()
			clues.shuffle()
			clues.resize(3)
			var labels = clues.map(func(c): return item.pairs[c])
			set_tiles(labels, labels)
		"pick":
			set_tiles(item.items + item.other, item.items)
			hint = "Choose %d tiles in any order." % answer.size()
		"order", "spell":
			set_tiles(item.items, item.items)
		"echo", "reverse":
			choices = item.items.duplicate()
			choices.shuffle()
			answer = range(choices.size())
			answer.shuffle()
			answer.resize(4)
			if item.kind == "reverse":
				answer.reverse()
			hint = (
				"Repeat the sequence backwards."
				if item.kind == "reverse"
				else "Repeat the sequence in order."
			)
		"queue":
			var line = item.items.duplicate()
			line.shuffle()
			line.resize(3)
			var facts = []
			for i in 2:
				if randi() % 2:
					facts.append("%s before %s" % [line[i], line[i + 1]])
				else:
					facts.append("%s after %s" % [line[i + 1], line[i]])
			facts.shuffle()
			hint = "   •   ".join(facts)
			set_tiles(line, line)
		"count":
			# Differences on a Golomb ruler are unique, so only one pair can match.
			var amounts = [0, 1, 4, 10, 12, 17]
			amounts.shuffle()
			var offset = randi_range(1, 6)
			for i in amounts.size():
				choices.append("%s   •   %d" % [item.items[i], amounts[i] + offset])
			answer = range(amounts.size())
			answer.shuffle()
			answer.resize(2)
			var target = amounts[answer[0]] + amounts[answer[1]] + offset * 2
			hint = "Choose two for a total of %d %s." % [target, item.unit]
		"trail":
			choices = item.items.duplicate()
			var directions = []
			var previous = int(item.path[0])
			for stop in item.path.slice(1):
				var next = int(stop)
				directions.append({1: "Right", -1: "Left", 3: "Down", -3: "Up"}[next - previous])
				answer.append(next)
				previous = next
			hint = "From gold   •   " + "   •   ".join(directions)
		"mirror":
			choices = range(12)
			for tile in item.tiles:
				var cell = int(tile)
				pattern.append(cell)
				answer.append(3 * (cell / 3) + 2 - cell % 3)


func set_tiles(labels, solution):
	choices = labels.duplicate()
	choices.shuffle()
	if ordered and choices == solution:
		choices.push_back(choices.pop_front())
	for value in solution:
		answer.append(choices.find(value))


func memory():
	return item.kind in ["echo", "reverse"]


func preview():
	var line = answer.duplicate()
	if item.kind == "reverse":
		line.reverse()
	return line.map(func(i): return choices[i])


func begin(now):
	if started:
		return
	started = true
	opens = now + (MEMORY_MS if memory() else 0)
	deadline = opens + LIMIT_MS


func can_select(now):
	return started and not finished and now >= opens and now < deadline


func choose(i, now):
	if not can_select(now) or i < 0 or i >= choices.size():
		return
	if item.kind == "trail" and i == int(item.path[0]):
		return
	if i in selected:
		selected.erase(i)
	elif selected.size() < answer.size():
		selected.append(i)


func check(now):
	if not started or finished or now < opens:
		return
	if now < deadline and selected.size() != answer.size():
		return
	finished = true
	won = (
		now < deadline
		and (selected == answer if ordered else answer.all(func(i): return i in selected))
	)


func solution():
	if item.has("solution"):
		return item.solution
	if item.kind == "mirror":
		return "The coloured squares show the matching pattern."
	var parts = []
	for j in answer.size():
		var text = choices[answer[j]]
		if item.kind == "match":
			text = clues[j] + " = " + text
		parts.append(text)
	return ("" if item.kind == "spell" else "   •   ").join(parts)
