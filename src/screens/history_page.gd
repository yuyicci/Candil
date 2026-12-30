class_name HistoryPage
extends Screen
## What has changed in the characters, newest first. Only the master has it, and may undo anything.

var _id: String
var _shows_all: bool = false


## With a character it shows only theirs.
func _init(hero_id: String = "") -> void:
	super()
	_id = hero_id


func _build() -> void:
	var lines: Array = [
		Ui.label("Aquí se apuntan todos los cambios de las fichas. Si alguno no te convence, deshazlo: el jugador lo verá al momento.", "Small"),
		Ui.tabs(["De los jugadores", "También los míos"], int(_shows_all), func(index: int) -> void:
			_shows_all = index == 1
			refresh()),
	]
	var entries: Array = Table.state.data.history.filter(func(entry: Dictionary) -> bool:
		return (_id.is_empty() or entry.hero == _id) and (_shows_all or entry.by_player) and Table.state.data.characters.has(entry.hero))
	if entries.is_empty():
		lines.append(Ui.label("Todavía no hay cambios.", "Small"))
	lines.append(PagedList.new(PagedList.cut(entries), _row, 10, open_pages, str(_shows_all)))
	if Table.state.data.history.any(func(entry: Dictionary) -> bool: return _id.is_empty() or entry.hero == _id):
		lines.append(Ui.button("Borrar todos los cambios", RecordsPage.ask.bind(["history"], _id), "Row", "trash-2"))
	content.add_child(Ui.margin(Ui.column(lines, 10), 16, 6))


func _row(entry: Dictionary) -> Control:
	var hero: Dictionary = Table.get_hero(entry.hero)
	var who: String = "%s, %s" % [entry.time, "el jugador" if entry.by_player else "tú"]
	return Ui.card([Ui.row([PartyScreen.create_portrait(hero, 44), Ui.column([Ui.label(hero.name, "Caption"), Ui.label(entry.text, "Strong"), Ui.label(who, "Caption")], 0), Ui.button("Deshacer", _ask.bind(entry), "Chip")], 10)])


## Asks only when other changes have to go too.
func _ask(entry: Dictionary) -> void:
	var group: Array = History.find_group(Table.state.data.history, entry.id)
	if group.size() < 2:
		_undo(entry)
		return
	var lines: Array = [Ui.label("¿Deshacer también lo que vino después?", "Heading"), Ui.label("Estos cambios dependen unos de otros:")]
	for one: Dictionary in group:
		lines.append(Ui.label("• " + one.text, "Strong"))
	lines.append(Ui.button("Deshacer los %d" % group.size(), func() -> void:
		App.close_sheet()
		_undo(entry), "Primary"))
	lines.append(Ui.button("Dejarlo como está", App.close_sheet))
	App.show_sheet(Ui.column(lines, 10))


func _undo(entry: Dictionary) -> void:
	Table.submit({"type": "undo", "entry": entry.id})
