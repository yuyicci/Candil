class_name PartyScreen
extends Screen
## The characters at the table: all of them for the master, the own ones for a player.


func _build() -> void:
	var heroes: Array = Table.state.data.characters.values() if Table.is_master else Table.get_my_heroes()
	if heroes.is_empty():
		content.add_child(ArtView.new(Compendium.get_art("scenes/viaje"), 380, Ink.PAPER, 0.3, 0.3))
		content.add_child(Ui.margin(Ui.column([
			Ui.label("El grupo" if Table.is_master else "Tu personaje", "Title"),
			Ui.label("Aquí aparecerán los personajes cuando los jugadores se conecten. También puedes crearlos tú." if Table.is_master else "Eliges raza, clase y trasfondo, y la app calcula lo demás. Son un par de minutos."),
			Ui.button("Conectar jugadores", func() -> void: App.open("Conexión", LinkPage.new(true)), "Primary", "wifi") if Table.is_master else null,
			Ui.button("Crear personaje", _create, "Button" if Table.is_master else "Primary", "plus"),
		], 12), 18, 4))
		return
	var lines: Array = [Ui.label("El grupo" if Table.is_master else "Personajes", "Title")]
	for hero: Dictionary in heroes:
		lines.append(_row(hero))
	if Table.is_master:
		lines.append(Ui.row([Ui.expand(Ui.button("Pedir tirada", func() -> void: App.show_sheet(RequestSheet.new()), "Button", "dices")), Ui.expand(Ui.button("Descansar todos", _ask_rest, "Button", "moon"))], 8))
	lines.append(Ui.button("Crear personaje", _create, "Button", "plus"))
	lines.append(Ui.space(14))
	content.add_child(Ui.margin(Ui.column(lines, 12), 16, int(14 + App.get_insets().x)))


func _row(hero: Dictionary) -> Control:
	var facts: String = "%d / %d PG   CA %d   Percepción pasiva %d" % [hero.hp, hero.max_hp, Hero.armour_class(hero), Hero.passive_perception(hero)]
	var left: int = Hero.pending(hero).size()
	var texts: VBoxContainer = Ui.column([
		Ui.label(hero.name, "Heading"), Ui.label(Hero.describe(hero), "Small"), Ui.health_bar(hero.hp, hero.max_hp), Ui.label(facts, "Caption"),
		Ui.colored("Le queda algo por elegir", "Caption", Ink.GOLD) if left > 0 else null,
	], 4)
	var result: Button = Ui.tappable(Ui.row([create_portrait(hero, 92), texts], 14), _open_hero.bind(hero), 10)
	result.add_theme_stylebox_override("normal", Ink.box(Ink.SHEET, 14, Ink.LINE, 0, 0))
	return result


static func create_portrait(hero: Dictionary, side: float) -> Control:
	var view: ArtView = ArtView.new(get_picture(hero), side, Ink.PAPER, 0.0, 0.12)
	view.custom_minimum_size.x = side
	view.close_up = get_face(hero)
	return view


## Their own photo, or the picture of the book while it has not arrived.
static func get_picture(hero: Dictionary) -> Texture2D:
	var own: Texture2D = Photos.get_texture(hero.get("photo", ""))
	return own if own != null else Compendium.get_art("heroes/" + hero.portrait)


## Where the face is in a portrait: centre and width, as fractions.
static func get_face(hero: Dictionary) -> Vector3:
	if Photos.has(hero.get("photo", "")):
		return Vector3(0.5, 0.5, 1.0)
	for job: Dictionary in Compendium.heroes.classes:
		if job.id == hero.portrait:
			return Vector3(job.face[0], job.face[1], job.face[2])
	return Vector3.ZERO


func _open_hero(hero: Dictionary) -> void:
	App.open("Personaje", CharacterPage.new(hero.id))


func _create() -> void:
	App.open("Nuevo personaje", CharacterMaker.new())


func _ask_rest() -> void:
	var rest: Callable = func(is_long: bool) -> void:
		App.close_sheet()
		for id: String in Table.state.data.characters:
			Table.submit({"type": "rest", "id": id, "is_long": is_long})
	App.show_sheet(Ui.column([
		Ui.label("Descansa todo el grupo", "Heading"),
		Ui.button("Corto: una hora", rest.bind(false), "Button", "sun"),
		Ui.button("Largo: ocho horas", rest.bind(true), "Primary", "moon"),
	], 12))
