extends RefCounted

const Ink = preload("res://scripts/world/ink.gd")


static func paint(canvas: CanvasItem, point: Vector2, item: Dictionary) -> void:
	var tint := Color("#" + str(item["color"]))
	var wood := Color("#926a53")
	match item["art"]:
		"bench":
			for x in [-18, 14]:
				Ink.box(canvas, Rect2(point + Vector2(x, -4), Vector2(4, 10)), wood, 2)
			Ink.box(canvas, Rect2(point + Vector2(-21, -16), Vector2(42, 10)), tint, 3, wood, 1)
			Ink.box(canvas, Rect2(point + Vector2(-21, -7), Vector2(42, 7)), tint.lightened(0.16), 3, wood, 1)
		"plant":
			for leaf in range(5):
				var tip := Vector2((leaf - 2) * 5, -17 - (2 - absi(leaf - 2)) * 4)
				canvas.draw_line(point, point + tip, tint.darkened(0.3), 1.5, true)
				Ink.ellipse(canvas, point + tip, Vector2(4, 5), tint.lightened(leaf * 0.045))
			Ink.box(canvas, Rect2(point + Vector2(-9, -5), Vector2(18, 12)), Color("#bc7c61"), 3, wood, 1)
		"bed":
			Ink.ellipse(canvas, point, Vector2(18, 8), tint.darkened(0.2))
			Ink.ellipse(canvas, point - Vector2(0, 4), Vector2(17, 8), tint)
			Ink.ellipse(canvas, point - Vector2(0, 5), Vector2(12, 5), tint.lightened(0.28))
		"lantern":
			Ink.ellipse(canvas, point - Vector2(0, 9), Vector2(24, 23), Color(tint, 0.24))
			Ink.box(canvas, Rect2(point + Vector2(-8, -21), Vector2(16, 25)), tint, 4, Ink.DARK, 2)
			Ink.ellipse(canvas, point - Vector2(0, 11), Vector2(3, 6), Ink.CREAM)
		"crate":
			Ink.box(canvas, Rect2(point + Vector2(-12, -13), Vector2(24, 18)), tint, 3, wood, 2)
			for x in [-6, 0, 6]:
				canvas.draw_line(point + Vector2(x, -10), point + Vector2(x, 2), tint.lightened(0.22), 1.4, true)
		"pumpkin":
			Ink.ellipse(canvas, point - Vector2(0, 6), Vector2(15, 11), tint.darkened(0.15))
			Ink.ellipse(canvas, point - Vector2(0, 6), Vector2(8, 11), tint.lightened(0.12))
			canvas.draw_line(point - Vector2(0, 16), point + Vector2(3, -22), wood, 2, true)
