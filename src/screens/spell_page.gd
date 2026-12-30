class_name SpellPage
extends Screen
## One spell. Its dice can be tapped.

var _spell: Dictionary
var _id: String


## With a character it can also be cast or forgotten.
func _init(spell: Dictionary, hero_id: String = "") -> void:
	super()
	_spell = spell
	_id = hero_id
	follows_table = false


func _build() -> void:
	var facts: Array = []
	for fact: Array in [["Lanzamiento", "time"], ["Alcance", "range"], ["Duración", "duration"], ["Componentes", "components"]]:
		facts.append(Ui.column([Ui.label(fact[0], "Caption"), Ui.label(_spell[fact[1]] if _spell[fact[1]] else "—")], 0))
	var kind: String = "Truco" if _spell.level == 0 else "Nivel %d" % _spell.level
	var lines: Array = [
		Ui.column([Ui.colored(_spell.name, "Title", Ink.MOSS), Ui.label("%s, %s" % [kind, SpellsScreen.get_summary(_spell).to_lower()], "Small")], 0),
		Ui.card([Ui.grid(2, facts, 12)]),
	]
	for text: String in _spell.text:
		lines.append(Ui.dice_text("", text, func(dice: String) -> void: Table.roll(dice, _spell.name)))
	if not _spell.classes.is_empty():
		lines.append(Ui.label("Lo aprenden: " + ", ".join(_spell.classes), "Caption"))
	if not _id.is_empty():
		lines.append_array(_actions())
	content.add_child(Ui.margin(Ui.column(lines, 14), 18, 10))


func _actions() -> Array:
	var hero: Dictionary = Table.get_hero(_id)
	var lines: Array = []
	var is_mine: bool = hero.spells.any(func(known: Dictionary) -> bool: return known.name == _spell.name)
	if not is_mine and not Hero.granted_spells(hero).has(_spell.name):
		# Outside the limits of the class: racial spells, scrolls, gifts of the master…
		lines.append(Ui.button("Añadir a mis conjuros", func() -> void:
			App.close_page()
			Table.submit({"type": "choose", "id": _id, "kind": "conjuros", "class": "extra", "picks": [_spell.name]}), "Primary", "plus"))
		return lines
	if _spell.level > 0:
		var chips: Array = []
		var slots: Array = Hero.slots(hero)
		for index: int in slots.size():
			var left: int = slots[index] - hero.slots_used[index]
			if index + 1 >= _spell.level and left > 0:
				chips.append(Ui.button("Nivel %d (quedan %d)" % [index + 1, left], _cast.bind({"type": "slot", "level": index + 1, "amount": 1}), "Primary" if chips.is_empty() else "Button"))
		var pact: Array = Hero.pact_slots(hero)
		if pact.size() >= _spell.level and pact[-1] > hero.pact_used:
			chips.append(Ui.button("Pacto (quedan %d)" % (pact[-1] - hero.pact_used), _cast.bind({"type": "pact", "amount": 1}), "Primary"))
		lines.append(Ui.label("Lanzarlo gasta un espacio" if not chips.is_empty() else "No te quedan espacios para este conjuro", "Heading"))
		lines.append(Ui.flow(chips))
	if is_mine:
		lines.append(Ui.button("Quitar de mis conjuros", func() -> void:
			App.close_page()
			Table.submit({"type": "unlearn", "id": _id, "name": _spell.name}), "Row", "trash-2"))
	return lines


func _cast(action: Dictionary) -> void:
	App.close_page()
	Table.submit(action.merged({"id": _id}))
	if _spell.concentration and not Table.get_hero(_id).conditions.has("Concentrado"):
		Table.submit({"type": "condition", "id": _id, "condition": "Concentrado"})

