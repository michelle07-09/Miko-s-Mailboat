extends RefCounted

const INK := Color("#294751")
const MUTED := Color("#4e6969")
const CREAM := Color("#fff2d7")
const PAPER := Color("#f8eed8")
const TEAL := Color("#326575")
const STROKE := Color("#acb5a1")


static func create() -> Theme:
	var result := Theme.new()
	var body := SystemFont.new()
	body.font_names = PackedStringArray(["Segoe UI", "Noto Sans", "DejaVu Sans"])
	result.default_font = body
	result.default_font_size = 16
	result.set_color("font_color", "Label", INK)
	result.set_color("font_color", "RichTextLabel", INK)
	result.set_color("default_color", "RichTextLabel", INK)
	for type_name in ["Button", "CheckButton", "OptionButton"]:
		result.set_color("font_color", type_name, INK)
		result.set_color("font_hover_color", type_name, INK)
		result.set_color("font_pressed_color", type_name, CREAM)
		result.set_color("font_focus_color", type_name, INK)
		result.set_color("font_disabled_color", type_name, MUTED)
		result.set_stylebox("normal", type_name, paper(Color("#f9eed6"), Color("#abc1b6"), 12, 1))
		result.set_stylebox("hover", type_name, paper(Color("#fffae9"), Color("#6f9a98"), 12, 2))
		result.set_stylebox("pressed", type_name, paper(TEAL, TEAL, 12, 2))
		result.set_stylebox("disabled", type_name, paper(Color("#ebe5d4"), Color("#c9c9b8"), 12, 1))
		result.set_stylebox("focus", type_name, paper(Color.TRANSPARENT, Color("#cb8d5a"), 12, 2))
	result.set_stylebox("panel", "PopupMenu", paper(CREAM, STROKE, 10, 1))
	result.set_color("font_color", "PopupMenu", INK)
	result.set_color("font_hover_color", "PopupMenu", CREAM)
	result.set_stylebox("hover", "PopupMenu", paper(TEAL, TEAL, 7, 1))
	return result


static func display_font() -> Font:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Georgia", "Noto Serif", "DejaVu Serif"])
	return font


static func paper(color: Color, outline: Color = Color.TRANSPARENT, rounding: int = 16, border: int = 1, shaded: bool = false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = outline
	style.set_border_width_all(border)
	style.set_corner_radius_all(rounding)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	if shaded:
		style.shadow_color = Color("#23434b37")
		style.shadow_size = 8
		style.shadow_offset = Vector2(0, 5)
	return style
