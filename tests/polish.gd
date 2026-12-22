extends SceneTree
const Race = preload("res://game/race.gd")
const Tour = preload("res://game/tour.gd")
const Awards = preload("res://game/awards.gd")
var game


func _initialize():
	run.call_deferred()


func press(parent, caption):
	for b in parent.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled and caption in [b.text, b.accessibility_name]:
			b.pressed.emit()
			return
	assert(false, "Missing button " + caption)


func check_order():
	var path = "user://journal-%d.cfg" % OS.get_process_id()
	var tour = Tour.new(path)
	for code in ["MY", "TH", "SG", "MY"]:
		var race = Race.new()
		assert(tour.start(race, code))
		race.player().pos = race.s.length
		race.s.chosen = 0
		race.s.correct = 0
		race.finish_reveal()
		tour = Tour.new(path)
	assert(tour.profile.win_order == ["MY", "TH", "SG"])
	assert(tour.earlier_wins().is_empty())
	assert(tour.souvenir_order() == tour.profile.win_order)
	assert(ConfigFile.new().save(path) == OK)
	tour = Tour.new(path)
	assert(tour.recovered and tour.profile.win_order == ["MY", "TH", "SG"])
	tour.save()
	assert(not tour.recovered and not tour.storage_error)
	assert(Tour.new(path + ".bak").profile.win_order == ["MY", "TH", "SG"])
	tour.profile.win_order.clear()
	assert(tour.earlier_wins().size() == 3)
	for suffix in ["", ".bak"]:
		DirAccess.remove_absolute(path + suffix)


func run():
	check_order()
	var t = Tour.new("")
	game = load("res://main.tscn").instantiate()
	game.tour = t
	game.travel.tour = t
	game.net.persist = false
	game.preferences.path = "user://polish-test-%d.cfg" % OS.get_process_id()
	root.add_child(game)
	game.travel.open()
	press(game.ui, "Create your passport")
	press(game.overlay, ">")
	game.overlay.find_children("*", "LineEdit", true, false)[0].text = "Scout"
	press(game.overlay, "Issue passport")
	assert(t.profile.passport_ready and t.profile.nickname == "Scout" and t.profile.avatar == 1)
	game.preferences.toggle("patterns")
	assert(game.travel.globe.skin.get_shader_parameter("patterns"))
	DirAccess.remove_absolute(game.preferences.path)
	game.travel.launch()
	var race = game.net.race
	race.player().pos = race.s.length
	race.move(-12, "setback")
	assert(race.player().backtracked == 12)
	race.s.tour.best_streak = 5
	race.player().right = 5
	race.player().total = 6
	win(race)
	assert(t.profile.trips.size() == 1 and t.profile.trips[0].result == "Won")
	assert(t.profile.journal.current_wins == 1)
	assert(t.profile.journal.drop == 12 and t.profile.journal.streak == 5)
	assert(t.star_count() == 3 and not t.can_equip(t.Cup.CROWN))
	press(game.ui, "Continue travelling")
	for code in t.codes:
		t.profile.records[code] = {"stars": [true, true, true], "wins": 1, "accuracy": 90}
	for chapter in t.chapters:
		t.profile.cups[chapter] = true
	assert(t.can_equip(t.Cup.CROWN) and t.star_count() == 591)
	game.travel.collection()
	press(game.ui, "Travel journal")
	press(game.overlay, "<")
	press(game.overlay, ">")
	press(game.overlay, "Back")
	game.travel.equip(t.Cup.CROWN)
	assert(game.net.gear == t.Cup.CROWN)
	game.travel.open()
	game.travel.launch(t.routes.size())
	race = game.net.race
	race.s.players[1].pos = race.s.length - 1
	win(race)
	assert(t.profile.journal.gap == 1)
	press(game.ui, "Homecoming")
	assert(t.profile.journal.best_wins == 2)
	press(game.overlay, "Skip")
	press(game.overlay, "Journey recap")
	press(game.overlay, "Credits")
	press(game.overlay, "Pause")
	press(game.overlay, "Resume")
	press(game.overlay, "Back")
	game.preferences.toggle("reduced_motion")
	press(game.overlay, "Credits")
	press(game.overlay, "Next")
	press(game.overlay, "Previous")
	press(game.overlay, "Back")
	press(game.overlay, "Travel journal")
	press(game.overlay, "Race log")
	press(game.overlay, "Previous race")
	press(game.overlay, "Latest")
	press(game.overlay, "Back")
	DirAccess.remove_absolute(game.preferences.path)
	press(game.overlay, "Back")
	press(game.ui, "World Tour")
	game.net.host(false)
	for i in 4:
		game.net.command("add")
	game.net.command("start")
	race = game.net.race
	race.s.players[0].sixes = 2
	race.s.players[1].sixes = 2
	assert(Awards.winners(race.s.players, "sixes")[1].contains(", "))
	race.s.phase = "over"
	race.s.finishers = [0]
	game.net.publish()
	var country = game.s.country
	press(game.ui, "Class awards")
	press(game.overlay, "Back")
	press(game.ui, "Random rematch")
	assert(game.s.phase == "lobby" and game.s.country != country and game.s.players.size() == 6)
	game.net.command("start")
	assert(game.s.players[0].sixes == 0)
	await process_frame
	print("Passport, map patterns, journal, crown, world finale, awards and rematch passed.")
	quit()


func win(race):
	race.s.turn = 0
	race.player().pos = race.s.length
	race.s.chosen = 0
	race.s.correct = 0
	race.finish_reveal()
	game.net.publish()
