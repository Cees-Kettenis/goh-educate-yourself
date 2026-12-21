extends MultiMeshInstance3D
## A small volume around the follow camera instead of particles over the whole globe.
signal shower(active)
var season = ""
var raining = false
var time = 0.
var progress = 0.
var warmth = 0.


func climate(code):
	var next = preload("res://game/destinations.gd").visits[code][0]
	if season == next:
		return
	season = next
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	var shape = SphereMesh.new()
	shape.radial_segments = 6
	shape.rings = 3
	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = {
		"snow": Color("faffffec"),
		"dust": Color("ffd788ac"),
		"leaves": Color("ff7923dc"),
		"spray": Color("d5ffffcc"),
		"rain": Color("e6fbff80"),
		"petals": Color("ffb8d5e9"),
		"pollen": Color("fff8bba1")
	}[season]
	shape.material = mat
	multimesh.mesh = shape
	multimesh.instance_count = {
		"rain": 104, "petals": 39, "pollen": 26, "snow": 58, "dust": 37, "leaves": 25, "spray": 33
	}[season]


func advance(delta, center, close_up):
	time += delta
	warmth = lerpf(warmth, progress, 1. - exp(-delta * .85))
	var wet = season == "rain" and fmod(time, 45.) > 35.
	if wet != raining:
		raining = wet
		shower.emit(wet)
	visible = close_up and (wet or season != "rain")
	if not visible:
		return
	position = center
	for i in multimesh.instance_count:
		var t = time + i * 6.3
		var drop = Vector3(fposmod(7.57 * i, 12.) - 6., 0, fposmod(3.37 * i, 9.) - 4.5)
		var axes = Basis.IDENTITY
		if wet:
			drop.y = fposmod(i * 1.57 - time * 6.4, 4.4)
			drop.x += drop.y * .21
			axes = Basis(Vector3.FORWARD, .21).scaled_local(Vector3(.013, .29, .013))
		elif season == "snow":
			drop.y = fposmod(i * 1.91 - time * .84, 4.5)
			drop.x += sin(t * 1.3) * .38 + drop.y * .24
			axes = axes.scaled(Vector3.ONE * (.041 + .02 * sin(i)))
		elif season == "dust":
			drop.x = fposmod(drop.x + time * 1.76, 12.) - 6.
			drop.y = .68 + sin(i * 27. + time) * .45
			axes = axes.scaled(Vector3(.093, .022, .025))
		elif season == "spray":
			var phase = fposmod(time * .58 + i * .27, 1.)
			drop.y = sin(phase * PI) * (.54 + .43 * cos(i))
			drop.x += phase * .8
			axes = axes.scaled(Vector3.ONE * (.004 + .044 * sin(phase * PI)))
		elif season in ["petals", "leaves"]:
			drop.y = fposmod(i * 3.507 - time * .61, 4.)
			drop.x += sin(t * 1.7) * .37 - drop.y * .32
			axes = Basis.from_euler(Vector3(t, 0, t * 2.)).scaled_local(Vector3(.091, .14, .024))
		else:
			drop.y = 1.2 + sin(i * 21. + time) * .79
			drop.x += sin(t * 1.62) * .47
			axes = Basis.IDENTITY.scaled(Vector3.ONE * (.024 + .021 * sin(i + time * 3.)))
		multimesh.set_instance_transform(i, Transform3D(axes, drop))
