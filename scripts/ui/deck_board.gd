extends Control

const Ink = preload("res://scripts/world/ink.gd")
const BoatRules = preload("res://scripts/core/boat_rules.gd")
const DecorArt = preload("res://scripts/world/decor_art.gd")
const Style = preload("res://scripts/ui/theme.gd")
const PADDING := Vector2(12, 11)

signal picked(id: String)

var selected: String = ""
var quarter_turn: int = 0
var pointer := Vector2i(-1, -1)
var cursor := Vector2i.ZERO


func _ready() -> void:
	custom_minimum_size.y = 124
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_exited.connect(func():
		pointer = Vector2i(-1, -1)
		queue_redraw()
	)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func _cell_size() -> Vector2:
	return (size - PADDING * 2) / Vector2(Game.deck_size())


func _cell(point: Vector2) -> Vector2i:
	return Vector2i(((point - PADDING) / _cell_size()).floor())


func _rect(area: Rect2i) -> Rect2:
	return Rect2(PADDING + Vector2(area.position) * _cell_size(), Vector2(area.size) * _cell_size())


func _piece(cell: Vector2i) -> String:
	var layout: Dictionary = Game.state["boat"]["layout"]
	for id: String in layout:
		if BoatRules.bounds(Game.decoration(id), layout[id]).has_point(cell):
			return id
	return ""


func _draw() -> void:
	Ink.box(self, Rect2(Vector2.ZERO, size), Color("#c3d9cb"), 14, Color("#779087"), 1)
	var deck := Game.deck_size()
	for y in range(deck.y):
		for x in range(deck.x):
			Ink.box(self, _rect(Rect2i(x, y, 1, 1)).grow(-2), Color("#e7d2ad") if y == 0 else Color("#ecdcb9"), 6, Color("#c3aa85"), 1)
	var layout: Dictionary = Game.state["boat"]["layout"]
	for id: String in layout:
		var placement: Dictionary = layout[id]
		var item := Game.decoration(id)
		var area := _rect(BoatRules.bounds(item, placement)).grow(-3)
		Ink.box(self, area, Color("#f9efd8"), 8, Color("#627d6e") if id == selected else Color("#b19c7f"), 2 if id == selected else 1)
		draw_set_transform(area.get_center(), int(placement["rotation"]) * PI / 2.0, Vector2.ONE * 0.8)
		DecorArt.paint(self, Vector2(0, 7), item)
		draw_set_transform(Vector2.ZERO)
	var field := Rect2i(Vector2i.ZERO, deck)
	var at := pointer if field.has_point(pointer) else cursor if has_focus() else Vector2i(-1, -1)
	if not field.has_point(at):
		return
	var dimensions := Vector2i.ONE
	var tint := Color("#6d7e70")
	if not selected.is_empty() and Game.owns_decoration(selected):
		dimensions = BoatRules.footprint(Game.decoration(selected), quarter_turn)
		tint = Color("#487f68") if Game.can_place_decoration(selected, at, quarter_turn) else Color("#ab655a")
	var preview := _rect(Rect2i(at, dimensions)).intersection(Rect2(Vector2.ZERO, size)).grow(-4)
	Ink.box(self, preview, Color(tint, 0.17), 6, tint, 2)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		pointer = _cell(event.position)
		queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and not get_viewport().gui_is_dragging():
		cursor = _cell(event.position).clamp(Vector2i.ZERO, Game.deck_size() - Vector2i.ONE)
		_activate(_cell(event.position))
		accept_event()
	elif event is InputEventKey and event.pressed:
		var step := Vector2i.ZERO
		match event.physical_keycode:
			KEY_LEFT: step.x = -1
			KEY_RIGHT: step.x = 1
			KEY_UP: step.y = -1
			KEY_DOWN: step.y = 1
			KEY_ENTER, KEY_SPACE:
				_activate(cursor)
				accept_event()
				return
			_: return
		pointer = Vector2i(-1, -1)
		cursor = (cursor + step).clamp(Vector2i.ZERO, Game.deck_size() - Vector2i.ONE)
		queue_redraw()
		accept_event()


func _activate(cell: Vector2i) -> void:
	if not Rect2i(Vector2i.ZERO, Game.deck_size()).has_point(cell):
		return
	var id := _piece(cell)
	if not id.is_empty():
		picked.emit(id)
	elif not selected.is_empty() and Game.place_decoration(selected, cell, quarter_turn):
		picked.emit(selected)


func _get_tooltip(at_position: Vector2) -> String:
	var id := _piece(_cell(at_position))
	return "" if id.is_empty() else tr(Game.decoration(id)["name"])


func _get_drag_data(at_position: Vector2) -> Variant:
	var cell := _cell(at_position)
	var id := _piece(cell)
	if id.is_empty():
		return null
	var placement: Dictionary = Game.state["boat"]["layout"][id]
	var preview := Label.new()
	preview.text = tr(Game.decoration(id)["name"])
	preview.add_theme_color_override("font_color", Ink.DARK)
	preview.add_theme_stylebox_override("normal", Style.paper(Ink.CREAM))
	set_drag_preview(preview)
	return {"id": id, "rotation": int(placement["rotation"]), "offset": cell - BoatRules.anchor(placement)}


func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has_all(["id", "rotation", "offset"]) and Game.can_place_decoration(data["id"], _cell(at_position) - data["offset"], data["rotation"])


func _drop_data(at_position: Vector2, data: Variant) -> void:
	if Game.place_decoration(data["id"], _cell(at_position) - data["offset"], data["rotation"]):
		picked.emit(data["id"])
