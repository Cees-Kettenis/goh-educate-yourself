extends SceneTree
const Race = preload("res://game/race.gd")
const World = preload("res://game/world.gd")
const Tour = preload("res://game/tour.gd")
var checked = 0


func _initialize():
	run.call_deferred()


# Independent winding check avoids ray intersections exactly at a vertex.
static func inside(sample, rings):
	var q = Vector2(sample.x, sample.z)
	for ring in rings:
		var angle = 0.
		for i in ring.size():
			angle += (ring[i - 1] - q).angle_to(ring[i] - q)
		if absf(angle) > PI:
			return true
	return false


func inspect_land(scenery, points):
	var sites = scenery.countryside_sites
	assert(scenery.cultural_sites.size() == 2, scenery.code)
	assert(scenery.cultural_sites[0][1] != scenery.cultural_sites[1][1])
	var unit = scenery.scale.x
	for i in sites.size():
		var p = sites[i][0]
		var radius = sites[i][1]
		for j in 16:
			var sample = p + Vector3.RIGHT.rotated(Vector3.UP, j * TAU / 16) * (radius - .01)
			assert(inside(sample, scenery.shores), scenery.code)
		for j in range(1, points.size()):
			var near = Geometry3D.get_closest_point_to_segment(
				p, points[j - 1] / unit, points[j] / unit
			)
			assert(p.distance_to(near) >= radius + .31, scenery.code)
		for j in i:
			assert(p.distance_to(sites[j][0]) >= radius + sites[j][1] - .01, scenery.code)
	checked += 1
	return sites.size()


func run():
	var world = World.new()
	root.add_child(world)
	for country in Race.COUNTRIES.size():
		for length in Race.LENGTHS:
			var race = Race.new()
			race.add(1)
			race.s.country = country
			race.s.length = length
			race.start()
			race.s.layout_seed = 7321 + country * 100 + length
			world.board(race.s)
			var count = inspect_land(world.scenery, world.route_points)
			print(world.scenery.code, " ", length, " ", count)
			if world.scenery.code == "LA":
				assert(count >= 10)
			await process_frame
	var t = Tour.new("")
	t.profile.origin = "MY"
	for chapter in t.chapters:
		t.profile.cups[chapter] = true
	for code in t.codes:
		t.profile.records[code] = {"stars": [true, false, false], "wins": 1, "accuracy": 70}
	for i in t.routes.size():
		var cup = Race.new()
		assert(t.start(cup, "MY", i))
		world.board(cup.s)
		for section in world.sections:
			inspect_land(section.scenery, section.points)
		await process_frame
	assert(checked == 788)
	print("Checked all 591 country boards and 197 sections of 19 regional cups.")
	quit()
