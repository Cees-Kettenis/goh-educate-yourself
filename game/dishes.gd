extends RefCounted
## Recipes come from the food cards in tools/tasting.txt. All dimensions are plate-relative.
const COLORS = {
	"milk": "fff9e8",
	"rice": "fff2c9",
	"cream": "f9db9b",
	"bread": "eda752",
	"toast": "a95423",
	"meat": "813622",
	"chicken": "bc5822",
	"cocoa": "4f231e",
	"ink": "292131",
	"rust": "b63915",
	"coral": "ff794e",
	"green": "81b83a",
	"leaf": "347130",
	"carrot": "fb731f",
	"honey": "da781b",
	"corn": "ffc633",
	"bean": "7e2831",
	"nut": "da9351",
	"pink": "f39aab",
	"purple": "893884",
	"jam": "ff9629",
	"tomato": "db321a"
}
var t


func _init(toys):
	t = toys


func serve(n, recipe, country):
	var trim = preload("res://game/destinations.gd").all[country].trim
	var tokens = recipe.split(" ")
	var kind = tokens[0]
	var a = COLORS[tokens[1]]
	var b = COLORS[tokens[2]]
	var c = COLORS[tokens[3]] if tokens.size() > 3 else COLORS.milk
	t.cone(n, Vector3.ZERO, 1.02, 1.17, .14, trim[0], 48)
	t.cone(n, Vector3.UP * .068, 1.17, 1.14, .052, "fffdf5", 48)
	t.cone(n, Vector3.UP * .1, .95, .95, .013, "f4e3c7", 48)
	for i in 16:
		var angle = TAU * i / 16
		var at = Vector3(1.049 * cos(angle), .1, 1.049 * sin(angle))
		t.box(n, at, Vector3(.086, .015, .053), trim[i % 2]).rotation.y = -angle + PI / 4
	var dish = t.group(n, Vector3.UP * .114)
	match kind:
		"bowl", "bake", "salad", "grains", "noodles":
			t.cone(
				dish,
				Vector3.UP * .136,
				.68,
				.942,
				.29,
				"8c492d" if kind == "bake" else "197693",
				32
			)
			t.cone(dish, Vector3.UP * .29, .94, .96, .06, "ffc566", 32)
			t.cone(dish, Vector3.UP * .326, .877, .883, .041, a, 32)
			if kind == "noodles":
				for i in 9:
					var ring = TorusMesh.new()
					ring.inner_radius = .054 + i * .077
					ring.outer_radius = ring.inner_radius + .066
					ring.rings = 24
					ring.ring_segments = 6
					var noodle = t.paint(dish, ring, Vector3.UP * .358, a)
					noodle.rotation.y = i * 1.4
					noodle.scale.z = .78
				t.ball(dish, Vector3(0, .44, 0), Vector3(.85, .17, .66), b)
			else:
				for i in 42:
					var angle = 2.4 * i
					var at = Vector3(cos(angle), 0, sin(angle)) * sqrt(i) * .116
					at.y = .355 + sin(i * 9.) * .017
					var tint = [b, c, a][i % 3]
					if kind == "grains":
						t.box(dish, at, Vector3(.085, .099, .24) if i % 3 == 0 else Vector3(.121, .117, .125), tint).rotation.y = angle
					elif kind == "salad":
						t.box(dish, at, Vector3(.28, .122, .18), tint).rotation = Vector3(
							.33, angle, .55 * sin(i)
						)
					elif kind == "bake":
						t.ball(dish, at, Vector3(.25, .095, .2), b if i % 4 == 1 else a)
					else:
						t.ball(dish, at, Vector3(.214, .137, .153), tint).rotation.y = angle
				if recipe.begins_with("salad rice"):
					t.ball(dish, Vector3.UP * .47, Vector3(.87, .12, .71), COLORS.milk)
					t.ball(dish, Vector3.UP * .55, Vector3.ONE * .32, COLORS.corn)
		"triangle":
			var rice = t.cone(dish, Vector3.UP * .23, .84, .83, .46, a, 3)
			rice.rotation.y = PI
			for i in 16:
				t.ball(
					dish,
					Vector3(.264 * sin(i * 2.), .462, -.08 + .16 * cos(i * 3.)),
					Vector3(.063, .03, .09),
					COLORS.milk
				)
			t.box(dish, Vector3(0, .24, .309), Vector3(.51, .496, .39), b)
		"waffle", "flat", "cake", "spiral":
			var h = .16 if kind == "cake" else .067
			for i in 3:
				t.cone(dish, Vector3.UP * (i + .5) * h, .835, .835, h, a if i != 1 else b, 48)
			if kind == "waffle":
				for axis in 2:
					var grid = t.group(dish)
					grid.rotation.y = axis * PI * .5
					for j in range(-6, 7):
						var x = j * .12
						t.box(
							grid,
							Vector3(x, 3 * h, 0),
							Vector3(.032, .043, 2 * sqrt(.68 - x * x)),
							COLORS.bread
						)
			elif kind == "spiral":
				for j in 70:
					var p = Vector3(cos(j * .22), 0, sin(j * .22)) * .011 * j
					t.ball(dish, p + Vector3.UP * .245, Vector3(.253, .25, .253), a)
					if j % 3 == 0:
						t.box(dish, p + Vector3.UP * .36, Vector3(.087, .043, .046), b)
			elif kind == "flat":
				for j in 22:
					t.ball(
						dish,
						Vector3(cos(j * 2.4) * .15 * sqrt(j), .2, sin(j * 2.4) * .15 * sqrt(j)),
						Vector3(.152, .036, .117),
						b
					)
		"raclette":
			for i in 5:
				var potato = t.group(dish)
				potato.rotation.y = TAU * i / 5.
				t.ball(potato, Vector3(0, .164, .516), Vector3(.566, .372, .713), b)
				t.ball(potato, Vector3(0, .185, .516), Vector3(.522, .384, .693), a)
				t.ball(potato, Vector3(0, .317, .412), Vector3(.659, .21, .641), c)
				t.ball(potato, Vector3(.138, .239, .707), Vector3(.132, .247, .157), c)
				t.ball(potato, Vector3(.092, .429, .51), Vector3(.09, .023, .057), b)
			t.ball(dish, Vector3.UP * .362, Vector3(.98, .28, .96), c)
		"fish":
			t.ball(dish, Vector3.UP * .208, Vector3(1.43, .456, .88), a)
			for d in [-1, 1]:
				t.ball(dish, Vector3(-.697, .203, d * .145), Vector3(.544, .153, .224), b).rotation.y = (
					.48 * d
				)
			t.ball(dish, Vector3(.489, .371, 0), Vector3.ONE * .108, COLORS.ink)
			for i in 3:
				t.box(dish, Vector3(.236 * (i - 1), .411, 0), Vector3(.044, .037, .338), b).rotation.y = .45
		"grill", "logs", "links", "roll":
			for i in 3:
				var item = t.group(dish, Vector3((i - 1) * .462, .196, 0))
				item.rotation.y = (i - 1) * .14
				t.box(item, Vector3.ZERO, Vector3(.413, .363, 1.22), a, .18)
				if kind in ["roll", "logs"]:
					t.ball(item, Vector3.BACK * .598, Vector3(.29, .26, .064), b)
				else:
					for j in 4:
						t.box(item, Vector3(0, .181, (j - 1.5) * .239), Vector3(.329, .038, .073), b).rotation.y = .36
		"loaf":
			t.box(dish, Vector3.UP * .286, Vector3(1.28, .579, 1.154), a, .11)
			t.box(dish, Vector3.UP * .565, Vector3(1.14, .05, 1.016), COLORS.cream)
			t.box(dish, Vector3.UP * .585, Vector3(.926, .05, .841), b)
			for i in 12:
				var at = Vector3(.323 * sin(i * 2.4), .611, .317 * cos(i * 2.4))
				t.box(dish, at, Vector3(.174, .137, .17), [COLORS.meat, COLORS.green, COLORS.chicken][i % 3]).rotation.y = i
		"sub", "open", "folded":
			var size = Vector3(1.831, .304, .81)
			t.box(dish, Vector3.UP * .158, size, a, .15)
			t.ball(dish, Vector3.UP * .341, Vector3(1.83, .255, .856), b)
			for i in 7:
				t.ball(
					dish,
					Vector3((i - 3) * .23, .396, .179 + sin(i * 2.4) * .14),
					Vector3(.319, .129, .33),
					c if tokens.size() > 3 else b
				)
			if kind == "sub":
				t.box(dish, Vector3(0, .542, -.159), Vector3(1.852, .332, .693), a, .163).rotation.x = -.15
				for i in 4:
					t.box(dish, Vector3((i - 1.5) * .376, .707, -.16), Vector3(.089, .026, .389), COLORS.cream).rotation.y = .42
			elif kind == "folded":
				t.ball(dish, Vector3(0, .489, -.129), Vector3(1.86, .155, .994), a).rotation.x = -.23
		"fries":
			for i in 24:
				var chip = t.box(
					dish,
					Vector3(.53 * cos(i * 3.9), .07 + .008 * i, .43 * sin(i * 3.9)),
					Vector3(.137, .134, .827),
					a
				)
				chip.rotation.y = i * .57
				if i % 2 == 0:
					t.ball(
						dish,
						chip.position + Vector3.UP * .137,
						Vector3(.25, .165, .179),
						b if i % 4 == 0 else c
					)
		"leaf", "pit", "lid", "boat":
			for d in [-1, 1]:
				t.ball(dish, Vector3(0, .18, d * .31), Vector3(1.7, .257, .677), a).rotation.x = (
					d * -.56
				)
			t.ball(dish, Vector3.UP * .225, Vector3(1.32, .38, .711), b)
			if kind == "pit":
				for i in 9:
					t.ball(
						dish,
						Vector3(cos(i * TAU / 9), .17, sin(i * TAU / 9)) * .791,
						Vector3(.44, .37, .383),
						"464052"
					)
			elif kind == "lid":
				t.ball(dish, Vector3.UP * .091, Vector3(1.87, 1., 1.87), a)
				t.ball(dish, Vector3.UP * .64, Vector3(.274, .161, .278), b)
		"mound", "split", "sundae":
			if kind == "split":
				for i in 3:
					var at = Vector3(cos(i * TAU / 3.), .19, sin(i * TAU / 3.)) * .46
					t.ball(dish, at, Vector3(.87, .618, .841), [a, b, c][i])
			elif kind == "sundae":
				t.cone(dish, Vector3.UP * .279, .35, .511, .558, "4285b3")
				for i in 3:
					t.ball(
						dish,
						Vector3(cos(i * TAU / 3.), 2., sin(i * TAU / 3.)) * .29,
						Vector3.ONE * .569,
						[a, b, c][i]
					)
			else:
				t.ball(dish, Vector3.UP * .006, Vector3(1.589, 1.298, 1.589), a)
				for i in 7:
					t.ball(
						dish,
						Vector3(.33 * cos(i), .585, .33 * sin(i)),
						Vector3(.196, .094, .172),
						b
					)
		"squares", "cakes", "bites", "chips", "cups", "tarts", "puffs", "pouches", "pastry", "crescents":
			var count = 4 if kind in ["squares", "cakes", "cups", "tarts", "pastry"] else 7
			for i in count:
				var item = t.group(dish)
				item.rotation.y = TAU * i / mini(count, 6) + .78
				if i != 6:
					item.position = item.basis.z * (.518 if count == 4 else .63)
				piece(item, kind, a, b)
		_:
			push_error("Unknown dish " + kind)


func piece(item, kind, a, b):
	match kind:
		"squares":
			item.rotation.y = 0
			t.box(item, Vector3.UP * .24, Vector3(.672, .48, .643), a)
			for j in 13:
				t.box(item, Vector3(.258 * sin(j * 1.67), .486, .247 * cos(j * 2.35)), Vector3(.094, .043, .063), b).rotation.y = j
		"tarts", "cups", "cakes":
			t.cone(item, Vector3.UP * .145, .289, .348, .29, a, 12)
			t.cone(item, Vector3.UP * .289, .268, .278, .037, b)
			for j in 5:
				t.ball(
					item,
					Vector3(cos(j * 2.4) * .162, .311, sin(j * 2.4) * .162),
					Vector3(.076, .034, .072),
					a
				)
		"crescents", "pastry":
			for j in 7:
				t.ball(
					item,
					Vector3((j - 3) * .076, .138, .018 * pow(j - 3, 2)),
					Vector3(.163, .295, .333),
					a
				)
				t.ball(
					item,
					Vector3((j - 3) * .076, .272, .018 * pow(j - 3, 2)),
					Vector3(.081, .049, .062),
					b
				)
		"pouches":
			t.ball(item, Vector3.UP * .147, Vector3(.539, .291, .539), a)
			for j in 8:
				var fold = t.group(item)
				fold.rotation.y = TAU * j / 8
				t.ball(fold, Vector3(0, .234, .102), Vector3(.126, .328, .149), a).rotation.x = -.72
		"chips":
			t.ball(item, Vector3.UP * .117, Vector3(.521, .061, .676), a).rotation.z = .36
		_:
			t.ball(item, Vector3.UP * .207, Vector3(.514, .436, .499), a)
			for j in 4:
				t.ball(
					item,
					Vector3(.127 * sin(j * 1.78), .403, .102 * cos(j * 1.69)),
					Vector3(.085, .045, .086),
					b
				)
