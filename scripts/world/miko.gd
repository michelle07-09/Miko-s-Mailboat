extends RefCounted

const Ink = preload("res://scripts/world/ink.gd")
const FUR := Color("#f3a264")
const SHADOW := Color("#d77c4e")
const CHEEK := Color("#efac87")
const CAP := Color("#357186")


static func paint(canvas: CanvasItem, clock: float, mood: String) -> void:
	var blink := fposmod(clock, 4.7) < 0.16
	var sleep := mood == "sleeping"
	var gaze := -1.5 if mood == "looking" else 2.5
	var bounce := sin(clock * 4.4) * (3.0 if mood in ["playing", "catching", "celebrating"] else 1.0)
	var face := Vector2(0, bounce + (8 if sleep else 0))
	var tail := Vector2(sin(clock * 2.3) * 8.0, cos(clock * 2.3) * 6.0)
	Ink.stroke(canvas, Vector2.ZERO, [Vector2(-21, 15), Vector2(-46, 15), Vector2(-61, 4) + tail, Vector2(-61, -9) + tail], Ink.DARK, 16)
	Ink.stroke(canvas, Vector2.ZERO, [Vector2(-21, 15), Vector2(-46, 15), Vector2(-61, 4) + tail, Vector2(-61, -9) + tail], FUR, 12)
	Ink.ellipse(canvas, Vector2(-61, -10) + tail, Vector2(6, 8), Ink.CREAM)
	Ink.ellipse(canvas, Vector2(0, 13), Vector2(36, 33), Ink.DARK)
	Ink.ellipse(canvas, Vector2(0, 13), Vector2(33, 30), SHADOW)
	Ink.ellipse(canvas, Vector2(7, 14), Vector2(22, 27), Ink.CREAM)
	for side: int in [-1, 1]:
		var paw := Vector2(side * 19, 38)
		Ink.ellipse(canvas, paw, Vector2(14, 9), Ink.DARK)
		Ink.ellipse(canvas, paw - Vector2(0, 2), Vector2(12, 7), Ink.CREAM)
		Ink.shape(canvas, face, [Vector2(side * 12, -51), Vector2(side * 43, -67), Vector2(side * 43, -26)], FUR, Ink.DARK, 3.0)
		Ink.shape(canvas, face, [Vector2(side * 23, -49), Vector2(side * 38, -57), Vector2(side * 38, -32)], Color("#eca38e"))
	Ink.ellipse(canvas, face + Vector2(0, -25), Vector2(47, 34), Ink.DARK)
	Ink.ellipse(canvas, face + Vector2(0, -25), Vector2(44, 31), FUR)
	Ink.ellipse(canvas, face + Vector2(0, -10), Vector2(34, 18), Ink.CREAM)
	Ink.ellipse(canvas, face + Vector2(0, -17), Vector2(19, 18), Ink.CREAM)
	for side: int in [-1, 1]:
		var eye := face + Vector2(side * 20 + gaze, -25)
		if blink or sleep or mood == "celebrating":
			canvas.draw_arc(eye + Vector2(0, 2), 5.5, PI + 0.3, TAU - 0.3, 12, Ink.DARK, 2.4, true)
		else:
			Ink.ellipse(canvas, eye, Vector2(6, 8), Ink.DARK)
			Ink.ellipse(canvas, eye - Vector2(1.3, 2.5), Vector2(2, 2.5), Color.WHITE)
		Ink.ellipse(canvas, face + Vector2(side * 30, -14), Vector2(7, 3.3), CHEEK)
		for line in range(2):
			var start := face + Vector2(side * 38, -10 + line * 4)
			canvas.draw_line(start, start + Vector2(side * 12, -3 + line * 4), Color("#795c52"), 1.4, true)
	Ink.shape(canvas, face, [Vector2(-4, -13), Vector2(4, -13), Vector2(0, -9)], Color("#ac625e"))
	if mood in ["surprised", "catching", "celebrating"]:
		Ink.ellipse(canvas, face + Vector2(0, -5), Vector2(4, 4), Ink.DARK)
	else:
		canvas.draw_arc(face + Vector2(-3, -8), 3.3, 0.12, PI - 0.12, 10, Ink.DARK, 1.6, true)
		canvas.draw_arc(face + Vector2(3, -8), 3.3, 0.12, PI - 0.12, 10, Ink.DARK, 1.6, true)
	Ink.ellipse(canvas, face + Vector2(-7, -55), Vector2(27, 11), Ink.DARK)
	Ink.ellipse(canvas, face + Vector2(-8, -58), Vector2(24, 12), Ink.CREAM)
	Ink.ellipse(canvas, face + Vector2(-7, -51), Vector2(27, 4), CAP)
	canvas.draw_circle(face + Vector2(-7, -59), 4.0, Color("#d89d51"), true, -1.0, true)
	if mood == "reading":
		Ink.shape(canvas, Vector2(17, 27), [Vector2(-18, -10), Vector2(12, -12), Vector2(16, 5), Vector2(-15, 9)], Ink.CREAM, Ink.DARK)
		Ink.stroke(canvas, Vector2(17, 27), [Vector2(-17, -9), Vector2(-2, 1), Vector2(12, -10)], CAP, 1.3)
	if mood == "fishing":
		canvas.draw_line(Vector2(25, 30), Vector2(44, -6), Color("#8e6042"), 4.0, true)
