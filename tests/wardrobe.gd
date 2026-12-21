extends SceneTree
const Tour = preload("res://game/tour.gd")
const Race = preload("res://game/race.gd")
const Pet = preload("res://game/pet.gd")
const Toys = preload("res://game/toys.gd")
const Clothes = preload("res://game/clothes.gd")


func _initialize():
	run.call_deferred()


func run():
	var t = Tour.new("")
	assert(Clothes.catalog.size() == 197)
	assert(Race.NAMES[Pet.Kind.CORGI] == "Jia Ren")
	assert(not t.save_traveller(["NL", "ID", "MY"], 1, "Cees"))
	assert(not Clothes.valid([1, 2, 3]) and not Clothes.valid(["NL", "XX", ""]))
	assert(not Clothes.valid(["NL", "ID"]))
	test_rewards()
	var toys = Toys.new()
	root.add_child(toys)
	if DisplayServer.get_name() != "headless":
		await check_previews(toys)
	for code in t.codes:
		var d = Clothes.catalog[code]
		assert(d.names.size() == 3 and d.pattern in Clothes.PATTERNS)
		assert(d.colors.size() == 3 and d.colors.all(func(c): return Color.html_is_valid(c)))
		for slot in 3:
			assert(not Clothes.name_of(code, slot).is_empty())
		for kind in Race.NAMES.size():
			var p = toys.animal(toys, kind)
			toys.outfit(p, 0, [code, code, code])
			assert(p.headwear and p.headwear.visible)
			assert(p.hem and not p.torso.visible)
			if code == "TH":
				var upper = p.feet[0].get_child(-1).get_child(1)
				assert(upper.material_override.albedo_color.is_equal_approx(Color("f6b227")))
			p.pose(Pet.Mood.SAD, true)
			assert(p.cap.visible and not p.headwear.visible)
			p.pose(Pet.Mood.THINKING, false)
			p._process(.14)
			assert(not p.cap.visible and p.headwear.visible)
			p.pose(Pet.Mood.HAPPY, false)
			p.travel = 1
			p.distance_steps = .55
			p._process(.23)
			assert(p.headwear.global_transform.is_finite())
			assert(p.hem.is_visible_in_tree() and p.hem.global_transform.is_finite())
			assert(p.core.basis.y.normalized().dot(Vector3.BACK) > .9)
			assert(p.core.scale.y > 1.0 and p.hem.scale.y > .4)
			p.stop_running()
			p._process(.01)
			assert(p.core.transform.is_equal_approx(Transform3D.IDENTITY))
			assert(is_equal_approx(p.hem.scale.y, .22))
			for foot in p.feet:
				assert(foot.get_child(-1).get_child_count() >= 3)
				assert(foot.get_child(-1).global_transform.is_finite())
			p.free()
		await process_frame
	print(
		"Checked all 197 sets on 10 animals in motion, in question poses and with the penalty cap."
	)
	quit()


func check_previews(toys):
	var clothes = Clothes.new(toys)
	var seen = {}
	for code in Clothes.catalog:
		var views = []
		for slot in 3:
			var view = Toys.portrait_view(128)
			root.add_child(view)
			clothes.display_piece(view, code, slot, false)
			views.append(view)
		await process_frame
		await RenderingServer.frame_post_draw
		for slot in 3:
			var image = views[slot].get_texture().get_image()
			var item = "%s %s" % [code, Clothes.name_of(code, slot)]
			var rect = image.get_used_rect()
			assert(rect.has_area() and Rect2i(1, 1, 126, 126).encloses(rect), item)
			var pixels = image.get_data()
			assert(not seen.has(pixels), "%s looks identical to %s" % [item, seen.get(pixels)])
			seen[pixels] = item
			views[slot].free()
	print("Checked ", seen.size(), " unique wardrobe previews.")


func test_rewards():
	var path = "user://outfit-test-%d.cfg" % OS.get_process_id()
	var t = Tour.new(path)
	var first = Race.new()
	assert(t.start(first, "MY"))
	first.player().total = 10
	first.player().right = 6
	first.s.phase = "over"
	t.finish(first.s)
	assert(t.summary.rewards == [0, 1])
	assert(t.can_wear(["MY", "MY", ""]) and not t.can_wear(["", "", "MY"]))
	var second = Race.new()
	assert(t.start(second, "MY"))
	second.s.phase = "over"
	second.player().total = 10
	second.player().right = 5
	second.s.tour.best_streak = 3
	t.finish(second.s)
	assert(t.summary.rewards == [2] and t.can_wear(["MY", "MY", "MY"]))
	var third = Race.new()
	assert(t.start(third, "MY"))
	third.s.phase = "over"
	third.player().total = 10
	third.player().right = 10
	t.finish(third.s)
	assert(not t.summary.rewards)
	t.profile.records.NL = {"stars": [true, false, false]}
	t.profile.records.ID = {"stars": [true, true, false]}
	assert(t.save_traveller(["NL", "ID", "MY"], 1, "Pandan"))
	var saved = Tour.new(path)
	assert(saved.profile.look == ["NL", "ID", "MY"] and saved.profile.nickname == "Pandan")
	var next = Race.new()
	assert(saved.start(next, "MY"))
	assert(next.player().avatar == 1 and next.player().look == saved.profile.look)
	for suffix in ["", ".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
