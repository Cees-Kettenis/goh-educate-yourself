extends SceneTree
const Toys = preload("res://game/toys.gd")
const Race = preload("res://game/race.gd")
const Pet = preload("res://game/pet.gd")


func _initialize():
	run.call_deferred()


func run():
	var toys = Toys.new()
	root.add_child(toys)
	assert(Race.CAST.size() == 6 and Race.CAST.all(func(id): return id < Pet.GAITS.size()))
	for k in Race.CAST:
		var pet = toys.animal(toys, k)
		pet.set_process(false)
		pet.pose(Pet.Mood.IDLE, true)
		var max_spread = 0.0
		var max_height = 0.0
		for frame in 120:
			pet.bearing = TAU * frame / 120
			pet.distance_steps = frame / 18.0
			pet.travel = minf(1.0, minf(frame, 119 - frame) / 8.0)
			pet._process(1.0 / 60)
			assert(pet.cap.visible and pet.cap.global_transform.is_finite())
			assert(pet.body.transform.is_finite())
			for part in pet.legs + pet.arms + pet.feet:
				assert(part.transform.is_finite() and part.scale.y > 0)
			if pet.travel == 1:
				var left = pet.feet[0].position
				var right = pet.feet[1].position
				max_spread = maxf(max_spread, absf(left.z - right.z))
				max_height = maxf(max_height, pet.body.position.y)
		if k == Pet.Kind.BEAR:
			assert(max_spread > 0.9)
		if k == Pet.Kind.HORSE:
			assert(max_spread < 0.7 and max_height > 1.0)
		if k == Pet.Kind.KOALA:
			assert(Race.NAMES[k] == "Anne" and Race.SPECIES[k] == "Koala")
			assert(pet.ears.size() == 2 and not pet.tail)
			assert(max_height > 0.74 and 0.1 < max_spread and max_spread < 0.4)
		if k == Pet.Kind.BIRD:
			assert(max_height > 1.3)
		pet.stop_running()
		pet.pose(Pet.Mood.THINKING, true)
		pet._process(0.01)
		assert(pet.chin_paw.visible and pet.cap.visible)
		assert(pet.legs.all(func(part): return not part.visible))
		assert(pet.body.rotation.y < 0.3 and pet.core.scale == Vector3.ONE)
		pet.free()
	print("Verified all six characters in motion and on return to the question pose.")
	quit()
