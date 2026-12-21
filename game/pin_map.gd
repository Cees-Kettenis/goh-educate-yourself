extends Control
## Project the question markers onto the same coastlines as the playing board.
const FONT = preload("res://art/Fredoka.ttf")
var coast
var locations
var options
var factor


func point(v):
	return size / 2 + Vector2(v[0], v[1]) * factor


func configure(atlas, s):
	mouse_filter = MOUSE_FILTER_IGNORE
	coast = atlas.coasts[3]
	locations = s.map
	options = s.options
	factor = [15, 12, 10, 11][s.country]


func _draw():
	draw_rect(Rect2(Vector2.ZERO, size), Color("a4e2ea"))
	for polygon in coast:
		var verts = PackedVector2Array()
		for v in polygon:
			verts.append(point(v))
		if verts.size() > 2:
			draw_colored_polygon(verts, Color("58a466"))
	var pin = point(locations[0])
	var used = [pin]
	for city in locations[1]:
		var center = point(locations[1][city])
		var label = "ABCD"[options.find(city)] if city in options else "X"
		var mark = center
		# Separate markers if the projection crowds two nearby cities.
		for j in 12:
			var blocked = false
			for other in used:
				if other.distance_to(mark) < 19:
					blocked = true
			if not blocked:
				break
			mark = (center + Vector2.from_angle(j * 2.4) * (19 + j)).clamp(
				Vector2(11, 11), size - Vector2(11, 11)
			)
		used.append(mark)
		draw_line(center, mark, Color("14284a"), 2)
		draw_circle(center, 3, Color("14284a"))
		draw_circle(mark, 10, Color("14284a"))
		draw_string(FONT, mark + Vector2(-5, 5), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
	draw_circle(pin, 7, Color.WHITE)
	draw_circle(pin, 5, Color("ea293a"))
