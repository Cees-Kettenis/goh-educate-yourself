extends Node3D
## All pieces face +Z. Rounded boxes use shared meshes with curved edge normals.
const Pet = preload("res://game/pet.gd")
var meshes = {}
var materials = {}


func group(parent, at = Vector3.ZERO) -> Node3D:
	var n = Node3D.new()
	parent.add_child(n)
	n.position = at
	return n


func paint(parent, mesh, at, tint) -> MeshInstance3D:
	var m = MeshInstance3D.new()
	m.mesh = mesh
	if not materials.has(tint):
		var mat = StandardMaterial3D.new()
		mat.albedo_color = Color(tint)
		mat.roughness = 0.64
		if mat.albedo_color.a < 1:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		materials[tint] = mat
	m.material_override = materials[tint]
	parent.add_child(m)
	m.position = at
	return m


func ball(parent, at, size, tint):
	if not meshes.has("ball"):
		var sphere = SphereMesh.new()
		sphere.radial_segments = 20
		sphere.rings = 10
		meshes.ball = sphere
	var n = paint(parent, meshes.ball, at, tint)
	n.scale = size
	return n


func box(parent, at, size, tint, radius = 0.06):
	var r = minf(radius, minf(size.x, minf(size.y, size.z)) * 0.49)
	var key = [size, r]
	if not meshes.has(key):
		var base = BoxMesh.new()
		base.size = size
		if r == 0:
			meshes[key] = base
		else:
			base.subdivide_width = 5
			base.subdivide_depth = 5
			base.subdivide_height = 5
			var a = base.get_mesh_arrays()
			var vs = a[Mesh.ARRAY_VERTEX]
			var ns = a[Mesh.ARRAY_NORMAL]
			var inner = size * 0.5 - Vector3.ONE * r
			for i in vs.size():
				var q = vs[i] / size * 6
				var v = Vector3.ZERO
				for j in 3:
					if absf(q[j]) > 0.1:
						v[j] = signf(q[j]) * (inner[j] + r * (absf(q[j]) - 1) * 0.5)
				var center = v.clamp(-inner, inner)
				ns[i] = (v - center).normalized()
				vs[i] = center + ns[i] * r
			a[Mesh.ARRAY_VERTEX] = vs
			a[Mesh.ARRAY_NORMAL] = ns
			a[Mesh.ARRAY_TANGENT] = null
			var rounded = ArrayMesh.new()
			rounded.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			meshes[key] = rounded
	return paint(parent, meshes[key], at, tint)


func cone(parent, at, bottom, top, h, tint, sides = 16):
	var key = [bottom, top, h, sides]
	if not meshes.has(key):
		var c = CylinderMesh.new()
		c.bottom_radius = bottom
		c.top_radius = top
		c.height = h
		c.radial_segments = sides
		meshes[key] = c
	return paint(parent, meshes[key], at, tint)


const FUR = [
	"ee8a33",
	"fff9ee",
	"a6a5b7",
	"ff912e",
	"b76543",
	"3e4557",
	"d45c26",
	"2d3848",
	"ac6b43",
	"95a4b8"
]
const MILK = "fff4dc"
const INK = "312337"


# Keep the player cards and the stock portrait atlas framed and lit alike.
static func portrait_view(size, cap = false):
	var view = SubViewport.new()
	view.size = Vector2i(size, size)
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 3.12 if cap else 2.32
	camera.position = Vector3(0, 1.35 if cap else 1.07, 5)
	view.add_child(camera)
	var lamp = DirectionalLight3D.new()
	lamp.rotation_degrees = Vector3(-38, -29, 0)
	lamp.light_energy = 0.68
	view.add_child(lamp)
	var fill = DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(20, 39, 0)
	fill.light_energy = 0.28
	view.add_child(fill)
	return view


func portrait_model(parent, index, gear = 0, look = [], cap = false):
	var pet = animal(parent, index)
	outfit(pet, gear, look)
	pet.pose(Pet.Mood.IDLE, cap)
	pet.set_process(false)
	pet.phase = 0.0
	pet._process(0.0)
	pet.head.rotation = Vector3.ZERO
	return pet


func animal(parent, i: int):
	var root = Pet.new()
	parent.add_child(root)
	root.phase = i * 1.827
	root.kind = i
	var fur = FUR[i]
	var chest = group(root, Vector3(0, 0.5, 0))
	root.core = group(chest)
	root.torso = group(root.core)
	ball(root.torso, Vector3.ZERO, Vector3(0.86, 0.97, 0.74), MILK if i == 5 else fur)
	ball(root.torso, Vector3(0, -0.04, 0.23), Vector3(0.6, 0.7, 0.34), MILK)
	var head = group(chest, Vector3(0, 0.65, 0.04))
	root.body = chest
	root.head = head
	head.rotation.x = -0.12
	box(head, Vector3.ZERO, Vector3(1.39, 1.1, 1.1), fur, 0.48)
	for d in [-1, 1]:
		limbs(root, d, fur)
		if i in [0, 2, 4, 8]:
			var ear = group(head, Vector3(d * 0.46, 0.5, 0))
			root.ears.append(ear)
			ear.rotation.z = -0.32 * d
			ear.scale = Vector3(0.8, 0.75, 0.9) if i != 0 else Vector3.ONE
			cone(ear, Vector3.ZERO, 0.32, 0.055, 0.84, fur, 12)
			cone(ear, Vector3(0, 0, 0.095), 0.22, 0.015, 0.67, "fc9891", 12)
			ball(ear, Vector3(0, 0.41, 0), Vector3.ONE * 0.113, fur)
		elif i == Pet.Kind.KOALA:
			koala_ear(root, d, fur)
		elif i != 7:
			var ear_y = 0.43 if i != 6 else 0.03
			ball(
				head, Vector3(0.51 * d, ear_y, 0), Vector3(0.46, 0.49, 0.29), INK if i == 3 else fur
			)
			ball(
				head,
				Vector3(0.53 * d, ear_y, 0.07),
				Vector3(0.31, 0.34, 0.19),
				"fbad93" if i != 5 else MILK
			)
		if i == 6:
			ball(head, Vector3(0.24 * d, 0, 0.36), Vector3(0.77, 0.76, 0.45), "ffbc83")
		if i in [2, 3]:
			for j in 2:
				ball(head, Vector3(0.60 * d, 0.09 - j * 0.16, 0.37), Vector3(0.24, 0.086, 0.09), INK).rotation.y = (
					d * 0.77
				)
		if i in [0, 4, 8]:
			ball(head, Vector3(0.27 * d, 0.205, 0.51), Vector3(0.16, 0.087, 0.06), MILK).rotation.z = (
				-0.22 * d
			)
		var eye = group(head, Vector3(0.294 * d, 0.02, 0.536 if i != 6 else 0.59))
		root.eyes.append(eye)
		ball(eye, Vector3.ZERO, Vector3(0.145, 0.18, 0.093), INK)
		ball(eye, Vector3(-0.017, 0.035, 0.041), Vector3.ONE * 0.048, "ffffff")
		var smile = group(head, eye.position + Vector3.BACK * 0.039)
		root.smiles.append(smile)
		for side in [-1, 1]:
			ball(smile, Vector3(side * 0.045, 0, 0), Vector3(0.145, 0.052, 0.052), INK).rotation.z = (
				-side * 0.6
			)
		var brow = ball(
			head, eye.position + Vector3(0, 0.125, 0.039), Vector3(0.163, 0.045, 0.056), INK
		)
		brow.rotation.z = -d * 0.5
		root.brows.append(brow)
		var tear = group(head, eye.position + Vector3(0.048 * d, 0, 0.106))
		ball(tear, Vector3.ZERO, Vector3(0.086, 0.12, 0.083), "35bcff")
		ball(tear, Vector3(-0.015, 0.014, 0.033), Vector3.ONE * 0.031, "f8ffff")
		root.tears.append(tear)
		ball(head, Vector3(0.452 * d, -0.117, 0.466), Vector3(0.19, 0.083, 0.05), "ff9289").rotation.y = (
			d * 0.59
		)
	if i in [2, 3]:
		for j in range(-1, 2):
			ball(head, Vector3(j * 0.16, 0.407, 0.43), Vector3(0.105, 0.345 - abs(j) * 0.12, 0.118), INK).rotation.x = -0.77
	if i in [0, 4]:
		ball(head, Vector3(0, 0.105, 0.5), Vector3(0.24, 0.74, 0.14), MILK)
	if i == 4:
		root.mane = group(head, Vector3(0, 0.48, 0.21))
		for j in 4:
			ball(root.mane, Vector3(j * 0.12 - 0.2, 0.04, 0.13), Vector3(0.25, 0.35, 0.55), "573238").rotation.z = -0.45
		for j in 5:
			ball(
				head,
				Vector3(0, 0.45 - 0.165 * j, -0.39 - 0.044 * j),
				Vector3(0.38, 0.34, 0.42),
				"573238" if j % 2 else "754234"
			)
		ball(head, Vector3(0, -0.26, 0.52), Vector3(0.85, 0.56, 0.57), "ffbd97")
		for d in [-1, 1]:
			ball(head, Vector3(d * 0.16, -0.2, 0.784), Vector3(0.075, 0.1, 0.044), INK)
	elif i == 7:
		ball(head, Vector3(0, -0.1, 0.66), Vector3(0.6, 0.45, 0.94), "ffb32d")
		ball(head, Vector3(0, 0.25, 0.51), Vector3(0.3, 0.41, 0.71), "ff5628")
	elif i == 5:
		ball(head, Vector3(0, -0.22, 0.56), Vector3(0.4, 0.38, 0.51), "666980")
		ball(head, Vector3(0, -0.3, 0.76), Vector3(0.31, 0.19, 0.17), INK)
	else:
		ball(head, Vector3(0, -0.237, 0.465), Vector3(0.82, 0.53, 0.285), MILK)
		root.mouth = group(head)
		root.frown = group(head, Vector3(0, -0.32, 0.62))
		for side in [-1, 1]:
			ball(root.frown, Vector3(side * 0.046, 0, 0), Vector3(0.126, 0.046, 0.052), INK).rotation.z = (
				-side * 0.38
			)
		ball(root.mouth, Vector3(0, -0.246, 0.617), Vector3(0.22, 0.18, 0.068), INK)
		ball(root.mouth, Vector3(0, -0.291, 0.639), Vector3(0.14, 0.12, 0.037), "ff7280")
		if i == Pet.Kind.KOALA:
			ball(head, Vector3(0, 0.012, 0.605), Vector3(0.287, 0.329, 0.223), "2b2535")
			ball(head, Vector3(-0.047, 0.08, 0.694), Vector3(0.08, 0.047, 0.025), "8e8392")
		else:
			for d in [-1, 1]:
				ball(head, Vector3(d * 0.102, -0.145, 0.592), Vector3(0.31, 0.24, 0.185), MILK)
			ball(
				head,
				Vector3(0, -0.086, 0.68),
				Vector3(0.19, 0.132, 0.12),
				"e47779" if i == 2 else INK
			)
	add_details(root, fur)
	dunce_cap(root)
	root.chin_paw = group(chest)
	ball(root.chin_paw, Vector3(0, 0.48, 0), Vector3(0.24, 1.42, 0.28), fur)
	if i in [4, 5, 7]:
		root.chin_point = Vector3(0.22, -0.43, 0.77)
	root.pose(Pet.Mood.IDLE, false)
	return root


func koala_ear(pet, side, fur):
	var ear = group(pet.head, Vector3(side * 0.631, 0.33, -0.022))
	pet.ears.append(ear)
	ball(ear, Vector3.ZERO, Vector3(0.79, 0.82, 0.39), fur)
	for j in 7:
		var angle = (j - 3) * 0.52
		var rim = Vector3(side * cos(angle), sin(angle), 0)
		ball(ear, rim * 0.317, Vector3(0.223, 0.214, 0.195), fur)
		ball(ear, rim * 0.226 + Vector3.BACK * 0.124, Vector3(0.199, 0.197, 0.13), MILK)
	ball(ear, Vector3(0, 0, 0.153), Vector3(0.53, 0.553, 0.17), MILK)
	ball(ear, Vector3(0, 0, 0.201), Vector3(0.395, 0.409, 0.105), "f4acaa")
	if side == 1:
		var bloom = group(ear, Vector3(-0.052, 0.142, 0.257))
		for j in 5:
			var petal = Vector3.UP.rotated(Vector3.BACK, j * TAU / 5.0)
			ball(bloom, petal * 0.095, Vector3(0.136, 0.154, 0.093), "fff6e6")
		ball(bloom, Vector3.BACK * 0.044, Vector3(0.129, 0.129, 0.077), "ffb51c")


func limbs(pet, d, fur):
	var i = pet.kind
	var hoof = i in [4, 8]
	var paw = INK if hoof else (MILK if i in [0, 1, 2, 3, 9] else fur)
	var foot = group(pet.body, Vector3(0.25 * d, -0.36, 0.1))
	pet.feet.append(foot)
	var arm = group(pet.body, Vector3(0.354 * d, 0.115, 0.07))
	pet.arms.append(arm)
	ball(arm, Vector3(0, -0.165, 0), Vector3(0.24, 0.48, 0.29), fur)
	var hand = group(arm, Vector3(0, -0.32, 0))
	pet.hands.append(hand)
	for end in [hand, foot]:
		if hoof:
			ball(end, Vector3(0, 0.095, 0), Vector3(0.24, 0.29, 0.23), MILK)
			box(end, Vector3(0, -0.023, 0.025), Vector3(0.28, 0.225, 0.33), paw, 0.097)
		elif i != 7:
			var size = Vector3(0.30, 0.252, 0.30) if end == hand else Vector3(0.37, 0.32, 0.51)
			if i in [1, 6]:
				size *= 1.13
			ball(end, Vector3.ZERO, size, paw)
			if i in [0, 1, 2, 3, 9]:
				var pad = "ef918e" if i in [0, 2] else "584254"
				ball(end, Vector3(0, -0.42 * size.y, -0.025), Vector3(0.148, 0.064, 0.109), pad)
				for toe in [-1, 0, 1]:
					ball(
						end,
						Vector3(toe * 0.072, -size.y * 0.365, 0.07 - abs(toe) * 0.025),
						Vector3.ONE * 0.068,
						pad
					)
	if i == 7:
		for j in 3:
			ball(
				arm,
				Vector3(0, -0.39 + j * 0.051, 0.19 - j * 0.179),
				Vector3(0.18, 0.64, 0.256),
				MILK if j == 2 else "344260"
			)
			ball(foot, Vector3((j - 1) * 0.081, 0, 0.1), Vector3(0.106, 0.136, 0.36), "f39128")
	if i == 3:
		for j in 2:
			ball(arm, Vector3(d * 0.051, -0.11 - j * 0.11, 0), Vector3(0.174, 0.054, 0.29), INK)
	# The shoulder, thigh and shin unfold as the character drops to all fours.
	for j in 3:
		var width = 0.26 if j == 0 else (0.34 if j == 1 else 0.21)
		if hoof:
			width *= 0.79
		var bone = ball(pet.body, Vector3.ZERO, Vector3(width, 1, width), fur)
		bone.visible = false
		pet.legs.append(bone)


func add_details(pet, fur):
	var i = pet.kind
	var cloth = [
		"e93952",
		"2284e3",
		"fcab20",
		"13b692",
		"bd253a",
		"43b788",
		"5a49bc",
		"e8412d",
		"55b984",
		"28977b"
	][i]
	pet.collar = group(pet.body, Vector3.UP * 0.184)
	cone(pet.collar, Vector3.ZERO, 0.48, 0.43, 0.184, cloth)
	cone(pet.collar, Vector3.DOWN * 0.056, 0.485, 0.477, 0.026, "ffda70")
	ball(pet.collar, Vector3(0, -0.034, 0.47), Vector3(0.17, 0.17, 0.09), "ffcd42")
	pet.scarf = group(pet.collar, Vector3(-0.37, 0, -0.14))
	ball(pet.scarf, Vector3.ZERO, Vector3.ONE * 0.24, cloth)
	for j in 2:
		var flap = group(pet.scarf)
		flap.rotation.y = 0.62 - 0.52 * j
		box(flap, Vector3(0, 0, -0.32), Vector3(0.183, 0.061, 0.66), cloth, 0.027)
		box(flap, Vector3(0, 0, -0.537), Vector3(0.188, 0.066, 0.063), "ffda70", 0.022)
	if i in [2, 3]:
		for side in [-1, 1]:
			for j in 2:
				ball(pet.head, Vector3(side * 0.514, -0.202 - j * 0.08, 0.476), Vector3(0.404, 0.025, 0.026), "513844").rotation.z = (
					side * (0.11 - 0.37 * j)
				)
	elif i == 1:
		for j in 3:
			ball(pet.head, Vector3(j * 0.102 - 0.095, 0.537, 0.085), Vector3(0.187, 0.252 - j * 0.04, 0.182), fur).rotation.z = 0.49
	elif i == 6:
		for j in range(-1, 2):
			ball(pet.head, Vector3(j * 0.157, 0.504, 0.079), Vector3(0.195, 0.418 - abs(j) * 0.152, 0.24), "ef682a").rotation.z = (
				-j * 0.51
			)
	elif i == 8:
		for side in [-1, 1]:
			for j in 3:
				ball(
					pet.head,
					Vector3(side * (0.135 + j * 0.133), 0.34 - 0.051 * j, 0.49 - j * 0.033),
					Vector3.ONE * 0.102,
					MILK
				)
	if i in [Pet.Kind.APE, Pet.Kind.KOALA]:
		return
	pet.tail = group(pet.body, Vector3(0, 0.01, -0.28))
	match i:
		0, 1, 5, 8:
			var length = {0: 0.56, 1: 0.31, 5: 0.24, 8: 0.32}[i]
			ball(
				pet.tail,
				Vector3(0, 0, -length * 0.4),
				Vector3(length * 0.69, length * 0.70, length),
				fur
			)
			ball(pet.tail, Vector3(0, 0, -length * 0.8), Vector3.ONE * length * 0.51, MILK)
		2, 3:
			var segment = pet.tail
			for j in 8:
				var color = INK if j % 2 else fur
				if j == 7 and i == 2:
					color = MILK
				ball(segment, Vector3(0, 0, -0.092), Vector3(0.186, 0.186, 0.266), color)
				segment = group(segment, Vector3(0, 0, -0.154))
				pet.tail_links.append(segment)
		4:
			for j in range(-1, 2):
				ball(pet.tail, Vector3(0.081 * j, 0, -0.441), Vector3(0.193, 0.29, 1.14 - 0.195 * abs(j)), "573238" if j else "754234").rotation.y = (
					-j * 0.145
				)
		7:
			for j in range(-1, 2):
				ball(
					pet.tail,
					Vector3(0.161 * j, 0, -0.374),
					Vector3(0.23, 0.129, 0.883),
					MILK if j else fur
				)


func dunce_cap(pet):
	# A folded paper cone that moves with the head and fits between the ears.
	var cap = group(pet.head, Vector3(0, 0.485, 0.045))
	pet.cap = cap
	cone(cap, Vector3.UP * 0.58, 0.43, 0.006, 1.16, "fff7d8", 32)
	cone(cap, Vector3.UP * 0.048, 0.45, 0.417, 0.096, "da2844", 32)
	cone(cap, Vector3.UP * 0.109, 0.416, 0.405, 0.03, "ffb122", 32)
	var letter = Label3D.new()
	cap.add_child(letter)
	letter.font = preload("res://art/Fredoka.ttf")
	letter.text = "D"
	letter.font_size = 96
	letter.modulate = Color("ce1236")
	letter.outline_modulate = Color("7e122e")
	letter.outline_size = 4
	letter.pixel_size = 0.0062
	letter.position = Vector3(0, 0.373, 0.304)
	letter.rotation.x = -0.35


func batch(parent):
	# Share draw calls for the repeated parts of the diorama.
	var batches = {}
	for prop in parent.get_children():
		for part in prop.get_children():
			var key = [part.mesh, part.material_override]
			if not batches.has(key):
				batches[key] = []
			batches[key].append(prop.transform * part.transform)
		prop.free()
	for key in batches:
		var transforms = batches[key]
		var mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = key[0]
		mm.instance_count = transforms.size()
		for i in transforms.size():
			mm.set_instance_transform(i, transforms[i])
		var node = MultiMeshInstance3D.new()
		node.multimesh = mm
		node.material_override = key[1]
		parent.add_child(node)


const Clothes = preload("res://game/clothes.gd")

const Cup = preload("res://game/cup_route.gd")


func medallion(parent, region):
	var sides = 6 + region % 4
	cone(parent, Vector3.ZERO, .185, .185, .064, "ffba1b", sides).rotation.x = PI / 2
	cone(parent, Vector3.BACK * .036, .143, .143, .015, Cup.ENAMEL[region], sides).rotation.x = (
		PI / 2
	)
	for j in 5:
		var ray = group(parent, Vector3.BACK * .05)
		ray.rotation.z = j * TAU / 5
		cone(ray, Vector3.UP * .046, .045, .004, .107, "ffdf4a", 5)


func outfit(pet, style, look = []):
	if style == Cup.CROWN:
		pet.graduation = group(pet.head, Vector3(0, .63, 0))
		var crown = pet.graduation
		cone(crown, Vector3.ZERO, .41, .46, .21, "ffbd27", 16)
		cone(crown, Vector3.ZERO, .422, .453, .095, "116496", 16)
		for i in 8:
			var tip = group(crown, Vector3.BACK.rotated(Vector3.UP, i * TAU / 8) * .395)
			cone(tip, Vector3.UP * .19, .154, .019, .27, "ffce40", 6)
			ball(tip, Vector3.UP * .33, Vector3.ONE * .079, "16dabd")
		cone(pet.collar, Vector3.ZERO, .56, .52, .20, "105784")
		cone(pet.collar, Vector3.DOWN * .085, .57, .57, .052, "ffca35")
		medallion(group(pet.core, Vector3(0, -.037, .57)), 0)
	elif style >= Cup.FIRST_MEDAL:
		var region = style - Cup.FIRST_MEDAL
		for side in [-1, 1]:
			var ribbon = group(pet.core, Vector3(.112 * side, .091, .452))
			ribbon.rotation = Vector3(-.51, 0, -.5 * side)
			box(ribbon, Vector3.ZERO, Vector3(.115, .49, .04), Cup.ENAMEL[region], .01)
			box(ribbon, Vector3.BACK * .024, Vector3(.029, .49, .01), "fff2be", .004)
		medallion(group(pet.core, Vector3(0, -.108, .565)), region)

	if look and look != Clothes.EMPTY:
		Clothes.new(self).dress(pet, look, style)
	match style:
		1:
			box(pet.core, Vector3(0, 0, -.42), Vector3(.82, .78, .37), "bb5728", .12)
			box(pet.core, Vector3(0, -.06, -.63), Vector3(.61, .35, .14), "ffbf54", .07)
			for d in [-1, 1]:
				ball(pet.core, Vector3(.34 * d, .06, .16), Vector3(.11, .56, .19), "b45a30")
		2:
			var z = .69 if pet.kind == 6 else .63
			for d in [-1, 1]:
				var rim = TorusMesh.new()
				rim.inner_radius = .173
				rim.outer_radius = .208
				paint(pet.head, rim, Vector3(.294 * d, .02, z), "3d2546").rotation.x = PI / 2
				box(pet.head, Vector3(.498 * d, .031, z - .121), Vector3(.035, .043, .30), "3d2546")
			box(pet.head, Vector3(0, .04, z), Vector3(.21, .038, .04), "3d2546")
		3:
			cone(pet.collar, Vector3.ZERO, .508, .50, .216, "10bbae")
			box(pet.collar, Vector3(-.21, -.23, .44), Vector3(.24, .52, .083), "10bbae").rotation.z = -.24
			box(pet.collar, Vector3(-.25, -.37, .5), Vector3(.23, .055, .04), "fff4dc").rotation.z = -.24
		5:
			pet.spin = true
		6, 7:
			var tint = "ffbf18" if style == 7 else "243762"
			pet.graduation = group(pet.head, Vector3(0, .65, 0))
			cone(pet.graduation, Vector3.ZERO, .46, .47, .29, tint)
			box(pet.graduation, Vector3.UP * .17, Vector3(1.29, .08, 1.29), tint).rotation.y = .62
			cone(pet.graduation, Vector3(.76, -.045, .175), .023, .023, .45, "ff7655")
			cone(pet.graduation, Vector3(.76, -.32, .175), .076, .025, .20, "ff7655")
			if style == 7:
				cone(pet.collar, Vector3.ZERO, .50, .50, .217, "ffae13")
				box(pet.core, Vector3(0, 0, .39), Vector3(.55, .51, .065), "25335b")
				ball(pet.core, Vector3(0, 0, .448), Vector3(.22, .22, .056), "ffd73c")
