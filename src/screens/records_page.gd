class_name RecordsPage
extends Screen
## What the app has been writing down by itself, to erase it by parts or all at once.

## [id, title, explanation]. All but the copies are parts of the table.
const PARTS: Array[Array] = [
	["rolls", "Tiradas de dados", "Las últimas tiradas de todos."],
	["history", "Cambios de las fichas", "Los personajes se quedan como están, pero esos cambios ya no se podrán deshacer."],
	["journal", "Diario", "Lo que habéis escrito de cada sesión."],
	["progress", "Avance de la aventura", "Las escenas hechas, por dónde vais en cada campaña y lo descubierto en los mapas."],
	["copies", "Copias automáticas", "La app guarda la partida anterior al actualizarse, con su historial. Sin ellas no podrá repararse sola si se estropea."],
]


func _build() -> void:
	var lines: Array = []
	if Link.is_guest():
		lines.append(Ui.label("Estás en la mesa del GM, y su historial solo lo borra el GM. Sal de la mesa para borrar el de tu móvil."))
	else:
		lines.append(Ui.label("Los personajes, las misiones y la gente no se borran aquí.", "Small"))
	var kept: Array = PARTS.filter(func(part: Array) -> bool: return count(part[0]) > 0 and (part[0] == "copies" or not Link.is_guest()))
	for part: Array in kept:
		var clear: Button = Ui.button("Borrar", ask.bind([part[0]]), "Button", "trash-2")
		clear.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		lines.append(Ui.card([Ui.row([Ui.column([Ui.label("%s (%d)" % [part[1], count(part[0])] if part[0] != "progress" else part[1], "Strong"), Ui.label(part[2], "Small")], 2), clear], 10)]))
	if kept.is_empty():
		lines.append(Ui.label("No hay nada guardado.", "Strong"))
	elif kept.size() > 1:
		lines.append(Ui.button("Borrar todo el historial", ask.bind(kept.map(func(part: Array) -> String: return part[0])), "Primary", "trash-2"))
	content.add_child(Ui.margin(Ui.column(lines, 12), 16, 6))


## How much there is of a part.
static func count(what: String) -> int:
	var data: Dictionary = Table.state.data
	match what:
		"copies":
			return Backup.get_copies().size()
		"progress":
			return data.scenes_done.size() + data.marks.size() + data.bookmarks.size() + int(not data.scene.is_empty())
	return data[what].size()


## Asks before erasing. With a character, only what was written down about them.
static func ask(parts: Array, hero_id: String = "") -> void:
	var lines: Array = [Ui.label("¿Borrar todo el historial?" if parts.size() > 1 else "¿Borrar esto?", "Heading")]
	for part: Array in PARTS:
		if parts.has(part[0]):
			var title: String = part[1] if hero_id.is_empty() else "Cambios de " + Table.get_hero(hero_id).name
			lines.append(Ui.column([Ui.label(title, "Strong"), Ui.label(part[2], "Small")], 0))
	lines.append(Ui.label("No se puede recuperar."))
	lines.append(Ui.button("Sí, borrar", func() -> void:
		App.close_sheet()
		clear_parts(parts, hero_id)
		App.show_notice("Historial borrado"), "Primary", "trash-2"))
	lines.append(Ui.button("Dejarlo como está", App.close_sheet))
	App.show_sheet(Ui.column(lines, 12))


static func clear_parts(parts: Array, hero_id: String = "") -> void:
	if parts.has("copies"):
		Backup.clear_copies()
	var in_table: Array = parts.filter(func(part: String) -> bool: return part != "copies")
	if in_table.is_empty():
		# The copies are not part of the table, but the page has to know.
		Table.changed.emit()
	else:
		Table.submit({"type": "clear", "parts": in_table, "hero": hero_id})
