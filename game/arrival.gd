extends RefCounted
const Race = preload("res://game/race.gd")
const Pet = preload("res://game/pet.gd")


static func intro(g):
	if g.ui.has_node("Arrival"):
		g.ui.get_node("Arrival").free()
	var stage = g.frame(g.ui, g.INK, 0, 0, 1440, 810, 0)
	stage.name = "Arrival"
	g.txt(stage, "GOH", 0, 47, 1440, 167, 146, g.GOLD)
	g.txt(stage, "Educate Yourself", 0, 201, 1440, 100, 81, g.PAPER)
	g.frame(stage, g.SKY, 0, 615, 1440, 195, 0)
	var end = func():
		if not stage.is_queued_for_deletion():
			stage.hide()
			stage.queue_free()
			g.preferences.config.set_value("options", "arrived", true)
			g.preferences.save()
	g.btn(stage, "Skip", 1254, 709, 142, 54, end, g.INK, 24, g.PAPER)
	var music = AudioStreamPlayer.new()
	stage.add_child(music)
	music.bus = "Music"
	music.stream = preload("res://art/audio/arrival.wav")
	music.volume_db = -9
	if g.audio.enabled and g.audio.music_on:
		music.play()
	for i in Race.CAST.size():
		var x = 145 + i * 192
		var group = Control.new()
		stage.add_child(group)
		group.position = Vector2(x, 371)
		g.frame(group, Color("17365055"), 18, 225, 158, 28, 14)
		var pet = g.animated_pet(group, Race.CAST[i], Pet.Mood.IDLE, false, Vector2(-14, -9), .74)
		pet.greeting = true
		var bag = g.world.group(pet, Vector3(.7, .27, .41))
		g.world.box(bag, Vector3.UP * .26, Vector3(.22, .16, .09), "714433", .04)
		g.world.box(bag, Vector3.ZERO, Vector3(.6, .48, .32), "cc6336", .06)
		for d in [-1, 1]:
			g.world.box(bag, Vector3.RIGHT * d * .16, Vector3(.065, .49, .33), "ffd065", .02)
		g.txt(group, Race.NAMES[Race.CAST[i]], -3, 262, 200, 48, 25)
		if g.world.reduced_motion:
			continue
		var fly = group.create_tween()
		group.position.x += 1440
		fly.tween_interval(.14 * i)
		(
			fly
			. tween_property(group, "position:x", float(x), .72)
			. set_trans(Tween.TRANS_CUBIC)
			. set_ease(Tween.EASE_OUT)
		)
		fly.tween_callback(pet.pose.bind(Pet.Mood.HAPPY, false))
	var fade = stage.create_tween()
	fade.tween_interval(2.75)
	fade.tween_property(stage, "modulate:a", 0., .33)
	fade.tween_callback(end)


static func passport(g):
	var profile = g.tour.profile
	var p = g.dialog(852, 506)
	g.txt(p, "Traveller passport", 33, 20, 626, 62, 38, g.INK, 0)
	g.btn(p, "Back", 672, 24, 145, 50, g.dismiss, g.SKY, 22)
	var photo = g.frame(p, g.SKY, 33, 104, 329, 364, 27)
	var name = LineEdit.new()
	p.add_child(name)
	name.position = Vector2(400, 170)
	name.size = Vector2(411, 58)
	name.max_length = 12
	name.text = profile.nickname
	for color in ["font_color", "caret_color", "font_placeholder_color"]:
		name.add_theme_color_override(color, g.BLUE)
	for state in ["normal", "focus"]:
		var style = g.style(Color.WHITE, 16, 0, 2, g.BLUE if state == "focus" else g.SKY)
		style.content_margin_left = 15
		name.add_theme_stylebox_override(state, style)
	name.add_theme_font_override("font", g.FONT)
	name.add_theme_font_size_override("font_size", 25)
	g.txt(p, "Name on passport", 400, 115, 409, 47, 24, g.BLUE, 0)
	var pick = [Race.CAST.find(profile.avatar)]
	var choose = func(delta):
		pick[0] = posmod(pick[0] + delta, Race.CAST.size())
		var avatar = Race.CAST[pick[0]]
		for child in photo.get_children():
			child.queue_free()
		g.animated_pet(photo, avatar, Pet.Mood.IDLE, false, Vector2(25, -2), .9, profile.gear, profile.look).greeting = true
		g.txt(photo, Race.NAMES[avatar], 63, 286, 204, 57, 25)
		name.placeholder_text = Race.NAMES[avatar]
	choose.call(0)
	g.btn(p, "<", 49, 393, 54, 54, choose.bind(-1), g.INK, 24, g.PAPER)
	g.btn(p, ">", 292, 393, 54, 54, choose.bind(1), g.INK, 24, g.PAPER)
	g.txt(
		p,
		"Start anywhere. Win a race to stamp your passport and open nearby stops.",
		400,
		246,
		402,
		114,
		22,
		g.BLUE,
		0,
		true
	)
	g.btn(
		p,
		"Issue passport",
		400,
		391,
		411,
		64,
		func():
			profile.passport_ready = true
			g.tour.save_traveller(profile.look, Race.CAST[pick[0]], name.text)
			g.net.traveller(profile)
			g.dismiss()
			g.travel.draw_ticket(),
		g.GOLD,
		25
	)


static func victory_passport(g, dim, complete):
	var left = g.frame(dim, g.PAPER, 19, 264, 158, 216, 14, 6)
	var right = g.frame(dim, g.PAPER, 177, 264, 158, 216, 14, 6)
	g.frame(right, Color("dfc790"), 0, 6, 5, 204, 2)
	g.txt(left, "PASSPORT", 0, 14, 158, 42, 21, g.BLUE)
	g.flag(left, g.s.country, 37, 66, 84)
	g.txt(left, Race.COUNTRIES[g.s.country], 8, 136, 142, 68, 17, g.INK, 1, true)
	g.txt(right, "First victory", 0, 14, 158, 42, 19, g.BLUE)
	var mark = g.seal(right, 15, 60, 128, true)
	mark.golden = complete
	if g.world.reduced_motion:
		return
	var cover = g.frame(dim, g.INK, 177, 264, 158, 216, 14, 6)
	g.txt(cover, "GOH", 0, 45, 158, 76, 47, g.GOLD)
	g.txt(cover, "PASSPORT", 0, 129, 158, 42, 21, g.GOLD)
	left.pivot_offset.x = 158
	left.scale.x = 0.
	mark.pivot_offset = mark.size / 2
	mark.scale = Vector2.ONE * 1.8
	mark.hide()
	var flip = dim.create_tween().set_trans(Tween.TRANS_SINE)
	flip.tween_property(cover, "scale:x", 0., .32).set_ease(Tween.EASE_IN).set_delay(.35)
	flip.tween_callback(cover.hide)
	flip.tween_property(left, "scale:x", 1., .32).set_ease(Tween.EASE_OUT)
	flip.tween_callback(mark.show)
	flip.tween_property(mark, "scale", Vector2.ONE, .24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
