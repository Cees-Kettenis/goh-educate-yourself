extends RefCounted
## Coordinates in longitude, latitude. A local equirectangular projection
## matches the preprocessed Natural Earth polygons in coasts.json.
const PROJECTIONS = [
	[109.46, 4.01, 1.0, 0.81],
	[137.1, 36.2, 0.83, 0.595],
	[133.5, -27, 0.9, 0.352],
	[5.31, 52.15, 0.615, 4.0]
]
const ROUTES = [
	[
		[100.38, 6.46],
		[100.45, 5.42],
		[101.12, 4.52],
		[101.68, 3.14],
		[102.31, 2.29],
		[103.74, 1.55],
		[103.72, 2.57],
		[103.24, 3.82],
		[103.05, 5.18],
		[102.23, 6.05],
		[104.85, 5.29],
		[106.46, 3.58],
		[108.41, 2.1],
		[110.36, 1.55],
		[111.57, 1.4],
		[112.61, 1.77],
		[113.97, 1.62],
		[114.8, 2.55],
		[113.79, 3.17],
		[113.1, 3.22],
		[113.96, 4.15],
		[115.4, 4.15],
		[116.05, 5.95],
		[116.84, 6.62],
		[117.69, 5.69],
		[118.12, 4.49]
	],
	[
		[130.56, 31.64],
		[130.52, 33.56],
		[131.96, 34.29],
		[133, 34.42],
		[133.46, 33.57],
		[134.59, 34.06],
		[135.51, 34.69],
		[136.97, 35.13],
		[138.56, 35.05],
		[139.72, 35.67],
		[140.24, 36.87],
		[139.87, 38.28],
		[140.96, 39.66],
		[140.75, 40.83],
		[140.69, 41.84],
		[141.35, 43.04],
		[142.38, 44.51],
		[144.32, 43.99],
		[144.38, 42.98]
	],
	[
		[115.85, -31.95],
		[117.92, -34.76],
		[122.05, -33.56],
		[121.47, -30.71],
		[118.72, -27.34],
		[114.5, -24.53],
		[118.62, -20.43],
		[122.24, -18.07],
		[128.14, -16.8],
		[130.86, -12.5],
		[133.67, -16.21],
		[133.88, -23.7],
		[130.98, -25.35],
		[134.75, -29.05],
		[138.71, -28.28],
		[139.34, -22.26],
		[143.52, -18.66],
		[144.26, -14.13],
		[145.71, -17.04],
		[149.07, -21.28],
		[153, -27.47],
		[151.19, -33.85],
		[149.1, -35.29],
		[144.98, -37.76],
		[147.3, -42.87]
	],
	[
		[5.69, 50.85],
		[5.93, 51.19],
		[6.15, 51.37],
		[5.48, 51.44],
		[5.08, 51.56],
		[4.78, 51.59],
		[4.29, 51.50],
		[3.63, 51.5],
		[3.93, 51.71],
		[4.48, 51.92],
		[4.30, 52.08],
		[4.63, 52.38],
		[4.75, 52.95],
		[5.37, 53.08],
		[5.8, 53.2],
		[6.56, 53.22],
		[6.93, 52.78],
		[6.9, 52.22],
		[6.2, 52.26],
		[6.10, 52.51],
		[5.47, 52.51],
		[5.01, 52.34],
		[5.12, 52.09],
		[5.89, 51.98],
		[5.86, 51.84]
	]
]
const CITIES = [
	[
		["Penang", 100.25, 5.4],
		["Kuala Lumpur", 101.69, 3.14],
		["Kuching", 110.36, 1.55],
		["Kota Kinabalu", 116.07, 5.98]
	],
	[
		["Fukuoka", 130.41, 33.59],
		["Osaka", 135.5, 34.69],
		["Tokyo", 139.69, 35.67],
		["Sapporo", 141.35, 43.06]
	],
	[
		["Perth", 115.86, -31.95],
		["Darwin", 130.84, -12.46],
		["Sydney", 151.21, -33.87],
		["Hobart", 147.33, -42.88]
	],
	[
		["Maastricht", 5.69, 50.85],
		["Venlo", 6.17, 51.37],
		["Eindhoven", 5.48, 51.44],
		["Breda", 4.78, 51.59],
		["Middelburg", 3.61, 51.5],
		["Rotterdam", 4.48, 51.92],
		["The Hague", 4.30, 52.08],
		["Haarlem", 4.63, 52.38],
		["Den Helder", 4.76, 52.96],
		["Leeuwarden", 5.8, 53.2],
		["Groningen", 6.56, 53.22],
		["Emmen", 6.9, 52.78],
		["Enschede", 6.9, 52.22],
		["Deventer", 6.16, 52.26],
		["Zwolle", 6.10, 52.51],
		["Lelystad", 5.47, 52.51],
		["Amsterdam", 4.90, 52.37],
		["Utrecht", 5.12, 52.09],
		["Arnhem", 5.91, 51.98],
		["Nijmegen", 5.86, 51.84]
	]
]
const GREENERY = [
	[
		[100.92, 5.82],
		[102.13, 4.67],
		[102.31, 3.69],
		[103.13, 2.6],
		[111.57, 2.0],
		[112.85, 2.44],
		[114.51, 3.64],
		[116.61, 4.84],
		[117.48, 4.55],
		[117.08, 5.82]
	],
	[
		[130.95, 32.51],
		[132.7, 33.48],
		[135.85, 34.03],
		[136.13, 35.34],
		[137.74, 36.4],
		[140.43, 37.84],
		[140.62, 39.06],
		[142.31, 43.34],
		[143.42, 43.67]
	],
	[
		[116.21, -29.34],
		[124.1, -16.78],
		[129.61, -15.01],
		[133.17, -13.77],
		[146.34, -20.41],
		[150.25, -26.96],
		[148.46, -32.35],
		[138.36, -33.04],
		[145.2, -36.66]
	],
	[
		[4.74, 52.59],
		[5.9, 53.06],
		[6.6, 53.21],
		[6.4, 52.74],
		[5.84, 52.23],
		[5.2, 52.12],
		[5.2, 51.52],
		[5.83, 51.2],
		[4.38, 51.62]
	]
]
const Destinations = preload("res://game/destinations.gd")
var index: int
var theme: int
var cities: Array
var decor: Array
var style: Dictionary
var coasts: Array
var route = Curve3D.new()


static func board_factor(country):
	return [0.965, 1.07, 0.89, 0.91][country] if country < 4 else 1.0


func _init(country: int):
	index = country
	style = Destinations.all[country]
	theme = int(style.theme)
	if index >= 4:
		var raw = FileAccess.get_file_as_string("res://data/world-%s.json" % style.code)
		var board = JSON.parse_string(raw)
		coasts = board.coasts
		cities = board.cities
		decor = board.decor
		build_route(board.route)
		return
	cities = CITIES[country]
	coasts = JSON.parse_string(FileAccess.get_file_as_string("res://data/coasts.json"))[index]
	for point in ROUTES[index]:
		route.add_point(project(point[0], point[1]))


func build_route(anchors):
	# Bow the long paths between headlands, then round off the switchbacks.
	var path = []
	var rng = RandomNumberGenerator.new()
	rng.seed = style.code.hash()
	for i in anchors.size():
		var p = project(anchors[i][0], anchors[i][1])
		if i:
			var start = path.back()
			var length = start.distance_to(p)
			var side = (p - start).normalized().cross(Vector3.UP)
			var amplitude = rng.randf_range(-0.23, 0.23)
			var segments = ceili(length / 1.24)
			for j in range(1, segments):
				var t = float(j) / segments
				var bow = amplitude * sin(t * PI * (2 if length > 3.8 else 1))
				path.append(start.lerp(p, t) + side * bow)
		path.append(p)
	for pass_index in 2:
		var smooth = [path.front()]
		for i in range(1, path.size()):
			smooth.append(path[i - 1].lerp(path[i], 0.24))
			smooth.append(path[i - 1].lerp(path[i], 0.76))
		smooth.append(path.back())
		path = smooth
	for p in path:
		route.add_point(p)


func project(lon: float, lat: float) -> Vector3:
	if index >= 4:
		return Vector3(lon, 0, lat)
	var p = PROJECTIONS[index]
	return Vector3((lon - p[0]) * p[2], 0, p[1] - lat) * p[3]


func point(i: float, count: int):
	return route.sample_baked(route.get_baked_length() * i / count)


# All measurements are in terrain coordinates until we choose the map scale.
# Stop radii and character sizes are fixed in world units.
const ROAD_GAP = 2.35


func route_unit(points, factor):
	var gap = 0.252 / factor * ROAD_GAP
	for i in points.size() - 1:
		gap = minf(gap, points[i].distance_to(points[i + 1]))
		for j in range(i + 2, points.size() - 1):
			var closest = Geometry3D.get_closest_points_between_segments(
				points[i], points[i + 1], points[j], points[j + 1]
			)
			gap = minf(gap, closest[0].distance_to(closest[1]))
	return gap / ROAD_GAP


func redistribute(path):
	# Re-space the counters by distance after rounding a corner. This also
	# keeps the ends of a long bridge from bunching up near the shore.
	var cumulative = [0.0]
	for i in range(1, path.size()):
		cumulative.append(cumulative.back() + path[i].distance_to(path[i - 1]))
	var result = [path.front()]
	var next = 1
	for i in range(1, path.size() - 1):
		var target = cumulative.back() * i / (path.size() - 1)
		while cumulative[next] < target:
			next += 1
		var t = inverse_lerp(cumulative[next - 1], cumulative[next], target)
		result.append(path[next - 1].lerp(path[next], t))
	result.append(path.back())
	return result


func spaced_route(count, layout_seed):
	var points = []
	var rng = RandomNumberGenerator.new()
	rng.seed = layout_seed
	for i in count + 1:
		var shift = 0.0 if i == 0 or i == count else rng.randf_range(-0.09, 0.09)
		points.append(point(i + shift, count))
	# Spread each switchback over several numbered stops. A single sharp
	# U-turn would make the incoming and outgoing roads look like a fork.
	for pass_index in 24:
		var rounded = points.duplicate()
		var changed = false
		for i in range(1, count):
			var a = (points[i] - points[i - 1]).normalized()
			var b = (points[i + 1] - points[i]).normalized()
			if a.dot(b) < 0.53:
				rounded[i] = points[i].lerp((points[i - 1] + points[i + 1]) * 0.5, 0.46)
				changed = true
		points = redistribute(rounded)
		if not changed and pass_index >= 1:
			break
	return points


func nearest_city(at):
	var best := INF
	var city := ""
	for place in cities:
		var distance = at.distance_to(project(place[1], place[2]))
		if distance < best:
			best = distance
			city = place[0]
	return city if best < 1.15 else ""
