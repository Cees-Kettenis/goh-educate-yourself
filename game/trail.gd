extends "res://game/toys.gd"
const Race = preload("res://game/race.gd")
const STOP_SCALE = Vector3(0.87, 1, 0.87)
const WOOD = ["a95329", "e09149", "ea8660", "754435"]
const STONE = ["d79252", "8583a0", "c56542", "925441"]

var fixed: Node3D
var atlas


func _ready():
	fixed = group(self)


func crossing(a, b, water, country, index):
	var delta = b - a
	var bridge = group(fixed, (a + b) * 0.5)
	bridge.rotation.y = -atan2(delta.z, delta.x)
	var length = delta.length()
	var count = maxi(2, roundi(length / 0.235))
	var step = length / count
	var trim = WOOD[country] if water else STONE[country]
	if atlas.index >= 4:
		trim = atlas.style.trim[1 if water else 0]
	box(bridge, Vector3(0, -0.135, 0), Vector3(1, 0.115, 0.44), trim, 0.02).scale.x = length
	for j in count:
		var x = (j + 0.5) * step - length * 0.5
		if absf(x) > length * 0.5 - 0.31:
			continue
		var shade = Color("cd7835" if water else ["efb76e", "ddc9be", "f0a45c", "cb7860"][country])
		if j % 2:
			shade = shade.lightened(0.16)
		box(bridge, Vector3(x, -0.066, 0), Vector3(0.231, 0.095, 0.6 if water else 0.48), shade, 0.021).scale.x = (
			step * 0.94 / 0.231
		)
		for d in [-1, 1]:
			if water and j % 3 == 0:
				cone(bridge, Vector3(x, -0.15, d * 0.287), 0.05, 0.051, 0.70, "80422f", 8)
				cone(bridge, Vector3(x, 0.177, d * 0.287), 0.057, 0.057, 0.064, "ffda83", 8)
			elif not water:
				box(bridge, Vector3(x, -0.067, d * 0.252), Vector3(0.231, 0.10, 0.079), "ffebb9", 0.014).scale.x = (
					step * 0.95 / 0.231
				)
	# Follow the chevrons around tight bends. Both strips are batched with the planks.
	if length > 1.54:
		for d in [-1, 1]:
			box(bridge, Vector3(0, -0.009, d * 0.063), Vector3(0.187, 0.022, 0.051), "92512e", 0.008).rotation.y = (
				d * 0.76
			)
	if length > 1.85 and index % 3 == 1:
		var side = -1 if cos(bridge.rotation.y) > 0 else 1
		var post = Vector3(0, 0, side * (0.294 if water else 0.353))
		wayside(bridge, post, 3 if atlas.index >= 4 else country)
	if water:
		for d in [-1, 1]:
			box(bridge, Vector3(0, 0.117, d * 0.288), Vector3(1, 0.045, 0.05), "fff1bd").scale.x = (
				length - 0.73
			)


func wayside(n, p, country):
	var pole = ["7d3922", "8f2817", "8d3f1c", "204964"][country]
	cone(n, p + Vector3.UP * 0.22, 0.037, 0.023, 0.72, pole, 8)
	match country:
		0:
			# A woven ketupat with two trailing palm strips.
			n = group(fixed, n.transform * p)
			p = Vector3.ZERO
			box(n, p + Vector3.UP * 0.58, Vector3(0.284, 0.284, 0.078), "2b9d63").rotation.z = (
				PI / 4
			)
			for i in 3:
				for j in 3:
					var offset = Vector3(i - 1, j - 1, 0).rotated(Vector3.BACK, PI / 4) * 0.083
					box(n, p + Vector3(0, 0.58, 0) + offset, Vector3(0.086, 0.086, 0.122), "5eab28" if (i + j) % 2 else "f6d639", 0.009).rotation.z = (
						PI / 4
					)
			for d in [-1, 1]:
				box(n, p + Vector3(0.056 * d, 0.345, 0), Vector3(0.043, 0.211, 0.032), "a7d92a").rotation.z = (
					d * 0.4
				)
		1:
			ball(n, p + Vector3.UP * 0.54, Vector3(0.231, 0.34, 0.231), "f13721")
			for j in 5:
				var y = 0.418 + j * 0.061
				var radius = 0.119 - 0.016 * abs(j - 2)
				cone(n, p + Vector3.UP * y, radius, radius, 0.013, "ffd37a")
			for y in [0.38, 0.71]:
				cone(n, p + Vector3.UP * y, 0.079, 0.079, 0.054, "2e2c47")
		2:
			var sign = group(fixed, n.transform * p + Vector3.UP * 0.528)
			box(sign, Vector3.ZERO, Vector3(0.329, 0.329, 0.048), "503527", 0.021).rotation.z = (
				PI / 4
			)
			box(sign, Vector3.BACK * 0.027, Vector3(0.284, 0.284, 0.026), "ffc21e").rotation.z = (
				PI / 4
			)
			box(sign, Vector3(0, 0.037, 0.048), Vector3(0.037, 0.126, 0.014), "433429")
			ball(sign, Vector3(0, -0.064, 0.048), Vector3.ONE * 0.041, "433429")
		3:
			cone(n, p + Vector3.UP * 0.5, 0.08, 0.119, 0.223, "ffdc77", 6)
			cone(n, p + Vector3.UP * 0.659, 0.155, 0.03, 0.13, pole, 6)
			for j in 4:
				var arm = Vector3.RIGHT.rotated(Vector3.UP, PI * j / 2) * 0.082
				box(n, p + arm + Vector3.UP * 0.501, Vector3(0.016, 0.238, 0.016), pole)
			ball(n, p + Vector3.UP * 0.745, Vector3.ONE * 0.064, "eaa638")


func stop(at, i, s, water):
	var node = group(self, at)
	var backing = group(fixed, at)
	node.scale = STOP_SCALE
	backing.scale = STOP_SCALE
	var level = s.tiles[i]
	var shade = Race.COLORS[level] if i else Color("ffa720")
	var special = s.specials[i]
	if special == "Event":
		shade = Color("ffbd21")
	var sides = [8, 6, 8, 6][atlas.theme] if not water else 12
	var trim = "ffba24" if special else "ffe9bc"
	var base = WOOD[atlas.theme] if water else STONE[atlas.theme]
	if atlas.index >= 4:
		base = atlas.style.trim[1 if water else 0]
	cone(backing, Vector3.DOWN * 0.131, 0.56, 0.61, 0.22, base, sides)
	cone(backing, Vector3.DOWN * 0.015, 0.606, 0.622, 0.065, trim, sides)
	cone(backing, Vector3.UP * 0.041, 0.55, 0.53, 0.075, "244050", sides)
	cone(node, Vector3.UP * 0.082, 0.505, 0.484, 0.04, shade, sides)
	for j in sides:
		var v = Vector3(sin(TAU * j / sides), 0, cos(TAU * j / sides))
		cone(
			backing,
			v * 0.572 + Vector3.UP * 0.026,
			0.025,
			0.028,
			0.021,
			"fffbe3" if special else base,
			6
		)
	for j in 4:
		var v = Vector3(sin(TAU * j / 4 + PI / 4), 0, cos(TAU * j / 4 + PI / 4))
		cone(backing, v * 0.397 + Vector3.UP * 0.107, 0.029, 0.029, 0.012, "fff7d9", 4)
	if water:
		for d in [-1, 1]:
			cone(backing, Vector3(0.33 * d, -0.34, 0.27), 0.065, 0.078, 0.42, "733a26", 8)
	if special == "Gate":
		for d in [-1, 1]:
			cone(node, Vector3(d * 0.48, 0.41, -0.25), 0.026, 0.024, 0.87, "914129")
			ball(node, Vector3(d * 0.48, 0.864, -0.25), Vector3.ONE * 0.09, "ffc812")
			for k in 3:
				box(
					node,
					Vector3(d * 0.638, 0.78 - 0.067 * k, -0.25),
					Vector3(0.31, 0.07, 0.04),
					["e34241", "fff0bd", shade][k],
					0.008
				)
	elif special != "":
		signpost(node, special)
	return node


func signpost(node, special):
	# Pitch the plaque towards the follow camera so the number remains visible above it.
	var plate = group(node, Vector3(0, 0.113, 0.503))
	plate.rotation.x = -0.72
	var caption = {
		"Event": "EVENT", "Shield": "SAFE", "Passport": "STAMP", "Lucky": "+%d" % Race.STAR_BONUS
	}[special]
	var width = 0.66 if special == "Lucky" else 0.86
	box(plate, Vector3.ZERO, Vector3(width, 0.276, 0.085), "ffbc27", 0.042)
	box(plate, Vector3.BACK * 0.039, Vector3(width - 0.041, 0.23, 0.044), "113451", 0.021)
	var label = Label3D.new()
	plate.add_child(label)
	label.font = preload("res://art/Fredoka.ttf")
	label.position = Vector3(0.109, 0, 0.067)
	label.text = caption
	label.font_size = 64
	label.pixel_size = (
		0.00225 if special in ["Passport", "Event"] else (0.0036 if special == "Lucky" else 0.0027)
	)
	label.outline_size = 0
	var mark = group(plate, Vector3(0.158 - width * 0.5, 0, 0.075))
	if special == "Event":
		cone(mark, Vector3.UP * .035, .045, .097, .12, "ffcf2f", 10)
		box(mark, Vector3.DOWN * .04, Vector3(.04, .065, .04), "ffcf2f")
		box(mark, Vector3.DOWN * .084, Vector3(.14, .035, .06), "ffcf2f")
	elif special == "Shield":
		var shield = cone(mark, Vector3.ZERO, 0.107, 0.107, 0.028, "ffcc32", 5)
		shield.rotation.x = PI / 2
		for side in [-1, 1]:
			box(
				mark,
				Vector3(0, 0.012, 0.025),
				Vector3(0.115, 0.033, 0.019) if side == 1 else Vector3(0.033, 0.115, 0.019),
				"177494"
			)
	elif special == "Passport":
		for d in [-1, 1]:
			var page = group(mark, Vector3(d * 0.051, 0, 0))
			page.rotation.z = d * 0.14
			box(page, Vector3.ZERO, Vector3(0.102, 0.153, 0.022), "ffba24")
			box(
				page,
				Vector3.UP * 0.014 + Vector3.BACK * 0.012,
				Vector3(0.089, 0.132, 0.02),
				"fff4d6"
			)
	else:
		for j in 5:
			var ray = group(mark)
			ray.rotation.z = j * TAU / 5
			cone(ray, Vector3.UP * 0.052, 0.054, 0.003, 0.121, "ffcf2f", 6)


func burst(at, shade):
	for k in 10:
		var angle = TAU * k / 10.0
		var dir = Vector3(cos(angle), 0, sin(angle))
		var bit = box(
			self,
			at + dir * 0.32,
			Vector3(0.067, 0.125, 0.04),
			[shade, "ffe126", "fffbd4"][k % 3],
			0.01
		)
		var t = bit.create_tween().set_parallel()
		(
			t
			. tween_property(
				bit, "position", at + dir * 0.69 + Vector3.UP * (0.39 + 0.2 * (k % 3)), 0.33
			)
			. set_trans(Tween.TRANS_QUAD)
			. set_ease(Tween.EASE_OUT)
		)
		t.tween_property(bit, "rotation", dir * 5, 0.42)
		t.tween_property(bit, "scale", Vector3.ZERO, 0.24).set_delay(0.18)
		t.chain().tween_callback(bit.queue_free)
