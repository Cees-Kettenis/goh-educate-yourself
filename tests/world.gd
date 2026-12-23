extends SceneTree
const Race = preload("res://game/race.gd")
const World = preload("res://game/world.gd")
const Countryside = preload("res://tests/countryside.gd")
const Destinations = preload("res://game/destinations.gd")


func _initialize():
	run.call_deferred()


func run():
	seed(721)
	var world = World.new()
	root.add_child(world)
	var routes = {}
	var combinations = {}
	var culture_sets = {}
	assert(Destinations.culture.size() == Race.COUNTRIES.size())
	var coasts = {}
	var min_sea = 10
	for i in Race.COUNTRIES.size():
		var d = Destinations.all[i]
		var profile = Destinations.culture[d.code]
		assert(profile.size() == 5 and Color.html_is_valid(profile[3]) and Color.html_is_valid(profile[4]))
		var models = profile.slice(0, 3)
		assert(not culture_sets.has(models), d.name)
		culture_sets[models] = true
		assert(i in Destinations.matches(d.regions[0], d.name))
		assert(i in Destinations.matches("All", d.code))
		var game = Race.new()
		game.add(1)
		game.s.country = i
		game.s.length = 70
		game.start()
		world.menu(i)
		world.board(game.s)
		assert(world.spots.size() == 71)
		for site in world.scenery.countryside_sites:
			for dir in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
				assert(Countryside.inside(site[0] + dir * (site[1] - .01), world.scenery.shores), d.code)
			for point in world.route_points:
				assert(site[0].distance_to(point / world.unit) >= site[1] + .72)
		if d.code == "LA":
			assert(world.scenery.countryside_sites.size() >= 10)
		assert(world.scenery.houses_built <= 2 * ceili(game.s.length / 10.0))
		assert(is_equal_approx(world.unit * world.map_root.scale.x, World.TILE_SIZE))
		var visits = world.scenery.scene_order.duplicate()
		visits.sort()
		assert(visits.size() >= 4 and not combinations.has(visits), d.name)
		combinations[visits] = true
		for kind in visits:
			assert(visits.count(kind) == 1)
			var stop = world.scenery.get_node_or_null("Visit_" + kind)
			assert(stop and stop.get_child_count() > 0, d.name + " " + kind)
		assert(world.weather.season == Destinations.visits[d.code][0])
		world.weather.advance(.1, Vector3.ZERO, true)
		var coast_key = hash(world.atlas.coasts)
		var route_key = hash(world.atlas.route.get_baked_points())
		assert(not coasts.has(coast_key) and not routes.has(route_key))
		coasts[coast_key] = true
		routes[route_key] = true
		var seen = {}
		for child in world.scenery.get_children():
			if child.name.begins_with("Coast_"):
				assert(not seen.has(child.name))
				seen[child.name] = true
		if d.code in world.scenery.INLAND:
			assert(not seen.has("Coast_whale") and not seen.has("Coast_palm"))
		min_sea = mini(min_sea, seen.size())
		assert(seen.size() <= ceili(game.s.length / 10.0))
		if i % 10 == 0:
			print(d.name, " checked")
		await process_frame
	print(routes.size(), " distinct routes and coastlines. Minimum coastal scenes ", min_sea)
	quit()
