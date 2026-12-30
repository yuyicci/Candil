class_name Home
extends Control
## Entrance: who are you today?

var _on_choose: Callable


func _init(on_choose: Callable) -> void:
	_on_choose = on_choose


func _ready() -> void:
	var art: ArtView = ArtView.new(Compendium.get_art("scenes/campamento"), 0.0, Ink.NIGHT, 0.55, 0.0)
	Ui.fill(art)
	add_child(art)
	var title: Label = Ui.colored(Edition.text("name"), "Title", Ink.SHEET)
	title.add_theme_font_size_override("font_size", 52)
	var column: VBoxContainer = Ui.column([
		title,
		Ui.colored(Edition.text("tagline"), "", Color("d5dcd3")),
		_gap(10),
		_choice("Dirijo la partida", "La aventura paso a paso, combate y mapas", "crown", true),
		_choice("Soy jugador", "Tu personaje, tus dados y lo que el GM te enseñe", "user", false),
	], 10)
	var frame: MarginContainer = Ui.margin(column, 22, int(26 + App.get_insets().y))
	add_child(frame)
	Ui.fill(frame)
	column.alignment = BoxContainer.ALIGNMENT_END


func _choice(title: String, note: String, icon_name: String, is_master: bool) -> Control:
	var fill: Color = Ink.CRIMSON if is_master else Color(Ink.SHEET, 0.96)
	var ink: Color = Color.WHITE if is_master else Ink.TEXT
	var texts: VBoxContainer = Ui.column([Ui.colored(title, "Strong", ink), Ui.colored(note, "Small", Color(ink, 0.8))], 0)
	var content: HBoxContainer = Ui.row([Ui.picture(icon_name, 28, ink), texts], 16)
	var result: Button = Ui.tappable(content, func() -> void: _on_choose.call(is_master), 14)
	for state: String in ["normal", "hover", "pressed"]:
		result.add_theme_stylebox_override(state, Ink.box(fill.darkened(0.15) if state == "pressed" else fill, 14, fill, 0, 0))
	return result


func _gap(height: float) -> Control:
	var result: Control = Control.new()
	result.custom_minimum_size.y = height
	return result
