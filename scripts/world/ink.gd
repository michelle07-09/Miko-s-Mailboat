extends RefCounted

const DARK := Color("#294751")
const CREAM := Color("#fff2d7")

static var _disc: ImageTexture
static var _boxes: Dictionary = {}


static func ellipse(canvas: CanvasItem, center: Vector2, radius: Vector2, color: Color) -> void:
	if _disc == null:
		const EDGE := 96
		var image := Image.create_empty(EDGE, EDGE, false, Image.FORMAT_RGBA8)
		for y in range(EDGE):
			for x in range(EDGE):
				var distance := Vector2(x + 0.5, y + 0.5).distance_to(Vector2.ONE * EDGE * 0.5)
				var alpha := clampf(EDGE * 0.5 - 0.6 - distance, 0.0, 1.0)
				image.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
		_disc = ImageTexture.create_from_image(image)
	canvas.draw_texture_rect(_disc, Rect2(center - radius, radius * 2), false, color)


static func shape(canvas: CanvasItem, origin: Vector2, points: Array, color: Color, rim: Color = Color.TRANSPARENT, width: float = 2.0) -> void:
	var corners := PackedVector2Array()
	for point: Vector2 in points:
		corners.append(origin + point)
	canvas.draw_colored_polygon(corners, color)
	if rim.a > 0.0:
		corners.append(corners[0])
		canvas.draw_polyline(corners, rim, width, true)


static func stroke(canvas: CanvasItem, origin: Vector2, points: Array, color: Color, width: float = 2.0) -> void:
	var corners := PackedVector2Array()
	for point: Vector2 in points:
		corners.append(origin + point)
	canvas.draw_polyline(corners, color, width, true)


static func box(canvas: CanvasItem, rectangle: Rect2, color: Color, rounding: int, outline: Color = Color.TRANSPARENT, border: int = 0) -> void:
	var key := Vector4i(color.to_rgba32(), outline.to_rgba32(), rounding, border)
	var style := _boxes.get(key) as StyleBoxFlat
	if style == null:
		style = StyleBoxFlat.new()
		style.bg_color = color
		style.set_corner_radius_all(rounding)
		style.border_color = outline
		style.set_border_width_all(border)
		_boxes[key] = style
	canvas.draw_style_box(style, rectangle)
