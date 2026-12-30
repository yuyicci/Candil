class_name RequestPage
extends Screen
## Who has answered the master's roll, and whether they made it.


func _build() -> void:
	var request: Dictionary = Table.state.data.request
	if request.is_empty():
		return
	var heroes: Array = Table.state.data.characters.values()
	var lines: Array = [Ui.column([Ui.colored(request.skill, "Title", Ink.CRIMSON), Ui.label("Dificultad %d. Los jugadores no la ven." % request.dc, "Small")], 0)]
	if heroes.is_empty():
		lines.append(Ui.label("Todavía no hay personajes en la mesa."))
	var made: int = 0
	for hero: Dictionary in heroes:
		var answer: Control = Ui.button("Tirar por %s" % hero.name, answer_for.bind(hero), "Button", "dices")
		if request.results.has(hero.id):
			var total: int = request.results[hero.id]
			made += int(total >= request.dc)
			answer = Ui.row([Ui.colored("Lo logra" if total >= request.dc else "Falla", "Strong", Ink.MOSS if total >= request.dc else Ink.CRIMSON, false), Ui.label(str(total), "Number", false)], 10)
			answer.size_flags_horizontal = Control.SIZE_SHRINK_END
		lines.append(Ui.card([Ui.row([PartyScreen.create_portrait(hero, 46), Ui.label(hero.name, "Strong"), answer], 10)]))
	if request.results.size() >= heroes.size() and not heroes.is_empty():
		lines.append(Ui.strip([Ui.label("Lo logran %d de %d" % [made, heroes.size()], "Heading"), Ui.label("Si es algo que hacen todos juntos, basta con que lo logre la mitad.", "Small")], Ink.MOSS if made * 2 >= heroes.size() else Ink.CRIMSON))
	lines.append(Ui.button("Terminar", func() -> void:
		App.close_page()
		Table.submit({"type": "request_end"}), "Primary", "check"))
	content.add_child(Ui.margin(Ui.column(lines, 10), 16, 6))


static func answer_for(hero: Dictionary) -> void:
	var what: String = Table.state.data.request.skill
	var result: Dictionary = Table.roll("1d20%+d" % Hero.check_bonus(hero, what), what, Dice.Mode.NORMAL, [], hero.name)
	Table.submit({"type": "request_answer", "id": hero.id, "total": result.total})
