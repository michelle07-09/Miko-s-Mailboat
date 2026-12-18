extends Control

const Ink = preload("res://scripts/world/ink.gd")
const BoatRules = preload("res://scripts/core/boat_rules.gd")
const DecorArt = preload("res://scripts/world/decor_art.gd")
const Miko = preload("res://scripts/world/miko.gd")
const CREAM := Color("#fff2d7")

signal miko_clicked

var companion: bool = false
var backdrop: bool = false
var animation := 0.0
var mood: String = ""
var mood_until: float = 0.0
var _cat_rect := Rect2()
var _click_offset: float = 0.0
var _gradients: Dictionary = {}
var _backdrop_key: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE if backdrop else Control.MOUSE_FILTER_PASS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if backdrop:
		Game.changed.connect(refresh_backdrop)
		resized.connect(queue_redraw)
		set_process(false)


func refresh_backdrop() -> void:
	var hour := Game.day_hour(Game.timestamp())
	var key := [companion, Game.state["island"], Game.state["voyage"].is_empty(), _night(hour), _sunset(hour)]
	if key != _backdrop_key:
		_backdrop_key = key
		queue_redraw()


func react(action: String, duration: float = 2.6) -> void:
	mood = action
	mood_until = animation + duration


func _process(delta: float) -> void:
	if get_window().mode == Window.MODE_MINIMIZED:
		return
	animation += delta
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and _cat_rect.has_point(event.position):
		miko_clicked.emit()
		accept_event()


func _draw() -> void:
	if Game.state.is_empty():
		return
	var now := Game.timestamp()
	var sky := Game.weather(now)
	var hour := Game.day_hour(now)
	if backdrop:
		if not companion:
			_paint_background(hour)
	elif companion:
		_paint_companion(sky)
	else:
		_paint_world(hour, sky)


func _night(hour: float) -> bool:
	return hour >= 19.0 or hour < 5.0


func _sunset(hour: float) -> bool:
	return (hour >= 17.0 and hour < 19.0) or (hour >= 5.0 and hour < 7.0)


func _paint_background(hour: float) -> void:
	var factor := size / Vector2(1280, 720)
	draw_set_transform(Vector2.ZERO, 0.0, factor)
	var night := _night(hour)
	var sunset := _sunset(hour)
	var top := Color("#545983") if night else Color("#e7bdaf") if sunset else Color("#b2d9d8")
	var horizon := Color("#999ab5") if night else Color("#f6d9ad") if sunset else Color("#f9e8c5")
	var deep := Color("#3f6685") if night else Color("#568fa0")
	var light := Color("#778fae") if night else Color("#94c5c6")
	_gradient(Rect2(0, 0, 1280, 355), top, horizon)
	Ink.ellipse(self, Vector2(1000, 136), Vector2(95, 95), Color(horizon, 0.17))
	Ink.ellipse(self, Vector2(1000, 136), Vector2(67, 67), Color(horizon, 0.4))
	Ink.ellipse(self, Vector2(1000, 136), Vector2(48, 48), Color("#f8edc7") if night else Color("#ffe8b2"))
	Ink.shape(self, Vector2(0, 317), [Vector2(0, 25), Vector2(85, -13), Vector2(144, 1), Vector2(230, -28), Vector2(315, 12), Vector2(394, -12), Vector2(540, 27), Vector2(650, -6), Vector2(745, 26), Vector2(829, 10), Vector2(976, 15), Vector2(1070, -19), Vector2(1280, 13), Vector2(1280, 37), Vector2(0, 37)], Color(light.darkened(0.13), 0.56))
	_gradient(Rect2(0, 344, 1280, 376), light, deep)
	if Game.state["voyage"].is_empty():
		_island(str(Game.state["island"]), Vector2(995, 399), night)
	else:
		_far_ship(Vector2(1020, 368), Color("#8ba7a7"))
	draw_set_transform(Vector2.ZERO)


func _paint_world(hour: float, sky: String) -> void:
	var factor := size / Vector2(1280, 720)
	draw_set_transform(Vector2.ZERO, 0.0, factor)
	var night := _night(hour)
	var deep := Color("#3f6685") if night else Color("#568fa0")
	var light := Color("#778fae") if night else Color("#94c5c6")
	if night:
		for index in range(36):
			var point := Vector2(fposmod(index * 113.3 + 26, 1280), 75 + fposmod(index * 29.9, 170))
			var glow := 0.32 + 0.31 * sin(animation * 1.2 + index)
			draw_circle(point, 1.3 + (index % 3) * 0.35, Color(CREAM, glow), true, -1, true)
		var meteor := fposmod(animation, 39.0)
		if meteor < 1.5:
			var comet := Vector2(840 + meteor * 166, 82 + meteor * 77)
			draw_line(comet - Vector2(68, 32), comet, Color(CREAM, (1.5 - meteor) / 1.9), 2, true)
	for index in range(7):
		var point := Vector2(fposmod(112.0 + index * 239 + animation * (6 + index), 1520) - 120, 114 + (index * 31) % 136)
		_cloud(point, 0.65 + (index % 3) * 0.25, Color(CREAM, 0.27 if night else 0.54))
	_water(1280.0, 355.0, 360.0, light, 45)
	var voyage: Dictionary = Game.state["voyage"]
	if voyage.is_empty() and (night or Game.state["island"] in ["moon", "frost", "maple"]):
		for index in range(8):
			var point := Vector2(1045 + index * 22, 363 - index % 3 * 11)
			var lift := sin(animation * 1.3 + index) * 9
			draw_circle(point + Vector2(0, lift), 1.6 + index % 2, Color(CREAM, 0.35 + 0.22 * sin(animation + index)), true, -1, true)
	_far_ship(Vector2(fposmod(animation * 10.0 + 210, 1325.0) - 45.0, 373), Color("#799eaa"))
	for index in range(4):
		var x := fposmod(animation * (15 + index) + index * 57 + 566, 1390.0) - 55.0
		var y := 208.0 + index * 14.0 + sin(animation * 1.5 + index) * 8.0
		var wing := sin(animation * 5.4 + index) * 4.0
		Ink.stroke(self, Vector2(x, y), [Vector2(-12, wing), Vector2(-6, -2), Vector2(0, 2), Vector2(6, -2), Vector2(12, wing)], Color(Ink.DARK, 0.45), 2.0)
	var swell := fposmod(animation, 27.0)
	if swell < 4.0:
		var animal := Vector2(1120 - swell * 78, 480 + sin(swell * 3.0) * 12)
		draw_arc(animal, 22.0 if int(animation / 27.0) % 2 == 0 else 42.0, PI + 0.35, TAU - 0.22, 18, Color(deep.darkened(0.2), 0.68), 4.0, true)
	if sky == "fog":
		Ink.ellipse(self, Vector2(922, 375), Vector2(420, 55), Color(CREAM, 0.13))
		Ink.ellipse(self, Vector2(368, 390), Vector2(380, 36), Color(CREAM, 0.09))
	var drift := sin(animation * 1.1) * 4.0
	var origin := Vector2(493 + float(Game.state["boat_position"]) * 185.0 + (sin(animation / 1.5) * 18.0 if not voyage.is_empty() else 0.0), 486 + drift)
	_paint_boat(origin, factor, 1.0)
	draw_set_transform(Vector2.ZERO, 0.0, factor)
	if sky == "rain":
		for index in range(85):
			var point := Vector2(fposmod(index * 83.9 - animation * 67, 1296), fposmod(index * 37.8 + animation * 470, 720))
			draw_line(point, point + Vector2(-4, 12), Color("#e4f0e6", 0.32), 1.2, true)
	draw_set_transform(Vector2.ZERO)


func _paint_companion(sky: String) -> void:
	var scale_factor := size / Vector2(560, 200)
	draw_set_transform(Vector2.ZERO, 0.0, scale_factor)
	var center := Vector2(276, 144)
	Ink.ellipse(self, center + Vector2(0, 19), Vector2(166, 24), Color("#71b3bd", 0.28))
	Ink.ellipse(self, center + Vector2(3, 20), Vector2(142, 20), Color("#71b3bd", 0.47))
	Ink.ellipse(self, center + Vector2(2, 22), Vector2(109, 13), Color("#c9e1d4", 0.43))
	for index in range(13):
		var slip := fposmod(animation * (9 + index % 3) + index * 28.0, 270)
		var point := center + Vector2(slip - 134.0, 16 + (index * 7) % 31)
		draw_line(point, point + Vector2(8 + index, -1), Color(CREAM, 0.15 + 0.18 * sin(animation + index)), 1.6, true)
	_paint_boat(center + Vector2(0, sin(animation * 1.2) * 3), scale_factor, 0.63)
	draw_set_transform(Vector2.ZERO, 0.0, scale_factor)
	if sky == "rain":
		for index in range(25):
			var point := Vector2(135 + fposmod(index * 45.0, 280), 62 + fposmod(animation * 135 + index * 15.8, 118))
			draw_line(point, point + Vector2(-3, 8), Color("#a7d4df", 0.5), 1.2, true)
	draw_set_transform(Vector2.ZERO)


func _paint_boat(origin: Vector2, frame_scale: Vector2, zoom: float) -> void:
	var stretch := 1.0 + Game.boat_upgrade_value("hull") * 0.11
	var boat_scale := frame_scale * zoom * Vector2(stretch, 1.0)
	draw_set_transform(origin * frame_scale, 0.0, boat_scale)
	Ink.ellipse(self, Vector2(3, 64), Vector2(198, 22), Color("#3b7386", 0.15))
	Ink.ellipse(self, Vector2(7, 62), Vector2(157, 10), Color(CREAM, 0.25))
	for line in range(4):
		var wake := sin(animation * 1.9 + line) * 13.0
		draw_arc(Vector2(wake, 37 + line * 3), 145 + line * 16, 0.12, 0.37, 18, Color(CREAM, 0.46 - line * 0.075), 2, true)
		draw_arc(Vector2(wake, 37 + line * 3), 145 + line * 16, 2.75, 3.0, 18, Color(CREAM, 0.38 - line * 0.06), 2, true)
	Ink.shape(self, Vector2.ZERO, [Vector2(-146, 6), Vector2(129, 2), Vector2(162, -15), Vector2(153, 18), Vector2(129, 52), Vector2(90, 63), Vector2(-91, 60), Vector2(-121, 45)], Color("#ad7358"), Ink.DARK, 5.0)
	Ink.shape(self, Vector2.ZERO, [Vector2(-138, 16), Vector2(150, 12), Vector2(133, 37), Vector2(105, 43), Vector2(-103, 43), Vector2(-127, 32)], _finish_color("paint", Color("#498391")))
	Ink.stroke(self, Vector2.ZERO, [Vector2(-132, 17), Vector2(128, 15), Vector2(150, 5)], CREAM, 4.0)
	Ink.stroke(self, Vector2.ZERO, [Vector2(-112, 48), Vector2(98, 53), Vector2(126, 42)], Color("#7d594f"), 2.2)
	var decking := _finish_color("floor", Color("#e5b184"))
	Ink.shape(self, Vector2.ZERO, [Vector2(-152, 3), Vector2(-95, -11), Vector2(123, -10), Vector2(159, -16), Vector2(150, -5), Vector2(122, 7), Vector2(-131, 11)], decking, Ink.DARK, 3.4)
	if Game.state["boat"]["finishes"].has("floor"):
		for x in range(-104, 128, 18):
			draw_line(Vector2(x, 7), Vector2(x + 13, -7), decking.darkened(0.22), 1.1, true)
	Ink.box(self, Rect2(-123, -35, 55, 38), Color("#ba855e"), 5, Ink.DARK, 3)
	Ink.box(self, Rect2(-126, -37, 61, 13), Color("#e0aa75"), 4, Ink.DARK, 3)
	Ink.box(self, Rect2(-101, -25, 24, 15), CREAM, 2)
	Ink.stroke(self, Vector2(-90, -19), [Vector2(-9, -4), Vector2(0, 3), Vector2(9, -4)], Color("#885f4a"), 1.2)
	draw_line(Vector2(-102, -34), Vector2(-102, -140), Ink.DARK, 4.0, true)
	draw_circle(Vector2(-102, -141), 5, Color("#d8a064"), true, -1.0, true)
	var flutter := sin(animation * 4.0) * 6.0
	Ink.shape(self, Vector2(-103, -133), [Vector2(0, 0), Vector2(34, 3 + flutter), Vector2(50, -2 + flutter), Vector2(42, 11), Vector2(51, 21 + flutter), Vector2(28, 24 + flutter), Vector2(0, 21)], _finish_color("flag", Color("#e49b83")), Ink.DARK, 2)
	Ink.ellipse(self, Vector2(-80, -122), Vector2(5, 4), CREAM)
	Ink.box(self, Rect2(105, -39, 22, 31), Ink.DARK, 5)
	Ink.box(self, Rect2(109, -35, 14, 22), Color("#edb56e"), 3)
	Ink.ellipse(self, Vector2(116, -24), Vector2(9, 10), Color("#ffdca0", 0.55 + 0.14 * sin(animation * 4.0)))
	Ink.ellipse(self, Vector2(116, -24), Vector2(25, 27), Color("#ffdca0", 0.12))
	Ink.ellipse(self, Vector2(-45, 20), Vector2(19, 19), Ink.DARK)
	Ink.ellipse(self, Vector2(-45, 20), Vector2(16, 16), Color("#eaad90"))
	Ink.ellipse(self, Vector2(-45, 20), Vector2(8, 8), Color("#518491"))
	for angle in [0.0, PI * 0.5, PI, PI * 1.5]:
		var direction := Vector2.from_angle(angle)
		draw_line(Vector2(-45, 20) + direction * 8.0, Vector2(-45, 20) + direction * 15.0, CREAM, 4.0, true)
	if Game.state["boat"]["finishes"].has("window"):
		for x in [48, 81]:
			var center := Vector2(x, 23)
			Ink.ellipse(self, center, Vector2(12, 11), Ink.DARK)
			Ink.ellipse(self, center, Vector2(10, 9), Color("#cf9d60"))
			Ink.ellipse(self, center, Vector2(7, 6), _finish_color("window", Color("#91c9cd")))
			draw_line(center - Vector2(1, 4), center - Vector2(4, 1), CREAM, 1.4, true)
	_draw_furniture(origin * frame_scale, boat_scale)
	var activity := mood if animation < mood_until else ""
	if activity.is_empty():
		if Game.fishing_stage != "ready" or bool(Game.state["auto_fish"]):
			activity = "surprised" if Game.fishing_stage == "bite" else "fishing"
		else:
			var moment := fposmod(animation, 42.0)
			activity = "sleeping" if moment > 28.0 else "looking" if moment > 18.0 else "sitting"
	if activity == "walking":
		_click_offset = move_toward(_click_offset, sin(animation * 4.0) * 23.0, 2.0)
	else:
		_click_offset = move_toward(_click_offset, 0, 1.0)
	var cat := Vector2((23 + _click_offset) * stretch, -45)
	draw_set_transform((origin + cat * zoom) * frame_scale, 0.0, frame_scale * zoom * 0.97)
	Miko.paint(self, animation, activity)
	_cat_rect = Rect2((origin + (cat - Vector2(52, 68)) * zoom) * frame_scale, Vector2(105, 112) * frame_scale * zoom)
	draw_set_transform(origin * frame_scale, 0.0, boat_scale)
	if Game.fishing_stage != "ready" or bool(Game.state["auto_fish"]):
		var bob := Vector2(174 + sin(animation * 1.8) * 8, 61 + sin(animation * (9.0 if Game.fishing_stage == "bite" else 2.1)) * 4)
		Ink.stroke(self, Vector2.ZERO, [Vector2(66, -52), Vector2(125, -53), Vector2(157, -22), bob], Color("#f7ecd2", 0.68), 1.65)
		Ink.ellipse(self, bob, Vector2(6, 5), Color("#e69a78"))
		draw_arc(bob, 10 + fposmod(animation * 7, 9), 0.18, PI - 0.18, 16, Color(CREAM, 0.54), 1.5, true)


func _finish_color(slot: String, fallback: Color) -> Color:
	var id: String = Game.state["boat"]["finishes"].get(slot, "")
	return fallback if id.is_empty() else Color("#" + str(Game.decoration(id)["color"]))


func _draw_furniture(origin: Vector2, boat_scale: Vector2) -> void:
	var layout: Dictionary = Game.state["boat"]["layout"]
	var step := 206.0 / Game.deck_size().x
	for row in range(Game.deck_size().y):
		for id: String in layout:
			var placement: Dictionary = layout[id]
			if int(placement["y"]) != row:
				continue
			var item := Game.decoration(id)
			var turn := int(placement["rotation"])
			var area := BoatRules.bounds(item, placement)
			var center := Vector2(-96 + (area.position.x + area.size.x * 0.5) * step, -10 + (row + area.size.y - 1) * 12)
			draw_set_transform(origin + center * boat_scale, 0.0, boat_scale * Vector2(0.59 if turn % 2 else 0.83, 0.85))
			DecorArt.paint(self, Vector2.ZERO, item)


func _island(id: String, origin: Vector2, night: bool) -> void:
	var sand := Color("#edcc9d")
	var green := Color("#81a786")
	var rock := Color("#8aaba6")
	match id:
		"mist":
			sand = Color("#ced4b7")
			green = Color("#628f82")
			rock = Color("#809d9b")
		"moon":
			sand = Color("#cdc4db")
			green = Color("#b19ed2")
			rock = Color("#879ab7")
		"maple":
			sand = Color("#e9c39d")
			green = Color("#c77e55")
			rock = Color("#af8c77")
		"frost":
			sand = Color("#deebdf")
			green = Color("#a4cac3")
			rock = Color("#a7bec2")
	if night:
		sand = sand.darkened(0.19)
		green = green.darkened(0.20)
		rock = rock.darkened(0.17)
	Ink.ellipse(self, origin + Vector2(0, 38), Vector2(285, 32), Color(CREAM, 0.24))
	Ink.ellipse(self, origin + Vector2(0, 30), Vector2(259, 28), Color("#709e9f", 0.63))
	Ink.shape(self, origin, [Vector2(-267, 23), Vector2(-199, -13), Vector2(-132, -31), Vector2(-108, -78), Vector2(-35, -123), Vector2(24, -152), Vector2(91, -105), Vector2(156, -83), Vector2(171, -58), Vector2(232, -12), Vector2(268, 20), Vector2(213, 41), Vector2(63, 49), Vector2(-125, 46), Vector2(-222, 40)], sand.darkened(0.22))
	Ink.shape(self, origin, [Vector2(-256, 19), Vector2(-197, -6), Vector2(-134, -22), Vector2(-106, -66), Vector2(-37, -109), Vector2(25, -142), Vector2(93, -93), Vector2(151, -73), Vector2(174, -47), Vector2(227, -7), Vector2(257, 18), Vector2(197, 35), Vector2(58, 42), Vector2(-130, 40), Vector2(-217, 34)], sand)
	Ink.shape(self, origin, [Vector2(-144, -16), Vector2(-111, -64), Vector2(-34, -111), Vector2(25, -142), Vector2(93, -93), Vector2(154, -75), Vector2(179, -40), Vector2(117, -28), Vector2(42, -44), Vector2(-35, 1)], green)
	Ink.shape(self, origin, [Vector2(-76, -63), Vector2(-28, -101), Vector2(25, -142), Vector2(42, -112), Vector2(90, -93), Vector2(107, -63), Vector2(48, -68), Vector2(18, -88), Vector2(-29, -65)], rock)
	if id == "frost":
		Ink.ellipse(self, origin + Vector2(70, -65), Vector2(27, 24), rock.darkened(0.35))
		Ink.ellipse(self, origin + Vector2(72, -62), Vector2(21, 19), Ink.DARK)
		draw_circle(origin + Vector2(78, -61), 5, Color("#ecc87c"), true, -1, true)
	for index in range(17):
		var x := -202.0 + index * 26.0
		var y := -6.0 - maxf(0, 54 - absf(x - 46) * 0.37) + (index * 9) % 12
		if index not in [3, 4, 5, 11]:
			_tree(origin + Vector2(x, y), 0.42 + (index % 4) * 0.13, green, id, index)
	_house(origin + Vector2(-117, -7), Color("#e7b98b"), Color("#b67564"), 1.12)
	_house(origin + Vector2(-48, -21), Color("#f2d3a0"), Color("#a37064"), 0.78)
	_house(origin + Vector2(93, -26), Color("#e2c4a0"), Color("#8b927d"), 0.67)
	if id in ["bay", "mist"]:
		var tower := origin + Vector2(29, -115)
		Ink.shape(self, tower, [Vector2(-13, 0), Vector2(-10, -48), Vector2(10, -48), Vector2(13, 0)], CREAM, rock.darkened(0.38), 2)
		Ink.shape(self, tower, [Vector2(-10, -24), Vector2(11, -24), Vector2(12, -13), Vector2(-11, -13)], Color("#ba7f6b"))
		Ink.box(self, Rect2(tower + Vector2(-13, -55), Vector2(26, 12)), Color("#eac681"), 4, rock.darkened(0.4), 2)
		Ink.shape(self, tower, [Vector2(-16, -52), Vector2(0, -66), Vector2(16, -52)], Color("#a76e65"))
		Ink.ellipse(self, tower + Vector2(0, -49), Vector2(28, 24), Color(CREAM, 0.15 + 0.07 * sin(animation * 1.1)))
	Ink.shape(self, origin, [Vector2(-125, 14), Vector2(-72, 22), Vector2(-86, 55), Vector2(-136, 47)], Color("#b38769"), Color("#866e61"), 1.8)
	for index in range(5):
		var start := origin + Vector2(-126 - index * 2, 17 + index * 6)
		draw_line(start, start + Vector2(51, 8), Color("#896f60"), 1.0, true)
	for index in range(15):
		var point := origin + Vector2(-225 + index * 29, 16 + sin(index * 10.0) * 13)
		Ink.ellipse(self, point, Vector2(2 + index % 4, 1.5), sand.lightened(0.22))


func _tree(point: Vector2, zoom: float, green: Color, style: String, index: int) -> void:
	var bent := sin(animation * 1.7 + index) * 2.1
	draw_line(point, point + Vector2(bent, -40) * zoom, Color("#8e7763"), 4.2 * zoom, true)
	if style in ["mist", "frost"]:
		for layer in range(3):
			var peak := point + Vector2(bent, -57 + layer * 10) * zoom
			Ink.shape(self, peak, [Vector2(0, 0), Vector2((12 + layer * 4) * zoom, 24 * zoom), Vector2(-(12 + layer * 4) * zoom, 24 * zoom)], green.darkened(layer * 0.045))
			if style == "frost":
				Ink.shape(self, peak, [Vector2(0, 0), Vector2(7 * zoom, 11 * zoom), Vector2(-7 * zoom, 10 * zoom)], Color("#dce8df"))
	else:
		for cluster in range(3):
			var crown := point + Vector2(bent + (cluster - 1) * 12, -39 + abs(cluster - 1) * 7) * zoom
			Ink.ellipse(self, crown, Vector2(14, 17) * zoom, green.lightened(cluster * 0.048))
		if style == "moon":
			draw_circle(point + Vector2(bent, -42 * zoom), 3.5 * zoom, Color(CREAM, 0.87), true, -1, true)


func _house(point: Vector2, wall: Color, roof: Color, zoom: float) -> void:
	Ink.box(self, Rect2(point + Vector2(-27, -33) * zoom, Vector2(54, 34) * zoom), wall, 3, roof.darkened(0.18), 2)
	Ink.shape(self, point, [Vector2(-35, -28) * zoom, Vector2(-4, -58) * zoom, Vector2(10, -55) * zoom, Vector2(35, -28) * zoom], roof)
	Ink.stroke(self, point, [Vector2(-34, -28) * zoom, Vector2(-4, -58) * zoom, Vector2(10, -55) * zoom, Vector2(35, -28) * zoom], roof.darkened(0.18), 2.1)
	Ink.box(self, Rect2(point + Vector2(-8, -17) * zoom, Vector2(14, 17) * zoom), roof.darkened(0.11), 2)
	for x in [-20, 12]:
		Ink.box(self, Rect2(point + Vector2(x, -22) * zoom, Vector2(9, 9) * zoom), CREAM, 2)
		draw_line(point + Vector2(x + 4, -22) * zoom, point + Vector2(x + 4, -13) * zoom, wall.darkened(0.12), 1.3)


func _cloud(origin: Vector2, zoom: float, color: Color) -> void:
	Ink.ellipse(self, origin, Vector2(63, 10) * zoom, color)
	Ink.ellipse(self, origin + Vector2(-22, -6) * zoom, Vector2(30, 13) * zoom, color)
	Ink.ellipse(self, origin + Vector2(9, -11) * zoom, Vector2(26, 19) * zoom, color)
	Ink.ellipse(self, origin + Vector2(31, -3) * zoom, Vector2(22, 12) * zoom, color)


func _water(width: float, begin_y: float, height: float, color: Color, count: int) -> void:
	for index in range(count):
		var depth := pow(float(index) / count, 1.45)
		var x := fposmod(index * 247.9 + animation * (8 + 28 * depth), width + 120) - 60
		var y := begin_y + height * depth + sin(index * 2.7 + animation * 1.7) * (1 + 5 * depth)
		if y < 443.0 and x > 720.0 and Game.state["voyage"].is_empty():
			continue
		var length := 9 + (index % 6) * 8 + depth * 63
		Ink.stroke(self, Vector2(x, y), [Vector2(0, 3), Vector2(length * 0.18, 1), Vector2(length * 0.7, 0), Vector2(length, 2)], Color(CREAM if index % 3 else color.darkened(0.18), 0.16 + depth * 0.14), 1.2 + depth * 1.6)


func _gradient(rectangle: Rect2, start: Color, end: Color) -> void:
	var key := Vector2i(start.to_rgba32(), end.to_rgba32())
	var texture := _gradients.get(key) as GradientTexture2D
	if texture == null:
		var colors := Gradient.new()
		colors.colors = PackedColorArray([start, end])
		texture = GradientTexture2D.new()
		texture.width = 2
		texture.height = 256
		texture.fill_to = Vector2(0, 1)
		texture.gradient = colors
		_gradients[key] = texture
	draw_texture_rect(texture, rectangle, false)


func _far_ship(origin: Vector2, color: Color) -> void:
	Ink.shape(self, origin, [Vector2(-16, 2), Vector2(20, 2), Vector2(14, 8), Vector2(-13, 8)], color.darkened(0.2))
	Ink.shape(self, origin, [Vector2(-1, -28), Vector2(-1, 0), Vector2(-13, 0)], color.lightened(0.4))
	Ink.shape(self, origin, [Vector2(2, -21), Vector2(14, 0), Vector2(2, 0)], color)
