extends SceneTree
const Race = preload("res://game/race.gd")
const Deck = preload("res://game/deck.gd")


func _initialize():
	seed(481)
	var punctuation = RegEx.create_from_string("[^\\p{L}\\p{N}]+")
	var total = 0
	var local = 0
	var owners = {}
	var toys = preload("res://game/toys.gd").new()
	var dishes = preload("res://game/dishes.gd").new(toys)
	for name in Race.COUNTRIES:
		var d = Deck.new(name, false)
		assert(d.stamps.size() == 12, name)
		var discoveries = 0
		var plates = 0
		var facts = {}
		var prompts = {}
		var notes = {}
		for level in Deck.COUNTS.size():
			assert(d.piles[level].size() == Deck.COUNTS[level], name + " tier " + str(level))
			assert(d.piles[level].any(func(card): return not card[9].has("general")))
			assert(d.piles[level].any(func(card): return card[9].has("general")))
			for card in d.piles[level]:
				assert(card.size() == 10 and int(card[0]) == level)
				if card[9].format == "discovery":
					assert(
						(
							level == 3
							and card[8].begins_with("https://")
							and not card[9].has("general")
						)
					)
					discoveries += 1
				var image = card[9].get("picture", "")
				if image.begins_with("dish-"):
					var plate = toys.group(toys)
					dishes.serve(plate, image.trim_prefix("dish-"), Race.COUNTRIES.find(name))
					assert(plate.get_child(-1).get_child_count() > 0, name)
					plate.free()
					plates += 1
				elif image in ["rice", "skewers"]:
					plates += 1
				var key = card[1].strip_edges().to_lower()
				var prompt = " " + punctuation.sub(key, " ", true).strip_edges() + " "
				var answer = punctuation.sub(card[2].to_lower(), " ", true).strip_edges()
				assert(not prompt.contains(" " + answer + " "), name + " " + key)
				assert(not key.contains("? think ") and not key.contains("you fly from"))
				assert(not prompts.has(key), name + " " + key)
				assert(not facts.has(card[9].id))
				assert(not notes.has(card[6]), name + " " + card[6])
				prompts[key] = true
				facts[card[9].id] = true
				notes[card[6]] = true
				# The two local names describe the same summit on the border.
				if card[2] in ["Maja e Korabit", "Golem Korab"]:
					for option in card.slice(3, 6):
						assert(option not in ["Maja e Korabit", "Golem Korab"])
				var choices = {}
				for option in card.slice(2, 6):
					assert(not choices.has(option.to_lower()))
					choices[option.to_lower()] = true
				for col in range(1, 8):
					assert(not card[col].strip_edges().is_empty())
				if not card[9].has("general"):
					assert(not owners.has(card[9].id), name + " shares a local card")
					owners[card[9].id] = name
					local += 1
				total += 1
		assert(facts.size() == 700)
		assert(discoveries == 1 and plates > 0, name)
	toys.free()
	assert(Deck.shared.size() == 700)
	# Exercise complete shuffle cycles on a large and a small local pack.
	for name in ["Malaysia", "Nauru"]:
		var deck = Deck.new(name, false)
		for level in 4:
			var drawn = {}
			for i in Deck.COUNTS[level]:
				var row = deck.draw(level)
				assert(not drawn.has(row[9].id))
				drawn[row[9].id] = true
			assert(deck.unused[level].is_empty())
			assert(deck.draw(level).size() == 10)
	var general = 0
	for trial in 100:
		var d = Deck.new("Malaysia", false)
		for i in 12:
			general += int(d.draw(i % 4)[9].has("general"))
	assert(general > 170 and general < 310)
	check_persistence()
	print(
		"Verified ",
		total,
		" slots across ",
		Race.COUNTRIES.size(),
		" boards, ",
		local,
		" local cards. General draws ",
		general,
		"/1200."
	)
	quit()


func check_persistence():
	var directory = ProjectSettings.globalize_path("user://test-deck-" + str(OS.get_process_id()))
	assert(DirAccess.make_dir_recursive_absolute(directory) == OK)
	var first = Deck.new("Malaysia", true, directory)
	for i in 16:
		first.draw(0)
	assert(not first.general_history.is_empty())
	var resumed = Deck.new("Malaysia", true, directory)
	assert(resumed.unused == first.unused)
	assert(resumed.subjects == first.subjects)
	assert(resumed.formats == first.formats)
	assert(resumed.recent == first.recent)
	assert(resumed.answers == first.answers)
	var other = Deck.new("Nauru", true, directory)
	assert(other.general_history == first.general_history)
	for i in 20:
		var next = other.draw(0)
		assert(next[9].id not in first.general_history)
	for file in DirAccess.get_files_at(directory):
		DirAccess.remove_absolute(directory.path_join(file))
	DirAccess.remove_absolute(directory)
