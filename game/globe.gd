extends TextureRect
## Pixel IDs on the sphere are also used for picking with the mouse.
signal selected(code)
const IDs = preload("res://art/globe_ids.png")
const Toys = preload("res://game/toys.gd")
const SIZE = 2.08
const Places = preload("res://game/destinations.gd")
const UNAVAILABLE = Color("a1afba")
const OPEN = Color("f36a68")
const PARTIAL = Color("ffad38")
const COMPLETE = Color("4ed879")
static var centres = JSON.parse_string(FileAccess.get_file_as_string("res://data/globe.json"))
static var pixels
var toys
var walker
var path: Curve3D
var origin: Vector3
var destination: Vector3
var departure: Basis
var roll = 0.
var margin = 0.
var saved_zoom = SIZE
var route_zoom = SIZE
var angle = 0.
var lift_axis: Vector3
var planet: Node3D
var pin: Node3D
var plane: Node3D
var colours = Image.create_empty(256, 1, false, Image.FORMAT_RGB8)
var patterns = Image.create_empty(256, 1, false, Image.FORMAT_R8)
var pattern_lookup: ImageTexture
var skin = ShaderMaterial.new()
var lookup: ImageTexture
var tour
var current = ""
var longitude = 0.0
var latitude = 0.0
var reduced_motion = false
var travel: Tween
var dragged = 0.0
var down = false
var elapsed = 0.0
var dots = []
var cam: Camera3D


func create(parent, progress, code):
	tour = progress
	parent.add_child(self)
	size = Vector2(670, 670)
	position = Vector2(40, 69)
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	var view = SubViewport.new()
	view.size = Vector2i(1050, 1050)
	view.transparent_bg = true
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_2X
	add_child(view)
	texture = view.get_texture()
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = SIZE
	cam.position.z = 4
	view.add_child(cam)
	var sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30, -30, 0)
	sun.light_energy = .85
	view.add_child(sun)
	var fill = DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(20, 35, 0)
	fill.light_energy = .36
	view.add_child(fill)
	toys = Toys.new()
	view.add_child(toys)
	planet = toys.group(toys)
	var earth = MeshInstance3D.new()
	earth.mesh = SphereMesh.new()
	earth.mesh.radius = 1.0
	earth.mesh.height = 2.0
	earth.mesh.radial_segments = 144
	earth.mesh.rings = 80
	skin.shader = preload("res://art/globe.gdshader")
	pattern_lookup = ImageTexture.create_from_image(patterns)
	skin.set_shader_parameter("symbols", pattern_lookup)
	lookup = ImageTexture.create_from_image(colours)
	skin.set_shader_parameter("borders", IDs)
	skin.set_shader_parameter("palette", lookup)
	earth.material_override = skin
	planet.add_child(earth)
	if not pixels:
		pixels = IDs.get_image()
	pin = toys.group(planet)
	toys.cone(pin, Vector3(0, .05, 0), .003, .034, .1, "143952")
	toys.ball(pin, Vector3(0, .105, 0), Vector3.ONE * .112, "143952")
	toys.ball(pin, Vector3(0, .11, .036), Vector3.ONE * .071, "ffdc58")
	plane = toys.group(toys)
	toys.ball(plane, Vector3.ZERO, Vector3(.235, .049, .064), "fffdee")
	toys.box(plane, Vector3.ZERO, Vector3(.052, .232, .017), "ffca26", .01)
	toys.box(plane, Vector3(-.088, 0, 0), Vector3(.036, .096, .024), "ff5f43", .01)
	toys.ball(plane, Vector3(.065, 0, .025), Vector3(.057, .047, .026), "163553")
	for i in 12:
		dots.append(toys.ball(toys, Vector3.ZERO, Vector3.ONE * .016, "fff7bc"))
	fly(code, false)


func rotate_map():
	planet.basis = Basis(Vector3.RIGHT, latitude) * Basis(Vector3.UP, -longitude)


func country_color(code):
	if not tour.can_visit(code):
		return UNAVAILABLE
	var count = tour.stars(code).count(true)
	return COMPLETE if count == 3 else (PARTIAL if count else OPEN)


func fly(code, animate = true):
	var previous = current
	stop_travel()
	origin = destination
	current = code
	for i in tour.codes.size():
		var color = country_color(tour.codes[i])
		var symbol = [UNAVAILABLE, OPEN, PARTIAL, COMPLETE].find(color) / 3.0
		patterns.set_pixel(i + 1, 0, Color(symbol, 0., 0.))
		colours.set_pixel(i + 1, 0, color)
	# The globe atlas reserves 255 for land without a playable board.
	colours.set_pixel(255, 0, UNAVAILABLE)
	pattern_lookup.update(patterns)
	lookup.update(colours)
	destination = surface(centres[code])
	pin.position = destination
	if reduced_motion or not animate or previous == "" or previous == code:
		centre(pin.position)
		return

	angle = origin.angle_to(destination)
	lift_axis = origin.cross(destination).normalized()
	var pair = Places.route_key(previous, code)
	if Places.neighbours.has(pair):
		path = Curve3D.new()
		path.bake_interval = .002
		path.add_point(origin)
		var points = Places.neighbours[pair].duplicate()
		if previous > code:
			points.reverse()
		for xy in points:
			path.add_point(surface(xy))
		path.add_point(destination)
		walker = toys.animal(toys, tour.profile.avatar)
		toys.outfit(walker, tour.profile.gear, tour.profile.look)
		walker.hide()
	saved_zoom = cam.size
	route_zoom = clampf(angle * 2.15, .42, SIZE)
	if not path:
		route_zoom = maxf(route_zoom, minf(saved_zoom, 1.1))
	pin.position = origin
	var duration = 1.1 + minf(.75, angle * .45)
	travel = create_tween()
	travel.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# Frame the departure before moving. A player might have spun the map
	# to the far side of the globe to select their destination.
	departure = north_up(origin)
	var arrival = departure * Basis(lift_axis, -angle)
	var correction = north_up(destination) * arrival.inverse()
	roll = atan2(correction.x.y, correction.x.x)
	margin = minf(.5, .24 * route_zoom / angle)
	travel.tween_method(frame_route.bind(planet.basis, route_view(margin)), 0., 1., .4)
	travel.tween_method(move_along_route, 0., 1., duration)
	travel.tween_method(
		frame_route.bind(north_up(destination), route_view(1. - margin)), 1., 0., .38
	)
	travel.tween_callback(stop_travel)


static func north_up(point):
	return (
		Basis(Vector3.RIGHT, asin(clampf(point.y, -1., 1.)))
		* Basis(Vector3.UP, -atan2(point.x, point.z))
	)


func route_view(t):
	# Follow the great circle without flipping longitude over a pole.
	return Basis(Vector3.BACK, roll * t) * departure * Basis(lift_axis, -angle * t)


func frame_route(t, rest, framed):
	planet.basis = rest.slerp(framed, t)
	cam.size = saved_zoom * pow(route_zoom / saved_zoom, t)


static func surface(xy):
	var lon = deg_to_rad(xy[0])
	var lat = deg_to_rad(xy[1])
	return Vector3(sin(lon) * cos(lat), sin(lat), cos(lon) * cos(lat))


func centre(point):
	longitude = atan2(point.x, point.z)
	latitude = asin(clampf(point.y, -1., 1.))
	rotate_map()


func route_position(t):
	if path:
		return path.sample_baked(t * path.get_baked_length(), true).normalized()
	var rise = sin(PI * t)
	var arc = minf(angle * .21, .16)
	return origin.slerp(destination, t) * (1. + .13 * rise) + lift_axis * arc * rise


func move_along_route(t):
	planet.basis = route_view(lerpf(margin, 1. - margin, t))
	pin.position = destination
	var point = planet.basis * route_position(t)
	var direction = (
		planet.basis * (route_position(minf(t + .04, 1.)) - route_position(maxf(0., t - .04)))
	)
	var pop = smoothstep(0., .09, minf(t, 1. - t))
	pin.visible = t >= .94
	if walker:
		walker.visible = pop > .001
		walker.scale = Vector3.ONE * cam.size * .061 * maxf(.001, pop)
		walker.position = point + Vector3.BACK * cam.size * .10
		walker.travel = pop
		walker.bearing = atan2(direction.x, -direction.y)
		walker.distance_steps = t * 4.
	else:
		plane.visible = pop > .001
		plane.position = point + Vector3.BACK * cam.size * .018
		plane.rotation.z = atan2(direction.y, direction.x)
		plane.scale = Vector3.ONE * cam.size * .47 * maxf(.001, pop)
	for i in dots.size():
		var d = t - .052 * (i + 1)
		dots[i].visible = d > 0. and pop > .001
		if dots[i].visible:
			dots[i].position = planet.basis * route_position(d) * 1.003
			dots[i].scale = Vector3.ONE * cam.size * minf(.008, angle * .042) * pop


func stop_travel():
	if travel:
		travel.kill()
		travel = null
		cam.size = saved_zoom
		pin.position = destination
		centre(destination)
	if walker:
		walker.hide()
		walker.queue_free()
		walker = null
	path = null
	plane.hide()
	pin.show()
	for dot in dots:
		dot.hide()


func _process(delta):
	if not reduced_motion:
		elapsed += delta
	pin.global_basis = Basis(Vector3.FORWARD, -.35)
	pin.scale = Vector3.ONE * (.96 + .06 * sin(elapsed * 4.0)) * cam.size / SIZE


func _gui_input(event):
	if event is InputEventMouseButton:
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			stop_travel()
			cam.size = clampf(
				cam.size * (.82 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.22), .42, SIZE
			)
		if event.button_index != MOUSE_BUTTON_LEFT:
			return
		if event.pressed:
			dragged = 0
			down = true
		else:
			down = false
			if dragged > 5:
				return
			var pt = (event.position / size - Vector2(.5, .5)) * cam.size
			if pt.length_squared() > 1:
				return
			var pos = planet.basis.inverse() * Vector3(pt.x, -pt.y, sqrt(1 - pt.length_squared()))
			var x = clampi(
				int((.5 + atan2(pos.x, pos.z) / TAU) * pixels.get_width()),
				0,
				pixels.get_width() - 1
			)
			var y = clampi(
				int((.5 - asin(pos.y) / PI) * pixels.get_height()), 0, pixels.get_height() - 1
			)
			var pixel = pixels.get_pixel(x, y)
			if pixel.g8 < 128:
				return
			var id = pixel.r8 - 1
			if id >= 0 and id < tour.codes.size():
				selected.emit(tour.codes[id])
	elif event is InputEventMouseMotion and down:
		stop_travel()
		dragged += event.relative.length()
		longitude -= event.relative.x * cam.size / size.x
		latitude = clampf(latitude + event.relative.y * cam.size / size.y, -1.55, 1.55)
		rotate_map()


func reveal_region(countries):
	if reduced_motion:
		return
	# Leave the status palette untouched. Only the rendered copy pulses.
	var flash = create_tween()
	flash.tween_method(highlight.bind(countries), 0., 1., .48)
	flash.tween_method(highlight.bind(countries), 1., 0., .64)
	flash.tween_callback(lookup.update.bind(colours))


func highlight(weight, countries):
	var frame = colours.duplicate()
	for code in countries:
		var index = tour.codes.find(code) + 1
		var color = colours.get_pixel(index, 0)
		frame.set_pixel(index, 0, color.lerp(Color("ffdb48"), weight))
	lookup.update(frame)
