extends RefCounted
## Persist country codes. Slot order matches the ticket's three stars.
const CROWN = preload("res://game/cup_route.gd").CROWN
const EMPTY = ["", "", ""]
const SLOTS = ["Shoes", "Top", "Head"]
const PATTERNS = [
	"batik", "check", "diamond", "dots", "floral", "lattice", "leaf", "stripe", "wave", "weave"
]
static var catalog = JSON.parse_string(FileAccess.get_file_as_string("res://data/outfits.json"))
var t


static func name_of(code, slot):
	return catalog[code].names[2 - slot]


static func valid(look):
	return (
		look is Array
		and look.size() == 3
		and look.all(func(c): return c is String and (c == "" or catalog.has(c)))
	)


func _init(toys):
	t = toys


func dress(pet, look, gear):
	if look[0]:
		footwear(pet.feet, catalog[look[0]], look[0], pet.kind == 7)
	if look[1]:
		var top = catalog[look[1]]
		pet.torso.hide()
		if gear not in [3, 7, CROWN]:
			pet.collar.hide()
		pet.hem = shirt(pet.core, pet.arms, top, gear, pet.legs)
	if look[2] and gear not in [6, 7, CROWN]:
		pet.headwear = hat(pet.head, look[2])
		if pet.mane and catalog[look[2]].hat not in ["bloom", "braid"]:
			pet.mane.hide()


# Use the same geometry, fabric and colours for the catalogue and the wearer.
func display_piece(view, code, slot, bird):
	var item = t.group(view)
	var d = catalog[code]
	match slot:
		0:
			var feet = [t.group(item, Vector3.LEFT * .25), t.group(item, Vector3.RIGHT * .25)]
			footwear(feet, d, code, bird)
			item.rotation_degrees = Vector3(26, -28, 0)
		1:
			var arms = []
			for side in [-1, 1]:
				var arm = t.group(item, Vector3(side * .397, .179, 0))
				arm.rotation.z = side * .68
				arms.append(arm)
			shirt(item, arms, d, 0)
			item.rotation_degrees = Vector3(9, -12, 0)
		2:
			hat(item, code)
			item.rotation_degrees = Vector3(19, -16, 0)
	var bounds = AABB()
	for mesh in item.find_children("*", "MeshInstance3D", true, false):
		var box = mesh.global_transform * mesh.get_aabb()
		bounds = bounds.merge(box) if bounds.has_volume() else box
	var camera = view.get_camera_3d()
	camera.size = maxf(bounds.size.x, bounds.size.y) * 1.04
	camera.position = bounds.get_center() + Vector3.BACK * 5


func cloth(mesh, d):
	var mat = ShaderMaterial.new()
	mat.shader = preload("res://art/fabric.gdshader")
	mat.set_shader_parameter("ground", Color(d.colors[0]))
	mat.set_shader_parameter("trim", Color(d.colors[1]))
	mat.set_shader_parameter("accent", Color(d.colors[2]))
	mat.set_shader_parameter("motif", PATTERNS.find(d.pattern))
	mesh.material_override = mat


func shirt(core, arms, d, gear, legs = []):
	var a = d.colors[0]
	var b = d.colors[1]
	var c = d.colors[2]
	var kind = d.top
	# The tunic and sleeves have separate pivots during the running animation.
	var flared = kind in ["poncho", "wrap", "blouse"]
	var hem = .575 if flared else .465
	var body = t.cone(core, Vector3(0, -.02, 0), hem, .448, .62, a, 32)
	body.scale.z = .945
	cloth(body, d)
	# Round off the shoulders and the bottom of the hem, including the rear view.
	t.ball(core, Vector3(0, .269, 0), Vector3(.9, .23, .85), a)
	var back = t.ball(core, Vector3(0, -.286, 0), Vector3(hem * 1.98, .22, hem * 1.87), a)
	t.cone(core, Vector3(0, -.307, 0), hem + .005, hem, .057, c, 32).scale.z = .95
	t.cone(core, Vector3(0, -.253, 0), hem - .003, hem - .01, .025, b, 32).scale.z = .95
	if gear not in [3, 7, CROWN]:
		t.cone(core, Vector3(0, .151, 0), .47, .435, .122, a, 32)
		t.cone(core, Vector3(0, .11, 0), .472, .47, .032, b, 32)
	for i in 2:
		var side = i * 2 - 1
		if legs:
			legs[3 * i + 1].material_override = back.material_override
		if kind != "vest":
			var sleeve = t.cone(arms[i], Vector3(0, -.092, 0), .179, .15, .253, a)
			sleeve.scale.z = 1.05
			if legs:
				legs[3 * i].material_override = sleeve.material_override
			t.cone(arms[i], Vector3(0, -.205, 0), .182, .178, .047, b if kind != "jersey" else c)
		if kind in ["shirt", "vest", "jacket"]:
			t.box(core, Vector3(.118 * side, .054, .436), Vector3(.119, .213, .04), b, .018).rotation.z = (
				-side * .74
			)
		if kind == "blouse":
			t.ball(core, Vector3(.082 * side, .046, .455), Vector3(.208, .123, .089), c).rotation.z = (
				.28 * side
			)
	if kind in ["shirt", "vest", "jacket", "tunic"]:
		t.box(core, Vector3(0, -.064, .448), Vector3(.078, .37, .032), a)
		for j in 3:
			t.ball(core, Vector3(0, .063 - j * .12, .474), Vector3.ONE * .055, b)
	if kind in ["wrap", "poncho"]:
		t.cone(core, Vector3(0, -.119, 0), .552, .52, .13, c, 32).scale.z = .95
		t.box(core, Vector3(0, -.12, .511), Vector3(.146, .122, .055), b)
	if kind == "blouse":
		t.ball(core, Vector3(0, .043, .49), Vector3.ONE * .089, b)
	return back


func footwear(feet, d, code, bird):
	var colors = d.get("shoe_colors", d.colors)
	var a = colors[0]
	var b = colors[1]
	var c = colors[2]
	var kind = d.shoes
	for i in 2:
		var foot = feet[i]
		for part in foot.get_children():
			part.hide()
		var shoe = t.group(foot)
		shoe.rotation.y = (i * 2 - 1) * .09
		var base = b if kind == "clog" else c
		if code == "UA":
			base = b
		if code == "GR":
			base = c
		t.box(shoe, Vector3(0, -.104, .025), Vector3(.405, .105, .583), base, .052)
		if kind == "sandal":
			t.ball(
				shoe, Vector3(0, .003, 0), Vector3(.367, .213, .505), "ed9239" if bird else "ffe0b4"
			)
			for sign in [-1, 1]:
				t.box(shoe, Vector3(.085 * sign, .072, .119), Vector3(.084, .113, .255), a).rotation.y = (
					-.73 * sign
				)
			if d.pattern in ["floral", "leaf"]:
				flower(shoe, Vector3(0, .142, .142), a, b).scale = Vector3.ONE * .5
			elif d.pattern in ["weave", "stripe"]:
				t.box(shoe, Vector3(0, .107, .025), Vector3(.344, .069, .095), b, .022)
			else:
				t.ball(shoe, Vector3(0, .104, .183), Vector3.ONE * .073, b)
			continue
		var colour = base if kind in ["clog", "boot"] else a
		t.ball(shoe, Vector3(0, -.012, .048), Vector3(.427, .306, .584), colour)
		t.cone(shoe, Vector3(0, .073, -.053), .191, .177, .181, colour)
		if kind == "clog":
			t.ball(shoe, Vector3(0, .012, .229), Vector3(.373, .224, .351), base).rotation.x = -.23
			for j in 2:
				t.box(shoe, Vector3(0, .13, .144 + j * .063), Vector3(.236, .031, .036), c, .012)
			t.ball(shoe, Vector3(0, .096, .342), Vector3(.096, .055, .056), a)
		elif kind == "boot":
			t.cone(shoe, Vector3(0, .153, -.048), .176, .193, .186, base)
			t.cone(shoe, Vector3(0, .224, -.048), .203, .21, .066, b)
			cloth(t.cone(shoe, Vector3(0, .164, -.048), .197, .20, .081, a), d)
			if d.pattern in ["diamond", "lattice", "check"]:
				for side in [-1, 1]:
					t.box(shoe, Vector3(0, .131, .171), Vector3(.20, .026, .031), b, .008).rotation.y = (
						side * .51
					)
		elif kind == "trainer":
			for j in 2:
				t.box(
					shoe,
					Vector3(0, .144 - j * .013, .088 + j * .067),
					Vector3(.216, .044, .043),
					"fff4d9"
				)
		else:
			t.ball(shoe, Vector3(0, .097, .215), Vector3(.15, .089, .115), b)
			if kind == "slip":
				t.ball(shoe, Vector3(0, .044, .279), Vector3(.263, .177, .213), a).rotation.x = -.52
			if code == "BN":
				t.box(shoe, Vector3(0, .112, .247), Vector3(.113, .084, .113), b, .021).rotation.y = (
					PI / 4
				)
				t.ball(shoe, Vector3(0, .15, .247), Vector3(.078, .068, .078), a)
			elif code == "MY":
				for side in [-1, 1]:
					t.ball(shoe, Vector3(.071 * side, .115, .211), Vector3(.118, .051, .057), b).rotation.y = (
						.65 * side
					)
			elif code == "ID":
				var rosette = flower(shoe, Vector3(0, .14, .22), b, c)
				rosette.scale = Vector3.ONE * .57
				rosette.rotation.x = -1.05
			elif kind == "flat" and d.pattern == "floral":
				var bloom = flower(shoe, Vector3(0, .128, .235), b, c)
				bloom.scale = Vector3.ONE * .53
				bloom.rotation.x = -.93
			if code == "GR":
				t.ball(shoe, Vector3(0, .082, .289), Vector3.ONE * .165, "312638")


func flower(parent, pos, a, b):
	var n = t.group(parent, pos)
	for j in 5:
		var angle = j * TAU / 5
		t.ball(n, Vector3(sin(angle), cos(angle), 0) * .09, Vector3(.114, .177, .084), a).rotation.z = -angle
	t.ball(n, Vector3(0, 0, .043), Vector3.ONE * .136, b)

	return n


# Low oval bands follow the crown all the way round, including the rear view.
func oval(parent, y, radius, height, tint, taper = 0.):
	var trim = t.cone(parent, Vector3.UP * y, radius, radius - taper, height, tint, 48)
	trim.scale.z = .90
	return trim


func dress_cap(n, code, d):
	var a = d.colors[0]
	var gold = d.colors[1]
	var ink = d.colors[2]
	match code:
		"BN":
			# Tall black velvet, woven purple sash and a faceted gold clasp.
			oval(n, .19, .52, .452, "181629", .034)
			t.ball(n, Vector3.UP * .405, Vector3(.975, .102, .877), "252039")
			oval(n, .377, .493, .018, gold)
			cloth(oval(n, .067, .535, .166, a, .013), d)
			oval(n, .154, .525, .027, gold)
			oval(n, -.013, .537, .025, gold)
			var clasp = t.group(n, Vector3(0, .124, .469))
			for angle in [0., PI / 4]:
				t.box(clasp, Vector3.ZERO, Vector3(.163, .163, .028), gold, .012).rotation.z = angle
			t.box(clasp, Vector3(0, 0, .026), Vector3(.099, .099, .04), a, .016).rotation.z = PI / 4
			t.ball(clasp, Vector3(0, .004, .05), Vector3.ONE * .045, "fff5c3")
		"MY":
			# Teal brocade and a narrow gold cord on a gently tapered crown.
			oval(n, .161, .527, .394, a, .069)
			t.ball(n, Vector3.UP * .352, Vector3(.924, .073, .833), "08736f")
			oval(n, .34, .468, .02, gold)
			cloth(oval(n, .074, .532, .198, a, .031), d)
			oval(n, .17, .506, .027, gold)
			oval(n, -.021, .536, .036, ink)
			for j in range(-2, 3):
				var angle = j * PI / 6.
				var stud = t.group(n, Vector3(.515 * sin(angle), .226, .463 * cos(angle)))
				stud.rotation.y = angle
				t.box(stud, Vector3.ZERO, Vector3(.054, .054, .024), gold, .009).rotation.z = PI / 4
		"ID":
			# Low, straight-sided peci with batik rosettes and a dark folded edge.
			oval(n, .133, .525, .34, ink, .015)
			cloth(oval(n, .146, .532, .236, a, .012), d)
			oval(n, .028, .538, .026, gold)
			oval(n, .271, .523, .019, gold)
			t.ball(n, Vector3.UP * .30, Vector3(1.022, .079, .913), a)


func blossoms(n, code, d):
	var a = d.colors[0]
	var b = d.colors[1]
	var c = d.colors[2]
	if code == "SG":
		# A side clip with an orchid lip, two buds and a pair of glossy leaves.
		var spray = t.group(n, Vector3(.345, -.032, .401))
		spray.rotation.y = .36
		for side in [-1, 1]:
			t.ball(spray, Vector3(.154 * side, .107, -.015), Vector3(.137, .382, .077), "18826c").rotation.z = (
				-side * .83
			)
			flower(spray, Vector3(.197 * side, .033, .034), "ff93bc", b).scale = Vector3.ONE * .64
		flower(spray, Vector3(0, .071, .083), a, b).scale = Vector3(1.52, 1.28, 1.1)
		t.ball(spray, Vector3(0, -.005, .153), Vector3(.136, .125, .069), "ffdfef")
		t.ball(spray, Vector3(0, .024, .193), Vector3(.067, .055, .04), "992357")
		return
	var ribbon = oval(n, -.093, .642, .115, a, .034)
	if code == "TH":
		# Layered white jasmine with gold centres and two strings of buds.
		for side in [-1, 1]:
			for j in 3:
				t.ball(
					n,
					Vector3((.575 + .044 * j) * side, -.105 - .083 * j, .344),
					Vector3(.076, .104, .075),
					"fff5ce"
				)
			t.ball(n, Vector3(.681 * side, -.368, .344), Vector3(.105, .142, .1), c)
		for j in range(-3, 4):
			var angle = j * .37
			var stem = t.group(
				n, Vector3(.605 * sin(angle), .021 - .009 * j * j, .535 * cos(angle))
			)
			stem.rotation.y = angle
			t.ball(stem, Vector3(.083, .053, -.023), Vector3(.095, .252, .074), "358657").rotation.z = -.66
			flower(stem, Vector3.ZERO, "fff6d8", b).scale = Vector3.ONE * (.89 if j == 0 else .69)
			flower(stem, Vector3(0, 0, .045), "ffffff", b).scale = Vector3.ONE * .53
		return
	cloth(ribbon, d)
	var clip = "clip" in d.names[0].to_lower() or "pin" in d.names[0].to_lower()
	var count = 3 if clip else (7 if d.pattern in ["floral", "weave"] else 5)
	for j in count:
		var offset = j - count / 2
		var angle = offset * (.535 if count == 5 else .37) + (.52 if clip else 0.)
		var pos = Vector3(.57 * sin(angle), .069 - .027 * abs(offset), .51 * cos(angle))
		var bloom = flower(n, pos, c if j % 2 else b, a)
		bloom.rotation.y = angle
		bloom.scale = Vector3.ONE * ((1.24 if clip else .95) if offset == 0 else .70)


func hat(head, code):
	var d = catalog[code]
	var a = d.colors[0]
	var b = d.colors[1]
	var c = d.colors[2]
	var kind = d.hat
	var n = t.group(head, Vector3(0, .477, .01))
	n.rotation.x = .055
	match kind:
		"songkok", "peci":
			dress_cap(n, code, d)
		"bloom":
			blossoms(n, code, d)
		"braid":
			for s in [-1, 1]:
				t.ball(n, Vector3(.229 * s, .015, .306), Vector3(.67, .245, .429), "efab39").rotation.z = (
					-s * .24
				)
				for j in 9:
					var x = s * (.55 + .155 * sin(minf(j / 3., 1.) * PI / 2))
					var y = -.07 - j * .109
					t.ball(n, Vector3(x + s * (.03 if j % 2 else -.03), y, .29), Vector3(.19, .242, .197), "f9bd46" if j % 2 else "d78726").rotation.z = (
						s * (.61 if j % 2 else -.61)
					)
				for dir in [-1, 1]:
					t.ball(n, Vector3(.697 * s + .068 * dir, -.918, .386), Vector3(.158, .12, .082), c).rotation.z = (
						.41 * dir
					)
				t.ball(n, Vector3(.697 * s, -.921, .412), Vector3.ONE * .083, "fff1cd")
		"band", "knot", "bonnet":
			var ribbon = oval(n, -.102, .644, .144, b if code == "JP" else a, .04)
			if code == "JP":
				ribbon.position.y = -.08
				ribbon.scale.y = 1.34
				t.ball(n, Vector3(0, -.073, .57), Vector3(.149, .16, .044), c)
				for side in [-1, 1]:
					t.box(n, Vector3(-.586, .014 * side, .123), Vector3(.334, .111, .061), b, .028).rotation.z = (
						side * .55
					)
			elif kind == "band":
				cloth(ribbon, d)
			if kind == "bonnet":
				t.ball(n, Vector3(0, -.09, -.182), Vector3(1.57, .874, 1.1), "fff2d3")
			if kind == "knot":
				for s in [-1, 1]:
					t.ball(n, Vector3(.375 * s, .134, .105), Vector3.ONE * .47, "33233a")
					flower(n, Vector3(.375 * s, .1, .35), a, b).scale = Vector3.ONE * .7
		"beanie", "tam", "chullo":
			t.ball(n, Vector3(0, .053, 0), Vector3(1.18, .712, 1.14), a)
			cloth(t.cone(n, Vector3(0, .017, 0), .605, .595, .174, b, 32), d)
			t.ball(n, Vector3(0, .434, 0), Vector3.ONE * .231, b)
			if kind == "chullo":
				for s in [-1, 1]:
					t.ball(n, Vector3(.61 * s, -.267, .155), Vector3(.208, .731, .283), a)
					t.ball(n, Vector3(.61 * s, -.642, .164), Vector3.ONE * .133, b)
		"topi", "fez", "pakol", "qeleshe", "kalpak":
			var tall = kind in ["fez", "kalpak"]
			var height = .436 if tall else .246
			var tint = c if kind == "fez" else ("fff5d9" if kind in ["qeleshe", "kalpak"] else a)
			var crown = t.cone(
				n, Vector3(0, height * .46, 0), .5, .343 if tall else .456, height, tint, 32
			)
			if kind == "topi":
				cloth(crown, d)
			if kind == "qeleshe":
				var tall_dome = code == "XK"
				t.ball(n, Vector3(0, .19, 0), Vector3(.932, .52 if tall_dome else .267, .932), tint)
				if tall_dome:
					t.cone(n, Vector3.UP * .036, .513, .506, .048, a, 40)
					t.cone(n, Vector3.UP * .081, .506, .501, .025, c, 40)
				else:
					cloth(t.cone(n, Vector3.UP * .043, .512, .495, .106, a, 40), d)
			if kind == "pakol":
				t.cone(n, Vector3(0, .034, 0), .58, .571, .166, c, 32)
			if kind == "fez":
				cloth(t.cone(n, Vector3.UP * .042, .519, .475, .107, a, 40), d)
				t.cone(n, Vector3.UP * .099, .474, .465, .023, b, 40)
				t.box(n, Vector3(.212, .426, 0), Vector3(.477, .043, .052), "252134")
				t.cone(n, Vector3(.447, .247, 0), .072, .024, .369, "252134")
			if kind == "kalpak":
				t.cone(n, Vector3.ZERO, .56, .53, .108, c, 32)
				t.box(n, Vector3(0, .22, .424), Vector3(.056, .425, .041), c).rotation.x = -.34
		"fold", "drape":
			t.ball(n, Vector3.ZERO, Vector3(1.23, .636, 1.087), a)
			if kind == "fold":
				for i in 3:
					var loop = t.cone(
						n,
						Vector3(0, i * .102, 0),
						.627 - i * .031,
						.613 - i * .028,
						.166,
						b if i == 1 else a,
						32
					)
					loop.rotation.z = .221 if i % 2 else -.2
					loop.scale.z = .93
					if i == 2:
						cloth(loop, d)
			else:
				for s in [-1, 1]:
					t.ball(n, Vector3(.654 * s, -.452, -.113), Vector3(.328, 1.34, .921), a).rotation.z = (
						.139 * s
					)
				t.cone(n, Vector3(0, .12, 0), .605, .581, .105, "292536", 32)
				if d.pattern == "check":
					cloth(t.cone(n, Vector3(0, .004, 0), .642, .622, .128, a, 32), d)
		"fur", "ushanka":
			t.cone(n, Vector3(0, .124, 0), .602, .54, .35, c, 32)
			for j in 18:
				var angle = j * TAU / 18
				t.ball(
					n, Vector3(sin(angle) * .535, 0, cos(angle) * .535), Vector3(.26, .305, .26), b
				)
			if kind == "ushanka":
				for s in [-1, 1]:
					t.box(n, Vector3(.644 * s, -.261, .072), Vector3(.204, .695, .528), c, .09)
		"beret", "flatcap", "cap":
			t.cone(n, Vector3.ZERO, .55, .55, .108, c, 32)
			var dome = t.ball(
				n,
				Vector3(.084 if kind == "beret" else 0, .117, .013),
				Vector3(1.24, .38 if kind != "cap" else .606, 1.155),
				a
			)
			if kind == "beret":
				dome.rotation.z = .193
			else:
				t.ball(n, Vector3(0, 0, .432), Vector3(.908, .09, .689), c)
			t.ball(n, Vector3(0, .399 if kind == "cap" else .308, 0), Vector3.ONE * .099, b)
		"conical", "mokorotlo":
			t.cone(n, Vector3(0, .212, 0), .935, .028, .556, "eabf69", 40)
			t.cone(n, Vector3(0, -.05, 0), .94, .895, .042, c, 40)
			if kind == "mokorotlo":
				for i in 3:
					t.cone(
						n, Vector3(0, .05 + i * .11, 0), .79 - i * .179, .72 - i * .179, .04, c, 40
					)
				t.ball(n, Vector3.UP * .493, Vector3(.152, .218, .152), "976024")
		_:
			brimmed(n, d, code)
	return n


func brimmed(n, d, code):
	var kind = d.hat
	var a = d.colors[0]
	var b = d.colors[1]
	var c = d.colors[2]
	var base = (
		{
			"gat": "232236",
			"alpine": "32573c",
			"bowler": "342a36",
			"cowboy": c,
			"gaucho": c,
			"cordobes": c,
			"bush": c,
			"fedora": "f8de9a",
			"panama": "ffefbb"
		}
		. get(kind, "edc675")
	)
	var wide = kind in ["gat", "sombrero", "vueltiao"]
	var r = .98 if wide else .824
	var h = .475 if kind in ["gat", "sombrero"] else .314
	if kind == "straw":
		base = {"leaf": "c49148", "floral": "ffe4ad", "wave": "dfb16b", "weave": "c7843d"}.get(
			d.pattern, base
		)
		if code == "IT":
			h = .194
		elif code == "PH":
			h = .426
		elif code in ["BS", "AG", "VC", "ST", "MU"]:
			r = .96
			h = .262
	t.cone(n, Vector3.ZERO, r, r, .065, base, 40)
	t.cone(n, Vector3(0, .036, 0), r, r - .019, .023, b if kind != "gat" else base, 40)
	t.cone(n, Vector3(0, .052 + h * .5, 0), .503, .223 if kind == "sombrero" else .415, h, base, 32)
	var sash = t.cone(n, Vector3(0, .126, 0), .511, .473, .15, a if kind != "gat" else "332c39", 32)
	if kind in ["straw", "alpine", "fedora", "gaucho", "bush"]:
		cloth(sash, d)
		t.cone(n, Vector3.UP * .205, .474, .469, .025, c, 36)
	if kind == "vueltiao":
		cloth(
			t.cone(n, Vector3(0, .21, 0), .501, .426, .289, a, 36),
			{"pattern": "diamond", "colors": [a, b, b]}
		)
	if kind == "bowler":
		t.ball(n, Vector3(0, .321, 0), Vector3(.89, .377, .891), base)
	if kind in ["cowboy", "bush", "sombrero"]:
		for s in [-1, 1]:
			t.ball(n, Vector3(.89 * r * s, .101, 0), Vector3(.217, .233, .927), base).rotation.z = (
				.55 * s
			)
	if code in ["IT", "PW", "VC"]:
		for side in [-1, 1]:
			t.box(n, Vector3(-.535, .125, .105 * side), Vector3(.387, .055, .143), c, .022).rotation.y = (
				side * .54
			)
	if code in ["BZ", "BS", "MU", "GY", "RO"]:
		flower(n, Vector3(-.271, .212, .419), c, b).scale = Vector3.ONE * .84
	if code in ["AT", "LI"]:
		var plume = t.group(n, Vector3(-.40, .13, .298))
		plume.rotation.z = .55
		t.ball(plume, Vector3.UP * .202, Vector3(.156, .576, .076), c)
		t.box(plume, Vector3(0, .177, .037), Vector3(.018, .429, .023), b)
	elif kind == "alpine":
		flower(n, Vector3(.326, .175, .378), "fff9da", b).scale = Vector3.ONE * .71
