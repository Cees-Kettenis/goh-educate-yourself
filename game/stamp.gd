extends Control
## A small two-colour travel stamp. Use the silhouette of each destination.
var country: int
var collected: bool
var ink: Color
var golden = false
const PAPER = Color("fff6de")


func _draw():
	ink = (
		[Color("087e73"), Color("c23755"), Color("bb521d"), Color("2262ae")][country % 4]
		if collected
		else Color("a5adac")
	)
	if golden:
		ink = Color("b4740a")
	draw_set_transform(size * 0.5, -0.12, Vector2.ONE * size.x / 100.)
	draw_circle(Vector2.ZERO, 47, ink, true, -1, true)
	draw_circle(Vector2.ZERO, 43, PAPER, false, 2, true)
	for i in 36:
		draw_circle(Vector2.RIGHT.rotated(i * TAU / 36) * 39, 0.92, PAPER)
	if country >= 4:
		var code = preload("res://game/destinations.gd").all[country].code
		draw_string(
			preload("res://art/Fredoka.ttf"),
			Vector2(-35, 12),
			code,
			HORIZONTAL_ALIGNMENT_CENTER,
			70,
			35,
			PAPER
		)
		return
	match country:
		0:
			for d in [-1, 1]:
				for i in 6:
					var w = 17 - i * 1.58
					rect(12 * d - w / 2, 14 - i * 6, w, 5)
				line(12 * d, -25, 12 * d, -15, 2)
			rect(-8, -1, 16, 4)
		1:
			draw_circle(Vector2(10, -11), 11, PAPER)
			draw_colored_polygon(
				PackedVector2Array(
					[Vector2(-31, 16), Vector2(-10, -12), Vector2(0, -12), Vector2(26, 16)]
				),
				PAPER
			)
			line(-12, -3, -6, 0, 3, ink)
			line(-6, 0, 1, -4, 3, ink)
		2:
			for i in 3:
				var x = i * 13 - 17
				var h = i * 6 - 22
				draw_colored_polygon(
					PackedVector2Array(
						[
							Vector2(x, 11),
							Vector2(x - 10, h),
							Vector2(x + 12, h + 11),
							Vector2(x + 8, 11)
						]
					),
					PAPER
				)
			rect(-26, 14, 52, 4)
		3:
			draw_colored_polygon(
				PackedVector2Array(
					[Vector2(-12, 23), Vector2(-6, -7), Vector2(6, -7), Vector2(12, 23)]
				),
				PAPER
			)
			for d in [-1, 1]:
				line(-19, -5 + 19 * d, 19, -5 - 19 * d, 6)
			draw_circle(Vector2(0, -5), 4, ink)
			rect(-3, 14, 6, 10, ink)


func rect(x, y, w, h, c = PAPER):
	draw_rect(Rect2(x, y, w, h), c)


func line(x, y, u, v, w, c = PAPER):
	draw_line(Vector2(x, y), Vector2(u, v), c, w, true)
