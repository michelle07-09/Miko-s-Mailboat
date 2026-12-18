extends Control

const Ink = preload("res://scripts/world/ink.gd")

var kind: String
var pigment: Color = Ink.DARK
var detail: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var s := minf(size.x, size.y) / 28.0
	draw_set_transform(size * 0.5, 0.0, Vector2(s, s))
	match kind:
		"resident":
			_resident()
		"fish":
			_fish()
		"bag":
			_box(Rect2(-9, -6, 18, 16), 4)
			draw_arc(Vector2(0, -5), 4.5, PI, TAU, 12, pigment, 1.8, true)
			_line([Vector2(-8, 0), Vector2(8, 0)])
		"map":
			_polygon([Vector2(-11, -7), Vector2(-4, -10), Vector2(4, -7), Vector2(11, -10), Vector2(11, 7), Vector2(4, 10), Vector2(-4, 7), Vector2(-11, 10)])
			for x in [-4, 4]:
				draw_line(Vector2(x, -8), Vector2(x, 8), pigment, 1.6, true)
		"mail":
			_box(Rect2(-11, -7, 22, 15), 3)
			_line([Vector2(-10, -6), Vector2(0, 2), Vector2(10, -6)])
		"shop":
			_box(Rect2(-8, -3, 16, 13), 2)
			_polygon([Vector2(-11, -3), Vector2(-7, -10), Vector2(7, -10), Vector2(11, -3)])
			_line([Vector2(-2, 10), Vector2(-2, 4), Vector2(3, 4), Vector2(3, 10)])
		"book":
			_box(Rect2(-10, -10, 20, 20), 3)
			draw_line(Vector2(-4, -9), Vector2(-4, 10), pigment, 1.6, true)
			_line([Vector2(0, -4), Vector2(6, -4)])
			_line([Vector2(0, 0), Vector2(4, 0)])
		"settings":
			for index in range(8):
				var direction := Vector2.from_angle(TAU / 8 * index)
				draw_line(direction * 7.0, direction * 11.0, pigment, 2, true)
			draw_arc(Vector2.ZERO, 7.5, 0, TAU, 24, pigment, 1.6, true)
			draw_arc(Vector2.ZERO, 3.0, 0, TAU, 18, pigment, 1.6, true)
		"screen":
			_box(Rect2(-10, -8, 20, 14), 3)
			_line([Vector2(-6, 10), Vector2(6, 10)])
			_line([Vector2(0, 6), Vector2(0, 10)])
		"coin":
			draw_circle(Vector2.ZERO, 10, Color("#e6b76e"), true, -1, true)
			draw_arc(Vector2.ZERO, 10, 0, TAU, 26, pigment, 1.7, true)
			draw_arc(Vector2.ZERO, 6, 0, TAU, 22, Color("#fef1c7"), 1.4, true)
		"heart":
			Ink.shape(self, Vector2.ZERO, [Vector2(0, 9), Vector2(-9, 0), Vector2(-8, -6), Vector2(-3, -8), Vector2(0, -5), Vector2(4, -8), Vector2(9, -6), Vector2(10, 0)], Color("#da917f"), pigment, 1.4)
		"sun":
			draw_circle(Vector2.ZERO, 5.5, Color("#edbd79"), true, -1.0, true)
			draw_arc(Vector2.ZERO, 5.5, 0, TAU, 24, pigment, 1.4, true)
			for index in range(8):
				var direction := Vector2.from_angle(TAU / 8 * index)
				draw_line(direction * 8, direction * 11, pigment, 1.4, true)
		"paw":
			Ink.ellipse(self, Vector2(0, 5), Vector2(7, 5), pigment)
			for index in range(4):
				Ink.ellipse(self, Vector2(-8 + index * 5.3, -4 - sin(index * 1.04) * 3.2), Vector2(2.1, 3.1), pigment)
		"cabin":
			_polygon([Vector2(-9, -1), Vector2(0, -10), Vector2(9, -1), Vector2(9, 10), Vector2(-9, 10)])
			_line([Vector2(-2, 10), Vector2(-2, 4), Vector2(2, 4), Vector2(2, 10)])
		"close":
			_line([Vector2(-5, -5), Vector2(5, 5)])
			_line([Vector2(5, -5), Vector2(-5, 5)])
		"compass":
			draw_arc(Vector2.ZERO, 10, 0, TAU, 28, pigment, 1.6, true)
			_polygon([Vector2(-5, 5), Vector2(-2, -2), Vector2(5, -5), Vector2(2, 2)])
		"anchor":
			draw_arc(Vector2.ZERO, 9, 0.15, PI - 0.15, 18, pigment, 1.8, true)
			draw_arc(Vector2(0, -7), 2.5, 0, TAU, 14, pigment, 1.6, true)
			_line([Vector2(0, -4), Vector2(0, 9)])
			_line([Vector2(-4, -1), Vector2(4, -1)])


func _resident() -> void:
	var island: String = detail.get("island", "bay")
	var coats := {"bay": "#647d83", "mist": "#bfa78d", "moon": "#a8826b", "maple": "#c98260", "frost": "#a2b9bb"}
	var coat := Color(coats[island])
	draw_circle(Vector2.ZERO, 12.5, Color("#eadaba"), true, -1, true)
	match island:
		"mist":
			Ink.ellipse(self, Vector2(-4, -8), Vector2(2.7, 5.3), coat)
			Ink.ellipse(self, Vector2(4, -8), Vector2(2.7, 5.3), coat)
		"moon":
			draw_circle(Vector2(-7, -5), 4.0, coat, true, -1, true)
			draw_circle(Vector2(7, -5), 4.0, coat, true, -1, true)
		"maple":
			Ink.shape(self, Vector2.ZERO, [Vector2(-10, 3), Vector2(-10, -11), Vector2(0, -4), Vector2(10, -11), Vector2(10, 3), Vector2(0, 9)], coat)
	Ink.ellipse(self, Vector2(0, 1), Vector2(9.4, 8.2), coat)
	Ink.ellipse(self, Vector2(0, 4), Vector2(6.5, 4.5), Ink.CREAM)
	draw_circle(Vector2(-3.8, -0.6), 1.05, pigment, true, -1, true)
	draw_circle(Vector2(3.8, -0.6), 1.05, pigment, true, -1, true)
	if island == "bay":
		Ink.shape(self, Vector2(0, 2), [Vector2(-4, 0), Vector2(4, 0), Vector2(0, 4)], Color("#e3ac66"))
	else:
		draw_circle(Vector2(0, 3), 1.5, pigment, true, -1, true)


func _fish() -> void:
	var fill := Color(detail.get("color", "#9dcdc7"))
	var form := int(detail.get("shape", 0))
	var length: float = [7.7, 8.4, 7.0, 9.5, 8.6, 9.1][form]
	var height: float = [4.5, 5.0, 5.7, 4.0, 6.4, 6.1][form]
	Ink.shape(self, Vector2(-6, 0), [Vector2(0, -1), Vector2(-7, -5 - form * 0.32), Vector2(-6, 5 + form * 0.24)], fill.darkened(0.13), pigment, 1.2)
	Ink.shape(self, Vector2(0, -1), [Vector2(-6, -2), Vector2(-3, -5.5 - form * 0.44), Vector2(2, -3)], fill.darkened(0.13), pigment, 1.15)
	Ink.ellipse(self, Vector2(2, 0), Vector2(length + 1.0, height + 0.8), pigment)
	Ink.ellipse(self, Vector2(2, 0), Vector2(length, height), fill)
	Ink.ellipse(self, Vector2(2, 1.2), Vector2(length * 0.8, height * 0.53), fill.lightened(0.26))
	draw_circle(Vector2(5.6, -1.1), 1.2, pigment, true, -1.0, true)
	if detail.has("shape"):
		for index in range(1 + form % 3):
			draw_circle(Vector2(-2.0 + 2.0 * index, -2.0 + index * 1.3), 0.85, fill.darkened(0.25), true, -1.0, true)


func _box(rectangle: Rect2, rounding: int) -> void:
	Ink.box(self, rectangle, Color.TRANSPARENT, rounding, pigment, 2)


func _line(points: Array) -> void:
	Ink.stroke(self, Vector2.ZERO, points, pigment, 1.8)


func _polygon(points: Array) -> void:
	Ink.shape(self, Vector2.ZERO, points, Color.TRANSPARENT, pigment, 1.8)
