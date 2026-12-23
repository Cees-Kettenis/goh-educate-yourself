extends "res://game/toys.gd"
## Shared miniature parts. Each country selects a centrepiece, two roadside
## scenes, a main colour and an accent. Dimensions are in local tile units.
var profiles = preload("res://game/destinations.gd").culture
const WOOD = "79412c"
const DARK_BLUE = "223649"
const IVORY = "fff0c9"
const GOLD = "ffb52b"
const LEAF = "308247"
const CLAY = "bc552b"
const STRAW = "dca34b"


func block(n, x, y, z, w, h, d, c):
	return box(n, Vector3(x, y, z), Vector3(w, h, d), c, .022)


func drum_shape(n, x, y, z, r, t, h, c, sides = 12):
	return cone(n, Vector3(x, y, z), r, t, h, c, sides)


func oval(n, x, y, z, w, h, d, c):
	return ball(n, Vector3(x, y, z), Vector3(w, h, d), c)


func roof(n, y, w, c):
	drum_shape(n, 0, y, 0, w, .09, .39, c, 4).rotation.y = PI / 4


func local_model(n, code_id, kind):
	var p = profiles[code_id]
	var a = p[3]
	var b = p[4]
	match kind:
		"stupa":
			for i in 3:
				var w = 1.12 - i * .19
				block(n, 0, .08 + i * .14, 0, w, .16, w, GOLD if i % 2 else b)
			oval(n, 0, .56, 0, .69, .7, .69, GOLD)
			for j in 5:
				drum_shape(
					n, 0, .88 + j * .11, 0, .27 - j * .043, .18 - j * .04, .14, GOLD if j % 2 else b
				)
			drum_shape(n, 0, 1.54, 0, .078, 0, .43, GOLD)
			for x in [-.46, .46]:
				for z in [-.46, .46]:
					drum_shape(n, x, .42, z, .095, .01, .58, GOLD)
		"pylon":
			for x in [-.39, .39]:
				drum_shape(n, x, .54, 0, .42, .32, 1.08, "df9d53", 4).rotation.y = PI / 4
				block(n, x, 1.1, 0, .53, .11, .56, STRAW)
				for j in 3:
					block(n, x, .39 + .19 * j, .28, .24, .044, .044, WOOD)
			block(n, 0, .83, 0, .48, .16, .4, b)
			oval(n, 0, .94, .21, .22, .22, .07, GOLD)
		"torii":
			for x in [-.41, .41]:
				drum_shape(n, x, .62, 0, .079, .067, 1.24, a)
				drum_shape(n, x, .12, 0, .105, .1, .24, DARK_BLUE)
			block(n, 0, .88, 0, 1.26, .09, .13, a)
			block(n, 0, 1.16, 0, 1.43, .13, .2, a)
			block(n, 0, 1.26, 0, 1.55, .08, .24, DARK_BLUE)
			block(n, 0, 1, .08, .14, .22, .04, GOLD)
		"angkor":
			for j in 3:
				var width = 1.29 - .11 * j
				block(n, 0, .08 + j * .12, 0, width, .14, width * .69, a)
			for x in [-.44, 0, .44]:
				var stretch = 1.45 if x == 0 else 1.
				for j in 6:
					var r = .226 - .026 * j
					drum_shape(
						n,
						x,
						.4 + stretch * j * .145,
						0,
						r,
						r * .94,
						.17 * stretch,
						a if j % 2 else b,
						8
					)
				drum_shape(n, x, .42 + stretch * .91, 0, .095, .005, .32, b, 8)
				block(n, x, .48, .21, .116, .3, .055, DARK_BLUE)
		"pavilion", "pagoda", "dzong", "stave", "tower101":
			var floors = 8 if kind == "tower101" else (2 if kind in ["pavilion", "dzong"] else 4)
			var h = 1.48 / floors
			for j in floors:
				var w = .49 if kind == "tower101" else 1. - j * .18
				var y = j * h
				block(n, 0, y + h * .5, 0, w * .8, h, w * .8, IVORY if kind == "dzong" else a)
				for x in [-.22, 0, .22]:
					block(n, x * w, y + h * .5, w * .41, .09, h * .52, .04, DARK_BLUE)
				if kind == "tower101":
					drum_shape(n, 0, y + h * .65, 0, .26, .39, h * .7, "46a6ac", 4).rotation.y = (
						PI / 4
					)
				else:
					drum_shape(n, 0, y + h, 0, w, .18, h * .72, b if kind != "stave" else WOOD, 4).rotation.y = (
						PI / 4
					)
			drum_shape(n, 0, 1.68, 0, .07, 0, .43, GOLD)
		"round", "beehive", "yurt", "bure", "maneaba", "fale":
			var tent = kind == "yurt"
			var open = kind in ["fale", "maneaba"]
			var hive = kind == "beehive"
			drum_shape(n, 0, .06, 0, .62, .61, .12, WOOD)
			for i in 10:
				var ang = i * TAU / 10
				drum_shape(n, .46 * cos(ang), .38, .46 * sin(ang), .036, .036, .64, WOOD)
			if not open:
				drum_shape(n, 0, .35, 0, .46, .46, .6, IVORY if tent else a)
				drum_shape(n, 0, .51, 0, .475, .475, .08, b)
			if hive:
				oval(n, 0, .29, 0, 1.15, 1.6, 1.15, STRAW)
			else:
				drum_shape(
					n,
					0,
					.79,
					0,
					.66,
					.15 if tent else .035,
					.36 if tent else .56,
					IVORY if tent else STRAW,
					16 if kind != "bure" else 4
				)
				drum_shape(n, 0, .62, 0, .67, .67, .07, a if tent else WOOD)
			if not open:
				block(n, 0, .28, .51, .24, .47, .15, DARK_BLUE)
				block(n, 0, .31, .6, .16, .38, .04, b)
		"stones", "trilithon", "sun", "columns", "arch", "treasury", "gate", "mission", "rock", "theatre", "parliament", "palace", "hall", "bluegate", "deco", "split":
			var c = (
				"d3ac77"
				if kind in ["stones", "trilithon", "sun", "columns", "arch", "treasury"]
				else a
			)
			if kind == "stones":
				for j in 9:
					var angle = j * TAU / 10
					var pos = Vector3(.51 * cos(angle), 0, .51 * sin(angle))
					if code_id == "ZW":
						block(n, pos.x, .31, pos.z, .37, .62, .2, "b99a72").rotation.y = (
							-angle + PI / 2
						)
					else:
						drum_shape(n, pos.x, .36, pos.z, .13, .105, .72, c, 6)
				if code_id == "ZW":
					drum_shape(n, 0, .52, 0, .24, .1, 1.04, c)
				return
			block(n, 0, .07, 0, 1.26, .14, .72, c)
			if (
				kind
				in [
					"theatre", "treasury", "parliament", "palace", "mission", "hall", "deco", "rock"
				]
			):
				block(n, 0, .57, -.11, 1.14, .97, .58, c)
				block(n, 0, .39, .19, .24, .58, .05, DARK_BLUE)
			for x in [-.49, .49]:
				block(n, x, .58, 0, .27, .98, .44, c)
				block(n, x, 1.06, 0, .32, .09, .49, b)
				if kind in ["bluegate", "split", "mission", "palace", "parliament", "sun"]:
					for i in 3:
						block(n, x, 1.14 + i * .12, 0, .32 - i * .08, .13, .36 - i * .08, c)
			if kind != "split":
				block(n, 0, 1.11, 0, 1.32, .19, .56, c)
			if kind in ["columns", "theatre", "treasury", "palace", "gate", "parliament", "hall"]:
				for x in [-.49, -.24, .24, .49]:
					drum_shape(n, x, .57, .3, .074, .067, .92, IVORY, 8)
				roof(n, 1.39, .97, b)
			if kind in ["arch", "bluegate", "mission"]:
				for i in 9:
					var ang = i * PI / 8
					block(n, .42 * cos(ang), .64 + .42 * sin(ang), .22, .18, .13, .08, IVORY).rotation.z = ang
			if kind == "rock":
				block(n, 0, 1.25, 0, .19, .1, .62, DARK_BLUE)
				block(n, 0, 1.25, 0, .66, .1, .17, DARK_BLUE)
		"arena":
			for k in 15:
				var angle = k * TAU / 15
				var h = .94 if k >= 7 else .52
				for y in [.1, h]:
					block(n, .57 * cos(angle), y, .57 * sin(angle), .17, .15, .27, "ecc083").rotation.y = -angle
				block(n, .57 * cos(angle), h * .5, .57 * sin(angle), .14, h, .09, a).rotation.y = -angle
		"tower", "clock", "minaret", "lighthouse", "obelisk", "spheres", "sail", "windcatcher", "phone":
			var color = IVORY if kind in ["lighthouse", "sail"] else a
			if kind == "obelisk":
				drum_shape(n, 0, .76, 0, .3, .16, 1.52, "d8a674", 4).rotation.y = PI / 4
				drum_shape(n, 0, 1.61, 0, .16, 0, .2, GOLD, 4).rotation.y = PI / 4
				return
			if kind == "sail":
				oval(n, 0, .72, 0, .97, 1.38, .38, "a8e8f8")
				block(n, -.32, .86, 0, .12, 1.78, .46, IVORY).rotation.z = .15
				for j in 6:
					block(n, 0, .25 + j * .19, 0, .86 - j * .04, .044, .42, IVORY)
				return
			if kind == "spheres":
				for j in 2:
					var x = j * .59 - .29
					drum_shape(n, x, .84 - j * .16, 0, .11, .014, 1.68 - j * .32, IVORY)
					oval(n, x, .77 - j * .19, 0, .56, .56, .56, a)
				oval(n, -.29, 1.23, 0, .32, .32, .32, a)
				return
			var round_tower = kind in ["minaret", "lighthouse"]
			if round_tower:
				drum_shape(n, 0, .55, 0, .32, .21, 1.1, color)
				for j in 2:
					drum_shape(n, 0, .29 + j * .42, 0, .31 - j * .041, .3 - j * .041, .13, b)
				drum_shape(n, 0, 1.12, 0, .36, .36, .11, DARK_BLUE)
				drum_shape(n, 0, 1.29, 0, .18, .18, .28, GOLD if kind == "lighthouse" else IVORY)
				drum_shape(n, 0, 1.54, 0, .28, 0, .29, b)
			else:
				block(n, 0, .61, 0, .6, 1.22, .6, b if kind == "phone" else a)
				for j in 3:
					for x in [-.135, .135]:
						block(n, x, .33 + j * .31, .31, .16, .22, .04, DARK_BLUE)
				block(n, 0, 1.25, 0, .73, .1, .73, b)
				if kind == "clock":
					oval(n, 0, .96, .36, .49, .49, .07, IVORY)
					block(n, 0, 1.04, .405, .032, .17, .04, DARK_BLUE)
					block(n, .067, .96, .405, .15, .035, .04, DARK_BLUE)
				if kind not in ["phone", "windcatcher"]:
					roof(n, 1.49, .54, DARK_BLUE)
		"castle", "fort", "fortress", "towerhouse", "mud", "kasbah", "wall", "brick":
			var sand = kind in ["mud", "kasbah", "towerhouse"]
			var c = a if sand or kind == "brick" else "dbb885"
			block(n, 0, .39, 0, 1.05, .78, .67, c)
			block(n, 0, .27, .35, .25, .51, .05, DARK_BLUE)
			for j in 5:
				block(n, j * .2 - .4, .82, .25, .12, .18, .16, c)
			for x in [-.46, .46]:
				if sand:
					drum_shape(n, x, .56, .12, .36, .23, 1.12, c, 4).rotation.y = PI / 4
					for i in 3:
						block(
							n,
							x,
							.34 + i * .32,
							.32,
							.34,
							.04,
							.12,
							IVORY if code_id == "YE" else WOOD
						)
						block(n, x, .46 + i * .32, .33, .1, .13, .07, DARK_BLUE)
				else:
					drum_shape(n, x, .51, .11, .24, .24, 1.02, c, 8)
					drum_shape(n, x, 1, .11, .27, .27, .12, b, 8)
					if kind == "castle":
						drum_shape(n, x, 1.29, .11, .32, 0, .52, a, 8)
					block(n, x, .74, .35, .08, .2, .04, DARK_BLUE)
		"basilica", "cathedral", "chapel", "dome", "onion":
			block(n, 0, .38, 0, .99, .76, .78, IVORY)
			block(n, 0, .28, .4, .21, .55, .04, WOOD)
			oval(n, 0, .53, .4, .21, .21, .06, WOOD)
			for j in [-1, 0, 1]:
				var y = 1.07 if j == 0 else .74
				var r = .33 if j == 0 else .18
				var x = j * .43
				drum_shape(n, x, y - .27, 0, r, r, .54, IVORY)
				if kind in ["chapel", "cathedral"]:
					drum_shape(n, x, y + .21, 0, r * 1.35, 0, .49, a, 8)
				else:
					oval(n, x, y, 0, r * 2.2, r * 2.3, r * 2.2, a if j == 0 else b)
					if kind == "onion":
						drum_shape(n, x, y + r, 0, r * .82, .01, r * 1.65, b)
				drum_shape(n, x, y + .37, 0, .031, .02, .39, GOLD)
				if kind != "dome":
					block(n, x, y + .49, 0, .15, .036, .036, GOLD)
		"bridge", "cantilever":
			oval(n, 0, .025, 0, 1.35, .07, .75, "48c9dc")
			for i in 11:
				var x = (i - 5) * .116
				var y = .43 - x * x
				block(n, x, y, 0, .16, .14, .39, a).rotation.z = -atan(2 * x)
				for z in [-.19, .19]:
					block(n, x, y + .14, z, .032, .29, .035, WOOD)
					block(n, x, y + .28, z, .16, .05, .06, b).rotation.z = -atan(2 * x)
			if kind == "cantilever":
				for x in [-.43, .43]:
					block(n, x, .5, 0, .07, 1, .19, DARK_BLUE)
					block(n, x, .99, 0, .49, .11, .21, b)
		"mill":
			drum_shape(n, 0, .55, 0, .38, .21, 1.1, "f2ce92")
			drum_shape(n, 0, 1.21, 0, .34, 0, .39, a)
			for i in 4:
				var v = Vector3.RIGHT.rotated(Vector3.BACK, .64 + i * PI / 2)
				block(n, v.x * .34, 1 + v.y * .34, .4, .66, .11, .04, IVORY).rotation.z = (
					.64 + i * PI / 2
				)
			oval(n, 0, 1, .44, .16, .16, .16, WOOD)
		"guild", "harbour", "gables", "balconies", "shophouse":
			for i in 3:
				var x = (i - 1) * .43
				var h = [.79, 1.04, .88][i]
				var c = [a, b, CLAY][i]
				block(n, x, h * .5, 0, .42, h, .53, c)
				for j in 3:
					block(n, x, h + j * .09, 0, .42 - .12 * j, .11, .53, c)
				for j in 2:
					for dx in [-.1, .1]:
						block(n, x + dx, h * (.43 + .34 * j), .28, .116, .15, .05, DARK_BLUE)
					if kind in ["balconies", "shophouse"]:
						block(n, x, h * (.43 + .34 * j) - .08, .35, .42, .05, .23, IVORY)
				block(n, x, .13, .28, .14, .27, .05, WOOD)
		"bai", "cabin", "cape", "chalet", "cottage", "ginger", "highland", "kampung", "machiya", "meeting", "painted", "plantation", "ranch", "revival", "sacred", "sauna", "spirit", "stilt", "stone", "timber", "turf", "verandah", "blue":
			house_style(n, kind, a, b)
		_:
			roadside(n, kind, a, b)


func house_style(n, k, a, b):
	var raised = k in ["kampung", "stilt", "spirit", "sacred"]
	var y = .38 if raised else .06
	var high = k in ["bai", "meeting", "spirit", "sacred", "turf", "ginger"]
	var c = WOOD if k in ["sauna", "cabin", "stilt", "machiya"] else a
	if k in ["blue", "cape", "timber", "revival"]:
		c = IVORY
	if raised:
		for x in [-.37, .37]:
			for z in [-.29, .29]:
				block(n, x, .2, z, .08, .4, .08, WOOD)
		for i in 4:
			block(n, 0, .08 + i * .09, .59 - i * .06, .31, .05, .1, b)
	block(n, 0, y, 0, 1.12, .09, .94, WOOD)
	block(n, 0, y + .26, -.06, .94, .53, .62, c)
	block(n, 0, y + .22, .27, .2, .43, .035, DARK_BLUE)
	for x in [-.32, .32]:
		block(n, x, y + .29, .27, .17, .19, .04, DARK_BLUE)
		block(n, x, y + .17, .29, .23, .04, .09, b)
	if k == "blue":
		oval(n, 0, y + .53, 0, .85, .74, .78, a)
		return
	var slope = .81 if high else .49
	var eave = .56 + .29 * tan(slope)
	for side in [-1, 1]:
		block(n, side * .29, y + eave, .01, .58 / cos(slope) + .08, .09, .97, LEAF if k == "turf" else b).rotation.z = (
			-side * slope
		)
		block(n, side * .29, y + eave, .5, .58 / cos(slope) + .08, .075, .063, a if high else WOOD).rotation.z = (
			-side * slope
		)
		block(n, side * .44, y + .31, .41, .05, .62, .05, IVORY if not raised else WOOD)
		if k in ["timber", "painted", "ginger", "meeting", "spirit", "bai"]:
			block(n, side * .26, y + .24, .32, .06, .54, .06, b if high else WOOD).rotation.z = (
				side * .68
			)
	for i in 4:
		var step = .112 * tan(slope)
		block(n, 0, y + .55 + i * step, 0, .9 - i * .224, step + .014, .65, c)
	if k == "kampung":
		for side in [-1, 1]:
			block(n, side * .47, y + .61, .49, .034, .29, .043, IVORY).rotation.z = side * .57
		for i in 7:
			block(n, (i - 3) * .131, y + .6, .45, .07, .1, .043, IVORY)
	if k == "machiya":
		for i in 7:
			block(n, i * .12 - .36, y + .22, .4, .038, .44, .04, WOOD)
	if k in ["sacred", "spirit", "meeting", "bai"]:
		for i in 4:
			oval(n, 0, y + .55 + i * .115, .39, .13, .11, .07, GOLD if i % 2 else IVORY)
		block(n, 0, y + .92, 0, .08, .44, .08, a)
	if k in ["verandah", "plantation", "ranch", "stilt", "kampung"]:
		for x in [-.31, .31]:
			block(n, x, y + .19, .44, .31, .05, .05, IVORY)
			for i in [-1, 0, 1]:
				block(n, x + .1 * i, y + .11, .44, .032, .22, .032, IVORY)


func roadside(n, k, a, b):
	match k:
		"boat", "dhow", "canoe", "dhoni", "felucca", "gondola", "longboat", "luzzu", "pirogue", "reeds", "regatta", "river":
			oval(n, 0, .035, 0, 1.51, .09, .91, "2eb8d0")
			var sail = k in ["dhow", "felucca", "regatta", "dhoni"]
			oval(n, 0, .16, 0, 1.22, .31, .44, STRAW if k == "reeds" else a)
			oval(n, 0, .25, 0, 1.19, .19, .42, b)
			for d in [-1, 1]:
				block(n, d * .57, .32, 0, .09, .37, .1, b).rotation.z = -d * .5
				if k == "luzzu":
					oval(n, d * .42, .22, .17, .09, .09, .06, DARK_BLUE)
			if sail:
				block(n, -.23, .81, 0, .046, 1.2, .046, WOOD)
				for j in 8:
					var w = .75 - j * .09
					block(
						n,
						-.21 + w * .5,
						.46 + .116 * j,
						0,
						w,
						.121,
						.044,
						b if k == "regatta" and j % 2 else IVORY
					)
			else:
				for j in 5:
					var x = (j - 2) * .19
					block(n, x, .33, 0, .06, .04, .36, WOOD)
					if k == "longboat":
						block(n, x, .31, .28, .045, .047, .54, GOLD).rotation.x = .69
				if k == "canoe":
					oval(n, 0, .12, .32, .92, .09, .12, WOOD)
					for x in [-.29, .29]:
						block(n, x, .19, .21, .05, .05, .34, WOOD)
		"diner":
			block(n, 0, .36, 0, 1.28, .72, .72, IVORY)
			block(n, 0, .49, 0, 1.32, .29, .76, b)
			for j in 5:
				block(n, (j - 2) * .29, .49, .39, .05, .29, .04, IVORY)
			block(n, 0, .77, 0, 1.43, .12, .91, a)
			block(n, 0, .97, 0, .066, .39, .06, DARK_BLUE)
			oval(n, 0, 1.21, 0, .78, .39, .16, "34ddda")
			for j in 5:
				var angle = j * TAU / 5
				block(n, .09 * cos(angle), 1.21 + .09 * sin(angle), .09, .22, .06, .04, a).rotation.z = angle
		"car", "bus", "rickshaw", "tuk", "jeepney", "truck":
			var tall = k == "bus"
			var c = b if tall else a
			block(n, 0, .33, 0, 1.17, .29, .57, c)
			for j in 2 if tall else 1:
				block(n, 0, .59 + j * .31, 0, 1.07 if tall else .8, .29, .51, DARK_BLUE)
				for x in [-.37, -.12, .12, .37]:
					block(n, x, .6 + j * .31, 0, .06, .3, .54, c)
				block(n, 0, .76 + j * .31, 0, 1.15 if tall else .94, .075, .64, c if tall else b)
			for x in [-.39, .39]:
				for z in [-.28, .28]:
					oval(n, x, .17, z, .31, .31, .12, DARK_BLUE)
					oval(n, x, .17, z * 1.2, .15, .15, .055, IVORY)
			if k in ["jeepney", "truck"]:
				for i in 7:
					oval(n, i * .114 - .342, .84, .25, .11, .12, .1, GOLD if i % 2 else a)
		"cattle", "zebu", "horses":
			var horse = k == "horses"
			for x in [-.32, .32]:
				var c = WOOD if x < 0 else "dfaa65"
				oval(n, x, .49, 0, .47, .48, .72, c)
				for dx in [-.13, .13]:
					for z in [-.2, .2]:
						block(n, x + dx, .21, z, .083, .43, .085, c)
					if not horse:
						block(n, x + dx, .86, .32, .06, .29, .07, IVORY).rotation.z = -dx * 4
				oval(n, x, .7, .27, .28, .55, .31, c)
				oval(n, x, .72, .42, .32, .28, .37, c)
				oval(n, x, .66, .55, .26, .17, .16, DARK_BLUE)
				if horse:
					oval(n, x, .86, .15, .18, .49, .14, DARK_BLUE)
					block(n, x, .73, 0, .53, .06, .33, a)
		"guitar", "kora", "harp", "music", "mbira", "drums", "steelpan":
			if k in ["drums", "steelpan"]:
				for j in 3:
					var x = (j - 1) * .41
					var h = .58 if j != 1 else .81
					var steel = k == "steelpan"
					drum_shape(
						n,
						x,
						h * .5,
						0,
						.04 if steel else .15,
						.05 if steel else .21,
						h,
						DARK_BLUE if steel else a
					)
					drum_shape(n, x, h, 0, .21, .23, .21, "60798e" if steel else b)
					drum_shape(n, x, h + .12, 0, .23, .23, .05, "cfebee" if steel else IVORY)
					if steel:
						for t in 6:
							oval(
								n,
								x + .14 * cos(t * TAU / 6),
								h + .15,
								.14 * sin(t * TAU / 6),
								.08,
								.03,
								.08,
								DARK_BLUE
							)
			elif k in ["guitar", "kora"]:
				for j in 2:
					var x = j * .55 - .28
					oval(n, x, .32, 0, .59, .61, .3, a if j else b)
					if k == "guitar":
						oval(n, x, .59, 0, .44, .45, .26, a if j else b)
					block(n, x, .94, 0, .109, .78, .1, WOOD)
					block(n, x, 1.31, 0, .19, .22, .13, GOLD)
					oval(n, x, .43, .14, .21, .21, .06, DARK_BLUE)
					for dx in [-.025, .025]:
						block(n, x + dx, .8, .17, .012, .99, .02, IVORY)
			else:
				block(n, 0, .4, 0, 1.09, .74, .21, WOOD)
				for j in 9:
					var h = .36 + abs(j - 4) * .09
					block(n, j * .11 - .44, .49, .13, .08, h, .08, IVORY if j % 2 else GOLD)
				if k == "harp":
					block(n, 0, .96, 0, 1.17, .13, .14, GOLD).rotation.z = .27
		_:
			crafts(n, k, a, b)


func crafts(n, k, a, b):
	match k:
		"carpets", "kente", "rugs", "textiles", "tiles", "prayer", "lantern", "charts", "dyes":
			for x in [-.58, .58]:
				block(n, x, .56, 0, .07, 1.12, .07, WOOD)
			block(n, 0, 1.04, 0, 1.31, .05, .06, WOOD)
			if k in ["prayer", "lantern"]:
				for j in 5:
					var x = (j - 2) * .222
					if k == "lantern":
						oval(n, x, .83, 0, .218, .36, .22, a)
						block(n, x, .61, 0, .04, .16, .04, GOLD)
					else:
						block(
							n, x, .88, 0, .186, .31, .04, ["237aba", IVORY, "d43724", LEAF, GOLD][j]
						)
			else:
				for j in 6:
					var x = (j - 2.5) * .17
					block(n, x, .61, 0, .172, .83, .04, a if j % 2 else b)
					for row in 3:
						block(n, x, .34 + row * .255, .038, .116, .116, .04, IVORY if (j + row) % 2 else DARK_BLUE).rotation.z = (
							PI / 4
						)
				if k == "dyes":
					drum_shape(n, 0, .17, .36, .24, .28, .34, a)
		"masks", "shields", "carnival", "skis", "surf":
			for j in 3:
				var x = (j - 1) * .39
				var h = 1.26 if j == 1 else 1.01
				var c = [a, b, CLAY][j]
				oval(n, x, h * .5, 0, .19 if k == "skis" else .41, h, .19, c).rotation.z = -x * .37
				for d in [-1, 1]:
					if k in ["masks", "carnival"]:
						oval(n, x + d * .085, h * .62, .099, .086, .107, .04, DARK_BLUE)
						block(n, x, h * .42, .1, .065, .21, .07, IVORY)
					else:
						block(n, x, h * .5 + d * .12, .105, .23, .07, .032, IVORY)
				if k == "carnival":
					for d in [-1, 0, 1]:
						oval(n, x + d * .083, h, 0, .12, .51, .15, GOLD if d else LEAF).rotation.z = (
							-d * .35
						)
		"bicycle", "bikes":
			for x in [-.36, .36]:
				oval(n, x, .29, 0, .57, .57, .09, DARK_BLUE)
				oval(n, x, .29, 0, .43, .43, .1, IVORY)
				block(n, x * .78, .5, .06, .06, .53, .06, a).rotation.z = sign(x) * .33
				block(n, x * .66, .74, .04, .21, .068, .09, WOOD)
			block(n, 0, .55, .05, .59, .07, .06, a)
			block(n, .44, .62, 0, .29, .26, .27, STRAW)
		"baseball", "cricket", "rugby":
			for x in [-.5, .5]:
				block(n, x, .58, 0, .067, 1.16, .067, IVORY).rotation.z = (
					x * .48 if k != "rugby" else 0
				)
			if k == "rugby":
				block(n, 0, .61, 0, 1.04, .067, .067, IVORY)
			if k == "cricket":
				for x in [-.11, 0, .11]:
					block(n, x, .36, 0, .046, .72, .047, STRAW)
			oval(
				n,
				0,
				.23,
				.24,
				.67 if k == "rugby" else .42,
				.42,
				.42,
				CLAY if k == "cricket" else IVORY
			)
			block(n, 0, .24, .45, .25, .04, .04, a)
		"hammock", "swing", "midsummer", "crosses":
			for x in [-.56, .56]:
				block(n, x, .59, 0, .079, 1.18, .079, WOOD)
			block(n, 0, 1.03, 0, 1.34, .069, .074, WOOD)
			if k == "hammock":
				for j in 9:
					var x = (j - 4) * .121
					block(n, x, .33 + x * x * 1.84, 0, .17, .09, .52, b if j % 2 else a).rotation.z = atan(
						3.68 * x
					)
			elif k == "swing":
				for x in [-.25, .25]:
					block(n, x, .71, 0, .038, .7, .038, WOOD)
				block(n, 0, .36, 0, .62, .062, .28, b)
			else:
				block(n, 0, .67, 0, .085, 1.34, .08, WOOD)
				if k == "midsummer":
					for i in 9:
						oval(n, (i - 4) * .15, 1.04, .04, .18, .18, .14, LEAF if i % 2 else GOLD)
		"mountains", "tents", "volcano", "dunes", "falls", "hotpool", "reef":
			var water = k in ["hotpool", "reef", "falls"]
			if water:
				oval(n, 0, .06, 0, 1.43, .12, 1.19, "36c8dc")
			for i in 3:
				var x = (i - 1) * .4
				var h = .96 if i == 1 else .68
				if k == "reef" or k == "hotpool":
					oval(n, x, .15, -.29, .42, .3, .41, "637684")
					for j in 3:
						oval(
							n,
							x,
							.3 + j * .19,
							0,
							.15,
							.27,
							.14,
							["f38563", b, a][i] if k == "reef" else "ffffff96"
						)
				elif k == "falls":
					block(n, x, h / 2, -.19, .41, h, .53, WOOD)
					block(n, x, h / 2, .12, .39, h, .16, "77deed")
					oval(n, x, .14, .17, .46, .21, .4, IVORY)
				elif k == "dunes":
					oval(n, x, .12, 0, .62, h, .82, STRAW)
				else:
					drum_shape(
						n,
						x,
						h * .5,
						0,
						.39,
						.1,
						h,
						IVORY if k == "tents" else WOOD,
						4 if k == "tents" else 7
					)
					drum_shape(n, x, h, 0, .13, .03, .21, CLAY if k == "volcano" else IVORY)
		"rice", "terraces", "hay", "wheat", "cane", "bulbs", "roses", "flax", "cotton", "bees":
			for j in 4:
				var h = .1 + j * .081
				block(
					n,
					0,
					h / 2,
					.39 - j * .26,
					1.16,
					h,
					.27,
					STRAW if k in ["hay", "wheat"] else LEAF
				)
				if k in ["rice", "terraces"]:
					continue
				for i in 4:
					var x = (i - 1.5) * .27
					var c = (
						{
							"wheat": GOLD,
							"hay": STRAW,
							"cane": "aacc43",
							"cotton": IVORY,
							"roses": "eb3967",
							"flax": "80a5fb"
						}
						. get(k, [a, b][j % 2])
					)
					if k == "bees":
						block(n, x, h + .14, .39 - j * .26, .25, .28, .26, c)
					else:
						oval(
							n,
							x,
							h + .08,
							.39 - j * .26,
							.18,
							.62 if k in ["wheat", "cane"] else .24,
							.19,
							c
						)
		"palms", "cedar", "olives", "breadfruit", "bananas", "oranges", "cashew", "grapes", "citrus", "rubber", "cactus":
			for i in 2:
				var x = i * .65 - .32
				var h = .82 + i * .27
				var palm = k in ["palms", "bananas"]
				drum_shape(n, x, h * .5, 0, .084, .061, h, LEAF if k == "cactus" else WOOD)
				if k == "cedar":
					for j in 3:
						drum_shape(n, x, h * .54 + j * .24, 0, .4 - j * .06, .03, .38, "1f7050", 8)
				elif palm:
					for j in 6:
						var ang = j * TAU / 6
						oval(n, x + .21 * cos(ang), h, .21 * sin(ang), .59, .127, .19, LEAF).rotation.y = -ang
				elif k == "cactus":
					for side in [-1, 1]:
						block(n, x + side * .1, h * .65, 0, .099, .39, .1, LEAF).rotation.z = (
							-side * .56
						)
				else:
					oval(n, x, h - .1, 0, .69, .64, .69, LEAF)
				if k not in ["cedar", "cactus", "rubber"]:
					for j in 3:
						var c = (
							{
								"grapes": "763396",
								"breadfruit": "aacc35",
								"olives": DARK_BLUE,
								"bananas": GOLD,
								"palms": WOOD
							}
							. get(k, "ff9020")
						)
						oval(n, x + j * .14 - .14, h - .24 + .085 * (j % 2), .24, .135, .17, .14, c)
		"balloons":
			for x in [-.28, .28]:
				block(n, x, .21, 0, .26, .26, .27, WOOD)
				drum_shape(n, x, .47, 0, .07, .21, .34, STRAW)
				oval(n, x, .82, 0, .64, .83, .64, a if x < 0 else b)
		_:
			market_table(n, k, a, b)


func market_table(n, k, a, b):
	var canopy = k not in ["jars", "baskets", "incense", "hats", "conical", "lacquer"]
	block(n, 0, .19, 0, 1.17, .38, .56, WOOD)
	block(n, 0, .41, 0, 1.27, .07, .63, STRAW)
	if canopy:
		for x in [-.53, .53]:
			block(n, x, .68, -.21, .058, 1.19, .055, WOOD)
		for j in 7:
			var x = (j - 3) * .19
			var c = a if j % 2 else IVORY
			block(n, x, 1.17, 0, .19, .06, .91, c).rotation.x = .21
			block(n, x, 1.02, .43, .19, .14, .046, c)
	for i in 3:
		var x = (i - 1) * .39
		var c = [a, b, CLAY][i]
		match k:
			"hats", "conical":
				drum_shape(n, x, .48, 0, .211, .211, .06, STRAW)
				drum_shape(n, x, .61, 0, .154, .012 if k == "conical" else .125, .23, IVORY)
				drum_shape(n, x, .56, 0, .145, .145, .045, c)
			"jars", "incense":
				oval(n, x, .61, 0, .37, .44, .37, WOOD)
				drum_shape(n, x, .81, 0, .13, .161, .11, c)
				if k == "incense":
					for j in [-1, 0, 1]:
						block(n, x + j * .055, 1, 0, .019, .49, .019, CLAY).rotation.z = -j * .24
			"baskets", "lacquer":
				for j in 4:
					drum_shape(
						n,
						x,
						.48 + j * .081,
						0,
						.12 + j * .016,
						.14 + j * .016,
						.09,
						c if j % 2 else STRAW
					)
			"coffee", "tea", "cafe":
				drum_shape(n, x, .55, 0, .119, .144, .23, IVORY)
				drum_shape(n, x, .666, 0, .13, .13, .018, LEAF if k == "tea" else WOOD)
				oval(n, x + .13, .57, 0, .127, .136, .069, IVORY)
			"spices", "stall", "cacao", "peppers":
				drum_shape(n, x, .49, 0, .13, .19, .1, IVORY)
				drum_shape(
					n, x, .65, 0, .18, .025, .23, WOOD if k == "cacao" else [CLAY, GOLD, LEAF][i]
				)
			"waffles", "books", "soap", "copper":
				for j in 3:
					block(n, x, .49 + j * .083, 0, .34, .076, .37, STRAW if k == "waffles" else c)
			"pretzel":
				for side in [-1, 1]:
					oval(n, x + .074 * side, .645, 0, .204, .26, .095, STRAW)
					oval(n, x + .074 * side, .65, 0, .088, .136, .11, WOOD)
					block(n, x, .574, .055, .042, .274, .044, STRAW).rotation.z = side * .88
			"pearls", "amber", "fish", "pierogi", "shells":
				for j in 3:
					oval(
						n,
						x,
						.51,
						j * .15 - .15,
						.31 if k != "pearls" else .125,
						.13,
						.14,
						{"amber": GOLD, "fish": "77c7d9"}.get(k, IVORY)
					)
			_:
				assert(false, "Unknown cultural model " + k)
