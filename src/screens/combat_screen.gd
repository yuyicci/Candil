class_name CombatScreen
extends Screen
## Turn order, health and conditions, with one big button to go on. Players see it too, without the enemies' numbers.

const WOUNDS: Array[String] = ["Derrotado", "A punto de caer", "Malherido", "Herido", "Ileso"]


func _build() -> void:
	var combat: Dictionary = Table.state.data.combat
	if combat.list.is_empty():
		_build_empty()
		return
	var is_running: bool = combat.round > 0
	var lines: Array = []
	if is_running:
		lines.append(_current_card())
		if not Link.is_guest():
			lines.append(Ui.row([Ui.button("", _step.bind(-1), "Button", "arrow-left"), Ui.expand(Ui.button("Siguiente turno", _step.bind(1), "Primary", "play"))], 8))
		elif Table.state.get_current_fighter().has("hero") and Table.can_edit(Table.state.get_body(Table.state.get_current_fighter())):
			lines.append(Ui.button("Terminar mi turno", _step.bind(1), "Primary", "check"))
		lines.append(_last_roll())
		lines.append(Ui.label("Orden de turnos", "Heading"))
	else:
		lines.append(Ui.label("Preparar combate", "Title"))
		lines.append(_difficulty())
	# Each turn opens the page of whoever has it.
	lines.append(PagedList.new(PagedList.cut(range(combat.list.size())), func(index: int) -> Control: return _row(combat.list[index], is_running and index == combat.turn), 12, open_pages, "%d/%d" % [combat.round, combat.turn], combat.turn if is_running else 0))
	if not Link.is_guest():
		if not is_running:
			lines.append(Ui.button("Tirar iniciativa y empezar", _start, "Primary", "swords"))
		lines.append(Ui.button("Añadir enemigos", _pick, "Button", "plus"))
		lines.append(Ui.button("Terminar combate" if is_running else "Vaciar la lista", _ask_end, "Button", "x"))
	lines.append(Ui.space(14))
	content.add_child(Ui.margin(Ui.column(lines, 12), 16, int(14 + App.get_insets().x)))


func _build_empty() -> void:
	content.add_child(ArtView.new(Compendium.get_art("scenes/batalla"), 380, Ink.PAPER, 0.3, 0.42))
	var lines: Array = [Ui.label("Combate", "Title")]
	if Link.is_guest() or not Table.is_master:
		lines.append(Ui.label("Cuando el GM empiece una pelea, aquí verás el orden de turnos y cuándo te toca."))
	else:
		lines.append_array([
			_numbered("1", "Elige los enemigos aquí, o pulsa «Preparar este combate» en una escena de la aventura."),
			_numbered("2", "Pulsa «Tirar iniciativa y empezar»: la app tira por todos y los ordena."),
			_numbered("3", "Pulsa «Siguiente turno» para avanzar. Al tirar un daño, la app te pregunta quién lo recibe."),
			Ui.button("Elegir enemigos", _pick, "Primary", "swords"),
		])
	content.add_child(Ui.margin(Ui.column(lines, 12), 18, 4))


func _numbered(number: String, text: String) -> Control:
	return Ui.row([Ui.colored(number, "Heading", Ink.CRIMSON, false), Ui.label(text)], 12)


func _difficulty() -> Control:
	var levels: Array[int] = []
	for hero: Dictionary in Table.state.data.characters.values():
		levels.append(hero.level)
	if levels.is_empty():
		return Ui.label("Crea los personajes en «Grupo» y aquí verás si la pelea es fácil o mortal para ellos.", "Small")
	var experience: Array[int] = []
	for one: Dictionary in Table.state.data.combat.list:
		if not one.has("hero"):
			experience.append(Rules.XP_BY_CR.get(one.cr, 0))
	var grade: int = Rules.difficulty(levels, experience)
	var color: Color = [Ink.SOFT, Ink.MOSS, Ink.GOLD, Ink.CRIMSON, Ink.CRIMSON][grade]
	return Ui.row([Ui.label("Dificultad para el grupo"), Ui.colored(Rules.DIFFICULTY_NAMES[grade], "Heading", color, false)])


func _current_card() -> Control:
	var fighter: Dictionary = Table.state.get_current_fighter()
	var body: Dictionary = Table.state.get_body(fighter)
	var is_hero: bool = fighter.has("hero")
	var is_mine: bool = is_hero and Link.is_guest() and Table.can_edit(body)
	var column: VBoxContainer = Ui.column([], 4)
	var art: Texture2D = _get_art(fighter)
	if art != null:
		column.add_child(ArtView.new(art, 220, Ink.PAPER, 0.4, _get_face(fighter)))
	var names: VBoxContainer = Ui.column([Ui.label("Ronda %d. %s" % [Table.state.data.combat.round, "¡Te toca!" if is_mine else "Es el turno de"], "Small"), Ui.colored(get_name_of(fighter), "Title", Ink.CRIMSON)], 0)
	var action: Button = null
	if not Link.is_guest() and not is_hero:
		action = Ui.button("Atacar", func() -> void: App.open("Bestiario", MonsterPage.new(Compendium.get_monster(fighter.monster))), "Good", "swords")
	elif not Link.is_guest():
		action = Ui.button("Ver ficha", func() -> void: App.open("Personaje", CharacterPage.new(fighter.hero)), "Good", "user")
	column.add_child(Ui.row([names, action], 8))
	if not body.conditions.is_empty():
		column.add_child(Ui.label(", ".join(body.conditions), "Strong"))
	var ideas: Array = Compendium.session.turn if is_hero else ([] if Link.is_guest() else Compendium.session.narrate)
	if not ideas.is_empty():
		# The same idea during the whole turn, and another one in the next.
		var at: int = (Table.state.data.combat.round * 7 + Table.state.data.combat.turn * 3) % ideas.size()
		column.add_child(Ui.row([Ui.picture("lightbulb", 18, Ink.GOLD), Ui.label(ideas[at], "Small")], 6))
	return column


## What was rolled last, so that nobody has to ask twice. Damage can be handed out from here.
func _last_roll() -> Control:
	var rolls: Array = Table.state.data.rolls
	if rolls.is_empty():
		return null
	var row: Control = TableScreen.create_roll_row(rolls[0])
	var lines: Array = [row]
	if str(rolls[0].reason).begins_with("Daño") and not Link.is_guest():
		lines.append(Ui.button("Aplicar el daño", func() -> void: App.show_sheet(TargetSheet.new(rolls[0].total)), "Chip", "swords"))
	return Ui.card(lines, 6)


func _row(fighter: Dictionary, is_current: bool) -> Control:
	var body: Dictionary = Table.state.get_body(fighter)
	var is_hero: bool = fighter.has("hero")
	var is_veiled: bool = fighter.get("is_hidden", false)
	var is_down: bool = body.hp <= 0
	var health: String = WOUNDS[clampi(body.hp, 0, 4)] if is_veiled else "%d / %d" % [body.hp, body.max_hp]
	var details: Array = [Ui.row([Ui.label(get_name_of(fighter), "Strong"), Ui.label(health, "Strong", false)], 6), Ui.health_bar(body.hp, body.max_hp)]
	var notes: PackedStringArray = PackedStringArray()
	if not is_veiled:
		notes.append("CA %d" % (Hero.armour_class(body) if is_hero else body.ac))
	if is_down and not is_veiled:
		notes.append("Caído" if is_hero else "Derrotado")
	elif not body.conditions.is_empty():
		notes.append(", ".join(body.conditions))
	if not notes.is_empty():
		details.append(Ui.label("   ".join(notes), "Caption"))
	var parts: Array = [create_portrait(fighter, 54), Ui.column(details, 4)]
	if Table.state.data.combat.round > 0:
		var initiative: Label = Ui.colored(str(fighter.initiative), "Number", Ink.CRIMSON if is_current else Ink.SOFT, false)
		initiative.custom_minimum_size.x = 30
		initiative.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		parts.push_front(initiative)
	var result: Button = Ui.tappable(Ui.row(parts, 12), _open_fighter.bind(fighter), 8)
	result.add_theme_stylebox_override("normal", Ink.box(Ink.SHEET, 12, Ink.CRIMSON if is_current else Ink.LINE, 0, 0, 2 if is_current else 1))
	if is_down:
		result.modulate.a = 0.55
	return result


static func create_portrait(fighter: Dictionary, side: float) -> Control:
	if fighter.has("hero"):
		return PartyScreen.create_portrait(Table.state.get_body(fighter), side)
	return BestiaryScreen.create_portrait(Compendium.get_monster(fighter.monster), side)


func _get_art(fighter: Dictionary) -> Texture2D:
	return PartyScreen.get_picture(Table.state.get_body(fighter)) if fighter.has("hero") else Compendium.get_monster_art(Compendium.get_monster(fighter.monster))


func _get_face(fighter: Dictionary) -> float:
	return PartyScreen.get_face(Table.state.get_body(fighter)).y if fighter.has("hero") else 0.0


## Numbers appear only when there are several of the same kind.
static func get_name_of(fighter: Dictionary) -> String:
	if fighter.has("hero"):
		return Table.state.get_body(fighter).name
	var same: int = Table.state.data.combat.list.filter(func(one: Dictionary) -> bool: return one.get("monster", "") == fighter.monster).size()
	return fighter.name if same < 2 else "%s %d" % [fighter.name, fighter.number]


func _open_fighter(fighter: Dictionary) -> void:
	if not Link.is_guest() or fighter.has("hero") and Table.can_edit(Table.state.get_body(fighter)):
		App.show_sheet(FighterSheet.new(fighter, get_name_of(fighter)))


func _pick() -> void:
	App.open("Elegir enemigos", BestiaryScreen.new(func(monster: Dictionary) -> void: App.show_sheet(CountSheet.new(monster))))


func _start() -> void:
	Table.submit({"type": "combat_start", "initiatives": {}})
	scroll_vertical = 0


func _step(amount: int) -> void:
	Table.submit({"type": "combat_step", "amount": amount})


func _ask_end() -> void:
	App.show_sheet(Ui.column([
		Ui.label("¿Terminar el combate?", "Heading"),
		Ui.label("Se quitan los enemigos. Los personajes conservan sus puntos de golpe."),
		Ui.button("Terminar", _end, "Primary"),
		Ui.button("Seguir combatiendo", App.close_sheet),
	], 12))


func _end() -> void:
	App.close_sheet()
	Table.submit({"type": "combat_end"})
