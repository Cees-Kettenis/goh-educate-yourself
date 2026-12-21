extends Control
## The coast of the board in a fixed north-up projection.
const Atlas = preload("res://game/atlas.gd")
var shapes = []


func setup(parent, country, rect):
	parent.add_child(self)
	mouse_filter = MOUSE_FILTER_IGNORE
	position = rect.position
	size = rect.size
	var bounds = Rect2()
	for loop in Atlas.new(country).coasts[3]:
		var vertices = PackedVector2Array()
		for v in loop:
			var point = Vector2(v[0], v[1])
			bounds = bounds.expand(point)
			vertices.append(point)
		if vertices.size() > 2:
			shapes.append(vertices)
	var scale_factor = minf(size.x / bounds.size.x, size.y / bounds.size.y)
	for polygon in shapes:
		for i in polygon.size():
			polygon[i] = (polygon[i] - bounds.get_center()) * scale_factor + size * .5


func _draw():
	for polygon in shapes:
		if Geometry2D.triangulate_polygon(polygon).size():
			draw_colored_polygon(polygon, Color("116483"))
		draw_polyline(polygon, Color("124b67"), 1.25, true)
