extends "res://game/toys.gd"
## The flag is sampled from the same sheet as the picker. Architectural details
## use the two main colours of that destination's flag.
const Destinations = preload("res://game/destinations.gd")


func flagpole(base, id):
	cone(base, Vector3.UP * 1.3, 0.044, 0.032, 2.6, "71412a")
	ball(base, Vector3.UP * 2.63, Vector3.ONE * 0.137, "ffba27")
	var cloth = QuadMesh.new()
	cloth.size = Vector2(1.15, 0.8625)
	var mat = StandardMaterial3D.new()
	mat.albedo_texture = Destinations.FLAGS
	mat.uv1_scale = Vector3(0.992 / 16, 0.99 / 13, 1)
	mat.uv1_offset = Vector3((id % 16 + 0.004) / 16, (float(id / 16) + 0.005) / 13, 0)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var flag = paint(base, cloth, Vector3(0.6, 2.09, 0), "ffffff")
	flag.material_override = mat
	flag.rotation.x = -0.58
	var wave = flag.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	wave.tween_property(flag, "rotation:x", -0.31, 1.4)
	wave.tween_property(flag, "rotation:x", -0.58, 1.4)


func monument(n, atlas):
	var code = atlas.style.code
	var tint = atlas.style.trim[0]
	var second = atlas.style.trim[1]
	var random = RandomNumberGenerator.new()
	random.seed = code.hash()
	match code:
		"EG", "SD":
			for j in 3:
				var h = 1.7 - j * 0.4
				var pyramid = cone(
					n, Vector3(j * 0.92 - 0.8, h / 2, j * 0.31), h * 0.84, 0, h, "d28c42", 4
				)
				pyramid.rotation.y = PI / 4
				cone(n, pyramid.position + Vector3.UP * h * 0.43, h * 0.13, 0, h * 0.15, "ffdc75", 4).rotation.y = (
					PI / 4
				)
		"FR":
			for sign_x in [-1, 1]:
				for sign_z in [-1, 1]:
					for k in 2:
						var w = 0.52 if k == 0 else 0.23
						var leg = box(
							n,
							Vector3(sign_x * w, 0.44 + k * 0.86, sign_z * w),
							Vector3(0.17, 1.06, 0.17),
							"854a34"
						)
						leg.rotation = Vector3(
							-sign_z * (0.43 - k * 0.28), 0, sign_x * (0.43 - k * 0.28)
						)
			for j in 2:
				var width = 1.12 - j * 0.53
				box(n, Vector3.UP * (0.87 + 0.81 * j), Vector3(width, 0.14, width), "cb8144")
			cone(n, Vector3.UP * 2.16, 0.26, 0.069, 1.1, "884938", 4)
			cone(n, Vector3.UP * 2.76, 0.14, 0.14, 0.12, "efb65c", 8)
			cone(n, Vector3.UP * 2.96, 0.025, 0.025, 0.32, "62434a", 6)
		"BR":
			cone(n, Vector3.UP * 0.48, 1.12, 0.4, 1, "36795b", 9)
			box(n, Vector3.UP * 1.04, Vector3(0.71, 0.22, 0.56), "48505b")
			cone(n, Vector3.UP * 1.62, 0.31, 0.18, 1.05, "e6eee5")
			box(n, Vector3.UP * 2.05, Vector3(1.83, 0.18, 0.26), "e7f0ec")
			ball(n, Vector3.UP * 2.29, Vector3(0.33, 0.4, 0.35), "e8efe8")
		"MX", "GT", "HN", "BZ", "PE", "SV":
			for j in 7:
				box(n, Vector3.UP * (0.1 + j * 0.19), Vector3.ONE * 0.2, "d49a62" if j % 2 else "f5c67c").scale = Vector3(
					10 - j, 1, 10 - j
				)
			box(n, Vector3.UP * 1.56, Vector3(0.74, 0.49, 0.55), "d68149")
			box(n, Vector3(0, 1.52, 0.28), Vector3(0.25, 0.39, 0.05), "463338")
		"CN", "KR", "KP", "TH", "VN", "LA", "KH", "MM", "TW", "BT":
			for j in 4:
				var h = 0.27 + j * 0.52
				box(n, Vector3.UP * h, Vector3(1.13 - 0.17 * j, 0.54, 0.97 - 0.11 * j), "ffd99c")
				cone(n, Vector3.UP * (h + 0.34), 1.38 - j * 0.198, 0.42, 0.36, tint, 4).rotation.y = (
					PI / 4
				)
				for d in [-1, 1]:
					box(
						n,
						Vector3(d * (0.32 - 0.06 * j), h, 0.49 - j * 0.055),
						Vector3(0.13, 0.32, 0.08),
						"542f32"
					)
			cone(n, Vector3.UP * 2.52, 0.12, 0.012, 0.57, "ffc135")
		"IN", "PK", "BD", "TR", "AE", "IR", "UZ", "SA", "OM", "QA", "KW", "SY", "IQ", "MA", "DZ", "TN", "AF", "BN", "AZ", "TM":
			box(n, Vector3.UP * 0.48, Vector3(1.38, 0.96, 1.11), "ffeac7")
			ball(
				n, Vector3.UP * 1.03, Vector3(1.31, 1.42, 1.31), "fff9db" if code == "IN" else tint
			)
			cone(n, Vector3.UP * 1.8, 0.094, 0, 0.48, "fdb62e")
			for d in [-1, 1]:
				cone(n, Vector3(0.92 * d, 0.75, 0), 0.15, 0.1, 1.5, "fff4d6")
				cone(n, Vector3(0.92 * d, 1.59, 0), 0.18, 0, 0.33, second)
			box(n, Vector3(0, 0.31, 0.56), Vector3(0.46, 0.62, 0.07), "285268")
			ball(n, Vector3(0, 0.61, 0.56), Vector3(0.46, 0.46, 0.08), "285268")
		"US", "CA", "SG", "PA", "ZA", "NG", "ID", "PH", "KE", "IL", "BH", "CL", "AR", "CO":
			for j in 5:
				var h = random.randf_range(0.69, 1.68) if j != 2 else 2.35
				var tower = group(n, Vector3((j - 2) * 0.46, 0, j % 2 * 0.28))
				box(tower, Vector3.UP * h / 2, Vector3(0.42, h, 0.55), "316c92")
				for k in int(h * 4):
					box(tower, Vector3.UP * (0.19 + k * 0.24), Vector3(0.44, 0.095, 0.58), "a5e9ee")
				box(tower, Vector3.UP * h, Vector3(0.47, 0.12, 0.65), second if j % 2 else tint)
				if j == 2:
					cone(tower, Vector3.UP * (h + 0.25), 0.09, 0.02, 0.65, "f6e7bb")
		_:
			if "Europe" in atlas.style.regions:
				box(n, Vector3.UP * 0.56, Vector3(1.47, 1.12, 0.82), "ffe1ae")
				box(n, Vector3(0, 0.37, 0.43), Vector3(0.37, 0.74, 0.08), "633937")
				for j in 3:
					var h = random.randf_range(1.15, 1.64) if j != 1 else 1.95
					var tower = group(n, Vector3((j - 1) * 0.73, 0, -0.41 if j == 1 else 0.29))
					cone(tower, Vector3.UP * h / 2, 0.36, 0.31, h, "fdd18e", 8)
					cone(tower, Vector3.UP * (h + 0.34), 0.45, 0, 0.79, tint, 8)
					box(tower, Vector3(0, h - 0.36, 0.29), Vector3(0.17, 0.29, 0.07), "29435d")
			else:
				for j in 3:
					var h = random.randf_range(0.67, 1.26) if j != 1 else 2.15
					var peak = group(n, Vector3((j - 1) * 0.77, 0, 0.42 * (1 - j % 2)))
					var color = ["299856", "647895", "ce7133", "589651"][atlas.theme]
					cone(peak, Vector3.UP * h / 2, 0.93, 0.14, h, color, 7)
					cone(
						peak,
						Vector3.UP * h * 0.92,
						0.325,
						0.12,
						h * 0.23,
						["91d741", "fff6f2", "ffcb65", "b8d652"][atlas.theme],
						7
					)


func trophy(base, region):
	var enamel = Cup.ENAMEL[region]
	var gold = "ffb51d"
	var rim = "ffdf57"
	cone(base, Vector3.ZERO, 1.07, .98, .4, "193550", 12)
	cone(base, Vector3.UP * .21, 1., .95, .11, enamel, 12)
	cone(base, Vector3.UP * .39, .79, .28, .29, gold)
	cone(base, Vector3.UP * .72, .23, .19, .53, rim)
	ball(base, Vector3.UP * .77, Vector3.ONE * .54, enamel)
	for side in [-1, 1]:
		var hoop = TorusMesh.new()
		hoop.inner_radius = .44
		hoop.outer_radius = .61
		var handle = paint(base, hoop, Vector3(1.02 * side, 1.95, 0), gold)
		handle.rotation.x = PI / 2
		handle.scale.z = 1.22
	var width = 1.02 + (region % 4) * .054
	cone(base, Vector3.UP * 1.24, .33, .89, .51, gold, 24)
	cone(base, Vector3.UP * 2.05, .89, width, 1.14, enamel, 24)
	cone(base, Vector3.UP * 2.62, width + .075, width + .075, .18, rim, 24)
	cone(base, Vector3.UP * 2.72, width - .09, width - .09, .03, "c67b19", 24)
	var badge = group(base, Vector3(0, 2.09, width - .05))
	badge.scale = Vector3.ONE * 2.5
	medallion(badge, region)
