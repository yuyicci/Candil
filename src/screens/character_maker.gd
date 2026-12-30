class_name CharacterMaker
extends Screen
## A few short steps, one choice each. Everything has a suggestion, so it can be done in a minute.

enum Step { RACE, SUBRACE, CLASS, BACKGROUND, NAME, KIT }

var _step: Step = Step.RACE
var _race: Dictionary = {}
var _subrace: Dictionary = {}
var _job: Dictionary = {}
var _background: Dictionary = {}
var _name: String = ""
var _level: int = 1
var _scores: Dictionary = {}
var _kit: Array[int] = []


func _init() -> void:
	super()
	follows_table = false


func _build() -> void:
	var lines: Array = []
	match _step:
		Step.RACE:
			lines = [_head("Elige una raza", ""), _gallery(Compendium.heroes.races, _choose_race)]
		Step.SUBRACE:
			lines = [_head("¿Qué tipo de %s?" % _race.name.to_lower(), "")] + _subraces().map(_subrace_card)
		Step.CLASS:
			lines = [_head("Elige una clase", "Decide cómo peleas y qué se te da bien."), _gallery(Compendium.heroes.classes, _choose_job)]
		Step.BACKGROUND:
			lines = [_head("¿Quién eras antes?", "A qué te dedicabas antes de la aventura. Te da habilidades y una historia.")] + Compendium.options.backgrounds.map(_background_card)
		Step.NAME:
			lines = _name_step()
		Step.KIT:
			lines = _kit_step()
	if _step != Step.RACE:
		lines.append(Ui.button("Volver al paso anterior", _go_back, "Row", "arrow-left"))
	content.add_child(Ui.margin(Ui.column(lines, 14), 16, 6))


func _head(title: String, note: String) -> Control:
	var bar: ProgressBar = Ui.health_bar(_step + 1, Step.size())
	bar.add_theme_stylebox_override("fill", Ink.box(Ink.CRIMSON, 3, Ink.CRIMSON, 0, 0, 0))
	return Ui.column([bar, Ui.label(title, "Title"), null if note.is_empty() else Ui.label(note, "Small")], 6)


func _gallery(options: Array, action: Callable) -> Control:
	var cards: Array = []
	for option: Dictionary in options:
		var art: ArtView = ArtView.new(Compendium.get_art("heroes/" + option.id), 180, Ink.PAPER, 0.3, PartyScreen.get_face({"portrait": option.id}).y)
		var bonus: Label = Ui.colored(describe_bonus(option.bonus), "Caption", Ink.MOSS) if option.has("bonus") else null
		var column: VBoxContainer = Ui.column([art, Ui.label(option.name, "Heading"), Ui.label(option.description, "Small"), bonus], 2)
		cards.append(Ui.tappable(column, action.bind(option), 4))
	return Ui.grid(2, cards, 12)


static func describe_bonus(bonus: Dictionary) -> String:
	if bonus.size() == 6:
		return "+1 a todo"
	var parts: PackedStringArray = PackedStringArray()
	for id: String in bonus:
		parts.append("+%d %s" % [bonus[id], Rules.ABILITY_NAMES[id]])
	return ", ".join(parts)


func _subraces() -> Array:
	var list: Array = Compendium.options.races[_race.id].subraces
	if _race.id == "humano" and Hero.has_talented_human():
		list = [
			{"id": "", "name": "Humano", "bonus": {}, "traits": [["+1 a todo", "Sirve para cualquier clase. Es el más sencillo."]]},
			{"id": "alternativo", "name": "Humano con talento", "bonus": {}, "traits": [["+1 a dos, una habilidad y una dote", "Regla opcional del manual: pregunta al GM."]]},
		]
	return list


func _subrace_card(one: Dictionary) -> Control:
	var traits: Array = [Ui.label(one.name, "Heading"), null if one.bonus.is_empty() else Ui.colored(describe_bonus(one.bonus), "Caption", Ink.MOSS)]
	for part: Array in one.traits.filter(func(trait_part: Array) -> bool: return trait_part[0] != "Mejora de Característica"):
		traits.append(Ui.column([Ui.label(part[0], "Strong"), Ui.label(part[1] if part[1].length() < 170 else part[1].left(part[1].rfind(" ", 165)) + "…", "Small")], 0))
	return _framed(Ui.tappable(Ui.column(traits, 6), _choose_subrace.bind(one), 14))


func _background_card(one: Dictionary) -> Control:
	var opening: String = one.text[0]
	var note: String = opening if opening.length() < 150 else opening.left(opening.rfind(" ", 145)) + "…"
	return _framed(Ui.tappable(Ui.column([Ui.label(one.name, "Heading"), Ui.colored(", ".join(one.skills), "Caption", Ink.MOSS), Ui.label(note, "Small")], 2), _choose_background.bind(one), 12))


func _framed(button: Button) -> Button:
	button.add_theme_stylebox_override("normal", Ink.box(Ink.SHEET, 12, Ink.LINE, 0, 0))
	return button


func _name_step() -> Array:
	var name_edit: LineEdit = LineEdit.new()
	name_edit.placeholder_text = "Nombre del personaje"
	name_edit.text = _name
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_edit.text_changed.connect(func(text: String) -> void: _name = text)
	var scores: Array = []
	for id: String in Rules.ABILITIES:
		scores.append(Ui.row([Ui.label(Rules.ABILITY_NAMES[id]), Ui.colored(Rules.signed(Rules.modifier(_scores[id])), "Strong", Ink.CRIMSON, false), Ui.stepper(str(_scores[id]), _change_score.bind(id))], 10))
	var roll: Button = Ui.button("Tirar 4d6 por cada una", _roll_scores, "Chip", "dices")
	roll.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return [
		_head("Ponle nombre", ""),
		Ui.row([PartyScreen.create_portrait({"portrait": _job.id}, 100), Ui.column([Ui.label("%s %s" % [_subrace.get("name", _race.name), _job.name.to_lower()], "Heading"), Ui.label(_background.name, "Small")], 2)], 14),
		Ui.row([name_edit, Ui.button("", _invent_name, "Button", "dices")], 8),
		Ui.row([Ui.label("Nivel", "Strong"), Ui.stepper(str(_level), _change_level)], 8),
		Ui.label("Características", "Heading"),
		Ui.label("Ya están repartidas de la mejor forma para esta clase. Cámbialas solo si quieres.", "Small"),
		roll,
		Ui.column(scores, 8),
		Ui.button("Seguir con el equipo", _go_on, "Primary", "chevron-right"),
	]


func _kit_step() -> Array:
	var lines: Array = [_head("¿Qué llevas?", "Elige una opción de cada grupo. Después podrás añadir más cosas.")]
	for group: int in _job.kit.size():
		var options: Array = _job.kit[group]
		if options.size() == 1:
			lines.append(Ui.card([Ui.label("También llevas", "Caption"), Ui.label(describe_bundle(options[0]))], 2))
			continue
		var rows: Array = []
		for index: int in options.size():
			var is_on: bool = _kit[group] == index
			rows.append(Ui.tappable(Ui.row([Ui.picture("check" if is_on else "circle", 22, Ink.MOSS if is_on else Ink.LINE.darkened(0.15)), Ui.label(describe_bundle(options[index]), "Strong" if is_on else "")], 10), _choose_kit.bind(group, index), 5))
		lines.append(Ui.card(rows, 2))
	lines.append(Ui.button("Crear personaje", _create.bind(false), "Primary", "check"))
	lines.append(Ui.button("Crear y añadir más objetos", _create.bind(true), "Button", "backpack"))
	return lines


## "Hacha de mano*2+Lanza" → "2 × Hacha de mano, Lanza"
static func describe_bundle(bundle: String) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for part: String in bundle.split("+"):
		parts.append("%s × %s" % [part.get_slice("*", 1), part.get_slice("*", 0)] if part.contains("*") else part)
	return ", ".join(parts)


func _go(step: Step) -> void:
	_step = step
	scroll_vertical = 0
	refresh()


## The back button of the phone undoes one step instead of losing the whole character.
func step_back() -> bool:
	if _step == Step.RACE:
		return false
	_go_back()
	return true


func _go_back() -> void:
	_go(Step.RACE if _step == Step.CLASS and _subraces().is_empty() else (_step - 1) as Step)


func _choose_race(race: Dictionary) -> void:
	_race = race
	_subrace = {}
	_go(Step.CLASS if _subraces().is_empty() else Step.SUBRACE)


func _choose_subrace(subrace: Dictionary) -> void:
	_subrace = {} if subrace.id.is_empty() else subrace
	_go(Step.CLASS)


func _choose_job(job: Dictionary) -> void:
	_job = job
	_scores = CharacterBuilder.suggest_scores(_race, _job, _subrace)
	_kit.assign(_job.kit.map(func(_group: Array) -> int: return 0))
	_go(Step.BACKGROUND)


func _choose_background(background: Dictionary) -> void:
	_background = background
	_go(Step.NAME)


func _choose_kit(group: int, index: int) -> void:
	_kit[group] = index
	refresh()


func _change_level(by: int) -> void:
	_level = clampi(_level + by, 1, 20)
	refresh()


func _change_score(by: int, id: String) -> void:
	_scores[id] = clampi(_scores[id] + by, 3, 20)
	refresh()


func _invent_name() -> void:
	_name = InventPage.invent("Nombre de persona")
	refresh()


## Four dice, the worst one out, six times. The best ones go where the class needs them.
func _roll_scores() -> void:
	var values: Array[int] = []
	for index: int in 6:
		var dice: Array = [randi_range(1, 6), randi_range(1, 6), randi_range(1, 6), randi_range(1, 6)]
		values.append(dice.reduce(func(sum: int, die: int) -> int: return sum + die) - dice.min())
	values.sort()
	values.reverse()
	var suggested: Dictionary = CharacterBuilder.suggest_scores(_race, _job, _subrace)
	for index: int in 6:
		var id: String = _job.priority[index]
		_scores[id] = mini(20, values[index] + suggested[id] - CharacterBuilder.SUGGESTED[index])
	refresh()


func _go_on() -> void:
	if _name.strip_edges().is_empty():
		_name = InventPage.invent("Nombre de persona")
	_go(Step.KIT)


func _create(wants_more: bool) -> void:
	var kit: Array = []
	for group: int in _kit.size():
		kit.append(_job.kit[group][_kit[group]])
	var known: Array = Table.state.data.characters.keys()
	Table.changed.connect(CharacterMaker._open_new.bind(known, wants_more), CONNECT_ONE_SHOT | CONNECT_DEFERRED)
	Table.submit({"type": "character_create", "character": CharacterBuilder.build(_name.strip_edges(), _race, _job, _level, _scores, _subrace, _background, kit)})


## Opens the character just made. As a guest it arrives a moment later, from the master's device.
static func _open_new(known: Array, wants_more: bool) -> void:
	App.close_page()
	for hero: Dictionary in Table.get_my_heroes():
		if not known.has(hero.id):
			# A player with one character already has it in their first tab.
			if Table.is_master or Table.get_my_heroes().size() > 1:
				App.open("Personaje", CharacterPage.new(hero.id))
			if wants_more:
				App.open("Añadir objetos", ItemsScreen.new(hero.id))
