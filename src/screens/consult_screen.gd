class_name ConsultScreen
extends Control
## The books: monsters, spells, objects, characters and quick rules, behind one row of buttons.

static var _last: int = 0

var _bar: MarginContainer
var _area: Control = Control.new()


func _ready() -> void:
	Ui.fill(self)
	_bar = Ui.margin(Ui.column([]), 16, int(12 + App.get_insets().x))
	_bar.add_theme_constant_override("margin_bottom", 0)
	_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var column: VBoxContainer = Ui.column([_bar, _area], 0)
	add_child(column)
	Ui.fill(column)
	_show(_last)


func _show(index: int) -> void:
	var parts: Array = [["Reglas", RulesScreen], ["Conjuros", SpellsScreen], ["Objetos", ItemsScreen], ["Clases", OptionsScreen]]
	if Table.is_master:
		parts.push_front(["Bestiario", BestiaryScreen])
	index = mini(index, parts.size() - 1)
	_last = index
	Ui.clear(_bar)
	_bar.add_child(Ui.tabs(parts.map(func(one: Array) -> String: return one[0]), index, _show))
	Ui.clear(_area)
	_area.add_child(parts[index][1].new())
