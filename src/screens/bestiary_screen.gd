class_name BestiaryScreen
extends Screen
## Search among the monsters of the books. With "on_pick" it chooses enemies for a fight.

const RANGES: Array[Array] = [["Todos", -1.0, 99.0], ["0–1", 0.0, 1.0], ["2–4", 2.0, 4.0], ["5–10", 5.0, 10.0], ["11+", 11.0, 99.0]]

var _on_pick: Callable
var _query: String = ""
var _range: int = 0
var _only_art: bool = true
var _results: VBoxContainer = Ui.column([], 10)
var _chips: HFlowContainer = Ui.flow()


func _init(on_pick: Callable = Callable()) -> void:
	super()
	_on_pick = on_pick
	follows_table = false


func _build() -> void:
	var search: LineEdit = LineEdit.new()
	search.placeholder_text = "Buscar: ogro, dragón, zombie…"
	search.clear_button_enabled = true
	search.text_changed.connect(_on_text_changed)
	content.add_child(Ui.margin(Ui.column([search, _chips, _results], 12), 16, 12))
	_fill_chips()
	if Compendium.is_loaded:
		_search()
	else:
		_results.add_child(Ui.label(Edition.text("loading"), "Small"))
		Compendium.loaded.connect(_search, CONNECT_ONE_SHOT)


func _fill_chips() -> void:
	Ui.clear(_chips)
	for index: int in RANGES.size():
		_chips.add_child(Ui.button(("Desafío " if index == 1 else "") + str(RANGES[index][0]), _set_range.bind(index), "ChipOn" if index == _range else "Chip"))
	if Compendium.has_plain_monsters():
		_chips.add_child(Ui.button("Con dibujo", _toggle_art, "ChipOn" if _only_art else "Chip"))


func _set_range(index: int) -> void:
	_range = index
	_fill_chips()
	_search()


func _toggle_art() -> void:
	_only_art = not _only_art
	_fill_chips()
	_search()


func _on_text_changed(text: String) -> void:
	_query = text
	_search()


func _search() -> void:
	Ui.clear(_results)
	var found: Array = Compendium.find(Compendium.monsters, _query, _is_wanted)
	if found.is_empty():
		_results.add_child(Ui.label("No hay ninguno así." + (" Prueba a quitar «Con dibujo» para buscar en todos los libros." if _only_art else " Prueba con otra palabra."), "Small"))
	_results.add_child(PagedList.new(PagedList.cut(found), _row, 10, open_pages, "%d/%s/%s" % [_range, _only_art, _query]))


func _is_wanted(monster: Dictionary) -> bool:
	var value: float = get_rating(monster.cr)
	return value >= RANGES[_range][1] and value <= RANGES[_range][2] and (not _only_art or Compendium.has_art(monster))


static func get_rating(text: String) -> float:
	if text.contains("/"):
		return text.get_slice("/", 0).to_float() / maxf(1.0, text.get_slice("/", 1).to_float())
	return text.to_float()


func _row(monster: Dictionary) -> Control:
	var texts: VBoxContainer = Ui.column([
		Ui.label(monster.name, "Strong"),
		Ui.label(monster.kind.get_slice(",", 0), "Small"),
		Ui.label("CA %d   PG %d   Desafío %s" % [monster.ac, monster.hp, monster.cr if monster.cr else "?"], "Caption"),
	], 0)
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	var content_row: HBoxContainer = Ui.row([create_portrait(monster, 76), texts, Ui.picture("plus" if _on_pick.is_valid() else "chevron-right", 22, Ink.SOFT)], 14)
	return Ui.tappable(content_row, _choose.bind(monster))


static func create_portrait(monster: Dictionary, side: float) -> Control:
	var texture: Texture2D = Compendium.get_monster_art(monster)
	if texture == null:
		var empty: PanelContainer = PanelContainer.new()
		empty.add_theme_stylebox_override("panel", Ink.box(Color(Ink.LINE, 0.5), 10, Ink.LINE, int(side / 4), int(side / 4), 0))
		empty.add_child(Ui.picture("skull", side / 2, Ink.SOFT))
		return empty
	var view: ArtView = ArtView.new(texture, side, Ink.PAPER, 0.0)
	view.custom_minimum_size.x = side
	return view


func _choose(monster: Dictionary) -> void:
	if _on_pick.is_valid():
		_on_pick.call(monster)
	else:
		App.open("Bestiario", MonsterPage.new(monster))
