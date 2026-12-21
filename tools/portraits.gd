extends SceneTree
## Render the player picker from the same models as the board using a graphical Godot process.
const Race = preload("res://game/race.gd")
const Toys = preload("res://game/toys.gd")
const SIZE = 320


func _initialize():
	render.call_deferred()


func render():
	var view = Toys.portrait_view(SIZE)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var toys = Toys.new()
	view.add_child(toys)
	var atlas = Image.create_empty(SIZE * Race.NAMES.size(), SIZE, false, Image.FORMAT_RGBA8)
	for i in Race.NAMES.size():
		var pet = toys.portrait_model(toys, i)
		await RenderingServer.frame_post_draw
		atlas.blit_rect(
			view.get_texture().get_image(), Rect2i(0, 0, SIZE, SIZE), Vector2i(i * SIZE, 0)
		)
		pet.free()
	var result = atlas.save_png("res://art/portraits.png")
	quit(0 if result == OK else 1)
