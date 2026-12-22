extends "res://game/keepsakes.gd"


func arrive(game, panel, skip, animate):
	var profile = game.tour.profile
	var sky = game.frame(panel, Color("9ce4fa"), 30, 121, 1140, 363, 14)
	sky.clip_contents = true
	stage(game, sky, Rect2(0, 0, 1140, 363), 5.5, -10.)
	for i in 9:
		ball(self, Vector3(-10 + i * 2.6, -.8, -7), Vector3(6, 4 + i % 3, 4), "72c5a4")
	box(self, Vector3(0, -.12, 1), Vector3(23, .23, 13), "8ba4ae")
	for i in 12:
		box(self, Vector3(i * 1.7 - 9, .01, -1.6), Vector3(.85, .02, .12), "fff5d5")
	for z in [-3.5, .4]:
		box(self, Vector3(0, .01, z), Vector3(19, .02, .06), "ffca47")
	# Glass concourse and control tower.
	box(self, Vector3(5, .75, -4.3), Vector3(8, 1.5, 1.5), "236486")
	box(self, Vector3(5, 1.55, -4.3), Vector3(8.4, .17, 2), "fff4d0")
	for i in 11:
		box(self, Vector3(1.1 + .77 * i, .75, -3.5), Vector3(.08, 1.5, .1), "addfee")
	box(self, Vector3(6.5, 1.35, -4), Vector3(.78, 2.7, .8), "ffedde")
	box(self, Vector3(6.5, 2.65, -4), Vector3(1.6, .76, 1.6), "205270")
	box(self, Vector3(6.5, 3.1, -4), Vector3(1.8, .16, 1.8), "fa6148")
	var plane = g.world.make_plane(self)
	plane.scale = Vector3.ONE * 4.5
	for i in 6:
		ball(plane, Vector3(-.22 + i * .08, .04, .1), Vector3(.044, .048, .03), "15516a")
	for x in [-.17, .28]:
		ball(plane, Vector3(x, -.12, .06), Vector3(.09, .09, .05), "17314d")
	var gate = Vector3(-1.3, .74, -1.6)
	plane.position = gate
	var cast = Race.CAST.duplicate()
	cast.erase(profile.avatar)
	cast.insert(2, profile.avatar)
	var hero
	for i in cast.size():
		var pet = animal(self, cast[i])
		pet.position = Vector3((i - 2.5) * 2.47, 0, 2.2)
		pet.pose(Pet.Mood.HAPPY, false)
		pet.elapsed = i * .32
		pet.greeting = true
		if cast[i] == profile.avatar:
			hero = pet
			outfit(hero, profile.gear, profile.look)
			hero.scale *= 1.24
			hero.position.z += .5
		if g.world.reduced_motion:
			pet._process(0.)
			pet.set_process(false)
	if not animate or g.world.reduced_motion:
		skip.hide()
		return
	var spot = hero.position
	hero.hide()
	hero.position = gate + Vector3(.9, -.74, 1)
	plane.position = Vector3(-11, 3, -1.6)
	plane.rotation.z = .12
	var landing = create_tween()
	landing.tween_property(plane, "position", Vector3(-4.8, .74, -1.6), 1.45)
	landing.parallel().tween_property(plane, "rotation:z", 0., .42).set_delay(1.1)
	landing.tween_property(plane, "position", gate, 1.55).set_trans(Tween.TRANS_QUAD).set_ease(
		Tween.EASE_OUT
	)
	landing.tween_callback(hero.show)
	landing.tween_property(hero, "position", spot, 1.2).set_trans(Tween.TRANS_SINE)
	landing.tween_callback(skip.hide)
