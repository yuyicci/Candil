class_name ReadPage
extends Screen
## Something to read, in parts that open and close: a class, a race, a magic item…

var _title: String
var _note: String
var _parts: Array
var _art: String


## "parts" is a list of [title, paragraphs]. A part without title is always open.
func _init(title: String, note: String, parts: Array, art: String = "") -> void:
	super()
	_title = title
	_note = note
	_parts = parts
	_art = art
	follows_table = false


func _build() -> void:
	if not _art.is_empty():
		content.add_child(ArtView.new(Compendium.get_art(_art), 260, Ink.PAPER, 0.35, PartyScreen.get_face({"portrait": _art.get_file()}).y))
	var lines: Array = [Ui.column([Ui.colored(_title, "Title", Ink.CRIMSON), null if _note.is_empty() else Ui.label(_note, "Small")], 0)]
	for part: Array in _parts:
		if part[0].is_empty():
			lines.append(Ui.prose(part[1], _roll))
		else:
			lines.append(Ui.card([Ui.fold(part[0], "", func() -> Control: return Ui.prose(part[1], _roll))]))
	content.add_child(Ui.margin(Ui.column(lines, 10), 16, 6))


func _roll(dice: String) -> void:
	Table.roll(dice, _title)
