extends "res://game/toys.gd"
## Populate the strip players see along the route. The same board gets the same scenery.
var rng = RandomNumberGenerator.new()
var shores: Array[PackedVector2Array] = []
var occupied = []
var country: int
var expanded: bool
var trim: Array
var remaining = []
var scene_order = []
var houses_built = 0
var house_offset = 0


func populate(atlas, points, unit, landmarks, layout_seed, shared_coast = null):
	country = atlas.theme
	expanded = atlas.index >= 4
	trim = atlas.style.trim
	remaining = [
		[market, terraces.bind(true), terraces.bind(false), lodge, city],
		[pagoda, gate, city, terraces.bind(true)],
		[city, canyon, cactus],
		[tulips, canal_house, pasture]
	][country]
	if expanded:
		remaining = [market, city, lodge]
		if country != 2:
			remaining.append_array([terraces.bind(true), pasture])
		else:
			remaining.append(canyon)
	rng.seed = layout_seed
	house_offset = layout_seed % 720
	scene_order = [0, 1, 3] if expanded or country != 2 else [0, 1, 2]
	for j in range(2, 0, -1):
		var k = rng.randi_range(0, j)
		var temp = scene_order[k]
		scene_order[k] = scene_order[j]
		scene_order[j] = temp
	occupied = landmarks.duplicate()
	for poly in atlas.coasts[3]:
		var ring = PackedVector2Array()
		for p in poly:
			ring.append(Vector2(p[0], p[1]) / unit)
		shores.append(ring)
	# Reserve sites for small animated scenes before filling the gaps.
	var local_sites = []
	for i in range(1, points.size(), 3):
		if local_sites.size() == 3:
			break
		for j in 28:
			var angle = j * TAU / 14
			var p = (
				points[i] / unit
				+ Vector3(cos(angle), 0, sin(angle)) * (2.07 + 0.84 * floor(j / 14.0))
			)
			if clear(p, 0.897, points, unit) and on_land(p, 0.45):
				local_sites.append(p)
				occupied.append([p, 0.897])
				break
	# Place larger pieces first so small details can fill the gaps.
	for pass_index in 3:
		for i in points.size():
			var center = points[i] / unit
			var attempts = [24, 16, 21][pass_index]
			var placed = 0
			for j in attempts:
				var dir = Vector2.from_angle(rng.randf_range(0, TAU))
				var p = center + Vector3(dir.x, 0, dir.y) * rng.randf_range(1.14, 4.47)
				var radius = [0.72, 0.43, 0.16][pass_index]
				if not clear(p, radius, points, unit):
					continue
				var land = on_land(p, radius * 0.41)
				if not land:
					continue
				var prop = group(self, p)
				prop.rotation.y = rng.randf_range(-0.51, 0.51)
				prop.scale = Vector3.ONE * rng.randf_range(0.81, 1.03)
				if pass_index == 0:
					village(prop)
				elif pass_index == 1:
					if rng.randf() < 0.35:
						dwelling(prop)
					else:
						tree(prop)
				else:
					ground_cover(prop)
				occupied.append([p, radius])
				placed += 1
				if placed == [2, 4, 7][pass_index]:
					break
	batch(self)
	coast(points, unit, shared_coast)
	for i in local_sites.size():
		local_scene(local_sites[i], i)


func clear(p, radius, points, unit):
	# Reserve the projected silhouette as well as the base, especially in front of a tile.
	var top = p - Vector3.BACK * radius * 1.65
	for point in points:
		var tile = point / unit
		var near = Geometry3D.get_closest_point_to_segment(tile, p, top)
		if tile.distance_squared_to(near) < pow(0.73 + radius, 2):
			return false
	for i in range(1, points.size()):
		if (
			p.distance_to(
				Geometry3D.get_closest_point_to_segment(p, points[i - 1] / unit, points[i] / unit)
			)
			< radius + 0.32
		):
			return false
	for item in occupied:
		if item[0].distance_squared_to(p) < pow(item[1] + radius, 2):
			return false
	return true


func on_land(at, margin):
	var p = Vector2(at.x, at.z)
	for ring in shores:
		if Geometry2D.is_point_in_polygon(p, ring):
			if margin == 0:
				return true
			for dir in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
				if not Geometry2D.is_point_in_polygon(p + dir * margin, ring):
					return false
			return true
	return false


func offshore(at):
	if on_land(at, 0):
		return false
	for i in 8:
		var dir = Vector2.from_angle(i * TAU / 8)
		if on_land(at + Vector3(dir.x, 0, dir.y) * 0.7, 0):
			return false
	return true


func canal_house(n):
	var brick = ["b44230", "275c7a", "db7735", "763741"][rng.randi_range(0, 3)]
	box(n, Vector3(0, 0.46, 0), Vector3(0.59, 0.92, 0.53), brick, 0.02)
	for i in 3:
		var width = 0.63 - i * 0.17
		box(n, Vector3(0, 0.94 + i * 0.11, 0), Vector3(width, 0.13, 0.55), brick, 0.015)
		box(n, Vector3(0, 1.01 + i * 0.11, 0), Vector3(width + 0.03, 0.04, 0.58), "fff2d9", 0.014)
	for i in 2:
		for d in [-1, 1]:
			var at = Vector3(0.15 * d, 0.47 + 0.29 * i, 0.275)
			box(n, at, Vector3(0.19, 0.235, 0.035), "fff2d9", 0.01)
			box(n, at + Vector3.BACK * 0.02, Vector3(0.14, 0.17, 0.035), "173952", 0.01)
	box(n, Vector3(0, 0.16, 0.27), Vector3(0.2, 0.32, 0.05), "204440", 0.016)


# A visit uses at most 568 houses on a 70-space board. Cycle through 720
# different combinations, changing the roof profile on every placement.
func dwelling(n):
	var pattern = (house_offset + houses_built * 137) % 720
	houses_built += 1
	var profile = pattern % 5
	var walls = [
		["ffac61", "ff775f", "66cdbc", "ffebba", "ffd465", "8acfe9"],
		["ffefda", "f4b882", "8fc9b8", "ffddba", "bf6752", "ffd47a"],
		["cc7858", "d99966", "e3b587", "f5c76c", "efd7a2", "9f5742"],
		["bb5b37", "da894f", "f3c679", "a7443b", "538aa6", "ebcfac"]
	]
	var wall = walls[country][pattern / 5 % 6]
	var roof = [trim[0], "245069", "cf582e", trim[1], "588b70", "7b423a"][pattern / 30 % 6]
	var detail = pattern / 180
	var base = n.get_child_count()
	box(n, Vector3.UP * 0.26, Vector3(0.67, 0.52, 0.54), wall, 0.036)
	box(n, Vector3(0, 0.16, 0.274), Vector3(0.15, 0.32, 0.04), "553938", 0.016)
	for d in [-1, 1]:
		box(n, Vector3(d * 0.22, 0.26, 0.278), Vector3(0.142, 0.18, 0.04), "fff5da", 0.012)
		box(n, Vector3(d * 0.22, 0.26, 0.303), Vector3(0.104, 0.14, 0.02), "285376", 0.008)
	match profile:
		0:
			for d in [-1, 1]:
				box(n, Vector3(0, 0.61, d * 0.17), Vector3(0.83, 0.082, 0.43), roof, 0.027).rotation.x = (
					d * 0.52
				)
			box(n, Vector3(0, 0.59, 0), Vector3(0.64, 0.21, 0.26), wall, 0.03)
		1:
			cone(n, Vector3.UP * 0.68, 0.6, 0.094, 0.36, roof, 4).rotation.y = PI / 4
		2:
			box(n, Vector3.UP * 0.54, Vector3(0.76, 0.092, 0.63), "ffefd0")
			box(n, Vector3.UP * 0.64, Vector3(0.54, 0.18, 0.42), roof)
		3:
			box(n, Vector3.UP * 0.545, Vector3(0.77, 0.08, 0.61), roof)
			ball(n, Vector3.UP * 0.58, Vector3(0.54, 0.45, 0.54), roof)
		4:
			for d in [-1, 1]:
				box(n, Vector3(d * 0.186, 0.695, 0), Vector3(0.56, 0.081, 0.67), roof, 0.023).rotation.z = (
					-d * 0.78
				)
			cone(n, Vector3.UP * 0.52, 0.33, 0.012, 0.74, wall, 4).rotation.x = PI / 2
	match detail:
		0:
			box(n, Vector3(-0.2, 0.65, 0.1), Vector3(0.124, 0.41, 0.139), "914328")
		1:
			box(n, Vector3(0, 0.397, 0.35), Vector3(0.55, 0.056, 0.24), roof).rotation.x = 0.23
			for d in [-1, 1]:
				cone(n, Vector3(d * 0.235, 0.18, 0.42), 0.023, 0.023, 0.39, "faf4df", 6)
		2:
			for d in [-1, 1]:
				ball(n, Vector3(d * 0.222, 0.092, 0.343), Vector3(0.24, 0.18, 0.2), "569c3d")
		3:
			box(n, Vector3(0, 0.044, 0.36), Vector3(0.56, 0.088, 0.18), "ffe1a6")
	var stretch = Vector3(0.89 + profile * 0.045, 0.81 + detail * 0.113, 1)
	for j in range(base, n.get_child_count()):
		var node = n.get_child(j)
		node.transform = node.transform.scaled(stretch)


## The picture quiz needs the original lanterns and canal house.
func house(n):
	if country == 3 and not expanded:
		canal_house(n)
		return
	var wall = [
		["f6aa58", "f0735f", "75c5bd"],
		["fff1cc", "f8dfb4", "ffe7b9"],
		["d27752", "ebac68", "e0c484"]
	][country % 3][rng.randi_range(0, 2)]
	var roof = ["b33731", "323e62", "4a8296"][country % 3]
	if expanded:
		roof = trim[rng.randi_range(0, 1)]
	box(n, Vector3(0, 0.26, 0), Vector3(0.67, 0.52, 0.54), wall, 0.04)
	box(n, Vector3(0, 0.16, 0.274), Vector3(0.15, 0.32, 0.04), "553938", 0.016)
	for d in [-1, 1]:
		box(n, Vector3(d * 0.22, 0.26, 0.278), Vector3(0.142, 0.18, 0.04), "fff5da", 0.012)
		box(n, Vector3(d * 0.22, 0.26, 0.303), Vector3(0.104, 0.14, 0.02), "285376", 0.008)
		box(n, Vector3(0, 0.61, d * 0.17), Vector3(0.83, 0.082, 0.43), roof, 0.027).rotation.x = (
			d * 0.52
		)
	box(n, Vector3(0, 0.59, 0), Vector3(0.64, 0.21, 0.26), wall, 0.03)
	if country == 0:
		for j in 7:
			box(n, Vector3((j - 3) * 0.094, 0.378, 0.36), Vector3(0.096, 0.064, 0.24), "fff5d9" if j % 2 else "ec4640", 0.018).rotation.x = 0.32
	elif country == 1:
		box(n, Vector3(0, 0.73, 0), Vector3(0.86, 0.08, 0.08), roof, 0.03)
		for d in [-1, 1]:
			ball(n, Vector3(0.35 * d, 0.365, 0.334), Vector3(0.119, 0.18, 0.12), "ec392d")
	else:
		box(n, Vector3(-0.2, 0.65, 0.1), Vector3(0.13, 0.37, 0.15), "89483a", 0.02)
		box(n, Vector3(0, 0.03, 0.34), Vector3(0.66, 0.06, 0.17), "fff3cf", 0.02)


func tree(n):
	if expanded and country == 1:
		cone(n, Vector3.UP * 0.23, 0.082, 0.067, 0.47, "834431")
		for k in 3:
			cone(
				n,
				Vector3.UP * (0.5 + 0.25 * k),
				0.4 - k * 0.075,
				0.017,
				0.62,
				["186648", "288450", "48aa4f"][k],
				8
			)
		return
	var leaves = [
		["338e49", "6aba3f", "28805a"],
		["ee749f", "ffa3c3", "ffd3d9"],
		["4e8060", "739d64", "89b87e"],
		["1b804e", "62a549", "3d9046"]
	][country]
	cone(n, Vector3.UP * 0.32, 0.095, 0.05, 0.64, "84543a", 8)
	for j in 3:
		var size = 0.59 if j == 1 else 0.47
		ball(
			n,
			Vector3((j - 1) * 0.22, 0.57 + (j % 2) * 0.22, j * 0.08),
			Vector3(size, size * 0.91, size),
			leaves[j]
		)
	if country == 1:
		for j in 5:
			ball(
				n,
				Vector3(rng.randf_range(-0.32, 0.32), 0.015, rng.randf_range(0.1, 0.42)),
				Vector3(0.09, 0.03, 0.07),
				"ff9cad"
			)


func ground_cover(n):
	if country == 3:
		var color = ["f14151", "ffb910", "f25caa", "ff6230"][rng.randi_range(0, 3)]
		for i in 3:
			var x = (i - 1) * 0.15
			var z = 0.08 * (i % 2)
			box(n, Vector3(x, 0.11, z), Vector3(0.034, 0.22, 0.034), "196442")
			cone(n, Vector3(x, 0.26, z), 0.045, 0.081, 0.145, color, 7)
		return
	var rock = country == 2 and rng.randf() < 0.6
	for j in 3:
		if rock:
			box(
				n,
				Vector3(0.12 * (j - 1), 0.05, 0.06 * j),
				Vector3(0.2, 0.17, 0.16),
				"bc633e" if j % 2 else "db8446",
				0.06
			)
		else:
			ball(n, Vector3(0.084 * (j - 1), 0.12, 0), Vector3(0.104, 0.28, 0.132), "42874a" if j % 2 else "73ab33").rotation.z = (
				(1 - j) * 0.67
			)
	if not rock:
		ball(
			n,
			Vector3(0.0, 0.24, 0.06),
			Vector3.ONE * 0.135,
			["ffd345", "ff7091", "fff8db"][rng.randi_range(0, 2)]
		)


## Draw each coastal scene without replacement, even on a 70-space route.
const COAST_SCENES = [
	"palm", "rocks", "beacon", "whale", "sail", "raft", "turtle", "buoy", "treasure", "ferry"
]


func coast(points, unit, shared_coast):
	var scenes = COAST_SCENES.duplicate() if shared_coast == null else shared_coast
	var candidates = range(points.size())
	while scenes and candidates:
		var i = candidates.pop_at(rng.randi_range(0, candidates.size() - 1))
		for attempt in 12:
			var dir = Vector2.from_angle(rng.randf() * TAU)
			var at = points[i] / unit + Vector3(dir.x, 0, dir.y) * rng.randf_range(2.05, 4.64)
			if not offshore(at) or not clear(at, 0.86, points, unit):
				continue
			var kind = scenes.pop_at(rng.randi_range(0, scenes.size() - 1))
			var n = group(self, at + Vector3.DOWN * 0.29)
			n.rotation.y = rng.randf_range(-0.64, 0.64)
			n.name = "Coast_" + kind
			occupied.append([at, 1.54])
			sea_scene(n, kind)
			if shared_coast != null:
				return
			break


func sea_scene(n, kind):
	if kind in ["palm", "rocks", "beacon"]:
		reef(n, kind)
		return
	var motion = n.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	var rate = rng.randf_range(1.1, 1.92)
	for d in [-1, 1]:
		motion.tween_property(n, "position:y", -0.27 + 0.062 * d, rate)
		motion.parallel().tween_property(n, "rotation:z", d * 0.077, rate)
	match kind:
		"whale":
			ball(n, Vector3.ZERO, Vector3(1.31, 0.83, 0.88), "336398")
			for side in [-1, 1]:
				ball(n, Vector3(0.27, 0.188, side * 0.34), Vector3.ONE * 0.11, "142943")
				ball(n, Vector3(-0.65, 0.19, side * 0.17), Vector3(0.38, 0.12, 0.4), "397ab2").rotation.x = (
					side * -0.61
				)
				for j in 3:
					ball(
						n,
						Vector3(side * 0.066 * j, 0.48 + 0.106 * j, 0),
						Vector3.ONE * 0.096,
						"edffff"
					)
		"turtle":
			ball(n, Vector3.ZERO, Vector3(0.94, 0.58, 0.77), "248458")
			ball(n, Vector3(0.5, 0.086, 0), Vector3.ONE * 0.39, "88ce47")
			for side in [-1, 1]:
				ball(n, Vector3(0.55, 0.16, side * 0.15), Vector3.ONE * 0.069, "183452")
				for d in [-1, 1]:
					ball(n, Vector3(d * 0.22, 0.05, side * 0.37), Vector3(0.23, 0.15, 0.44), "87c746").rotation.y = (
						d * side * 0.47
					)
			for j in 5:
				cone(
					n,
					Vector3(0.22 * cos(j * TAU / 5), 0.235, 0.156 * sin(j * TAU / 5)),
					0.116,
					0.09,
					0.064,
					"54b846",
					6
				)
		"raft", "treasure":
			for j in 5:
				cone(n, Vector3(0, 0.06, (j - 2) * 0.172), 0.09, 0.09, 1.23, "bd6931" if j % 2 else "eda949").rotation.z = (
					PI / 2
				)
			if kind == "treasure":
				box(n, Vector3.UP * 0.34, Vector3(0.7, 0.43, 0.42), "823b20")
				for d in [-1, 1]:
					box(n, Vector3(0.24 * d, 0.34, 0), Vector3(0.083, 0.46, 0.45), "fdb925")
				box(n, Vector3(0, 0.35, 0.216), Vector3(0.13, 0.14, 0.04), "ffcb45")
			else:
				cone(n, Vector3.UP * 0.55, 0.035, 0.027, 0.92, "573825")
				cone(n, Vector3.UP * 1.04, 0.64, 0.07, 0.29, "ee3e46", 8)
				ball(n, Vector3(0.31, 0.23, 0.18), Vector3.ONE * 0.26, "ffdd34")
		"buoy":
			for j in 4:
				cone(
					n,
					Vector3.UP * (0.11 + j * 0.154),
					0.43 - j * 0.09,
					0.34 - j * 0.09,
					0.16,
					"f04733" if j % 2 == 0 else "fff4e1"
				)
			ball(n, Vector3.UP * 0.736, Vector3.ONE * 0.22, "ffc827")
		"sail", "ferry":
			box(
				n,
				Vector3.ZERO,
				Vector3(1.28, 0.38, 0.57),
				"be3b28" if kind == "sail" else "1a4773",
				0.16
			)
			box(n, Vector3.UP * 0.19, Vector3(1.19, 0.08, 0.53), "fff6cf")
			if kind == "sail":
				cone(n, Vector3.UP * 0.76, 0.03, 0.03, 1.19, "53352b")
				for d in [-1, 1]:
					var sail = cone(
						n,
						Vector3(d * 0.22, 0.74, 0),
						0.33,
						0,
						0.84,
						"fffafa" if d == 1 else "ffc931",
						3
					)
					sail.scale.z = 0.24
					sail.rotation.z = d * 0.32
			else:
				box(n, Vector3.UP * 0.39, Vector3(0.8, 0.37, 0.41), "fcffff")
				cone(n, Vector3(-0.28, 0.67, 0), 0.102, 0.098, 0.31, "ed5339")
				for j in 4:
					box(
						n,
						Vector3((j - 1.5) * 0.181, 0.42, 0.21),
						Vector3(0.135, 0.144, 0.04),
						"22678c"
					)


func reef(n, kind):
	# Small sandbars sit below the high-water line around the coast.
	ball(n, Vector3.DOWN * 0.05, Vector3(1.52, 0.135, 1.08), "40cbca")
	ball(n, Vector3.ZERO, Vector3(1.31, 0.16, 0.89), "ffda86")
	if kind == "palm":
		cone(n, Vector3(0.09, 0.43, 0), 0.096, 0.052, 0.78, "ad5525", 9).rotation.z = -0.26
		for j in 7:
			var a = j * TAU / 7
			var leaf = ball(
				n,
				Vector3(0.18 + 0.245 * sin(a), 0.81 + 0.033 * (j % 3), 0.245 * cos(a)),
				Vector3(0.215, 0.12, 0.58),
				["16a460", "78ca39", "28b558"][j % 3]
			)
			leaf.rotation = Vector3(0.28, a, 0)
	elif kind == "beacon":
		for j in 4:
			cone(
				n,
				Vector3.UP * (0.173 + j * 0.212),
				0.237 - 0.027 * j,
				0.21 - 0.027 * j,
				0.22,
				"e63e32" if j % 2 else "fff4da",
				10
			)
		cone(n, Vector3.UP * 0.96, 0.19, 0.19, 0.06, "214858")
		cone(n, Vector3.UP * 1.075, 0.125, 0.125, 0.17, "ffc336")
		cone(n, Vector3.UP * 1.22, 0.21, 0, 0.15, "c42f2a")
	else:
		for j in 3:
			cone(
				n,
				Vector3((j - 1) * 0.255, 0.13, 0),
				0.23,
				0.125,
				0.19 + 0.32 * (j % 2),
				"526782",
				6
			)
	for j in 5:
		var p = Vector3(-0.23 + 0.081 * j, 0.139, 0.23)
		ball(n, p, Vector3(0.109, 0.15 + 0.063 * (j % 2), 0.1), ["ff584a", "ff9c63", "ffdd37"][j % 3]).rotation.z = (
			0.37 * (2 - j)
		)


func village(n):
	if remaining:
		ball(
			n,
			Vector3.DOWN * 0.055,
			Vector3(1.66, 0.17, 1.39),
			["64af43", "83bb56", "ce7941", "5da74b"][country]
		)
		remaining.pop_at(rng.randi_range(0, remaining.size() - 1)).call(n)
		return
	# Smaller settlements have different footprints, roofs, gardens and orientations.
	var places = rng.randi_range(2, 4)
	var angle = rng.randf_range(0, TAU)
	for i in places:
		var offset = Vector3.RIGHT.rotated(Vector3.UP, angle + i * TAU / places)
		var start = n.get_child_count()
		if i == 0 or (i == 2 and places == 4):
			dwelling(n)
		else:
			tree(n)
		var local = Transform3D(
			Basis(Vector3.UP, rng.randf_range(-0.7, 0.7)).scaled(
				Vector3.ONE * rng.randf_range(0.43, 0.72)
			),
			offset * rng.randf_range(0.26, 0.49)
		)
		for j in range(start, n.get_child_count()):
			n.get_child(j).transform = local * n.get_child(j).transform


func terraces(n, forest):
	for j in 4:
		cone(n, Vector3(0, 0.08 + j * 0.143, -0.065 * j), 0.68 - j * 0.125, 0.65 - j * 0.122, 0.151, ["3b9f46", "8bc631", "58ac2b", "acd934"][j], 12).scale.z = 0.86
	if forest:
		for j in 3:
			var p = Vector3(0.28 * (j - 1), 0.56 + 0.22 * (j % 2), -0.14)
			cone(n, p, 0.054, 0.035, 0.64, "783916", 7)
			for k in 3:
				cone(
					n,
					p + Vector3.UP * (0.22 + 0.14 * k),
					0.25 - 0.054 * k,
					0.0,
					0.4,
					["12684e", "168552", "47ac58"][k],
					8
				)
	else:
		for j in 3:
			for k in 5:
				ball(
					n,
					Vector3(0.152 * (k - 2), 0.165 + j * 0.143, 0.467 - 0.17 * j),
					Vector3(0.19, 0.121, 0.14),
					"258143"
				)


func market(n):
	var wall = ["ee754c", "4cbdac", "efa734"][rng.randi_range(0, 2)]
	box(n, Vector3(0, 0.5, -0.1), Vector3(1.0, 0.99, 0.64), wall)
	box(n, Vector3(0, 1.01, -0.1), Vector3(1.09, 0.089, 0.75), "ffeec1")
	for j in 8:
		box(n, Vector3(j * 0.126 - 0.44, 1.09, -0.1), Vector3(0.121, 0.098, 0.66), "ad3929").rotation.x = 0.16
		var cloth = "ed3832" if j % 2 else "fff4cb"
		box(n, Vector3(j * 0.126 - 0.44, 0.556, 0.36), Vector3(0.127, 0.061, 0.432), cloth).rotation.x = 0.33
		ball(n, Vector3(j * 0.126 - 0.44, 0.46, 0.55), Vector3(0.132, 0.119, 0.073), cloth)
	for j in 3:
		var x = 0.303 * (j - 1)
		box(n, Vector3(x, 0.809, 0.224), Vector3(0.224, 0.29, 0.067), "fff2bf")
		box(n, Vector3(x, 0.808, 0.259), Vector3(0.158, 0.217, 0.043), "184765")
		box(n, Vector3(x, 0.287, 0.236), Vector3(0.255, 0.38, 0.06), "572942")
		box(n, Vector3(x, 0.128, 0.45), Vector3(0.291, 0.151, 0.198), "964323")
		for k in 3:
			ball(
				n,
				Vector3(x + 0.084 * (k - 1), 0.241, 0.447),
				Vector3.ONE * 0.102,
				["e8341c", "ffc30c", "7ac622"][j]
			)


func lodge(n):
	for d in [-1, 1]:
		for z in [-1, 1]:
			cone(n, Vector3(0.393 * d, 0.17, z * 0.194), 0.047, 0.047, 0.34, "7c3924")
		box(n, Vector3(0, 0.82, 0.198 * d), Vector3(1.31, 0.11, 0.62), "873938").rotation.x = (
			d * 0.69
		)
	box(n, Vector3(0, 0.483, 0), Vector3(1.123, 0.42, 0.54), "d98837")
	for j in 4:
		box(n, Vector3(0.256 * (j - 1.5), 0.489, 0.279), Vector3(0.169, 0.243, 0.051), "462338")


func pagoda(n):
	for j in 3:
		var w = 0.781 - 0.126 * j
		var h = 0.245 + 0.398 * j
		box(n, Vector3.UP * h, Vector3(w, 0.416, w), "db3720")
		for d in [-1, 0, 1]:
			box(n, Vector3(d * w * 0.287, h, w * 0.502), Vector3(0.103, 0.18, 0.033), "ffda88")
		cone(n, Vector3.UP * (h + 0.213), w * 1.04, w * 0.341, 0.246, "213a5e", 4).rotation.y = (
			PI / 4
		)
	cone(n, Vector3.UP * 1.473, 0.077, 0.008, 0.411, "ffc229")


func gate(n):
	for d in [-1, 1]:
		cone(n, Vector3(0.391 * d, 0.55, 0), 0.075, 0.063, 1.1, "e7351d")
		cone(n, Vector3(0.391 * d, 0.139, 0), 0.088, 0.083, 0.222, "232e45")
		ball(n, Vector3(0.524 * d, 0.631, 0), Vector3(0.132, 0.205, 0.135), "ffa32f")
	for y in [0.78, 1.007]:
		box(n, Vector3.UP * y, Vector3(1.225, 0.097, 0.12), "cc2e14")
	box(n, Vector3.UP * 1.102, Vector3(1.34, 0.111, 0.213), "1f2947")
	box(n, Vector3.UP * 0.89, Vector3(0.124, 0.252, 0.1), "ffc23c")


func city(n):
	for j in 3:
		var x = (j - 1) * 0.363
		var h = [0.86, 1.42, 1.08][j]
		box(n, Vector3(x, h / 2, 0), Vector3(0.354, h, 0.402), ["275789", "317592", "506599"][j])
		for k in int(h / 0.18):
			box(
				n,
				Vector3(x, 0.149 + 0.17 * k, 0),
				Vector3(0.369, 0.066, 0.421),
				"ffdf6e" if k % 3 == 0 else "84cdf0",
				0.009
			)
		if country == 1:
			box(
				n,
				Vector3(x + 0.069, h * 0.57, 0.225),
				Vector3(0.095, h * 0.68, 0.081),
				["ff4483", "ff483d", "51fbec"][j]
			)
	cone(n, Vector3.UP * 1.544, 0.029, 0.005, 0.305, "e02a39")


func canyon(n):
	for j in 3:
		var h = [0.56, 1.09, 0.793][j]
		for k in 3:
			cone(
				n,
				Vector3(0.356 * (j - 1), h * (k + 0.5) / 3, 0),
				0.362 - 0.061 * k,
				0.309 - 0.062 * k,
				h * 0.345,
				["963723", "bf4721", "e26d29"][k],
				7
			)
	cactus(n)


func cactus(n):
	for j in 7:
		var a = j * TAU / 7
		ball(n, Vector3(0.13 * sin(a), 0.182, 0.377 + 0.109 * cos(a)), Vector3(0.105, 0.47, 0.109), "6b963e").rotation = Vector3(
			0.77, a, 0
		)


func tulips(n):
	for j in 4:
		box(n, Vector3(0, 0.052, (j - 1.5) * 0.222), Vector3(1.24, 0.11, 0.206), "316d38")
		for k in 6:
			var p = Vector3(0.196 * (k - 2.5), 0.143, (j - 1.5) * 0.222)
			cone(n, p, 0.026, 0.027, 0.201, "318639", 6)
			cone(
				n,
				p + Vector3.UP * 0.135,
				0.052,
				0.091,
				0.145,
				["f93c66", "fbb80e", "a05adc", "ef3819"][j],
				7
			)


func pasture(n):
	for d in [-1, 1]:
		for j in 3:
			box(n, Vector3(0.476 * (j - 1), 0.17, 0.343 * d), Vector3(0.07, 0.317, 0.071), "fff1cb")
		box(n, Vector3(0, 0.219, 0.343 * d), Vector3(1.09, 0.069, 0.059), "fff1cb")
		for x in [-1, 1]:
			box(n, Vector3(x * 0.171, 0.19, d * 0.107), Vector3(0.085, 0.31, 0.083), "39293a")
		ball(n, Vector3(0.132 * d, 0.443, 0.092), Vector3.ONE * 0.201, "32293c")
	box(n, Vector3(0, 0.36, 0), Vector3(0.633, 0.321, 0.31), "fff8ed", 0.119)
	box(n, Vector3(0.321, 0.51, 0.06), Vector3(0.271, 0.302, 0.262), "463749")
	box(n, Vector3(0.4, 0.455, 0.152), Vector3(0.236, 0.129, 0.19), "ff9fa0")


func mill(n):
	cone(n, Vector3.UP * 0.455, 0.378, 0.236, 0.91, "9e4527", 10)
	cone(n, Vector3.UP * 0.986, 0.36, 0, 0.377, "214954", 10)
	box(n, Vector3(0, 0.175, 0.346), Vector3(0.159, 0.33, 0.08), "452932")
	for d in [-1, 1]:
		box(n, Vector3(0, 0.81, 0.295), Vector3(0.108, 1.413, 0.054), "ffefbc").rotation.z = (
			d * 0.785
		)
	ball(n, Vector3(0, 0.81, 0.334), Vector3.ONE * 0.172, "e73223")


# Moving details live outside the static MultiMeshes.
func local_scene(at, zone):
	var base = group(self, at)
	base.rotation.y = rng.randf_range(-0.35, 0.35)
	match scene_order[zone]:
		0:
			vendor(base)
		1:
			train(base)
		2:
			kangaroo(base)
		3:
			canal(base)
	base.name = "Visit" + str(zone)


func vendor(base):
	box(base, Vector3(0, 0.28, 0), Vector3(0.96, 0.38, 0.46), "dc4521")
	for d in [-1, 1]:
		cone(base, Vector3(0.34 * d, 0.155, 0.224), 0.16, 0.16, 0.072, "17314c").rotation.x = PI / 2
		ball(base, Vector3(0.34 * d, 0.155, 0.27), Vector3.ONE * 0.124, "ffd945")
		cone(base, Vector3(0.415 * d, 0.676, 0), 0.027, 0.027, 0.545, "833f29")
	box(base, Vector3.UP * 0.48, Vector3(1.07, 0.055, 0.51), "ffdfab")
	for i in 9:
		var x = (i - 4) * 0.132
		var tint = "ffb222" if i % 2 else "fff4db"
		box(base, Vector3(x, 0.998, 0), Vector3(0.132, 0.057, 0.77), tint, 0.012).rotation.x = 0.19
		ball(base, Vector3(x, 0.91, 0.36), Vector3(0.134, 0.152, 0.079), tint)
	for i in 5:
		box(base, Vector3(0.067 * i - 0.3, 0.523, 0.095), Vector3(0.016, 0.022, 0.49), "ad6228")
		ball(base, Vector3(0.067 * i - 0.3, 0.553, 0), Vector3(0.069, 0.07, 0.26), "bc521e")
	cone(base, Vector3(0.207, 0.594, 0), 0.091, 0.112, 0.183, "457c92")
	for i in 3:
		var puff = ball(base, Vector3(0.207, 0.67, 0), Vector3.ONE * 0.083, "ffffffac")
		var rise = puff.create_tween().set_loops()
		rise.tween_interval(0.35 * i)
		rise.tween_property(puff, "position", Vector3(0.35, 1.23, -0.38), 1.3).from(
			Vector3(0.207, 0.67, 0)
		)
		rise.parallel().tween_property(puff, "scale", Vector3.ZERO, 1.3).from(Vector3.ONE * 0.133)
		rise.tween_interval(0.86 - 0.35 * i)


func train(base):
	for d in [-1, 1]:
		box(base, Vector3(0.742 * d, 0.23, 0), Vector3(0.19, 0.46, 0.3), "7597a6")
	box(base, Vector3(0, 0.412, 0), Vector3(1.95, 0.135, 0.42), "445774")
	var carriage = group(base, Vector3.UP * 0.641)
	box(carriage, Vector3.ZERO, Vector3(1.03, 0.322, 0.336), "fffae8", 0.147)
	box(carriage, Vector3(0, -0.053, 0), Vector3(1.006, 0.052, 0.348), "205691")
	for i in 5:
		box(
			carriage,
			Vector3((i - 2) * 0.163, 0.047, 0.16),
			Vector3(0.125, 0.099, 0.038),
			"143552",
			0.018
		)
	var t = carriage.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	for x in [-0.44, 0.44]:
		t.tween_property(carriage, "position:x", x, 1.82)
		t.tween_interval(0.86)


func canal(base):
	box(base, Vector3.UP * 0.044, Vector3(1.59, 0.082, 0.86), "29a5c3")
	for d in [-1, 1]:
		box(base, Vector3(0, 0.139, 0.42 * d), Vector3(1.594, 0.192, 0.097), "ad523b")
		for k in 7:
			box(
				base,
				Vector3(0.222 * (k - 3), 0.233, 0.42 * d),
				Vector3(0.212, 0.048, 0.113),
				"ffe2a3"
			)
	var houseboat = group(base, Vector3.UP * 0.16)
	box(houseboat, Vector3.ZERO, Vector3(0.872, 0.18, 0.381), "19395a", 0.082)
	box(houseboat, Vector3.UP * 0.139, Vector3(0.677, 0.19, 0.312), "fcf6de")
	for i in 4:
		box(
			houseboat,
			Vector3(0.152 * (i - 1.5), 0.15, 0.16),
			Vector3(0.112, 0.119, 0.041),
			"31748c"
		)
	box(houseboat, Vector3.UP * 0.249, Vector3(0.737, 0.054, 0.35), "e14c33")
	var t = houseboat.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	for x in [-0.33, 0.33]:
		t.tween_property(houseboat, "position:x", x, 2.31)


func kangaroo(base):
	var roo = group(base)
	var fur = "ba5329"
	for d in [-1, 1]:
		ball(roo, Vector3(0.096, 0.057, d * 0.105), Vector3(0.42, 0.111, 0.104), fur)
		ball(roo, Vector3(-0.044, 0.231, d * 0.109), Vector3(0.282, 0.368, 0.203), fur)
		ball(roo, Vector3(0.211, 0.385, d * 0.154), Vector3(0.103, 0.268, 0.119), fur).rotation.z = 0.67
		ball(roo, Vector3(0.104, 0.912, d * 0.082), Vector3(0.107, 0.312, 0.104), fur).rotation.z = 0.36
		ball(roo, Vector3(0.243, 0.743, d * 0.118), Vector3.ONE * 0.055, INK)
	ball(roo, Vector3(0.029, 0.394, 0), Vector3(0.355, 0.616, 0.342), fur).rotation.z = -0.41
	ball(roo, Vector3(0.199, 0.728, 0), Vector3(0.319, 0.293, 0.274), fur)
	ball(roo, Vector3(0.323, 0.686, 0), Vector3(0.227, 0.152, 0.193), MILK)
	ball(roo, Vector3(0.414, 0.719, 0), Vector3.ONE * 0.095, INK)
	cone(roo, Vector3(-0.381, 0.129, 0), 0.115, 0.031, 0.684, fur).rotation.z = 1.83
	var t = roo.create_tween().set_loops().set_trans(Tween.TRANS_QUAD)
	t.tween_interval(rng.randf_range(1.4, 3.2))
	for j in 2:
		t.tween_property(roo, "position:y", 0.251, 0.22).set_ease(Tween.EASE_OUT)
		t.tween_property(roo, "position:y", 0, 0.21).set_ease(Tween.EASE_IN)
