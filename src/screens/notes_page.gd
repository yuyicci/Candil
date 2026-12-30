class_name NotesPage
extends Screen
## Quests, people and the journal of the campaign.

const LISTS: Array[Array] = [["quests", "Misiones"], ["people", "Gente"], ["journal", "Diario"]]

var _list: int = 0


func _init(list: int = 0) -> void:
	super()
	_list = list


func _build() -> void:
	var id: String = LISTS[_list][0]
	var notes: Array = Table.state.data[id]
	var lines: Array = [Ui.tabs(LISTS.map(func(one: Array) -> String: return one[1]), _list, func(index: int) -> void:
		_list = index
		refresh())]
	if notes.is_empty():
		lines.append(Ui.label({"quests": "Todavía no hay misiones.", "people": "Aquí apuntaréis a quién habéis conocido.", "journal": "Escribid dos líneas al acabar cada sesión y nadie olvidará lo que pasó."}[id], "Small"))
	if id == "people" and Table.state.data.campaign == Edition.get_first() and _can_write() and Table.is_master and notes.size() < 5:
		lines.append(Ui.button("Cargar la gente de " + Edition.text("first_campaign_name"), _load_people, "Button", "users"))
	lines.append(PagedList.new(PagedList.cut(notes), func(note: Dictionary) -> Control: return _row(id, note), 10, open_pages, id))
	if _can_write():
		lines.append(Ui.button("Añadir", write.bind(id), "Primary", "plus"))
	content.add_child(Ui.margin(Ui.column(lines, 10), 16, 6))


static func _can_write() -> bool:
	return not Link.is_guest()


func _row(id: String, note: Dictionary) -> Control:
	var is_done: bool = note.get("is_done", false)
	var texts: Array = [Ui.label(note.title, "Strong") if not note.title.is_empty() else null, null if note.text.is_empty() else Ui.label(note.text)]
	if note.get("is_secret", false):
		texts.append(Ui.colored("Solo lo ves tú", "Caption", Ink.CRIMSON))
	var body: Button = Ui.tappable(Ui.column(texts, 2), write.bind(id, note) if _can_write() else func() -> void: pass, 10)
	body.add_theme_stylebox_override("normal", Ink.box(Ink.SHEET, 12, Ink.LINE, 0, 0))
	if is_done:
		body.modulate.a = 0.55
	if id != "quests":
		return body
	var mark: Button = Ui.button("", func() -> void:
		if _can_write():
			Table.submit({"type": "note_edit", "list": id, "id": note.id, "values": {"is_done": not is_done}}), "Row", "check" if is_done else "circle")
	for state: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		mark.add_theme_color_override(state, Ink.MOSS if is_done else Ink.LINE.darkened(0.15))
	return Ui.row([mark, body], 6)


func _load_people() -> void:
	for one: Array in Compendium.guide.people:
		if not Table.state.data.people.any(func(note: Dictionary) -> bool: return note.title == one[0]):
			Table.submit({"type": "note_add", "list": "people", "note": {"title": one[0], "text": one[1], "is_secret": true}})


## A sheet to write a note, new or already there.
static func write(id: String, note: Dictionary = {}) -> void:
	var title: LineEdit = LineEdit.new()
	title.placeholder_text = {"quests": "Qué hay que hacer", "people": "Nombre", "journal": "Título (si quieres)"}[id]
	title.text = note.get("title", "")
	var text: TextEdit = TextEdit.new()
	text.placeholder_text = "Detalles"
	text.text = note.get("text", "")
	text.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	text.custom_minimum_size.y = 130
	var secret: CheckButton = CheckButton.new()
	secret.text = "Los jugadores no lo ven"
	secret.button_pressed = note.get("is_secret", false)
	secret.visible = Table.is_master and id != "journal"
	var save: Callable = func() -> void:
		var values: Dictionary = {"title": title.text.strip_edges(), "text": text.text.strip_edges(), "is_secret": secret.button_pressed}
		if values.title.is_empty() and values.text.is_empty():
			return
		if note.is_empty():
			Table.submit({"type": "note_add", "list": id, "note": values})
		else:
			Table.submit({"type": "note_edit", "list": id, "id": note.id, "values": values})
		App.close_sheet()
	var remove: Button = null
	if not note.is_empty():
		remove = Ui.button("Borrar", func() -> void:
			App.close_sheet()
			Table.submit({"type": "note_remove", "list": id, "id": note.id}), "Row", "trash-2")
	App.show_sheet(Ui.column([Ui.label("Apuntar" if note.is_empty() else "Cambiar", "Heading"), title, text, secret, Ui.button("Guardar", save, "Primary", "check"), remove], 12))
