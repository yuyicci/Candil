class_name ItemsScreen
extends Screen
## Everything that can be carried: weapons, armour, gear and magic items. With a character, tapping + adds it.

const KINDS: Array[String] = ["Armas", "Armaduras", "Equipo", "Mágicos"]

var _id: String
var _kind: int
var _query: String = ""
var _results: VBoxContainer = Ui.column([], 8)
var _chips: MarginContainer = Ui.margin(Ui.column([]), 0)


## Without a character it is only for reading.
func _init(hero_id: String = "", kind: int = 0) -> void:
	super()
	_id = hero_id
	_kind = kind
	follows_table = false


func _build() -> void:
	var search: LineEdit = LineEdit.new()
	search.placeholder_text = "Buscar: espada, cuerda, poción…"
	search.clear_button_enabled = true
	search.text_changed.connect(func(text: String) -> void:
		_query = text
		_fill())
	var lines: Array = [search, _chips, _results]
	if not _id.is_empty():
		lines.append(Ui.button("Escribir un objeto propio", _ask_own, "Button", "pencil"))
	content.add_child(Ui.margin(Ui.column(lines, 12), 16, 6))
	_fill()


func _fill() -> void:
	Ui.clear(_chips)
	_chips.add_child(Ui.tabs(KINDS, _kind, func(index: int) -> void:
		_kind = index
		_fill()))
	Ui.clear(_results)
	var found: Array = Compendium.find(Compendium.items if _kind == 3 else Compendium.gear, _query, _is_wanted)
	if found.is_empty():
		_results.add_child(Ui.label("No hay nada así aquí. Prueba en otro grupo.", "Small"))
	_results.add_child(PagedList.new(PagedList.cut(found), _row, 8, open_pages, "%d/%s" % [_kind, _query]))


func _is_wanted(one: Dictionary) -> bool:
	return [one.kind == "arma", one.kind in ["armadura", "escudo"], one.kind in ["equipo", "paquete"], true][_kind]


## A few words with what matters of an ordinary object.
static func describe(facts: Dictionary) -> String:
	match facts.get("kind", ""):
		"arma":
			return "%s %s. %s" % [facts.damage, facts.damage_kind, facts.notes] if not facts.damage.is_empty() else facts.notes
		"armadura":
			var agility: String = "" if facts.dex == 0 else (" + Destreza" if facts.dex > 2 else " + Destreza (máx. 2)")
			return "CA %d%s. %s%s" % [facts.base, agility, facts.group.capitalize(), ". Desventaja en Sigilo" if facts.noisy else ""]
		"escudo":
			return "+2 a la CA"
		"paquete":
			return "Contiene " + ", ".join(facts.holds).replace("*", " ×").to_lower()
	return ""


func _row(one: Dictionary) -> Control:
	var is_magic: bool = _kind == 3
	var note: String = one.kind if is_magic else describe(one)
	var texts: Array = [Ui.label(one.name, "Strong"), null if note.is_empty() else Ui.label(note, "Small")]
	if not is_magic:
		texts.append(Ui.label("%s%s" % [one.cost, ", %s kg" % str(snappedf(one.weight / 2.0, 0.1)).trim_suffix(".0").replace(".", ",") if one.get("weight", 0.0) > 0.0 else ""], "Caption"))
	var open: Callable = func() -> void: App.open(one.name, ReadPage.new(one.name, one.kind, [["", one.text]]))
	var body: Button = Ui.tappable(Ui.column(texts, 0), open if is_magic else _add.bind(one), 4)
	if _id.is_empty():
		return body
	var count: int = 0
	for mine: Dictionary in Table.get_hero(_id).get("items", []):
		if mine.name == one.name:
			count = mine.count
	var parts: Array = [body, Ui.colored("×%d" % count, "Strong", Ink.MOSS, false) if count > 0 else null, Ui.button("", _add.bind(one), "Button", "plus")]
	return Ui.row(parts, 8)


func _add(one: Dictionary) -> void:
	if _id.is_empty():
		return
	if one.kind == "paquete":
		for part: String in one.holds:
			_give(part.get_slice("*", 0), maxi(1, part.get_slice("*", 1).to_int()) if part.contains("*") else 1, false)
	else:
		_give(one.name, 1, _kind == 3)
	if Link.is_guest():
		await Table.changed
	var at: int = scroll_vertical
	_fill()
	await get_tree().process_frame
	scroll_vertical = at


func _give(item: String, count: int, is_magic: bool) -> void:
	var given: Dictionary = {"name": item, "count": count}
	if is_magic:
		given.magic = true
	Table.submit({"type": "item_add", "id": _id, "item": given})


func _ask_own() -> void:
	var edit: LineEdit = LineEdit.new()
	edit.placeholder_text = "Qué es"
	App.show_sheet(Ui.column([Ui.label("Objeto propio", "Heading"), edit, Ui.button("Añadir", func() -> void:
		if not edit.text.strip_edges().is_empty():
			_give(edit.text.strip_edges(), 1, false)
			App.close_sheet()
			App.close_page(), "Primary", "plus")], 12))
	edit.grab_focus()
