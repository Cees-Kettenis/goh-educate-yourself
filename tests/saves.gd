extends SceneTree
## Exercise the slot buttons with real files under a temporary user directory.
const Saves = preload("res://game/saves.gd")
const Tour = preload("res://game/tour.gd")
const Globe = preload("res://game/globe.gd")
var game
var directory


func _initialize():
	run.call_deferred()


func run():
	directory = ProjectSettings.globalize_path("user://test-saves-%d" % OS.get_process_id())
	assert(DirAccess.make_dir_recursive_absolute(directory) == OK)
	var legacy = Tour.new(directory.path_join("world-tour.cfg"))
	legacy.profile.xp = 182
	legacy.profile.gear = 1
	legacy.profile.records = {
		"MY": {"accuracy": 91, "stars": [true, true, true], "wins": 2},
		"TH": {"accuracy": 81, "stars": [true, true, false], "wins": 1},
		"SG": {"accuracy": 67, "stars": [true, false, false], "wins": 1}
	}
	legacy.profile.topics = {"Music": [2, 3]}
	legacy.profile.cups = {"Western Europe": true}
	legacy.profile.runs = 6
	assert(legacy.save_traveller(["TH", "MY", "MY"], 1, "Mochi"))
	game = load("res://main.tscn").instantiate()
	game.saves = Saves.new(directory)
	game.tour = game.saves.read(game.saves.active)
	game.travel.tour = game.tour
	root.add_child(game)
	assert(game.saves.active == 1 and game.net.nickname == "Mochi")
	assert(game.tour.profile.origin == "MY")
	assert(game.tour.can_visit("NL") and not game.tour.can_visit("JP"))
	assert(not game.saves.select(0) and not game.saves.select(4))
	enter_tour(1)
	assert(game.tour.profile.records == legacy.profile.records)
	assert(game.travel.globe.colours.get_pixel(255, 0).to_html() == Globe.UNAVAILABLE.to_html())
	for code in ["MY", "SG", "TH", "BN", "JP"]:
		var globe = game.travel.globe
		globe.fly(code, false)
		var tint = globe.colours.get_pixel(game.tour.codes.find(code) + 1, 0)
		var expected = {
			"MY": Globe.COMPLETE,
			"TH": Globe.PARTIAL,
			"SG": Globe.PARTIAL,
			"BN": Globe.OPEN,
			"JP": Globe.UNAVAILABLE
		}
		assert(tint.to_html() == expected[code].to_html())
	game.travel.select("NL")
	game.travel.launch()
	var race = game.net.race
	race.deck.draw(0)
	race.deck.general_history = ["slot-one"]
	race.deck.save_history(true)
	game.s.players[0].stamps = [3]
	game.record_stamps()
	game.missed.append(["Old prompt"])
	var checkpoint = game.tour.profile.checkpoint.duplicate(true)
	game.travel.open()
	game.home()
	enter_tour(2)
	assert(not game.overlay and game.travel.choosing_start)
	game.open_countries(true)
	assert(game.tour.profile == Tour.new("").profile and game.missed.is_empty())
	assert(game.net.nickname == "" and game.net.gear == 0 and game.net.avatar == 0)
	assert(game.net.look == ["", "", ""] and not game.tour.can_wear(["MY", "", ""]))
	game.search_country.text = "NL"
	game.search_country.text_changed.emit("NL")
	game.search_country.text_submitted.emit("NL")
	assert(game.travel.code == "NL" and not game.travel.globe.travel)
	game.travel.launch()
	assert(game.net.s.tour.code == "NL" and not game.collected())
	assert(not game.net.race.deck.general_history and not game.net.race.deck.subjects)
	game.net.race.deck.draw(0)
	var second_history = game.net.race.deck.general_history.duplicate()
	game.s.players[0].stamps = [6]
	game.record_stamps()
	game.travel.open()
	switch_to(3)
	assert(game.tour.profile == Tour.new("").profile)
	assert(Saves.new(directory).active == 3)
	game.travel.select("BR")
	game.travel.launch()
	assert(game.net.s.tour.code == "BR" and not game.collected())
	game.travel.open()
	game.home()
	enter_tour(1)
	assert(game.tour.profile.checkpoint == checkpoint and game.net.nickname == "Mochi")
	assert(
		(
			game.tour.profile.cups == legacy.profile.cups
			and game.tour.profile.topics == legacy.profile.topics
		)
	)
	game.travel.launch(-1, true)
	assert(game.collected() == [3] and game.net.race.deck.general_history == ["slot-one"])
	assert(game.net.race.deck.subjects == race.deck.subjects)
	game.travel.open()
	game.home()
	switch_to(2)
	game.net.host(false)
	assert(game.net.s.players[0].nickname == "" and game.net.s.players[0].gear == 0)
	assert(game.net.race.save_dir == game.saves.directory(2))
	game.travel.open()
	game.travel.launch(-1, true)
	assert(game.collected() == [6] and game.net.s.tour.code == "NL")
	assert(game.net.race.deck.general_history == second_history)
	assert(game.saves.read(3).profile.checkpoint.tour.code == "BR")
	for slot in [2, 3]:
		var saved = game.saves.read(slot)
		assert(saved.codes.filter(saved.can_visit) == ["NL" if slot == 2 else "BR"])
	check_delete(checkpoint)
	game.net.close()
	for i in [3, 2, 1]:
		var folder = game.saves.directory(i)
		for file in DirAccess.get_files_at(folder):
			DirAccess.remove_absolute(folder.path_join(file))
		assert(DirAccess.remove_absolute(folder) == OK)
	print(
		"Three saves passed, including legacy progress, stamps, deck history, deletion and reuse."
	)
	quit()


func check_delete(checkpoint):
	game.travel.open()
	game.home()
	var saves = game.saves
	assert(not saves.delete_slot(0) and not saves.delete_slot(4))
	var unrelated = directory.path_join("deck-notes.cfg")
	assert(ConfigFile.new().save(unrelated) == OK)
	assert(ConfigFile.new().save(directory.path_join("world-tour.cfg.tmp")) == OK)
	game.save_picker(true)
	find_button("Delete Save 1").pressed.emit()
	find_button("Cancel").pressed.emit()
	assert(saves.read(1).profile.checkpoint == checkpoint)
	find_button("Delete Save 1").pressed.emit()
	game.dialog_back.call()
	assert(saves.read(1).profile.checkpoint == checkpoint)

	# Delete the original profile without removing the settings or other slots.
	find_button("Delete Save 1").pressed.emit()
	find_button("Delete Save 1").pressed.emit()
	assert(not find_button("Delete Save 1") and not saves.has_data(1))
	assert(saves.read(1).profile == Tour.new("").profile)
	assert(FileAccess.file_exists(unrelated) and Saves.new(directory).active == 2)
	assert(DirAccess.get_files_at(directory).size() == 2)
	assert(game.tour.profile.checkpoint.tour.code == "NL")
	assert(saves.read(3).profile.checkpoint.tour.code == "BR")

	# Deleting the active slot must also clear the in-memory traveller and passport.
	var first_click = find_button("Delete Save 2").get_global_rect()
	find_button("Delete Save 2").pressed.emit()
	assert(not first_click.intersects(find_button("Delete Save 2").get_global_rect()))
	assert(find_button("Cancel").has_focus())
	find_button("Delete Save 2").pressed.emit()
	assert(not find_button("Delete Save 2") and not saves.has_data(2))
	assert(DirAccess.get_files_at(saves.directory(2)).is_empty())
	assert(game.tour.profile == Tour.new("").profile and game.passport.get_sections().is_empty())
	assert(game.travel.tour == game.tour and game.stamps.is_empty())
	choose_slot(2)
	assert(game.travel.choosing_start and game.screen == "tour")
	game.travel.select("JP")
	game.travel.launch()
	assert(game.net.s.tour.code == "JP" and not game.net.race.deck.subjects)
	game.travel.open()
	game.save_picker()
	find_button("Delete Save 2").pressed.emit()
	find_button("Delete Save 2").pressed.emit()
	assert(game.travel.choosing_start and not saves.has_data(2))
	assert(saves.read(3).profile.checkpoint.tour.code == "BR")


func find_button(caption):
	for button in game.overlay.find_children("*", "Button", true, false):
		if caption in [button.text, button.accessibility_name]:
			return button
	return null


func enter_tour(slot):
	for button in game.ui.find_children("*", "Button", true, false):
		if button.text == "World Tour":
			button.pressed.emit()
			assert(game.overlay and game.screen == "home")
			choose_slot(slot)
			assert(not game.overlay and game.screen == "tour")
			return
	assert(false, "Missing World Tour button")


func switch_to(slot):
	game.save_picker()
	choose_slot(slot)


func choose_slot(slot):
	for label in game.overlay.find_children("*", "Label", true, false):
		if label.text.begins_with("Save %d " % slot):
			label.get_parent().pressed.emit()
			assert(game.saves.active == slot)
			return
	assert(false, "Missing save button")
