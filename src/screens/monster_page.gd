class_name MonsterPage
extends Screen
## A monster of the book. The dice in its text can be tapped.

var _monster: Dictionary


func _init(monster: Dictionary) -> void:
	super()
	_monster = monster
	follows_table = false


func _build() -> void:
	var art: Texture2D = Compendium.get_monster_art(_monster)
	if art != null:
		content.add_child(ArtView.new(art, minf(400.0, 340.0 * art.get_height() / art.get_width() + 40.0), Ink.PAPER, 0.18))
	var lines: Array = [
		Ui.column([Ui.colored(_monster.name, "Title", Ink.CRIMSON), Ui.label(_monster.kind, "Small")], 0),
		Ui.row([_stat("shield", str(_monster.ac), "Armadura"), _stat("heart", str(_monster.hp), "Vida (%s)" % _monster.dice), _stat("skull", _monster.cr if _monster.cr else "?", "Desafío")], 8),
	]
	if not _monster.speed.is_empty():
		lines.append(Ui.row([Ui.picture("footprints", 20, Ink.SOFT), Ui.label(_monster.speed)], 8))
	var abilities: Array = []
	for index: int in 6:
		abilities.append(_ability(index))
	lines.append(Ui.grid(6, abilities, 6))
	for piece: Array in _monster.text:
		if piece[0] == "#":
			lines.append(Ui.label(piece[1].capitalize(), "Heading"))
		else:
			var title: String = _get_lead(piece[1])
			lines.append(Ui.dice_text(title, piece[1].substr(title.length()).strip_edges(), func(dice: String) -> void: Table.roll(dice, _monster.name + (": " + title.trim_suffix(".") if title else ""), Dice.Mode.NORMAL, [] if dice.contains("d20") else TargetSheet.create_follow())))
	lines.append(Ui.label("%s, página %d" % [_monster.book, _monster.page], "Caption"))
	lines.append(Ui.button("Añadir al combate", _add, "Primary", "swords"))
	content.add_child(Ui.margin(Ui.column(lines, 14), 18, 14))


## The name that opens a paragraph: "Garrote grande." or "Sentidos:".
func _get_lead(text: String) -> String:
	var found: RegExMatch = RegEx.create_from_string("^[^.:]{2,60}(\\([^)]*\\))?[.:]").search(text)
	return found.get_string() if found != null else ""


func _stat(icon_name: String, value: String, note: String) -> Control:
	var number: Label = Ui.label(value, "Number", false)
	var result: PanelContainer = Ui.card([Ui.row([Ui.picture(icon_name, 20, Ink.CRIMSON), number], 8), Ui.label(note, "Caption")], 0)
	return Ui.expand(result)


func _ability(index: int) -> Control:
	var id: String = Rules.ABILITIES[index]
	var bonus: int = Rules.modifier(_monster.scores[index])
	var column: VBoxContainer = Ui.column([Ui.label(id.to_upper(), "Caption", false), Ui.label(Rules.signed(bonus), "Strong", false)], 0)
	for child: Label in column.get_children():
		child.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var result: Button = Ui.tappable(column, func() -> void: Table.roll("1d20%+d" % bonus, "%s: %s" % [_monster.name, Rules.ABILITY_NAMES[id]]), 6)
	result.add_theme_stylebox_override("normal", Ink.box(Ink.SHEET, 10, Ink.LINE, 0, 0))
	return result


func _add() -> void:
	App.show_sheet(CountSheet.new(_monster))
