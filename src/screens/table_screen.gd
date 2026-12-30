class_name TableScreen
extends Screen
## What everybody shares: the connection, the picture on the table, requests, notes and the last rolls.


func _build() -> void:
	var is_master: bool = Table.is_master
	var lines: Array = [Ui.label("La mesa", "Title"), _connection(is_master)]
	if is_master:
		lines.append(_master_tools())
	else:
		lines.append_array(_player_view())
	lines.append(Ui.button("Misiones, gente y diario", func() -> void: App.open("Notas de la campaña", NotesPage.new()), "Button", "notebook-pen"))
	var rolls: Array = Table.state.data.rolls.slice(0, 8)
	if not rolls.is_empty():
		lines.append(Ui.row([Ui.label("Últimas tiradas", "Heading"), Ui.button("Borrar", RecordsPage.ask.bind(["rolls"]), "Chip", "trash-2") if not Link.is_guest() else null], 8))
		lines.append(Ui.column(rolls.map(create_roll_row), 4))
	lines.append(Ui.button("Copias y versión", func() -> void: App.open("Copias y versión", CopiesPage.new()), "Row", "check-check"))
	lines.append(Ui.button("Borrar historial", func() -> void: App.open("Historial", RecordsPage.new()), "Row", "trash-2"))
	if not Edition.list("credits").is_empty():
		lines.append(Ui.button("Créditos y licencias", func() -> void: App.open("Créditos y licencias", CreditsPage.new()), "Row", "scroll-text"))
	lines.append(Ui.button("Volver a la portada", App.home_wanted.emit, "Row", "arrow-left"))
	lines.append(Ui.space(14))
	content.add_child(Ui.margin(Ui.column(lines, 12), 16, int(14 + App.get_insets().x)))


static func create_roll_row(roll: Dictionary) -> Control:
	var who: String = roll.get("who", "")
	var total: Label = Ui.colored(str(roll.total), "Number", Ink.MOSS if roll.natural == 20 else (Ink.CRIMSON if roll.natural == 1 else Ink.TEXT), false)
	total.custom_minimum_size.x = 40
	total.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return Ui.row([Ui.column([Ui.label(roll.reason if who.is_empty() else "%s: %s" % [who, roll.reason], "Strong"), Ui.label(roll.detail, "Caption")], 0), total], 8)


func _connection(is_master: bool) -> Control:
	var open: Callable = func() -> void: App.open("Conexión", LinkPage.new(is_master))
	match Link.role:
		Link.Role.MASTER:
			return Ui.tappable(Ui.card([Ui.row([Ui.picture("wifi", 24, Ink.MOSS), Ui.label("Mesa abierta: %d %s" % [Link.guests.size(), "jugador conectado" if Link.guests.size() == 1 else "jugadores conectados"], "Strong")])]), open)
		Link.Role.GUEST:
			var is_in: bool = Link.is_connected_to_table()
			return Ui.tappable(Ui.card([Ui.row([Ui.picture("wifi", 24, Ink.MOSS if is_in else Ink.GOLD), Ui.label("Conectado con el GM" if is_in else Link.status, "Strong")])]), open)
	return Ui.button("Conectar jugadores" if is_master else "Unirme a la mesa", open, "Primary", "wifi")


func _master_tools() -> Control:
	var tools: Array = [
		["Pedir tirada", "dices", func() -> void: App.show_sheet(RequestSheet.new())],
		["Inventar algo", "wand-sparkles", func() -> void: App.open("Inventar algo", InventPage.new())],
		["Guía de la sesión", "lightbulb", func() -> void: App.open("Guía de la sesión", GuidePage.new())],
		["Subir de nivel a todos", "arrow-up", _ask_level],
		["Cambios de los jugadores", "scroll-text", func() -> void: App.open("Cambios", HistoryPage.new())],
	]
	if not Table.state.data.shared.is_empty():
		tools.append(["Dejar de enseñar", "eye-off", SharedPage.share.bind({})])
	if not Table.state.data.request.is_empty():
		tools.append(["Ver la tirada pedida", "check", func() -> void: App.open("Tirada de grupo", RequestPage.new())])
	return Ui.grid(2, tools.map(_tool))


func _tool(one: Array) -> Control:
	var title: Label = Ui.label(one[0], "Strong")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var result: Button = Ui.tappable(Ui.column([Ui.picture(one[1], 28, Ink.CRIMSON), title], 4), one[2], 12)
	result.add_theme_stylebox_override("normal", Ink.box(Ink.SHEET, 12, Ink.LINE, 0, 0))
	return result


func _ask_level() -> void:
	App.show_sheet(Ui.column([
		Ui.label("¿Suben todos de nivel?", "Heading"), Ui.label("Cada jugador verá un aviso en su personaje y elegirá sus mejoras."),
		Ui.label(GuidePage.describe_levelling(), "Small"),
		Ui.button("Sí, se lo han ganado", func() -> void:
			App.close_sheet()
			Table.submit({"type": "grant_level"}), "Primary", "arrow-up"),
	], 12))


func _player_view() -> Array:
	var lines: Array = []
	var shared: Dictionary = Table.state.data.shared
	if not shared.is_empty():
		var open: Callable = func() -> void: App.open(shared.title, SharedPage.new())
		if not shared.get("has_mist", false):
			lines.append(Ui.tappable(ArtView.new(Compendium.get_art(shared.art), 220, Ink.PAPER, 0.0, 0.4), open))
		lines.append(Ui.button("Ver: " + shared.title, open, "Button", "map" if shared.has("map") else "image"))
	var others: Array = Table.state.data.characters.values()
	if Link.is_guest() and not others.is_empty():
		lines.append(Ui.label("El grupo", "Heading"))
		for hero: Dictionary in others:
			lines.append(Ui.row([PartyScreen.create_portrait(hero, 48), Ui.column([Ui.label(hero.name, "Strong"), Ui.health_bar(hero.hp, hero.max_hp), Ui.label(Hero.describe(hero), "Caption")], 2)], 12))
	lines.append(Ui.button("Ideas para jugar mejor", func() -> void: App.open("Ideas para jugar", GuidePage.new(false)), "Button", "lightbulb"))
	return lines
