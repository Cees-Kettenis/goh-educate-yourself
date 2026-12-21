extends RefCounted
## END uses the same highest tier and history as an ordinary Goh space.
const Destinations = preload("res://game/destinations.gd")
const COUNTS = [280, 187, 140, 93]
const GENERAL = "res://data/general.json"
const LOCAL_CHANCE = 0.8
static var passports = JSON.parse_string(FileAccess.get_file_as_string("res://data/passports.json"))
static var shared = JSON.parse_string(FileAccess.get_file_as_string(GENERAL))
var piles = [[], [], [], []]
var unused = [[], [], [], []]
var stamps = []
var recent = []
var subjects = []
var formats = []
var answers = []
var general_history = []
var seen = {}
var history_path: String
var path: String
var version: String


func _init(country: String, persist: bool, directory := "user://"):
	var id = Destinations.names.find(country)
	var filename = country.to_lower() if id < 4 else "cards-" + Destinations.all[id].code
	var raw = FileAccess.get_file_as_string("res://data/" + filename + ".json")
	for row in JSON.parse_string(raw):
		piles[int(row[0])].append(row)
		if row[9].has("stamp"):
			stamps.append({"stamp": row[9].stamp, "note": row[6]})
	if id >= 4:
		for entry in passports[Destinations.all[id].code]:
			stamps.append({"stamp": entry[0], "note": entry[1]})
	# The general bank is stored once. Each board indexes only its tier deficits.
	for row in shared:
		var level = int(row[0])
		if piles[level].size() < COUNTS[level] and country not in row[9].get("exclude", []):
			piles[level].append(row)
	if persist:
		path = directory.path_join("deck-" + country + ".cfg")
		history_path = directory.path_join("general-history.cfg")
		version = (FileAccess.get_sha256(GENERAL) + raw).sha256_text()
		var save = ConfigFile.new()
		if save.load(history_path) == OK:
			general_history.assign(save.get_value("deck", "general", []))
		save = ConfigFile.new()
		if save.load(path) != OK or save.get_value("deck", "version", "") != version:
			return
		for i in piles.size():
			var ids = save.get_value("deck", str(i), [])
			if (
				ids is Array
				and ids.all(func(j): return j is int and j >= 0 and j < piles[i].size())
			):
				unused[i] = ids
		subjects.assign(save.get_value("deck", "subjects", []))
		recent.assign(save.get_value("deck", "recent", []))
		formats.assign(save.get_value("deck", "formats", []))
		answers.assign(save.get_value("deck", "answers", []))


func draw(level, local_first := false, regional := false):
	var pool = unused[level]
	var cards = piles[level]
	if pool.is_empty():
		pool.assign(range(cards.size()))
		pool.shuffle()
	# A previous solo race may have exhausted the local cards, leaving a long
	# tail of general trivia. Give this cup a local draw before using that tail.
	if regional:
		var fresh_local = func(i):
			var meta = cards[i][9]
			return not meta.has("general") and not seen.has(meta.id)
		if not pool.any(fresh_local):
			var refill = range(cards.size()).filter(fresh_local)
			refill.shuffle()
			pool.append_array(refill)
	# Prefer the board's own questions four times in five. After either
	# source runs out, finish the other before starting another cycle.
	var want_general = not regional and not local_first and randf() >= LOCAL_CHANCE
	var best = -1
	var pick = 0
	for i in range(pool.size() - 1, -1, -1):
		var card = cards[pool[i]]
		var meta = card[9]
		var general = meta.has("general")
		var topic = "Vocabulary" if meta.has("language") else card[7]
		var score = (
			64 * int(not seen.has(meta.id))
			+ 32 * int(not general or meta.id not in general_history)
			+ 16 * int(want_general == general)
			+ 8 * int(meta.family not in subjects)
			+ 4 * int(meta.format not in formats)
			+ 2 * int(topic not in recent)
			+ int(card[2].to_lower() not in answers)
		)
		if score > best:
			pick = i
			best = score
		if best == 127:
			break
	var chosen = cards[pool.pop_at(pick)]
	var info = chosen[9]
	seen[info.id] = true
	remember(recent, "Vocabulary" if info.has("language") else chosen[7], 3)
	remember(formats, info.format, 5)
	remember(subjects, info.family, 50)
	remember(answers, chosen[2].to_lower(), 10)
	if info.has("general"):
		remember(general_history, info.id, 100)
	if path:
		save_history(info.has("general"))
	return chosen


func remember(history, value, limit):
	history.append(value)
	if history.size() > limit:
		history.pop_front()


func save_history(general):
	var save = ConfigFile.new()
	save.set_value("deck", "version", version)
	save.set_value("deck", "subjects", subjects)
	save.set_value("deck", "recent", recent)
	save.set_value("deck", "formats", formats)
	save.set_value("deck", "answers", answers)
	for i in piles.size():
		save.set_value("deck", str(i), unused[i])
	if save.save(path) != OK:
		push_warning("Could not save question history.")
	if general:
		save = ConfigFile.new()
		save.set_value("deck", "general", general_history)
		if save.save(history_path) != OK:
			push_warning("Could not save shared trivia history.")
