class_name SpellsScreen
extends Screen
## Search among the spells, by class and level.

var _id: String
var _query: String = ""
var _class: String = ""
var _level: int = -1
var _results: VBoxContainer = Ui.column([], 0)
var _filters: VBoxContainer = Ui.column([], 8)


## With a character, each spell offers to be added to the sheet.
func _init(hero_id: String = "") -> void:
	super()
	_id = hero_id
	follows_table = false


func _build() -> void:
	var search: LineEdit = LineEdit.new()
	search.placeholder_text = "Buscar: bola de fuego, dormir…"
	search.clear_button_enabled = true
	search.text_changed.connect(func(text: String) -> void:
		_query = text
		_search())
	content.add_child(Ui.margin(Ui.column([search, _filters, _results], 12), 16, 12))
	_fill_filters()
	if Compendium.is_loaded:
		_search()
	else:
		Compendium.loaded.connect(_search, CONNECT_ONE_SHOT)


func _fill_filters() -> void:
	Ui.clear(_filters)
	var classes: Array = []
	for one: Dictionary in Compendium.heroes.classes:
		if not one.caster.is_empty():
			classes.append(Ui.button(one.name, _set_class.bind(one.name), "ChipOn" if _class == one.name else "Chip"))
	var levels: Array = []
	for level: int in 10:
		levels.append(Ui.button("Truco" if level == 0 else str(level), _set_level.bind(level), "ChipOn" if _level == level else "Chip"))
	_filters.add_child(Ui.flow(classes, 6))
	_filters.add_child(Ui.flow(levels, 4))


func _set_class(name_wanted: String) -> void:
	_class = "" if _class == name_wanted else name_wanted
	_fill_filters()
	_search()


func _set_level(level: int) -> void:
	_level = -1 if _level == level else level
	_fill_filters()
	_search()


func _search() -> void:
	Ui.clear(_results)
	var found: Array = Compendium.find(Compendium.spells, _query, _is_wanted)
	if found.is_empty():
		_results.add_child(Ui.label("No hay ninguno así. Quita algún filtro o prueba otra palabra.", "Small"))
	_results.add_child(PagedList.new(PagedList.cut(found), _row, 0, open_pages, "%s/%d/%s" % [_class, _level, _query]))


func _row(spell: Dictionary) -> Control:
	var number: Label = Ui.colored("T" if spell.level == 0 else str(spell.level), "Number", Ink.MOSS, false)
	number.custom_minimum_size.x = 26
	return Ui.tappable(Ui.row([number, Ui.column([Ui.label(spell.name, "Strong"), Ui.label(get_summary(spell), "Small")], 0)], 12), _open_spell.bind(spell), 7)


static func get_summary(spell: Dictionary) -> String:
	return spell.school.capitalize() + (", concentración" if spell.concentration else "") + (", ritual" if spell.ritual else "")


func _is_wanted(spell: Dictionary) -> bool:
	return (_class.is_empty() or spell.classes.has(_class)) and (_level < 0 or spell.level == _level)


func _open_spell(spell: Dictionary) -> void:
	App.open("Conjuro", SpellPage.new(spell, _id))
