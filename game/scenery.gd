extends "res://game/culture.gd"
## Populate the route first, then the open countryside. The same board gets the same scenery.
var rng = RandomNumberGenerator.new()
var shores: Array[PackedVector2Array] = []
var occupied = []
var country: int
var expanded: bool
var trim: Array
var climate = ""
var scene_order = []
var code = ""
var countryside_sites = []
var cultural_sites = []
var houses_built = 0
var house_offset = 0


func populate(atlas, points, unit, landmarks, layout_seed, shared_coast = null):
	code = atlas.style.code
	country = atlas.theme
	expanded = atlas.index >= 4
	trim = atlas.style.trim
	rng.seed = layout_seed
	house_offset = layout_seed % 720
	var profile = preload("res://game/destinations.gd").visits[code]
	climate = profile[0]
	scene_order = profile.slice(1)
	for j in range(scene_order.size() - 1, 0, -1):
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
	# Spread set pieces throughout the trip, even on 70-space routes.
	for segment in scene_order.size():
		var i = mini(points.size() - 1, int((segment + .38) * points.size() / scene_order.size()))
		var site = find_site(points, unit, i)
		if site != null:
			local_sites.append(site)
			occupied.append([site, 0.897])
	# Use two village-sized sites, away from each other and the animated stops.
	for j in 2:
		var anchor = int(points.size() * (.22 if j == 0 else .77))
		var site = find_site(points, unit, anchor)
		if site != null:
			var model = group(self, site)
			model.rotation.y = .28 if j == 0 else -.28
			var kind = profiles[code][j + 1]
			local_model(model, code, kind)
			assert(model.get_child_count() > 0, code + " " + kind)
			cultural_sites.append([site, kind])
			occupied.append([site, .897])
	# Leave clear ground around the landmarks and the moving pieces.
	for i in occupied.size():
		occupied[i] = [occupied[i][0], occupied[i][1] + .67]
	# The original maps also have a few hand-picked local buildings and fields.
	if not expanded and shared_coast == null:
		var sights = [
			[market, terraces.bind(false), lodge, city],
			[pagoda, city, terraces.bind(true)],
			[city, canyon],
			[tulips, canal_house, pasture],
		][country]
		for i in sights.size():
			var index = int((i + .76) * points.size() / sights.size())
			place_detail(points, unit, index, .86, sights[i])
	# Allow at most one settlement per ten spaces. Short cup legs already
	# have their own flag, monument and four or five moving scenes.
	if shared_coast == null:
		# Count the two new scenes against the generic village budget.
		var remaining = ceili((points.size() - 1) / 10.) - cultural_sites.size()
		if remaining > 0:
			scatter(points, unit, ceili((points.size() - 1.) / remaining), .93, village)
	scatter(points, unit, 3 if climate == "dust" else 2, .66, grove)
	scatter(points, unit, 1, .31, ground_cover)
	# Keep the same coastal selection and animated scenes for saved layouts.
	var previous = rng.state
	countryside(points, unit, shared_coast != null)
	rng.state = previous
	batch(self)
	coast(points, unit, shared_coast)
	for i in local_sites.size():
		local_scene(local_sites[i], i)


func countryside(points, unit, cup):
	# Sample the entire island. Jitter breaks up straight rows, while the
	# spacing keeps neighbouring patches separate on the overview.
	var bounds = Rect2(shores[0][0], Vector2.ZERO)
	for ring in shores:
		for vertex in ring:
			bounds = bounds.expand(vertex)
	var spacing = maxf(2.85, sqrt(bounds.get_area() / (110. if cup else 570.)))
	var patch_scale = clampf(spacing / 2.85, 1., 1.85)
	for row in ceili(bounds.size.y / spacing):
		for col in ceili(bounds.size.x / spacing):
			var radius = 1.04 * patch_scale
			var pos = null
			for attempt in 3:
				var offset = Vector2(rng.randf_range(.08, .92), rng.randf_range(.08, .92))
				var site = bounds.position + (Vector2(col, row) + offset) * spacing
				var candidate = Vector3(site.x, 0, site.y)
				if inland(candidate, radius) and clear(candidate, radius, points, unit):
					pos = candidate
					break
			if pos == null:
				continue
			var patch = group(self, pos)
			patch.rotation.y = rng.randf_range(-.8, .8)
			patch.scale = Vector3.ONE * rng.randf_range(.92, 1.18) * patch_scale
			var roll = rng.randf()
			if roll < .14 and not cup and houses_built + 2 <= 2 * (ceili((points.size() - 1) / 10.) - cultural_sites.size()):
				village(patch)
			elif roll < .34:
				low_hills(patch)
			elif roll < .51 and climate not in ["dust", "snow"]:
				if code == "NL":
					tulips(patch)
				else:
					terraces(patch, climate == "leaves")
			elif climate == "dust" and roll < .8:
				ground_cover(patch)
			else:
				cluster(patch, rng.randi_range(2, 4), false)
			occupied.append([pos, radius])
			countryside_sites.append([pos, radius])
	# Small islands often fall between grid samples. Try one tree at the
	# centre of each empty island, keeping the same road and shore checks.
	if not cup and countryside_sites.size() < 4:
		for ring in shores:
			var bounds_local = Rect2(ring[0], Vector2.ZERO)
			for vertex in ring:
				bounds_local = bounds_local.expand(vertex)
			var center = bounds_local.get_center()
			var at = Vector3(center.x, 0, center.y)
			if not inland(at, .68) or not clear(at, .68, points, unit):
				continue
			var sapling = group(self, at)
			sapling.scale = Vector3.ONE * .94
			tree(sapling)
			occupied.append([at, .68])
			countryside_sites.append([at, .68])


# Cardinal samples can miss a narrow inlet. Check the whole footprint.
func inland(at, margin):
	var center = Vector2(at.x, at.z)
	for ring in shores:
		# Confirm with an independent horizontal ray. A ray through a
		# coastline vertex can otherwise classify open water as land.
		if not Geometry2D.is_point_in_polygon(center, ring):
			continue
		var inside = false
		for i in ring.size():
			var a = ring[i - 1]
			var b = ring[i]
			if (a.y > center.y) != (b.y > center.y):
				if center.x < a.x + (b.x - a.x) * (center.y - a.y) / (b.y - a.y):
					inside = not inside
		if not inside:
			continue
		for i in ring.size():
			var edge = Geometry2D.get_closest_point_to_segment(center, ring[i-1], ring[i])
			if center.distance_squared_to(edge) < margin * margin:
				return false
		return true
	return false


func low_hills(parent):
	var tones = ["60b647", "92ce55", "478c49"]
	if climate == "dust":
		tones = ["cf844b", "ffba6a", "a65e41"]
	elif climate == "snow":
		tones = ["819aae", "eef7fe", "577690"]
	for i in 3:
		var h = [.68, .39, .29][i]
		var at = [Vector3.ZERO, Vector3(.39, 0, .18), Vector3(-.42, 0, .13)][i]
		cone(parent, at + Vector3.UP * h * .5, .48 if i == 0 else .31, .095, h, tones[[2, 0, 1][i]], 9)
		if not i:
			cone(parent, at + Vector3.UP * h * .88, .20, .045, h * .37, tones[1], 9)


# Each stretch gets a single opportunity, even if there is room for more.
# Skipping cramped or offshore sites keeps the empty stretches intentional.
func scatter(points, unit, stride, radius, build):
	for start in range(0, points.size() - 1, stride):
		var index = rng.randi_range(start, mini(start + stride - 1, points.size() - 1))
		place_detail(points, unit, index, radius, build)


func place_detail(points, unit, index, radius, build):
	for j in 8:
		var dir = Vector2.from_angle(rng.randf_range(0, TAU))
		var p = points[index] / unit + Vector3(dir.x, 0, dir.y) * rng.randf_range(1.68, 4.86)
		if not clear(p, radius, points, unit) or not on_land(p, radius * .7):
			continue
		var prop = group(self, p)
		prop.rotation.y = rng.randf_range(-.51, .51)
		prop.scale = Vector3.ONE * rng.randf_range(.78, .97)
		build.call(prop)
		occupied.append([p, radius])
		return


# On a narrow peninsula, try neighbouring bends before using a small offshore terrace.
func find_site(points, unit, start):
	var terrace = null
	for offset in [0, -1, 1, -3, 3, -5, 5]:
		var i = (start + offset) % points.size()
		for j in 42:
			var angle = j * TAU / 14
			var p = (
				points[i] / unit
				+ Vector3(cos(angle), 0, sin(angle)) * (2.07 + .84 * floor(j / 14.))
			)
			if not clear(p, .897, points, unit):
				continue
			if on_land(p, .45):
				return p
			if terrace == null and offshore(p):
				terrace = p
	if terrace != null:
		var platform = group(self, terrace)
		cone(platform, Vector3.DOWN * .24, .94, .86, .42, "ddac73", 12)
		cone(platform, Vector3.DOWN * .04, .88, .84, .08, "ffdf95", 12)
	return terrace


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


# Vary roof, walls and details between the few settlements along the route.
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
	if climate == "snow":
		profile = 4 if pattern % 2 else 0
		roof = "d8eaf0" if pattern % 3 else "475d70"
	elif climate == "dust" and country == 2:
		profile = 2 if pattern % 3 else 3
		wall = ["eac18c", "f2d8a4", "d7905b"][pattern % 3]
		roof = "ba7246"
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
	if (climate == "spray" and country == 0) or (climate == "dust" and country == 2):
		cone(n, Vector3.UP * .395, .092, .057, .79, "9c582e", 8).rotation.z = -.11
		for i in 7:
			var angle = TAU * i / 7
			var pos = Vector3(.08 + .23 * sin(angle), .822 + .046 * (i % 2), .23 * cos(angle))
			var frond = ball(
				n, pos, Vector3(.222, .105, .615), ["358049", "6db243", "55933b"][i % 3]
			)
			frond.rotation = Vector3(.25 if i % 2 else -.35, angle, 0)
		return
	if climate == "snow":
		cone(n, Vector3.UP * 0.23, 0.082, 0.067, 0.47, "834431")
		for k in 3:
			cone(
				n,
				Vector3.UP * (0.5 + 0.25 * k),
				0.4 - k * 0.075,
				0.017,
				0.62,
				["196348", "37845e", "dbf5fa"][k],
				8
			)
		return
	var leaves = [
		["338e49", "6aba3f", "28805a"],
		["ee749f", "ffa3c3", "ffd3d9"],
		["4e8060", "739d64", "89b87e"],
		["1b804e", "62a549", "3d9046"]
	][country]
	if expanded:
		match climate:
			"leaves":
				leaves = ["a04a2f", "df802d", "ddae46"]
			"dust":
				leaves = ["938a38", "b8a84a", "78833d"]
			"rain", "spray":
				leaves = ["20755a", "58b843", "207d42"]
			"petals":
				leaves = ["e88aa8", "ffb7bf", "ffd2ba"]
			_:
				leaves = ["3b8e47", "87b746", "488653"]
	cone(n, Vector3.UP * 0.32, 0.095, 0.05, 0.64, "84543a", 8)
	for j in 3:
		var size = 0.59 if j == 1 else 0.47
		ball(
			n,
			Vector3((j - 1) * 0.22, 0.57 + (j % 2) * 0.22, j * 0.08),
			Vector3(size, size * 0.91, size),
			leaves[j]
		)
	if climate == "petals":
		for j in 5:
			ball(
				n,
				Vector3(rng.randf_range(-0.32, 0.32), 0.015, rng.randf_range(0.1, 0.42)),
				Vector3(0.09, 0.03, 0.07),
				"ff9cad"
			)


func ground_cover(n):
	if code == "NL":
		var color = ["f14151", "ffb910", "f25caa", "ff6230"][rng.randi_range(0, 3)]
		for i in 3:
			var x = (i - 1) * 0.15
			var z = 0.08 * (i % 2)
			box(n, Vector3(x, 0.11, z), Vector3(0.034, 0.22, 0.034), "196442")
			cone(n, Vector3(x, 0.26, z), 0.045, 0.081, 0.145, color, 7)
		return
	var rock = climate in ["dust", "snow"] or (code == "AU" and rng.randf() < 0.6)
	var shades = ["8195ab", "aac3ce"] if climate == "snow" else ["df945d", "c67846"]
	for j in 3:
		if rock:
			box(
				n,
				Vector3(0.12 * (j - 1), 0.05, 0.06 * j),
				Vector3(0.2, 0.17, 0.16),
				shades[j % 2],
				0.06
			)
		else:
			ball(n, Vector3(0.084 * (j - 1), 0.12, 0), Vector3(0.104, 0.28, 0.132), "42874a" if j % 2 else "73ab33").rotation.z = (
				(1 - j) * 0.67
			)
	if not rock and rng.randf() < .38:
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

const INLAND = [
	"AF",
	"AD",
	"AM",
	"AT",
	"AZ",
	"BY",
	"BT",
	"BO",
	"BW",
	"BF",
	"BI",
	"CF",
	"TD",
	"CZ",
	"SZ",
	"ET",
	"HU",
	"KZ",
	"XK",
	"KG",
	"LA",
	"LS",
	"LI",
	"LU",
	"MW",
	"ML",
	"MD",
	"MN",
	"NP",
	"NE",
	"MK",
	"PY",
	"RW",
	"SM",
	"RS",
	"SK",
	"SS",
	"CH",
	"TJ",
	"TM",
	"UG",
	"UZ",
	"VA",
	"ZM",
	"ZW"
]


func coast(points, unit, shared_coast):
	# Exclusions belong to this country. Only remove placed pieces from the shared cup pool.
	var scenes = (COAST_SCENES if shared_coast == null else shared_coast).duplicate()
	if code in INLAND:
		scenes.erase("whale")
	if code in INLAND or climate in ["snow", "leaves"]:
		scenes.erase("palm")
		scenes.erase("turtle")
	for kind in ["sail", "turtle"]:
		if scene_order.has("sails" if kind == "sail" else kind):
			scenes.erase(kind)
	var candidates = range(points.size())
	var budget = ceili((points.size() - 1) / 10.0)
	while scenes and candidates and budget > 0:
		var i = candidates.pop_at(rng.randi_range(0, candidates.size() - 1))
		for attempt in 12:
			var dir = Vector2.from_angle(rng.randf() * TAU)
			var at = points[i] / unit + Vector3(dir.x, 0, dir.y) * rng.randf_range(2.05, 4.64)
			if not offshore(at) or not clear(at, 0.86, points, unit):
				continue
			var kind = scenes.pop_at(rng.randi_range(0, scenes.size() - 1))
			if code == "AU" and not has_node("Coast_surf"):
				kind = "surf"
			var n = group(self, at + Vector3.DOWN * 0.29)
			n.rotation.y = rng.randf_range(-0.64, 0.64)
			n.name = "Coast_" + kind
			occupied.append([at, 1.54])
			sea_scene(n, kind)
			budget -= 1
			if shared_coast != null:
				shared_coast.erase(kind)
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
		"surf":
			ball(n, Vector3.ZERO, Vector3(1.64, .19, .44), "ff692b")
			ball(n, Vector3.UP * .074, Vector3(1.48, .08, .32), "ffdb42")
			for j in 6:
				ball(
					n,
					Vector3(-.74 + .23 * j, .15, -.29),
					Vector3(.41, .13 + .13 * sin(j * .74), .25),
					"ddffff"
				)
			rider(group(n, Vector3.UP * .13))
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
	cluster(n, rng.randi_range(2, 4), true)


func grove(n):
	cluster(n, 1 if climate == "dust" else rng.randi_range(1, 3), false)


func cluster(n, places, settlement):
	var angle = rng.randf_range(0, TAU)
	for i in places:
		var offset = Vector3.RIGHT.rotated(Vector3.UP, angle + i * TAU / places)
		var start = n.get_child_count()
		if settlement and (i == 0 or (i == 2 and places == 4)):
			dwelling(n)
		else:
			tree(n)
		var scale_by = rng.randf_range(.53, .8) if places > 1 else .99
		var local = Transform3D(
			Basis(Vector3.UP, rng.randf_range(-0.7, 0.7)).scaled(Vector3.ONE * scale_by),
			offset * (.4 if settlement else .28) if places > 1 else Vector3.ZERO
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
	var rotor = group(n, Vector3(0, .81, .295))
	for i in 4:
		var blade = group(rotor)
		blade.rotation.z = i * PI / 2
		box(blade, Vector3(0, .38, 0), Vector3(.049, .74, .055), "552d26")
		box(blade, Vector3(.087, .49, 0), Vector3(.15, .49, .034), "ffefbc")
	rotor.create_tween().set_loops().tween_property(rotor, "rotation:z", TAU, 7.).from(0.)
	ball(n, Vector3(0, 0.81, 0.334), Vector3.ONE * 0.172, "e73223")


# Moving details live outside the static MultiMeshes.
func local_scene(at, zone):
	var base = group(self, at)
	base.rotation.y = rng.randf_range(-0.35, 0.35)
	var kind = scene_order[zone]
	match kind:
		"bike", "taxi":
			street(base, kind == "taxi")
		"elephant", "camel":
			safari(base, kind == "elephant")
		"sails", "turtle", "canoe":
			lagoon(base, kind)
		"grapes", "coffee", "wheat":
			harvest(base, kind)
		_:
			Callable(self, kind).call(base)
	base.name = "Visit_" + kind


func vendor(base):
	box(base, Vector3(0, 0.28, 0), Vector3(0.96, 0.38, 0.46), "dc4521")
	for d in [-1, 1]:
		cone(base, Vector3(0.34 * d, 0.155, 0.224), 0.16, 0.16, 0.072, "17314c").rotation.x = PI / 2
		ball(base, Vector3(0.34 * d, 0.155, 0.27), Vector3.ONE * 0.124, "ffd945")
		cone(base, Vector3(0.415 * d, 0.676, 0), 0.027, 0.027, 0.545, "833f29")
	box(base, Vector3.UP * 0.48, Vector3(1.07, 0.055, 0.51), "ffdfab")
	for i in 9:
		var x = (i - 4) * 0.132
		var tint = ("ffb222" if code == "MY" else trim[0]) if i % 2 else "fff4db"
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
	box(carriage, Vector3(0, -0.053, 0), Vector3(1.006, 0.052, 0.348), trim[0])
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


func hawker_plate(base, rice):
	cone(base, Vector3.ZERO, .81, .98, .11, "f8f6df", 48)
	ball(base, Vector3(0, .065, 0), Vector3(1.7, .07, 1.61), "3c934f")
	if rice:
		ball(base, Vector3(-.19, .105, 0), Vector3(.86, .63, .86), "fffef1")
		ball(base, Vector3(.39, .15, .24), Vector3(.53, .21, .51), "bf3823")
		ball(base, Vector3(.36, .15, -.27), Vector3(.43, .15, .5), "fff9eb")
		ball(base, Vector3(.36, .245, -.27), Vector3(.25, .09, .26), "ffb51d")
		for i in 3:
			var slice_at = Vector3(-.6 + i * .18, .14 + i * .013, .37 + i * .1)
			cone(base, slice_at, .156, .156, .065, "227b43")
			cone(base, slice_at + Vector3.UP * .034, .131, .131, .016, "c5ee86")
	else:
		for i in 4:
			var row = group(base, Vector3(-.54 + i * .25, .19, 0))
			row.rotation.y = (i - 1) * .09
			box(row, Vector3.ZERO, Vector3(.035, .035, 1.54), "ffcc86")
			for j in 4:
				var chunk = box(
					row,
					Vector3(0, 0, -.53 + .22 * j),
					Vector3(.21, .245, .21),
					"b74115" if (i + j) % 3 == 0 else "ea7723",
					.074
				)
				chunk.rotation.y = sin(i * j) * .21
				box(chunk, Vector3.UP * .12, Vector3(.18, .014, .033), "813820")
		cone(base, Vector3(.56, .16, .04), .23, .28, .23, "fff3d6")
		cone(base, Vector3(.56, .28, .04), .24, .24, .02, "b96121")


func lanterns(base):
	for d in [-1, 1]:
		cone(base, Vector3(.78 * d, .61, 0), .042, .04, 1.22, "703821")
		var pot = group(base, Vector3(.58 * d, .04, .24))
		cone(pot, Vector3.UP * .11, .11, .16, .23, "c4592f")
		for j in 4:
			ball(pot, Vector3((j - 1.5) * .054, .29, .02), Vector3(.12, .36, .12), "85d54c").rotation.z = (
				(1.5 - j) * .42
			)
	for i in 5:
		var x = (i - 2) * .315
		var y = 1.05 + x * x * .31
		box(base, Vector3(x, y, 0), Vector3(.34, .023, .023), "3f302a").rotation.z = x * .6
		var lamp = group(base, Vector3(x, y, 0))
		cone(lamp, Vector3.DOWN * .24, .04, .04, .4, "f5a72b")
		var bulb = ball(
			lamp,
			Vector3.DOWN * .22,
			Vector3(.239, .283, .239),
			"ff6131" if i % 2 == 0 else "ffca32"
		)
		bulb.material_override = bulb.material_override.duplicate()
		bulb.material_override.emission_enabled = true
		bulb.material_override.emission = Color("f65411") * .47
		var sway = lamp.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		for side in [-1, 1]:
			sway.tween_property(lamp, "rotation:z", side * .35, .81 + i * .04)


func canopy(base):
	for d in [-1, 1]:
		cone(base, Vector3(.71 * d, .66, -.1), .109, .065, 1.32, "784223")
		ball(base, Vector3(.72 * d, 1.32, -.08), Vector3(.72, .54, .74), "2ab563")
		ball(base, Vector3(.83 * d, 1.55, -.08), Vector3(.51, .49, .51), "86d43b")
	box(base, Vector3(0, 1.34, 0), Vector3(1.48, .105, .11), "945729")
	var vine = group(base, Vector3.UP * 1.34)
	cone(vine, Vector3.DOWN * .32, .028, .028, .64, "33762b")
	var monkey = group(vine, Vector3(0, -.72, .09))
	ball(monkey, Vector3.DOWN * .16, Vector3(.31, .4, .28), "8b4627")
	ball(monkey, Vector3.ZERO, Vector3(.44, .39, .4), "99401d")
	ball(monkey, Vector3(0, -.03, .13), Vector3(.36, .29, .19), "ffca84")
	for d in [-1, 1]:
		ball(monkey, Vector3(.207 * d, .017, .02), Vector3.ONE * .145, "af542a")
		ball(monkey, Vector3(.078 * d, .018, .219), Vector3.ONE * .055, INK)
		ball(monkey, Vector3(.12 * d, .003, 0), Vector3(.097, .36, .09), "a24b27").rotation.z = (
			d * .53
		)
		ball(monkey, Vector3(.115 * d, -.321, .03), Vector3(.121, .15, .148), "734022")
	for i in 10:
		ball(
			monkey,
			Vector3(.15 + .19 * sin(i * .39), -.124 - .14 * cos(i * .39), -.14),
			Vector3.ONE * .076,
			"8b4627"
		)
	var swing = vine.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	for d in [-1, 1]:
		swing.tween_property(vine, "rotation:z", d * .58, .96)


func rider(node):
	for d in [-1, 1]:
		ball(node, Vector3(.11 * d, .13, 0), Vector3(.11, .34, .12), "203d62").rotation.z = d * .52
		ball(node, Vector3(.21 * d, .38, 0), Vector3(.33, .086, .1), "e89957").rotation.z = -.24
	ball(node, Vector3(0, .35, 0), Vector3(.27, .33, .25), "fa6841")
	ball(node, Vector3(0, .607, 0), Vector3.ONE * .266, "ffa565")
	ball(node, Vector3(0, .691, 0), Vector3(.31, .15, .31), "ffdd38")


func street(base, taxi):
	box(base, Vector3.ZERO, Vector3(1.96, .04, .81), "7f8295")
	var vehicle = group(base, Vector3.UP * .2)
	for d in [-1, 1]:
		var wheel = group(vehicle, Vector3(.322 * d, 0, 0))
		for j in 2:
			var tire = cone(
				wheel,
				Vector3.BACK * (.022 * j),
				.183 - .057 * j,
				.183 - .057 * j,
				.071,
				"273244" if not j else "e2e2cf"
			)
			tire.rotation.x = PI / 2
		box(wheel, Vector3.BACK * .063, Vector3(.032, .264, .02), "a45136")
		wheel.create_tween().set_loops().tween_property(wheel, "rotation:z", -TAU, 1.3).from(0.)
	if taxi:
		box(vehicle, Vector3.UP * .21, Vector3(.78, .266, .48), "13ab9a")
		for d in [-1, 1]:
			box(vehicle, Vector3(.32 * d, .54, 0), Vector3(.05, .64, .4), "176797")
		box(vehicle, Vector3.UP * .83, Vector3(.9, .116, .58), "ffcb34")
		ball(vehicle, Vector3(.395, .24, .14), Vector3.ONE * .136, "fff3ba")
	else:
		for d in [-1, 1]:
			box(vehicle, Vector3(.18 * d, .144, 0), Vector3(.072, .49, .074), "ec582f").rotation.z = (
				d * .77
			)
		box(vehicle, Vector3.UP * .29, Vector3(.51, .062, .073), "ed5237")
		rider(group(vehicle, Vector3.UP * .19))
	var trip = vehicle.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	for d in [1, -1]:
		trip.tween_property(vehicle, "position:x", .441 * d, 1.71)
		trip.tween_property(vehicle, "rotation:y", PI if d == 1 else 0., .65)


func safari(base, elephant):
	var fur = "8896ad" if elephant else "bb7236"
	for d in [-1, 1]:
		for z in [-1, 1]:
			cone(base, Vector3(.28 * d, .32, z * .19), .088, .121, .61, fur)
	ball(base, Vector3.UP * .64, Vector3(1., .67, .68), fur)
	var head = group(base, Vector3(.49, .81, 0))
	if not elephant:
		ball(base, Vector3(-.11, .9, 0), Vector3(.49, .43, .43), fur)
		ball(head, Vector3(.038, .134, 0), Vector3(.25, .77, .28), fur).rotation.z = -.31
	var face = group(head, Vector3(.18, .44, 0) if not elephant else Vector3.ZERO)
	ball(face, Vector3.ZERO, Vector3(.58, .5, .53) if elephant else Vector3(.407, .27, .27), fur)
	for d in [-1, 1]:
		ball(face, Vector3(.145, .03, (.226 if elephant else .113) * d), Vector3.ONE * .064, INK)
		ball(
			face,
			Vector3(-.11, .072, (.25 if elephant else .088) * d),
			Vector3(.4, .48, .164) if elephant else Vector3(.08, .22, .073),
			fur
		)
	if elephant:
		for i in 9:
			ball(
				face,
				Vector3(.185 + .034 * i, -.05 - .12 * sin(.49 * i), 0),
				Vector3.ONE * (.17 - .008 * i),
				fur
			)
	var sway = head.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	for d in [1, -1]:
		sway.tween_property(head, "rotation:z", .22 * d, 1.3)


func swing(node, property, low, high, duration):
	node.set_indexed(property, low)
	var t = node.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	t.tween_property(node, property, high, duration)
	t.tween_property(node, property, low, duration)


func cable(base):
	for d in [-1, 1]:
		var peak = group(base, Vector3(.58 * d, 0, -.15))
		var h = 1.08 + .16 * d
		cone(peak, Vector3.UP * h * .5, .37, 0, h, "5f7798", 7)
		cone(peak, Vector3.UP * h * .82, .14, 0, h * .38, "f4ffff", 7)
		box(peak, Vector3(0, h - .12, .21), Vector3(.05, .67, .05), "233f62")
	box(base, Vector3(0, 1.23, .06), Vector3(1.29, .027, .035), INK).rotation.z = .27
	var line = group(base, Vector3(0, 1.23, .06))
	line.rotation.z = .27
	var cabin = group(line)
	cabin.rotation.z = -.27
	box(cabin, Vector3.DOWN * .11, Vector3(.037, .24, .04), INK)
	box(cabin, Vector3.DOWN * .35, Vector3(.45, .37, .35), trim[0], .095)
	box(cabin, Vector3.DOWN * .31, Vector3(.46, .16, .36), "8bd9ed")
	box(cabin, Vector3.DOWN * .31, Vector3(.026, .17, .37), MILK)
	box(cabin, Vector3.DOWN * .18, Vector3(.42, .045, .34), MILK)
	swing(cabin, "position:x", -.52, .52, 3.1)


func balloon(base):
	var basket = group(base)
	cone(basket, Vector3.UP * .09, .091, .13, .18, "ab5a29", 8)
	for d in [-1, 1]:
		box(basket, Vector3(d * .155, .29, 0), Vector3(.019, .32, .019), INK).rotation.z = -d * .29
	for i in 10:
		var panel = group(basket)
		panel.rotation.y = TAU * i / 10
		ball(panel, Vector3(0, .83, .214), Vector3(.304, 1., .45), trim[0] if i % 2 else MILK)
	cone(basket, Vector3.UP * .39, .124, .25, .18, trim[1])
	swing(basket, "position:y", .034, .33, 2.5)
	swing(basket, "rotation:z", -.14, .12, 3.)


func kite(base):
	var spool = group(base)
	spool.rotation.z = -.35
	box(spool, Vector3.UP * .59, Vector3(.014, 1.2, .014), MILK)
	var wing = group(spool, Vector3.UP * 1.18)
	wing.rotation.z = PI / 4
	box(wing, Vector3.ZERO, Vector3(.57, .57, .04), trim[0])
	box(wing, Vector3.BACK * .023, Vector3(.39, .39, .033), MILK)
	box(wing, Vector3.BACK * .045, Vector3(.26, .26, .02), trim[1])
	var tail = group(wing, Vector3(-.27, -.27, 0))
	for i in 4:
		box(tail, Vector3(0, -.12 * i, 0), Vector3(.028, .15, .028), "ffc739")
		box(tail, Vector3(0, -.12 * i, 0), Vector3(.14, .071, .047), trim[i % 2]).rotation.z = .35
	swing(tail, "rotation:z", -1.5, -.88, .54)
	swing(spool, "rotation:z", -.41, .23, 2.)


func pottery(base):
	cone(base, Vector3.UP * .088, .53, .45, .18, "744135", 12)
	var wheel = group(base, Vector3.UP * .18)
	cone(wheel, Vector3.UP * .039, .49, .51, .078, "efb765")
	cone(wheel, Vector3.UP * .27, .22, .36, .4, trim[0])
	cone(wheel, Vector3.UP * .58, .36, .143, .23, trim[0])
	cone(wheel, Vector3.UP * .79, .14, .21, .21, trim[1])
	cone(wheel, Vector3.UP * .892, .162, .167, .015, INK)
	for i in 12:
		var panel = group(wheel)
		panel.rotation.y = i * PI / 6
		box(panel, Vector3(0, .46, .341), Vector3(.126, .126, .032), MILK if i % 2 else "ffb93e").rotation.z = (
			PI / 4
		)
	wheel.create_tween().set_loops().tween_property(wheel, "rotation:y", TAU, 5.).from(0.)


func loom(base):
	for side in [-1, 1]:
		box(base, Vector3(.58 * side, .61, 0), Vector3(.087, 1.22, .14), "74442b")
		box(base, Vector3(.58 * side, .062, 0), Vector3(.16, .124, .56), "643627")
		box(base, Vector3(0, .66 + .43 * side, 0), Vector3(1.32, .098, .107), "aa6738")
	for i in 13:
		var x = (i - 6) * .076
		box(base, Vector3(x, .65, 0), Vector3(.024, .86, .025), MILK)
		box(base, Vector3(x, .42, 0), Vector3(.08, .384, .061), trim[i % 2])
		box(base, Vector3(x, .47 + .067 * cos(i * 1.55), .039), Vector3(.082, .082, .024), "ffda73").rotation.z = (
			PI / 4
		)
	var shuttle = group(base, Vector3(0, .69, .044))
	ball(shuttle, Vector3.ZERO, Vector3(.34, .106, .12), "ffb454")
	box(shuttle, Vector3.ZERO, Vector3(.13, .126, .137), trim[1])
	swing(shuttle, "position:x", -.44, .44, .75)


func drums(base):
	for i in 3:
		var drum = group(base, Vector3((i - 1) * .475, 0, .16 if i == 1 else 0.))
		var h = [.48, .66, .55][i]
		cone(drum, Vector3.UP * h * .5, .158, .228, h, trim[i % 2], 12)
		for j in 8:
			var cord = group(drum)
			cord.rotation.y = j * PI / 4.
			box(cord, Vector3(0, h * .5, .194), Vector3(.023, h, .025), "ffc452").rotation.x = .12
		cone(drum, Vector3.UP * h, .226, .229, .061, MILK)
		var mallet = group(drum, Vector3(0, h + .096, -.31))
		box(mallet, Vector3.BACK * .15, Vector3(.035, .035, .36), INK)
		ball(mallet, Vector3.BACK * .31, Vector3.ONE * .126, "ef6441")
		swing(mallet, "rotation:x", -.88, 0., [.23, .46, .345][i])


func fountain(base):
	cone(base, Vector3.UP * .085, .73, .75, .17, "ffcc84", 12)
	cone(base, Vector3.UP * .174, .67, .67, .026, "39cbf3", 12)
	cone(base, Vector3.UP * .38, .19, .093, .44, MILK)
	cone(base, Vector3.UP * .62, .16, .371, .14, trim[0], 12)
	cone(base, Vector3.UP * .686, .33, .33, .027, "65e7ff", 12)
	for i in 6:
		var jet = group(base)
		jet.rotation.y = TAU * i / 6.
		for j in 3:
			var drop = ball(jet, Vector3.ZERO, Vector3.ONE * .09, "a8f9ff")
			var t = drop.create_tween().set_loops()
			t.tween_interval(j * .28)
			t.tween_method(splash.bind(drop), 0., 1., .84)
			t.tween_interval(.56 - j * .28)


func splash(phase, drop):
	drop.position = Vector3(0, .7 + .46 * sin(phase * PI) - .52 * phase * phase, .12 + .43 * phase)


func parrot(base):
	cone(base, Vector3.UP * .29, .1, .076, .58, "693425")
	box(base, Vector3.UP * .56, Vector3(1.23, .09, .13), "995220")
	var bird = group(base, Vector3.UP * .59)
	ball(bird, Vector3(0, .28, 0), Vector3(.36, .59, .39), "eb452b")
	ball(bird, Vector3(.083, .606, .01), Vector3.ONE * .424, "e73927")
	ball(bird, Vector3(.252, .561, .053), Vector3(.213, .277, .271), "ffba38")
	ball(bird, Vector3(.292, .482, .053), Vector3(.115, .151, .221), INK)
	for side in [-1, 1]:
		ball(bird, Vector3(.152, .643, .17 * side), Vector3.ONE * .123, MILK)
		ball(bird, Vector3(.167, .649, .214 * side), Vector3.ONE * .068, INK)
		var wing = group(bird, Vector3(-.04, .42, side * .14))
		ball(wing, Vector3(-.121, -.176, 0), Vector3(.23, .54, .147), "126fbd").rotation.z = -.51
		ball(wing, Vector3(-.057, -.099, 0), Vector3(.26, .32, .172), "ffd72e")
		swing(wing, "rotation:x", -side * 1.04, -side * .08, .49)
	swing(bird, "rotation:y", -.95, .25, 1.8)


func harvest(base, kind):
	var wheat = kind == "wheat"
	for i in 11 if wheat else 3:
		var stem = group(
			base, Vector3((i - 5) * .114 if wheat else (i - 1) * .478, 0, sin(i * 2.) * .16)
		)
		box(stem, Vector3.UP * .38, Vector3(.046, .765, .043), "ac7939")
		for d in [-1, 1]:
			ball(stem, Vector3(.11 * d, .77, 0), Vector3(.32, .122, .23), "388e45").rotation.z = (
				d * .46
			)
		for j in 6 if wheat else 10:
			var x = (j % 2 - .5) * .078 if wheat else sin(j * 1.9) * .122 * (1. - j * .076)
			var at = Vector3(
				x, 1.16 - j * .067 if wheat else .712 - .039 * j, .079 + cos(j * 1.9) * .055
			)
			var color = "fdb72a" if wheat else ("db3925" if kind == "coffee" else "64318e")
			ball(stem, at, Vector3(.104, .142, .112), color)
		swing(stem, "rotation:z", -.169, .146, 1.2 + .17 * sin(i))


func lagoon(base, kind):
	ball(base, Vector3.UP * .027, Vector3(1.74, .121, 1.19), "55e4ef")
	ball(base, Vector3.UP * .065, Vector3(1.49, .117, 1.03), "17a4cc")
	if kind == "turtle":
		for i in 3:
			var baby = group(base, Vector3(-.24 + i * .24, .15, (i % 2 - .5) * .45))
			ball(baby, Vector3.ZERO, Vector3(.36, .199, .282), "3e8648")
			ball(baby, Vector3.UP * .061, Vector3(.24, .102, .21), "9bd544")
			ball(baby, Vector3(.194, .036, 0), Vector3.ONE * .151, "92ce45")
			for d in [-1, 1]:
				ball(baby, Vector3(.222, .061, d * .061), Vector3.ONE * .033, INK)
				var fin = ball(baby, Vector3(.055, 0, .15 * d), Vector3(.145, .076, .21), "65ba44")
				swing(fin, "rotation:y", -.92, .72, .48)
			swing(baby, "position:x", -.42 + i * .24, -.01 + i * .24, 2.2)
		return
	var hull = group(base, Vector3.UP * .157)
	ball(hull, Vector3.ZERO, Vector3(1.103, .223, .281), trim[0])
	box(hull, Vector3.UP * .059, Vector3(.97, .046, .234), MILK)
	if kind == "sails":
		cone(hull, Vector3.UP * .51, .024, .02, .981, "663b2a")
		for side in [-1, 1]:
			var sail = cone(
				hull,
				Vector3(side * .179, .53, 0),
				.183,
				.017,
				.723,
				trim[1] if side == 1 else MILK,
				8
			)
			sail.scale.z = .37
			sail.rotation.z = side * .36
	else:
		for d in [-1, 1]:
			box(hull, Vector3(.27 * d, .052, -.127), Vector3(.052, .044, .367), "f1ba65")
		ball(hull, Vector3(0, .012, -.31), Vector3(.863, .085, .105), "b56133")
		var oar = group(hull, Vector3(0, .134, .161))
		box(oar, Vector3.ZERO, Vector3(.042, .644, .05), "a77234")
		ball(oar, Vector3.DOWN * .239, Vector3(.133, .242, .05), trim[1])
		oar.rotation.x = -.94
		swing(oar, "rotation:z", -.88, .88, .88)
	swing(hull, "rotation:z", -.113, .07, 1.49)
	swing(hull, "position:x", -.15, .14, 2.1)
