class_name RulesScreen
extends Screen
## Quick rules: what to do in a turn, difficulty numbers and conditions.

var _open: String = "En tu turno"


func _init() -> void:
	super()
	follows_table = false


func _build() -> void:
	var lines: Array = []
	for section: Dictionary in Compendium.rules.sections:
		lines.append(_section(section.title, section.icon, section.intro, section["items"]))
	lines.append(_section("Estados", "zap", "Qué le pasa a quien los sufre.", Compendium.rules.conditions))
	content.add_child(Ui.margin(Ui.column(lines, 10), 16, 12))


func _section(title: String, icon_name: String, intro: String, items: Array) -> Control:
	var is_open: bool = _open == title
	var head: Button = Ui.tappable(Ui.row([Ui.picture(icon_name, 24, Ink.CRIMSON), Ui.label(title, "Heading"), Ui.picture("minus" if is_open else "plus", 20, Ink.SOFT)], 12), _toggle.bind(title))
	var parts: Array = [head]
	if is_open:
		if not intro.is_empty():
			parts.append(Ui.label(intro))
		for item: Dictionary in items:
			parts.append(Ui.column([Ui.label(item.name, "Strong"), null if item.text.is_empty() else Ui.label("\n".join(item.text))], 0))
	return Ui.card(parts, 12)


func _toggle(title: String) -> void:
	_open = "" if _open == title else title
	refresh()
