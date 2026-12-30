class_name Ink
extends RefCounted
## Colours, fonts and the theme. Everything looks like a page of the books: pale paper, ink and crimson headings.

const PAPER: Color = Color("e9ece2")
const SHEET: Color = Color("f7f8f3")
const LINE: Color = Color("c6cdbd")
const TEXT: Color = Color("1c2427")
const SOFT: Color = Color("56625f")
const CRIMSON: Color = Color("8a1c1c")
const MOSS: Color = Color("2f6652")
const GOLD: Color = Color("a8781f")
const NIGHT: Color = Color("12181b")

const BODY: int = 17
const SMALL: int = 15


static func create_theme() -> Theme:
	var theme: Theme = Theme.new()
	var body: Font = _font("alegreya-sans-latin-500-normal")
	var strong: Font = _font("alegreya-sans-latin-700-normal")
	var title: Font = _font("alegreya-latin-800-normal")
	theme.default_font = body
	theme.default_font_size = BODY
	theme.set_color("font_color", "Label", TEXT)
	_variation(theme, "Small", body, SMALL, SOFT)
	_variation(theme, "Strong", strong, BODY, TEXT)
	_variation(theme, "Caption", strong, 13, SOFT)
	_variation(theme, "Heading", title, 22, CRIMSON)
	_variation(theme, "Title", title, 32, TEXT)
	_variation(theme, "Number", strong, 24, TEXT)
	_variation(theme, "Huge", title, 84, CRIMSON)
	theme.set_font("normal_font", "RichTextLabel", body)
	theme.set_font("bold_font", "RichTextLabel", strong)
	theme.set_font_size("normal_font_size", "RichTextLabel", BODY)
	theme.set_font_size("bold_font_size", "RichTextLabel", BODY)
	theme.set_color("default_color", "RichTextLabel", TEXT)
	theme.set_constant("line_separation", "RichTextLabel", 2)
	theme.set_stylebox("panel", "PanelContainer", box(SHEET, 14, LINE))
	_button(theme, "Button", SHEET, TEXT, LINE)
	_button(theme, "Primary", CRIMSON, Color.WHITE, CRIMSON)
	_button(theme, "Good", MOSS, Color.WHITE, MOSS)
	_button(theme, "Chip", PAPER, TEXT, LINE, 10, 11)
	_button(theme, "ChipOn", MOSS, SHEET, MOSS, 10, 11)
	_button(theme, "Row", Color.TRANSPARENT, TEXT, Color.TRANSPARENT, 0, 0)
	for name: String in ["Button", "Primary", "Good", "Chip", "ChipOn"]:
		theme.set_font("font", name, strong)
	theme.set_font_size("font_size", "Chip", SMALL)
	theme.set_font_size("font_size", "ChipOn", SMALL)
	theme.set_stylebox("normal", "LineEdit", box(SHEET, 10, LINE, 12, 14))
	theme.set_stylebox("focus", "LineEdit", box(Color.TRANSPARENT, 10, CRIMSON, 12, 14, 2))
	theme.set_color("font_color", "LineEdit", TEXT)
	theme.set_color("caret_color", "LineEdit", CRIMSON)
	theme.set_color("font_placeholder_color", "LineEdit", SOFT)
	theme.set_stylebox("normal", "TextEdit", box(SHEET, 10, LINE, 12, 14))
	theme.set_stylebox("focus", "TextEdit", box(Color.TRANSPARENT, 10, CRIMSON, 12, 14, 2))
	for color: Array in [["font_color", TEXT], ["caret_color", CRIMSON], ["font_placeholder_color", SOFT]]:
		theme.set_color(color[0], "TextEdit", color[1])
	theme.set_stylebox("background", "ProgressBar", box(LINE, 3, LINE, 0, 0, 0))
	theme.set_stylebox("fill", "ProgressBar", box(MOSS, 3, MOSS, 0, 0, 0))
	for part: String in ["scroll", "grabber", "grabber_highlight", "grabber_pressed"]:
		theme.set_stylebox(part, "VScrollBar", StyleBoxEmpty.new())
	return theme


## Same height digits: easier to read at a glance than the old style ones of this typeface.
static func _font(name: String) -> Font:
	var font: FontVariation = FontVariation.new()
	font.base_font = load("res://assets/fonts/%s.woff2" % name)
	font.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("lnum"): 1}
	return font


static func box(fill: Color, radius: int, border: Color, pad_y: int = 14, pad_x: int = 14, width: int = 1) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = pad_x
	style.content_margin_right = pad_x
	style.content_margin_top = pad_y
	style.content_margin_bottom = pad_y
	return style


static func _variation(theme: Theme, name: String, font: Font, size: int, color: Color) -> void:
	theme.set_type_variation(name, "Label")
	theme.set_font("font", name, font)
	theme.set_font_size("font_size", name, size)
	theme.set_color("font_color", name, color)


static func _button(theme: Theme, name: String, fill: Color, text: Color, border: Color, pad_y: int = 12, pad_x: int = 16) -> void:
	if name != "Button":
		theme.set_type_variation(name, "Button")
	theme.set_stylebox("normal", name, box(fill, 10, border, pad_y, pad_x))
	theme.set_stylebox("hover", name, box(fill, 10, border, pad_y, pad_x))
	theme.set_stylebox("pressed", name, box(fill.darkened(0.14) if fill.a > 0.0 else Color(TEXT, 0.08), 10, border, pad_y, pad_x))
	theme.set_stylebox("disabled", name, box(Color(fill, fill.a * 0.5), 10, border, pad_y, pad_x))
	theme.set_stylebox("focus", name, box(Color.TRANSPARENT, 10, GOLD if name != "Row" else Color.TRANSPARENT, pad_y, pad_x, 2))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		theme.set_color(state, name, text)
	theme.set_color("font_disabled_color", name, Color(text, 0.45))
	theme.set_constant("icon_max_width", name, 22)
	theme.set_constant("h_separation", name, 8)
