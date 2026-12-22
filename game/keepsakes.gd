extends "res://game/vistas.gd"
## The collection and awards screens are built from the same save and models.
const Race = preload("res://game/race.gd")
const Globe = preload("res://game/globe.gd")
var g


func stage(game, panel, rect, height, tilt):
	g = game
	var view = SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.size = Vector2i(rect.size * 1.4)
	view.msaa_3d = Viewport.MSAA_2X
	panel.add_child(view)
	view.add_child(self)
	var cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.rotation_degrees.x = tilt
	cam.size = height
	cam.position = cam.basis.z * 17 + Vector3.UP * height * .31
	add_child(cam)
	for d in [-1, 1]:
		var light = DirectionalLight3D.new()
		light.rotation_degrees = Vector3(-44, 49 * d, 0)
		light.light_energy = .8 if d < 0 else .39
		light.light_color = Color("fff1dc") if d < 0 else Color("daeeff")
		add_child(light)
	var picture = TextureRect.new()
	picture.texture = view.get_texture()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.position = rect.position
	picture.size = rect.size
	panel.add_child(picture)


func room(game):
	game.dismiss()
	game.wipe("room")
	stage(game, game.ui, Rect2(0, 0, 1440, 810), 8.1, -14.)
	var profile = g.tour.profile
	var won = g.tour.souvenir_order()
	# Floorboards and a lapis wall with painted panelling.
	box(self, Vector3(0, 3.8, -2.48), Vector3(17, 8, .2), "397e88")
	for i in 24:
		box(self, Vector3(i * .65 - 7.47, .84, -2.31), Vector3(.64, 1.68, .12), "206373", .02)
	for y in [.12, 1.65]:
		box(self, Vector3(0, y, -2.2), Vector3(16, .16, .17), "ffd697")
	for i in 17:
		box(
			self,
			Vector3(0, -.11, i * .63 - 2.1),
			Vector3(17, .22, .63),
			["e8a766", "f6bb78", "eeb06b"][i % 3],
			.028
		)
	for i in 3:
		var rug = cone(
			self,
			Vector3(0, .015 + i * .022, 1.75),
			2.31 - .14 * i,
			2.31 - .14 * i,
			.023,
			["c45339", "ffdd95", "ed7751"][i],
			64
		)
		rug.scale.x = 1.41
	for i in 22:
		var a = TAU * i / 22.
		var stitch = box(
			self,
			Vector3(2.62 * cos(a), .074, 1.75 + 1.83 * sin(a)),
			Vector3(.15, .018, .15),
			"ffda84"
		)
		stitch.rotation.y = PI / 4.
	wall_map(won)
	cabinet(won)
	wardrobe()
	var pet = animal(self, profile.avatar)
	outfit(pet, profile.gear, profile.look)
	pet.position = Vector3(0, .1, 1.8)
	pet.greeting = true
	if g.world.reduced_motion:
		pet._process(0.)
		pet.set_process(false)
	pet.scale = Vector3.ONE * 1.22
	plant(-2.85, -1.)
	plant(3.14, -1.)
	# Postmarked travel trunk with brass straps.
	var trunk = group(self, Vector3(-2.66, .5, 2.4))
	trunk.rotation.y = .37
	box(trunk, Vector3.ZERO, Vector3(1.52, 1., .66), "914628", .14)
	for x in [-.5, .5]:
		box(trunk, Vector3(x, 0, 0), Vector3(.113, 1.025, .69), "ffbb50")
		box(trunk, Vector3(x, .2, .362), Vector3(.18, .18, .05), "ffda79")
	box(trunk, Vector3.UP * .57, Vector3(.5, .16, .12), "522839")
	for i in mini(won.size(), 3):
		var id = g.tour.codes.find(won[-1 - i])
		var tag = group(trunk, Vector3(.08 - .22 * i, .04 - .16 * i, .34 + .02 * i))
		tag.rotation.z = .26 if i % 2 else -.23
		tag.scale = Vector3.ONE * .28
		flagpole(tag, id)
	var ui = g.ui
	g.btn(ui, "Back", 42, 35, 142, 55, g.travel.collection, g.INK, 22, g.PAPER)
	var signpost = g.frame(ui, g.INK, 516, 28, 408, 64, 29, 6)
	g.txt(signpost, "My travel room", 0, 0, 408, 64, 33, g.PAPER)
	g.btn(ui, "World Tour", 1192, 35, 205, 55, g.travel.open, g.GOLD, 22)
	g.btn(ui, "Souvenirs", 93, 602, 241, 54, g.travel.collection, g.PAPER, 22)
	g.btn(ui, "Wardrobe", 1113, 602, 235, 54, g.wardrobe.open, g.PAPER, 22)
	g.btn(ui, "Postcards", 584, 702, 272, 62, album, g.GOLD, 25)
	if profile.cups:
		g.btn(ui, "Trophy case", 93, 296, 241, 50, g.travel.medal_case, g.GOLD, 21)


func plant(x, z):
	var pot = group(self, Vector3(x, 0, z))
	cone(pot, Vector3.UP * .33, .28, .39, .64, "dc6840")
	cone(pot, Vector3.UP * .6, .43, .43, .13, "ffce74")
	for i in 7:
		var a = TAU * i / 7
		var leaf = ball(
			pot,
			Vector3(.23 * sin(a), .99 + .14 * cos(a * 3), .24 * cos(a)),
			Vector3(.33, 1.06, .19),
			"43b77b" if i % 2 else "86cb55"
		)
		leaf.rotation = Vector3(.54, a, 0)


func wall_map(won):
	box(self, Vector3(0, 3.86, -2.19), Vector3(6.24, 3.36, .22), "743f2c")
	box(self, Vector3(0, 3.86, -2.04), Vector3(6.07, 3.18, .12), "ffe8aa")
	var card = QuadMesh.new()
	card.size = Vector2(5.86, 2.94)
	var map = paint(self, card, Vector3(0, 3.86, -1.97), "ffffff")
	var palette = Image.create_empty(256, 1, false, Image.FORMAT_RGB8)
	palette.fill(Color("f7d595"))
	palette.set_pixel(0, 0, Color("83d5d3"))
	for code in won:
		palette.set_pixel(1 + g.tour.codes.find(code), 0, Color("148465"))
		var location = Globe.centres[code]
		ball(
			self,
			Vector3(5.86 * location[0] / 360., 3.86 + 2.94 * location[1] / 180., -1.9),
			Vector3.ONE * .081,
			"f45937"
		)
	var mat = ShaderMaterial.new()
	mat.shader = preload("res://art/wall_map.gdshader")
	mat.set_shader_parameter("borders", Globe.IDs)
	mat.set_shader_parameter("pins", ImageTexture.create_from_image(palette))
	map.material_override = mat


func cabinet(won):
	var shelf = group(self, Vector3(-5.03, 0, -1.12))
	box(shelf, Vector3(0, 2.26, -.62), Vector3(3.48, 4.55, .23), "863d29")
	for d in [-1, 1]:
		box(shelf, Vector3(1.69 * d, 2.32, 0), Vector3(.21, 4.6, 1.5), "be6234")
	for i in 4:
		box(shelf, Vector3(0, .32 + 1.42 * i, 0), Vector3(3.68, .18, 1.52), "ffbc68")
	for i in mini(4, won.size()):
		var id = g.tour.codes.find(won[-1 - i])
		var item = group(shelf, Vector3((i % 2 - .5) * 1.57, .45 + 1.42 * (i / 2), 0))
		item.scale = Vector3.ONE * .325
		cone(item, Vector3.ZERO, 2., 1.94, .28, "f9b53e")
		if id < 4:
			g.world.landmark(item, Vector3.LEFT * .31, id, .52)
		else:
			monument(
				item, {"style": Destinations.all[id], "theme": int(Destinations.all[id].theme)}
			)
		flagpole(group(item, Vector3(.86, 0, .41)), id)
	var cups = g.tour.profile.cups.keys()
	for i in mini(3, cups.size()):
		var item = group(shelf, Vector3((i - 1) * 1.06, 3.29, 0))
		item.scale = Vector3.ONE * .31
		trophy(item, g.tour.chapters.find(cups[-1 - i]))
	for i in 6:
		box(
			shelf,
			Vector3(-1.19 + .23 * i, 4.96, 0),
			Vector3(.212, .65 + .08 * (i % 3), .78),
			Race.COLORS[i % 4]
		)


func wardrobe():
	var closet = group(self, Vector3(5.04, 0, -1.04))
	box(closet, Vector3(0, 2.35, 0), Vector3(3.11, 4.7, 1.59), "95452d", .13)
	for d in [-1, 1]:
		box(closet, Vector3(.755 * d, 2.42, .82), Vector3(1.464, 4.25, .13), "e8944f")
		box(closet, Vector3(.755 * d, 2.5, .91), Vector3(1.23, 3.78, .08), "ffb96a")
		ball(closet, Vector3(.24 * d, 2.14, 1.06), Vector3.ONE * .22, "924326")
	box(closet, Vector3.UP * 4.68, Vector3(3.41, .25, 1.86), "ffc571")
	var brim = group(closet, Vector3(.31, 4.84, .1))
	cone(brim, Vector3.ZERO, .93, .91, .1, "fdd064")
	cone(brim, Vector3.UP * .21, .58, .47, .46, "f1ac45")
	cone(brim, Vector3.UP * .12, .59, .56, .13, "cf5531")


func album(page = 0):
	var entries = []
	for country in (
		g.passport.get_section_keys("postcards") if g.passport.has_section("postcards") else []
	):
		for fact in g.passport.get_value("postcards", country):
			entries.append([country, fact])
	var p = g.dialog(820, 483)
	g.txt(p, "Travel postcards", 30, 24, 485, 60, 37, g.INK, 0)
	g.btn(p, "Close", 631, 29, 150, 52, g.dismiss, g.SKY, 22)
	if not entries:
		g.txt(
			p,
			"The postcards you see on the board will appear here.",
			62,
			160,
			696,
			120,
			27,
			g.BLUE,
			1,
			true
		)
		return
	var entry = entries[page]
	var id = Race.COUNTRIES.find(entry[0])
	var photo = g.frame(p, g.SKY, 31, 113, 311, 238, 12)
	g.travel.souvenir(photo, id, 11, 23, 1.15)
	g.animated_pet(
		photo,
		g.tour.profile.avatar,
		Pet.Mood.HAPPY,
		false,
		Vector2(169, 106),
		.40,
		g.tour.profile.gear,
		g.tour.profile.look
	)
	g.flag(p, id, 374, 119, 58)
	g.txt(p, entry[0], 449, 107, 335, 72, 26, g.INK, 0, true)
	g.txt(p, entry[1], 375, 190, 408, 155, 23, g.BLUE, 0, true)
	g.btn(p, "<", 215, 389, 91, 55, album.bind(posmod(page - 1, entries.size())), g.SKY)
	g.txt(p, "%d / %d" % [page + 1, entries.size()], 314, 389, 192, 55, 23)
	g.btn(p, ">", 514, 389, 91, 55, album.bind((page + 1) % entries.size()), g.GOLD)


func podium(game, panel, region):
	stage(game, panel, Rect2(56, 104, 614, 222), 4.45, -8.)
	var players = game.s.players.duplicate()
	var hero = players.pop_at(game.s.turn)
	players.sort_custom(
		func(a, b): return a.pos > b.pos or (a.pos == b.pos and a.points > b.points)
	)
	players.push_front(hero)
	for i in players.size():
		var h = [.72, .44, .27][i]
		var base = group(self, Vector3([0., -2.34, 2.34][i], 0., 0.))
		box(base, Vector3.UP * h * .5, Vector3(2.15, h, 1.24), ["ffb324", "99bbcc", "d57442"][i])
		box(base, Vector3.UP * h, Vector3(2.24, .11, 1.32), "fff0b6")
		var p = players[i]
		var pet = animal(base, p.avatar)
		outfit(pet, p.get("gear", 0), p.get("look", []))
		pet.scale = Vector3.ONE * .84
		pet.position.y = h + .05
		pet.pose(Pet.Mood.HAPPY if i == 0 else Pet.Mood.IDLE, false)
		if i == 0:
			var cup = group(pet.body, Vector3(0, .1, .97))
			cup.scale = Vector3.ONE * .34
			trophy(cup, region)
			if g.world.reduced_motion:
				cup.position = Vector3(0, 1.46, .85)
				pet.champion = true
				pet.elapsed = 1.3
				pet._process(0.)
				pet.set_process(false)
				continue
			var lift = cup.create_tween().set_trans(Tween.TRANS_SINE)
			lift.tween_interval(.32)
			lift.tween_property(cup, "position", Vector3(0, 1.46, .85), .68)
			pet.champion = true
		else:
			pet.greeting = true
			pet.rotation.y = .41 if i == 1 else -.41
		if g.world.reduced_motion:
			pet.set_process(false)
			continue
		var rise = base.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		rise.tween_property(base, "position:y", 0., .62).from(-3.).set_delay(
			.11 * (players.size() - i - 1)
		)
