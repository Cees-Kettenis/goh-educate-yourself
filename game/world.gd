extends "res://game/toys.gd"

signal shower(active)
var weather
signal entering_country(country: int)
signal step_landed(index: int, direction: int)

const Race = preload("res://game/race.gd")
var cam = Camera3D.new()
var sea = MeshInstance3D.new()
var scene: Node3D
var trail
var scenery
var sections = []
var overview_center := Vector3.ZERO
var aircraft: Node3D
var stops = []
var light = DirectionalLight3D.new()
var birds = []
var flocks = []
var spots = []
var pawns = []
var floats = []
const TILE_SIZE = 1.12
const FOLLOW_WIDTH = 9.35
const MIN_WIDTH = 6.85
const MAX_FOLLOW = 18.0
var follow_width = FOLLOW_WIDTH
var map_width = 20.0
var map_center = Vector3.ZERO
var overview_width := 20.0
var camera_center := Vector3.ZERO
var camera_move: Tween
var movement: Tween
var clock := 0.0
var title := false
var dice: Node3D
var special_dice = false
var roll_speed = 1.0
var cursor: Node3D
var plane: Node3D
var sails: Node3D
var rng = RandomNumberGenerator.new()


func _ready():
	var env = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("79e3eb")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("d0deff")
	env.environment.ambient_light_energy = 0.42
	add_child(env)
	add_child(light)
	light.rotation_degrees = Vector3(-49, -58, 0)
	light.light_energy = 0.57
	light.shadow_enabled = true
	light.shadow_opacity = 0.68
	light.shadow_normal_bias = 1.5
	light.shadow_bias = 0.08
	light.directional_shadow_max_distance = 180
	add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.size = 20.0
	sea.mesh = PlaneMesh.new()
	sea.mesh.size = Vector2(360, 360)
	sea.position.y = -0.34
	sea.material_override = ShaderMaterial.new()
	sea.material_override.shader = preload("res://art/sea.gdshader")
	add_child(sea)


func reset(menu: bool):
	if camera_move:
		camera_move.kill()
	if movement:
		movement.kill()
	if is_instance_valid(dice):
		dice.free()
	if scene:
		scene.free()
	weather = null
	shower.emit(false)
	special_dice = false
	roll_speed = 1.0
	title = menu
	spots.clear()
	stops.clear()
	sections.clear()
	overview_center = Vector3.ZERO
	aircraft = null
	birds.clear()
	flocks.clear()
	light.light_energy = 0.57 if menu else 0.43
	light.light_color = Color.WHITE
	pawns.clear()
	floats.clear()
	dice = null
	cursor = null
	plane = null
	sails = null
	scene = group(self)
	cam.rotation_degrees.x = -30 if menu else -51
	cam.position = cam.basis.z * 32
	rng.seed = 295


func island(parent, at, w, d):
	var base = group(parent, at)
	for lay in [
		[-0.59, 1.12, "88f4ef"],
		[-0.53, 1.06, "d2ffff"],
		[-0.39, 1.0, "ebb575"],
		[-0.28, 0.99, "ffe3a1"],
		[-0.135, 0.947, "84b951"],
		[0.0, 0.94, "a7dc59"]
	]:
		var m = cone(base, Vector3(0, lay[0] - 0.18, 0), 1, 0.97, 0.36, lay[2], 64)
		m.scale = Vector3(w * lay[1], 1, d * lay[1])
	return base


func palm(parent, at, factor = 1.0):
	var tree = group(parent, at)
	tree.scale = Vector3.ONE * factor
	tree.rotation.y = rng.randf_range(-1.8, 1.8)
	for j in 6:
		cone(tree, Vector3(j * j * 0.009, 0.16 + j * 0.305, 0), 0.133, 0.165, 0.334, "aa643f" if j % 2 else "c98145", 8).rotation.z = (
			-0.035 * j
		)
	for j in 8:
		var stem = group(tree, Vector3(0.3, 1.81, 0))
		stem.rotation.y = j * PI / 4
		stem.rotation.z = 0.29 * (j % 2)
		var green = ["159651", "51c449", "1eaf5d", "82d932"][j % 4]
		ball(stem, Vector3(0.38, 0.1, 0), Vector3(1, 0.23, 0.52), green).rotation.z = 0.09
		ball(stem, Vector3(0.92, -0.09, 0), Vector3(0.87, 0.16, 0.41), green).rotation.z = -0.58
	for j in 3:
		ball(
			tree,
			Vector3(0.3 + cos(j * 2) * 0.21, 1.68, sin(j * 2) * 0.22),
			Vector3.ONE * 0.35,
			"93502d"
		)


func bush(parent, at, size = 1.0, pink = false):
	var n = group(parent, at)
	n.scale = Vector3.ONE * size
	for j in 3:
		ball(
			n,
			Vector3(0.36 * (j - 1), 0.19, 0),
			Vector3.ONE * (0.95 if j == 1 else 0.62),
			(["f7729c", "ffabcd", "ff92b4"] if pink else ["299958", "5bc53f", "1fa75b"])[j]
		)
	for j in 3:
		ball(
			n,
			Vector3(0.28 * (j - 1), 0.43 + 0.13 * (j % 2), 0.31),
			Vector3.ONE * 0.16,
			"fff9d3" if j % 2 else "ffbd26"
		)


func landmark(parent, at, country, factor):
	var n = group(parent, at)
	n.scale = Vector3.ONE * factor
	match country:
		0:
			for d in [-1, 1]:
				var tower = group(n, Vector3(d * 0.94, 0, 0))
				for row in 15:
					var r = 0.7 - 0.102 * floor(row / 4.0)
					cone(tower, Vector3(0, 0.15 + row * 0.285, 0), r, r, 0.29, "3689ab", 12)
					cone(
						tower,
						Vector3(0, 0.289 + row * 0.285, 0),
						r + 0.045,
						r + 0.045,
						0.115,
						"ecfbff",
						12
					)
				for j in 4:
					var rib = group(tower)
					rib.rotation.y = PI / 2 * j + 0.34
					cone(rib, Vector3(0.54, 1.58, 0), 0.09, 0.065, 3.16, "b3e2ef", 8)
				cone(tower, Vector3(0, 4.52, 0), 0.424, 0.085, 0.62, "f2fcfe", 12)
				cone(tower, Vector3(0, 5.12, 0), 0.075, 0.02, 0.93, "f7fcfa")
				ball(tower, Vector3(0, 5.59, 0), Vector3.ONE * 0.125, "ff573f")
				box(n, Vector3(d * 0.48, 1.76, 0), Vector3(0.108, 1.2, 0.12), "f8fcff").rotation.z = (
					0.64 * d
				)
			box(n, Vector3(0, 2.2, 0), Vector3(1.72, 0.4, 0.53), "e4f2f3")
			box(n, Vector3(0, 2.2, 0), Vector3(1.72, 0.17, 0.56), "437ea1")
		1:
			cone(n, Vector3(0, 1.6, 0), 3, 0.62, 3.2, "557ec3", 16)
			cone(n, Vector3(0, 3.6, 0), 0.96, 0.52, 0.92, "fffaff", 16)
			for d in [-1, 1]:
				box(n, Vector3(d, 1, 1.8), Vector3(0.22, 2.45, 0.24), "e73a26")
			for j in [1.7, 2.2]:
				box(n, Vector3(0, j, 1.8), Vector3(3, 0.22, 0.28), "ea482c")
			box(n, Vector3(0, 2.42, 1.8), Vector3(3.4, 0.19, 0.44), "313950")
		2:
			box(n, Vector3(0, 0.25, 0), Vector3(5.6, 0.5, 2.7), "d98549")
			for j in 3:
				for d in [-1, 1]:
					var sail = cone(
						n,
						Vector3((j - 1) * 1.55, 1.4, d * 0.55),
						1.03,
						0.055,
						2.85 - j * 0.45,
						"fff8e3",
						12
					)
					sail.rotation.z = 0.54
					sail.scale.z = 0.68
					sail.rotation.x = d * 0.31
			box(n, Vector3(0, 0.73, 0.85), Vector3(4.4, 0.64, 0.83), "26506b")

		3:
			# Dutch smock mill with a revolving, four-sail cap.
			cone(n, Vector3.UP * 0.65, 1.06, 0.9, 1.30, "c75c3d", 12)
			cone(n, Vector3.UP * 1.32, 1.2, 1.2, 0.15, "fff1cd", 12)
			cone(n, Vector3.UP * 2.28, 0.84, 0.53, 1.85, "25736a", 8)
			cone(n, Vector3.UP * 3.49, 0.83, 0.18, 0.71, "263654", 10)
			box(n, Vector3(0, 0.45, 0.98), Vector3(0.48, 0.89, 0.12), "463343")
			for d in [-1, 1]:
				box(n, Vector3(0.35 * d, 2.03, 0.62), Vector3(0.27, 0.41, 0.08), "fff7d3")
			var rotor = group(n, Vector3(0, 3.03, 1.0))
			if parent == map_root:
				sails = rotor
			ball(rotor, Vector3.ZERO, Vector3.ONE * 0.51, "ef5630")
			for i in 4:
				var arm = group(rotor)
				arm.rotation.z = PI / 2 * i
				box(arm, Vector3(0, 1.12, 0), Vector3(0.105, 2.24, 0.12), "5f3827")
				box(arm, Vector3(0.24, 1.49, 0), Vector3(0.4, 1.48, 0.085), "fff5d7")
				box(arm, Vector3(0.24, 2.06, 0.05), Vector3(0.4, 0.2, 0.08), "d44532")


func boat(at, factor, color):
	var b = group(scene, at)
	b.scale = Vector3.ONE * factor
	b.rotation.y = -0.44
	box(b, Vector3.ZERO, Vector3(1.5, 0.37, 0.65), color, 0.17)
	box(b, Vector3.UP * 0.19, Vector3(1.42, 0.14, 0.62), "fff9df")
	cone(b, Vector3.UP * 0.84, 0.033, 0.033, 1.42, "804643")
	for d in [-1, 1]:
		var sail = cone(
			b, Vector3(d * 0.26, 0.87, 0), 0.4, 0, 0.96, "fffdf5" if d == 1 else "ffcf54", 3
		)
		sail.scale.z = 0.24
		sail.rotation.z = d * 0.32
	floats.append([b, at.y])


const Atlas = preload("res://game/atlas.gd")
var atlas
var map_root: Node3D
var reduced_motion := false
var start_full_map := false
var following := true
var focus = 0
var preview = -1
var lineup = []

var route_points = []
var reserved = []
var unit := 1.0


func on_route_side(at, extent):
	for item in reserved:
		if (at / unit).distance_to(item[0]) < extent + item[1]:
			return false
	for point in route_points:
		if point.distance_to(at) < (extent + 1.0) * unit:
			return false
	return true


func clear_site(at, extent):
	if title:
		return at
	var best = at
	var best_score = -INF
	for ring in 6:
		for j in 16:
			var point = at + Vector3(cos(j * PI / 8), 0, sin(j * PI / 8)) * ring * 0.16
			var gap = INF
			for tile in route_points:
				var delta = tile - point
				delta.z += 0.16
				gap = minf(gap, delta.length() - 0.62 * unit - extent)
			var score = minf(gap, 0) - ring * 0.029
			if score > best_score:
				best_score = score
				best = point
	return best


func original_landmarks(country):
	var site = [
		atlas.project(101.69, 3.14),
		atlas.project(138.73, 35.36),
		atlas.project(151.21, -33.86),
		atlas.project(4.64, 51.88)
	][country]
	if not title:
		site += [
			Vector3(0.49, 0, -0.38),
			Vector3(-0.33, 0, -0.52),
			Vector3(-0.87, 0, -0.31),
			Vector3(0.29, 0, -0.54)
		][country]
	var size = minf(0.32, unit * [0.42, 0.44, 0.44, 0.47][country])
	if not title:
		site = clear_site(site, size * [1.74, 2.8, 2.8, 2.45][country])
		reserved.append([site / unit, 1.15])
	landmark(map_root, site, country, 0.42 if title else size)
	if country == 0:
		var summit = clear_site(atlas.project(116.55, 6.07), 0.41)
		reserved.append([summit / unit, 0.44 / unit])
		cone(map_root, summit + Vector3.UP * 0.35, 0.43, 0.125, 0.7, "6e8990", 7)
		cone(map_root, summit + Vector3.UP * 0.72, 0.187, 0.071, 0.24, "bacbd2", 7)
	elif country == 2:
		var rock = clear_site(atlas.project(131.03, -25.34), 0.58)
		ball(map_root, rock, Vector3(1.37, 0.85, 0.8), "bf562e")
		reserved.append([rock / unit, 0.71 / unit])
	for j in atlas.GREENERY[country].size():
		var pt = atlas.GREENERY[country][j]
		var v = atlas.project(pt[0], pt[1])
		if title:
			if j % 3 == 0 and country in [0, 2]:
				palm(map_root, v, 0.27)
			else:
				bush(map_root, v, 0.37, country == 1)
		elif country == 0 and on_route_side(v, 0.69):
			palm(map_root, v, unit * 0.51)
			reserved.append([v / unit, 0.72])


func flag_base(pole):
	cone(pole, Vector3.DOWN * .29, .18, .18, .66, "844b31")
	cone(pole, Vector3.UP * .05, .24, .21, .11, "fff0c9")
	cone(pole, Vector3.UP * .14, .19, .16, .09, "f39726")


func country_landmarks():
	var vista = preload("res://game/vistas.gd").new()
	map_root.add_child(vista)
	var focus_site = atlas.point(0.45, 1)
	if title:
		var best = INF
		for coord in atlas.decor:
			var point = atlas.project(coord[0], coord[1])
			if point.length() < best:
				focus_site = point
				best = point.length()
	var size = 0.92 if title else unit * 0.68
	if not title:
		focus_site = clear_site(focus_site, size * 1.41)
		reserved.append([focus_site / unit, 1.23])
	var center = group(vista, focus_site)
	center.scale = Vector3.ONE * size
	vista.monument(center, atlas)
	var pole = group(
		vista,
		(
			focus_site + Vector3(1.24, 0, -0.42) * size
			if title
			else clear_site(route_points[0] + Vector3(-1.65, 0, -0.75) * unit, unit * 0.78)
		)
	)
	pole.scale = Vector3.ONE * (1.03 if title else unit * 0.78)
	if not title:
		flag_base(pole)
	vista.flagpole(pole, atlas.index)
	if not title:
		reserved.append([pole.position / unit, 0.88])
		return
	for coord in atlas.decor:
		var v = atlas.project(coord[0], coord[1])
		if v.distance_to(focus_site) < 1.6 or v.distance_to(pole.position) < 1.1:
			continue
		var scale_by = rng.randf_range(0.21, 0.49)
		var kind = rng.randi_range(0, 5)
		if kind == 0:
			continue
		if kind == 1:
			var block = group(map_root, v)
			block.rotation.y = rng.randf_range(-0.69, 0.69)
			block.scale = Vector3.ONE * scale_by
			box(block, Vector3.UP * 0.54, Vector3(1.07, 1.08, 0.91), "ffeed1")
			cone(block, Vector3.UP * 1.23, 0.96, 0.11, 0.59, atlas.style.trim[rng.randi_range(0, 1)], 4).rotation.y = (
				PI / 4
			)
			box(block, Vector3(0, 0.36, 0.46), Vector3(0.34, 0.74, 0.035), "753e31")
			continue
		if kind == 2:
			bush(map_root, v, scale_by, atlas.theme == 3)
			continue
		if atlas.theme == 0:
			palm(map_root, v, scale_by)
		elif atlas.theme == 1:
			for j in 3:
				cone(
					map_root,
					v + Vector3.UP * scale_by * (0.61 + 0.46 * j),
					scale_by * (0.89 - j * 0.17),
					0,
					scale_by * 1.27,
					["156952", "1c875e", "5db652"][j],
					7
				)
		elif atlas.theme == 2:
			cone(
				map_root,
				v + Vector3.UP * 0.37 * scale_by,
				scale_by,
				scale_by * 0.61,
				0.74 * scale_by,
				"c26634",
				6
			)
		else:
			cone(
				map_root,
				v + Vector3.UP * scale_by * 0.54,
				0.17 * scale_by,
				0.125 * scale_by,
				1.1 * scale_by,
				"813a24",
				7
			)
			ball(
				map_root,
				v + Vector3.UP * 1.48 * scale_by,
				Vector3(1.1, 1.5, 1.1) * scale_by,
				"238843" if kind == 3 else "7ebe31"
			)


func terrain(country, at, factor, steps = 0, layout_seed = 0):
	atlas = Atlas.new(country)
	if steps:
		route_points = atlas.spaced_route(steps, layout_seed)
		unit = atlas.route_unit(route_points, factor)
		# Longer routes get more land instead of progressively smaller tiles.
		var growth = TILE_SIZE / (unit * factor)
		overview_width = 20.0 * growth
		at *= growth
		factor *= growth
	build_land(country, at, factor, layout_seed)


func build_land(country, at, factor, layout_seed, shared_coast = null):
	map_root = group(scene, at)
	if reduced_motion:
		map_root.process_mode = Node.PROCESS_MODE_DISABLED
	map_root.scale = Vector3.ONE * factor
	for layer in 4:
		var surface = SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var y = [-0.27, -0.22, -0.13, 0.0][layer] / factor
		for poly in atlas.coasts[layer]:
			var coords = PackedVector2Array()
			for p in poly:
				coords.append(Vector2(p[0], p[1]))
			for i in Geometry2D.triangulate_polygon(coords):
				surface.set_normal(Vector3.UP)
				surface.add_vertex(Vector3(coords[i].x, y, coords[i].y))
			for j in coords.size():
				var a = Vector3(coords[j - 1].x, y, coords[j - 1].y)
				var b = Vector3(coords[j].x, y, coords[j].y)
				var normal = (b - a).cross(Vector3.UP).normalized()
				for v in [
					a,
					b,
					a + Vector3.DOWN * (0.22 / factor),
					b,
					b + Vector3.DOWN * (0.22 / factor),
					a + Vector3.DOWN * (0.22 / factor)
				]:
					surface.set_normal(normal)
					surface.add_vertex(v)
		var mesh = paint(
			map_root,
			surface.commit(),
			Vector3.ZERO,
			[
				"71e4e5",
				"e6ffef",
				"ffe090",
				(
					atlas.style.grass
					if country >= 4
					else ["91ce52", "94cc64", "e6a34c", "71bd63"][country]
				)
			][layer]
		)
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
		if layer == 3 and not title:
			var grass = ShaderMaterial.new()
			grass.shader = preload("res://art/meadow.gdshader")
			grass.set_shader_parameter(
				"grass",
				(
					Color(atlas.style.grass)
					if country >= 4
					else Color(["aadd54", "afd960", "f4b357", "abdc4f"][country])
				)
			)
			grass.set_shader_parameter(
				"shadow_tint", Color(["36a855", "408574", "cd692b", "42b352"][atlas.theme])
			)
			mesh.material_override = grass
	reserved.clear()
	if country < 4:
		original_landmarks(country)
		if shared_coast != null:
			var flag = preload("res://game/vistas.gd").new()
			map_root.add_child(flag)
			flag.position = clear_site(
				route_points.front() + Vector3(-1.2, 0, -1.4) * unit, .7 * unit
			)
			flag.scale = Vector3.ONE * .72 * unit
			flag_base(flag)
			flag.flagpole(flag, country)
			reserved.append([flag.position / unit, .85])
	else:
		country_landmarks()
	if not title:
		scenery = preload("res://game/scenery.gd").new()
		map_root.add_child(scenery)
		scenery.scale = Vector3.ONE * unit
		scenery.populate(atlas, route_points, unit, reserved, layout_seed, shared_coast)
		return
	boat(at + Vector3(5, -0.3, 4.31), 0.68, "eb5841")


func crossing(t):
	return Vector3(0.68 + t * 3.64, 0.18, -1.89 - sin(t * PI) * 1.94)


var wardrobe_lineup = []


func menu(country = 0, avatars = [], people = []):
	var cast = avatars.slice(0, 3)
	for id in 3:
		if cast.size() < 3 and id not in cast:
			cast.append(id)
	var looks = people.slice(0, 3).map(func(p): return [p.get("gear", 0), p.get("look", [])])
	if title and preview == country and lineup == cast and looks == wardrobe_lineup:
		return
	reset(true)
	preview = country
	lineup = cast
	wardrobe_lineup = looks
	cam.size = 20
	cam.rotation_degrees.x = -38
	cam.position = cam.basis.z * 32
	var loc = Vector3(3.73, 0, -2.52)
	terrain(country, loc, 0.736 if country == 0 else 0.68)
	if country == 0:
		for j in range(1, 13):
			var v = crossing(j / 13.0)
			ball(scene, v, Vector3.ONE * 0.078, "fff6cf")
		plane = make_plane(scene)
		plane.visible = not reduced_motion
	for j in [1, 2, 0]:
		var pos = [Vector3(3.52, 0.05, 5.38), Vector3(0.8, 0.05, 4.62), Vector3(6.29, 0.05, 4.62)][j]
		var plinth = island(scene, pos, 1.56, 1.27)
		var pet = animal(plinth, cast[j])
		if j < looks.size():
			outfit(pet, looks[j][0], looks[j][1])
		pet.set_process(not reduced_motion)
		pet.greeting = true
		pet.neighbour = [-1., 1., -1.][j]
		pet.rotation.y = [0.0, 0.32, -0.32][j]
		pet.rotation.x = -0.25
		pet.scale = Vector3.ONE * (1.51 if j == 0 else 1.34)
		pawns.append(pet)
	var beach = island(scene, Vector3(-9, 0, 8.61), 1.6, 1.31)
	palm(beach, Vector3.ZERO, 0.78)
	bush(beach, Vector3(-0.68, 0, 0.25))
	var headland = island(scene, Vector3(-7, 0, -8.55), 1.58, 1.05)
	for j in 3:
		var h = [0.34, 0.72, 0.55][j]
		cone(
			headland,
			Vector3(0.51 * (j - 1), h / 2, 0.29),
			0.51,
			0.26,
			h,
			["648997", "385579", "507886"][j],
			7
		)
	var garden = island(scene, Vector3(9, 0, -8.57), 1.26, 1.53)
	bush(garden, Vector3(-0.28, 0, 0.35), 1.12, true)


func make_plane(parent):
	var model = group(parent)
	ball(model, Vector3.ZERO, Vector3(1.12, 0.24, 0.23), "fffcf1")
	box(model, Vector3(0.02, 0, 0), Vector3(0.24, 0.071, 1.1), "fff6d6", 0.03)
	box(model, Vector3(-0.4, 0.083, 0), Vector3(0.21, 0.27, 0.059), "ed4a31", 0.028).rotation.z = 0.32
	ball(model, Vector3(0.32, 0.06, 0), Vector3(0.22, 0.16, 0.19), "13587b")
	for signum in [-1, 1]:
		box(model, Vector3(0.03, 0, 0.50 * signum), Vector3(0.245, 0.081, 0.13), "ed4a31", 0.04)
	return model


func flight_path(a, b):
	var count = ceili(a.distance_to(b) / .58)
	for j in range(2, count - 1):
		var pos = a.lerp(b, float(j) / count)
		# Only show dots over the sea. The land hides any portion over a road.
		pos.y = -.245
		ball(scene, pos, Vector3(.21, .07, .21), "fffbd5")


func board(s):
	reset(false)
	weather = preload("res://game/weather.gd").new()
	scene.add_child(weather)
	weather.shower.connect(shower.emit)
	cam.rotation_degrees.x = -56
	cam.size = 20
	cam.position = cam.basis.z * 32
	following = not (start_full_map or reduced_motion)
	focus = -1
	camera_center = Vector3.ZERO
	trail = preload("res://game/trail.gd").new()
	scene.add_child(trail)
	if Race.Cup.travelling(s):
		var plan = Race.Cup.layout(s)
		overview_width = plan.width * 1.31
		overview_center = Vector3(-.079, 0, -.014) * overview_width
		var coast = preload("res://game/scenery.gd").COAST_SCENES.duplicate()
		for section in plan.maps:
			atlas = section.atlas
			route_points = section.points
			unit = TILE_SIZE / section.factor
			build_land(
				atlas.index,
				section.center * plan.cell,
				section.factor,
				s.layout_seed + sections.size(),
				coast
			)
			var label = Label3D.new()
			scene.add_child(label)
			label.position = map_root.position + Vector3.BACK * (plan.cell.z * .42)
			label.font = preload("res://art/Fredoka.ttf")
			label.font_size = 32
			label.pixel_size = overview_width / 2880.
			label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			label.outline_modulate = Color("123651")
			label.outline_size = 13
			label.text = "%d. %s" % [sections.size() + 1, Race.COUNTRIES[atlas.index]]
			label.hide()
			sections.append(
				{
					"atlas": atlas,
					"points": route_points,
					"scenery": scenery,
					"root": map_root,
					"label": label
				}
			)
			build_stops(s)
		aircraft = make_plane(scene)
		aircraft.hide()
	else:
		var country = s.country
		terrain(
			country, Vector3(1.54, 0, 0.26), Atlas.board_factor(country), s.length, s.layout_seed
		)
		build_stops(s)
	cam.size = overview_width
	follow_width = FOLLOW_WIDTH
	map_width = overview_width
	map_center = overview_center
	position_camera()
	trail.batch(trail.fixed)
	for i in [int(s.length * 0.43)]:
		var flock = group(scene, spots[i] + Vector3(0, 1.62, -1.8))
		flocks.append([flock, flock.position.x, i])
		for k in 3:
			var gull = group(flock, Vector3(0.31 * k, 0.09 * k, 0.25 * abs(k - 1)))
			for d in [-1, 1]:
				var wing = group(gull)
				ball(wing, Vector3(d * 0.078, 0, 0), Vector3(0.192, 0.032, 0.078), "fff8da")
				birds.append([wing, d, k + i])
	for p in s.players:
		var pet = animal(scene, p.avatar)
		pet.set_process(not reduced_motion)
		outfit(pet, p.get("gear", 0), p.get("look", []))
		pet.rotation.x = -0.32
		pawns.append(pet)
	cursor = group(scene)
	cursor.scale = Vector3.ONE * TILE_SIZE
	cone(cursor, Vector3.ZERO, 0, 0.2, 0.3, "ffe528", 6)
	place(s)
	if not following:
		frame_board()


func build_stops(s):
	trail.atlas = atlas
	for local in route_points.size():
		var i = spots.size()
		var at = map_root.to_global(route_points[local]) + Vector3.UP * 0.19
		spots.append(at + Vector3.UP * 0.1)
		if local:
			var prev = spots[i - 1] - Vector3.UP * 0.1
			var mid = (route_points[local] + route_points[local - 1]) * 0.5 / unit
			trail.crossing(prev, at, not scenery.on_land(mid, 0.15), atlas.theme, i)
		elif i:
			flight_path(spots[i - 1], spots[i])
		var w = TILE_SIZE
		var shade = Race.COLORS[s.tiles[i]] if s.tiles[i] != -1 else Color("ffb910")
		var stop = trail.stop(at, i, s, not scenery.on_land(route_points[local] / unit, 0.24))
		stops.append(stop)
		var label = Label3D.new()
		stop.add_child(label)
		label.position = Vector3.UP * 0.127
		label.rotation.x = -PI / 2
		label.font = preload("res://art/Fredoka.ttf")
		label.font_size = 72
		label.outline_size = 10
		label.outline_modulate = shade.darkened(0.37)
		label.pixel_size = w * 0.0064
		label.text = str(i)
		if i == s.length or i == 0:
			label.text = "END" if i else "GO"
			label.pixel_size = w * (0.0054 if i else 0.007)


func nearby_city(s):
	var pos = s.players[s.turn].pos
	if not sections:
		return atlas.nearest_city(route_points[pos])
	var index = Race.Cup.leg(s, pos)
	var local = pos if index == 0 else pos - s.tour.legs[index].first
	return sections[index].atlas.nearest_city(sections[index].points[local])


func place(s):
	weather.climate(Race.Cup.codes[s.country])
	weather.progress = float(s.players.map(func(p): return p.pos).max()) / s.length
	if aircraft:
		aircraft.hide()
	if sections:
		var section = sections[Race.Cup.leg(s, s.players[0].pos)]
		atlas = section.atlas
		map_root = section.root
		route_points = section.points
		scenery = section.scenery
		unit = TILE_SIZE / map_root.scale.x
	if movement:
		movement.kill()
	for j in pawns.size():
		var pos = s.players[j].pos
		var sharing = []
		for k in s.players.size():
			if s.players[k].pos == pos:
				sharing.append(k)
		var a = sharing.find(j) * TAU / sharing.size()
		var pet = pawns[j]
		pet.visible = s.phase not in ["order", "order_die"]
		pet.ready_to_roll = j == s.turn and s.phase == "roll"
		pet.waiting = j != s.turn and s.players.size() > 2 and s.round >= 4
		pet.stop_running()
		var mood = Pet.Mood.HAPPY if j in s.finishers else Pet.Mood.IDLE
		if j == s.turn and s.phase in ["question", "reveal"]:
			mood = Pet.card_mood(s)
		pet.pose(mood, s.players[j].cap)
		if reduced_motion:
			pet._process(0.)
		pet.position = spots[pos]
		pet.rotation.z = 0.0
		if sharing.size() > 1:
			pet.position += Vector3(cos(a), 0, sin(a)) * 0.32 * TILE_SIZE
		pet.scale = (
			Vector3.ONE
			* TILE_SIZE
			* (0.59 if sharing.size() == 1 else (0.36 if sharing.size() <= 3 else 0.27))
		)
	if focus != s.turn or reduced_motion:
		focus = s.turn
		if following:
			frame_board()
	var height = 3.74 if s.players[s.turn].cap else 2.4
	cursor.position = pawns[s.turn].position + Vector3.UP * (pawns[s.turn].scale.x * height)
	cursor.translate(Vector3(0, 0, -0.19 * TILE_SIZE))
	cursor.visible = s.phase == "roll"


func space_at(pointer: Vector2) -> int:
	# Project onto the plane of the numbered spaces. Zoom and panning stay local.
	var plane = Plane(Vector3.UP, spots[0].y)
	var point = plane.intersects_ray(
		cam.project_ray_origin(pointer), cam.project_ray_normal(pointer)
	)
	if point != null:
		for i in range(1, spots.size()):
			if spots[i].distance_squared_to(point) < 0.56 * 0.56:
				return i
	return -1


func toggle_view():
	following = not following
	if not following:
		map_width = overview_width
		map_center = overview_center
	frame_board()


func zoom(direction, anchor = Vector2(0.5, 0.5)):
	var factor = pow(0.81, direction)
	if following:
		follow_width = clampf(follow_width * factor, MIN_WIDTH, MAX_FOLLOW)
	else:
		var width = clampf(map_width * factor, MIN_WIDTH, overview_width)
		# Keep the point under the cursor fixed when exploring the whole board.
		var offset = (anchor - Vector2(0.5, 0.5)) * Vector2(1.0, 9.0 / 16.0)
		map_center += map_delta(offset, map_width - width)
		map_width = width
		clamp_map()
	frame_board(true)


func map_delta(offset, width):
	return Vector3(offset.x, 0, offset.y / sin(deg_to_rad(56.0))) * width


func clamp_map():
	var limit = map_delta(Vector2(0.5, 9.0 / 32.0), overview_width - map_width)
	map_center = map_center.clamp(overview_center - limit, overview_center + limit)


func drag_map(delta):
	if following or map_width >= overview_width:
		return
	map_center -= map_delta(delta, map_width)
	clamp_map()
	if not camera_move.is_running():
		camera_center = map_center
		position_camera()


func follow_target() -> Vector3:
	# Keep the board level during a stride. Leave space on the left for the player list.
	var pos = pawns[focus].position
	# Leave room for the tip and turn marker below the location banner.
	var height = 1.52 if pawns[focus].cap.visible else 0.93
	return Vector3(pos.x - 0.62, height, pos.z)


func frame_board(zooming = false):
	for section in sections:
		section.label.visible = not following and map_width >= overview_width * .67
	if camera_move:
		camera_move.kill()
	var start = camera_center
	var width = cam.size
	var pitch = cam.rotation_degrees.x
	var follow_pitch = lerpf(-29.0, -42.0, smoothstep(MIN_WIDTH, FOLLOW_WIDTH, follow_width))
	var end = follow_target() if following else map_center
	var distance = start.distance_to(end)
	# Pull back when handing off to a distant player so the trip is easy to follow.
	var lift = (
		minf(distance * 0.65, overview_width - follow_width)
		if following and width <= MAX_FOLLOW and not zooming
		else 0.0
	)
	var duration = 0.17 if zooming else clampf(0.37 + distance * 0.036, 0.48, 0.93)
	camera_move = scene.create_tween()
	if reduced_motion:
		camera_center = end
		cam.size = follow_width if following else map_width
		cam.rotation_degrees.x = follow_pitch if following else -56.
		position_camera()
		camera_move.kill()
		return
	camera_move.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	camera_move.tween_method(
		func(t: float):
			camera_center = start.lerp(follow_target() if following else map_center, t)
			cam.size = (
				lerpf(width, follow_width if following else map_width, t) + lift * sin(PI * t)
			)
			cam.rotation_degrees.x = lerpf(pitch, follow_pitch if following else -56.0, t)
			position_camera(),
		0.0,
		1.0,
		duration
	)


func position_camera():
	cam.position = camera_center + cam.basis.z * (cam.size * 1.1 + 12.0)


func move(s, speed = 1.0):
	roll_speed = speed
	special_dice = s.players[s.turn].get("gear", 0) == 4
	var n = pawns[s.turn]
	cursor.visible = false
	n.ready_to_roll = false
	n.pose(Pet.Mood.IDLE, s.players[s.turn].cap)
	movement = n.create_tween()
	movement.set_speed_scale(roll_speed)
	if s.phase == "moving" and not s.get("route", 0):
		roll([s.die], s.sides)
	elif s.phase == "setback":
		roll(s.setback_dice)
	if reduced_motion:
		movement.tween_interval(Race.movement_delay(s))
		movement.tween_callback(place_static.bind(s))
		return
	movement.tween_interval(Race.movement_delay(s))
	var from = n.position
	var destination = s.players[s.turn].pos
	var step = 1 if destination > s.origin else -1
	# Fly straight over the intervening spaces on the express route.
	if s.phase == "moving" and s.get("route", 0) == 5:
		if not aircraft:
			aircraft = make_plane(scene)
			aircraft.hide()
		var delta = spots[destination] - from
		var country = Race.Cup.country(s, destination)
		if country != Race.Cup.country(s, s.origin):
			movement.tween_callback(entering_country.emit.bind(country))
		movement.tween_method(
			fly_step.bind(n, from, spots[destination], atan2(delta.x, delta.z)),
			0.,
			1.,
			Race.STEP_SECONDS * 5 + Race.Cup.flight_time(s)
		)
		movement.tween_callback(land_effect.bind(destination, 2))
		movement.tween_callback(n.stop_running)
		return
	var last_heading = 0.0
	for j in range(s.origin + step, destination + step, step):
		var delta = spots[j] - from
		var heading = atan2(delta.x, delta.z)
		var index = absi(j - s.origin) - 1
		if index == 0:
			last_heading = heading
		heading = last_heading + angle_difference(last_heading, heading)
		var country = Race.Cup.country(s, j)
		if country != Race.Cup.country(s, j - step):
			movement.tween_callback(entering_country.emit.bind(country))
			movement.tween_method(
				fly_step.bind(n, from, spots[j], heading),
				0.,
				1.,
				Race.STEP_SECONDS + Race.Cup.FLIGHT_SECONDS
			)
		else:
			movement.tween_method(
				traverse.bind(n, from, spots[j], index, last_heading, heading),
				0.0,
				1.0,
				Race.STEP_SECONDS
			)
		last_heading = heading
		if step > 0:
			for other in s.players.size():
				if other != s.turn and s.players[other].pos == j - 1 and j > 1:
					movement.tween_callback(pawns[other].react_to_pass)
		if j == s.origin + step:
			movement.parallel().tween_property(
				n, "scale", Vector3.ONE * TILE_SIZE * 0.59, Race.STEP_SECONDS
			)
		if j == destination:
			movement.tween_callback(
				land_effect.bind(
					j, 0 if s.phase == "moving" and s.get("route", 0) == 3 else s.tiles[j]
				)
			)
		movement.tween_callback(step_landed.emit.bind(absi(j - s.origin) - 1, step))
		from = spots[j]
	movement.tween_method(settle.bind(n), 0.0, 1.0, 0.20)
	movement.tween_callback(n.stop_running)


func place_static(s):
	var destination = s.players[s.turn].pos
	var country = Race.Cup.country(s, destination)
	if country != Race.Cup.country(s, s.origin):
		entering_country.emit(country)
	pawns[s.turn].position = spots[destination]
	if following:
		frame_board()


func fly_step(t, pawn, start, end, heading):
	var progress = smoothstep(0., 1., t)
	var lift = sin(PI * t)
	var size = smoothstep(0., .42, lift)
	pawn.travel = 0.
	pawn.bearing = heading
	pawn.position = start.lerp(end, progress) + Vector3.UP * (lift * 2.45 + size * .22)
	aircraft.visible = t > 0 and t < 1
	aircraft.position = pawn.position - Vector3.UP * .22
	aircraft.scale = Vector3.ONE * maxf(.001, size * 2.15)
	aircraft.rotation = Vector3(0, heading - PI / 2, .25 * cos(PI * t))
	if following and not camera_move.is_running():
		camera_center = follow_target() + Vector3.UP * lift * 2.45
		cam.size = follow_width + lift * 3.8
		position_camera()


func land_effect(j, level):
	trail.burst(spots[j], Race.COLORS[level])
	var t = stops[j].create_tween()
	t.tween_property(stops[j], "scale", Vector3(1.09, 0.74, 1.09) * trail.STOP_SCALE, 0.084)
	(
		t
		. tween_property(stops[j], "scale", trail.STOP_SCALE, 0.21)
		. set_trans(Tween.TRANS_BACK)
		. set_ease(Tween.EASE_OUT)
	)


func traverse(t, pawn, from, to, index, previous, heading):
	pawn.position = from.lerp(to, t)
	pawn.distance_steps = index + t
	pawn.travel = smoothstep(0, 0.44, pawn.distance_steps)
	pawn.bearing = lerpf(previous, heading, smoothstep(0.0, 0.56, t))


func settle(t, pawn):
	# Return by the shortest arc, even after winding around several bends.
	if t == 0:
		return
	pawn.bearing = wrapf(pawn.bearing, -PI, PI)
	pawn.travel = 1.0 - smoothstep(0, 1, t)


func roll(results: Array, sides := 6):
	if is_instance_valid(dice):
		dice.queue_free()
	dice = group(cam, Vector3(0, 0, -10))
	dice.scale = Vector3.ONE * cam.size / 20.0
	var pair = results.size() == 2
	var duration = Race.SETBACK_SECONDS if pair else Race.ROLL_SECONDS
	for i in results.size():
		var side = (2 * i - 1) if pair else 0
		var block = group(dice, Vector3(side * 1.88, 2.45 if pair else 0, 0))
		build_die(block, sides, results[i], side, duration)
		if pair and not reduced_motion:
			# Emphasize both dice together once the second one settles.
			var highlight = block.create_tween()
			highlight.set_speed_scale(roll_speed)
			highlight.tween_interval(Race.SETBACK_SPIN)
			(
				highlight
				. tween_property(block, "scale", Vector3.ONE * 1.14, 0.16)
				. set_trans(Tween.TRANS_BACK)
				. set_ease(Tween.EASE_OUT)
			)
	var lifetime = dice.create_tween()
	lifetime.set_speed_scale(roll_speed)
	lifetime.tween_interval(duration)
	lifetime.tween_callback(dice.queue_free)


func build_die(block, sides, result, side, duration):
	box(
		block,
		Vector3.ZERO,
		Vector3.ONE * 2.35,
		"ff8949" if special_dice else ("fff9e5" if sides == 6 else "ffcc5b"),
		0.38
	)
	var faces = [
		Vector3.ZERO,
		Vector3(0, PI / 2, 0),
		Vector3(PI / 2, 0, 0),
		Vector3(-PI / 2, 0, 0),
		Vector3(0, -PI / 2, 0),
		Vector3(0, PI, 0)
	]
	for j in 6:
		var f = group(block)
		f.rotation = faces[j]
		var num = j % sides + 1
		var dots = []
		if num % 2:
			dots.append(Vector2.ZERO)
		for d in [-1, 1]:
			if num > 1:
				dots.append(Vector2(d, d))
			if num > 3:
				dots.append(Vector2(d, -d))
			if num == 6:
				dots.append(Vector2(d, 0))
		for pt in dots:
			ball(
				f,
				Vector3(pt.x * 0.61, pt.y * 0.61, 1.17),
				Vector3(0.39, 0.39, 0.07),
				"f34643" if num == 1 else "122f49"
			)
	# Let the second die settle a beat later, then hold both faces together.
	var spin = Race.SETBACK_SPIN if side == 1 else 0.64
	if reduced_motion:
		block.rotation = -faces[result - 1]
		return
	var tween = block.create_tween()
	tween.set_speed_scale(roll_speed)
	block.rotation = Vector3(5, -7 if side == 1 else 7, 3)
	(
		tween
		. tween_property(block, "rotation", -faces[result - 1], spin)
		. set_trans(Tween.TRANS_QUAD)
		. set_ease(Tween.EASE_OUT)
	)
	tween.tween_interval(duration - spin - 0.1)
	tween.tween_property(block, "scale", Vector3.ONE * 0.001, 0.1)


func _process(delta):
	if reduced_motion:
		return
	clock += delta
	if not title:
		if weather:
			weather.advance(delta, camera_center, following)
			light.light_color = Color.WHITE.lerp(Color("ffb580"), weather.warmth * .84)
			if weather.raining:
				light.light_color = light.light_color.lerp(Color("b0c4ea"), .63)
		for wing in birds:
			wing[0].rotation.z = wing[1] * (0.22 + 0.49 * sin(clock * 6 + wing[2]))
		for flock in flocks:
			flock[0].position.x = flock[1] + 3.8 * sin(clock * 0.33 + flock[2])
	if sails:
		sails.rotation.z += 0.72 * delta
	if plane:
		var progress = fmod(0.48 + clock * 0.12, 1.0)
		plane.scale = Vector3.ONE * clampf(sin(progress * PI) * 3.0, 0.01, 1.0)
		plane.position = crossing(progress) + Vector3.UP * 0.22
		plane.rotation.y = atan(1.67 * cos(progress * PI))
		plane.rotation.x = 0.17 * sin(clock * 1.2)
	if (
		not title
		and following
		and focus >= 0
		and not camera_move.is_running()
		and not (aircraft and aircraft.visible)
	):
		camera_center = camera_center.lerp(follow_target(), 1.0 - exp(-delta * 10.0))
		position_camera()
	if is_instance_valid(dice):
		dice.scale = Vector3.ONE * cam.size / 20.0
	for f in floats:
		f[0].position.y = f[1] + sin(clock * 1.5) * 0.078
		f[0].rotation.z = sin(clock * 1.69) * 0.08
	if cursor:
		cursor.get_child(0).position.y = 0.05 * sin(clock * 5)
