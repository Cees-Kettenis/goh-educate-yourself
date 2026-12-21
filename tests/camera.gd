extends SceneTree
const Race = preload("res://game/race.gd")
const World = preload("res://game/world.gd")


func _initialize():
	run.call_deferred()


func run():
	var world = World.new()
	root.add_child(world)
	for country in Race.COUNTRIES.size():
		for length in Race.LENGTHS:
			var race = Race.new()
			race.add(1)
			race.add(1)
			var s = race.s
			s.country = country
			s.length = length
			race.start()
			for result in [6, 2]:
				race.act(1, "opening_roll", 0, false)
				s.die = result
				race.finish_opening_roll()
			s.players[1].pos = length - 1
			world.board(s)
			await world.camera_move.finished
			assert(world.following and is_equal_approx(world.cam.size, World.FOLLOW_WIDTH))
			assert(world.camera_center.is_equal_approx(world.follow_target()))
			world.zoom(10)
			await world.camera_move.finished
			assert(is_equal_approx(world.cam.size, World.MIN_WIDTH))
			# Test a moving target and then a handoff across the map.
			race.move(4, "bonus")
			world.move(s)
			await world.movement.finished
			await create_timer(0.55).timeout
			assert(world.pawns[0].position.is_equal_approx(world.spots[4]))
			assert(world.camera_center.distance_to(world.follow_target()) < 0.06)
			race.landed()
			world.place(s)
			await world.camera_move.finished
			assert(world.focus == 1 and world.camera_center.is_equal_approx(world.follow_target()))
			race.move(1, "moving")
			race.landed()
			world.place(s)
			race.resolve_answer(-1)
			race.finish_reveal()
			world.move(s)
			await create_timer(Race.SETBACK_SPIN + 0.1).timeout
			assert(world.dice.get_child_count() == 2)
			assert(world.pawns[1].position.is_equal_approx(world.spots[length]))
			await world.movement.finished
			assert(
				world.pawns[1].position.is_equal_approx(
					world.spots[length - (s.setback_dice[0] + s.setback_dice[1])]
				)
			)
			world.toggle_view()
			await world.camera_move.finished
			race.landed()
			world.place(s)
			assert(not world.following and is_equal_approx(world.cam.size, world.overview_width))
			assert(world.camera_center.is_zero_approx())
			world.zoom(2, Vector2(0.75, 0.5))
			await world.camera_move.finished
			assert(world.camera_center.x > 0 and world.cam.size < world.overview_width)
			var before = world.camera_center
			world.drag_map(Vector2(0.1, 0.1))
			assert(before != world.camera_center)
			world.toggle_view()
			await world.camera_move.finished
			assert(world.focus == 0 and world.camera_center.is_equal_approx(world.follow_target()))
			assert(is_equal_approx(world.cam.size, World.MIN_WIDTH))
			print(Race.COUNTRIES[country], " ", length, " spaces passed")
	quit()
