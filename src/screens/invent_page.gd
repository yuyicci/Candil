class_name InventPage
extends Screen
## Names, rumours, trouble and treasure, for when the players go where nobody expected.

var _results: Dictionary[String, String] = {}


func _init() -> void:
	super()
	follows_table = false


## One idea of a kind, such as "Rumor", joining a piece of each list.
static func invent(kind: String) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for list: Array in Compendium.session.invent[kind]:
		parts.append(list.pick_random())
	return " ".join(parts)


func _build() -> void:
	var lines: Array = [Ui.label("Toca una tarjeta para otra idea.", "Small")]
	for kind: String in Compendium.session.invent:
		if not _results.has(kind):
			_results[kind] = invent(kind)
		lines.append(_card(kind, _results[kind], func() -> void: _results[kind] = invent(kind)))
	if not _results.has("Tesoro"):
		_results["Tesoro"] = _invent_treasure()
	lines.append(_card("Tesoro", _results["Tesoro"], func() -> void: _results["Tesoro"] = _invent_treasure()))
	content.add_child(Ui.margin(Ui.column(lines, 10), 16, 6))


func _card(title: String, text: String, renew: Callable) -> Control:
	var result: Button = Ui.tappable(Ui.row([Ui.column([Ui.label(title, "Caption"), Ui.label(text, "Strong")], 0), Ui.picture("dices", 24, Ink.CRIMSON)], 10), func() -> void:
		renew.call()
		refresh(), 12)
	result.add_theme_stylebox_override("normal", Ink.box(Ink.SHEET, 12, Ink.LINE, 0, 0))
	return result


## Coins for the level of the group and, now and then, something magical.
func _invent_treasure() -> String:
	var level: int = 1
	for hero: Dictionary in Table.state.data.characters.values():
		level = maxi(level, hero.level)
	var text: String = "%d po y %d pp" % [randi_range(2, 12) * level, randi_range(3, 30) * level]
	var modest: Array = Compendium.items.filter(func(one: Dictionary) -> bool:
		var kind: String = one.kind.to_lower()
		return kind.contains("infrecuente") or kind.contains("común"))
	if randf() < 0.45 and not modest.is_empty():
		text += ", y " + str(modest.pick_random().name)
	return text
