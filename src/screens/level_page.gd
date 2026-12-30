class_name LevelPage
extends Screen
## Going up a level: which class, how much health, and everything that is gained.

var _id: String
var _class: String
var _rolled: int = 0
var _shows_all: bool = false
var _footer: Button


static func open_for(id: String) -> void:
	var page: LevelPage = LevelPage.new(id)
	App.open("Subir de nivel", page, page._footer)


func _init(id: String) -> void:
	super()
	_id = id
	_class = Table.get_hero(id).classes[0].id
	follows_table = false
	_footer = Ui.button("Subir", _confirm, "Primary", "arrow-up")


func _build() -> void:
	var hero: Dictionary = Table.get_hero(_id)
	var after: Dictionary = hero.duplicate(true)
	CharacterBuilder.raise(after, _class, _rolled)
	var job: Dictionary = Hero.job_of(_class)
	_footer.text = "Subir a nivel %d" % after.level
	var classes: Array = []
	for one: Dictionary in Compendium.heroes.classes:
		if Hero.level_in(hero, one.id) > 0 or _shows_all and Hero.why_not_class(hero, one.id).is_empty():
			classes.append(Ui.button(one.name, _set_class.bind(one.id), "ChipOn" if one.id == _class else "Chip"))
	if not _shows_all:
		classes.append(Ui.button("Otra clase…", func() -> void:
			_shows_all = true
			refresh(), "Chip"))
	content.add_child(ArtView.new(Compendium.get_art("heroes/" + _class), 220, Ink.PAPER, 0.35, PartyScreen.get_face({"portrait": _class}).y))
	var lines: Array = [
		Ui.column([Ui.colored("%s, nivel %d" % [hero.name, after.level], "Title", Ink.CRIMSON), Ui.label("%s de nivel %d" % [job.name, Hero.level_in(after, _class)], "Small")], 0),
		Ui.flow(classes, 6),
		Ui.label("Solo aparecen las clases que tus características permiten combinar.", "Small") if _shows_all else null,
		Ui.label("Puntos de golpe", "Heading"),
		Ui.row([Ui.label("+%d" % (after.max_hp - hero.max_hp), "Title", false), Ui.label("Pasas de %d a %d." % [hero.max_hp, after.max_hp], "Small")], 12),
		Ui.row([Ui.expand(Ui.button("La media, sin riesgo", _take_average, "ChipOn" if _rolled == 0 else "Chip")), Ui.expand(Ui.button("Tirar d%d" % job.die if _rolled == 0 else "Has sacado %d" % _rolled, _roll, "Chip" if _rolled == 0 else "ChipOn", "dices"))], 8),
		Ui.label("Qué ganas", "Heading"),
	]
	for gain: String in _gains(hero, after):
		lines.append(Ui.row([Ui.picture("plus", 18, Ink.MOSS), Ui.label(gain, "Strong")], 8))
	for feature: Dictionary in Hero.features_at(_class, Hero.subclass_in(hero, _class), Hero.level_in(after, _class)):
		lines.append(Ui.card([Ui.fold(feature.name, "", func() -> Control: return Ui.prose(feature.text), true)]))
	content.add_child(Ui.margin(Ui.column(lines, 12), 16, 0))


## What changes besides the features: mastery, spell slots, uses and new choices.
static func _gains(hero: Dictionary, after: Dictionary) -> Array[String]:
	var result: Array[String] = []
	var mastery: int = Rules.proficiency(after.level)
	if mastery > Rules.proficiency(hero.level):
		result.append("Tu competencia sube a %s: mejoran ataques, salvaciones y habilidades" % Rules.signed(mastery))
	var before: Array = Hero.slots(hero)
	var now: Array = Hero.slots(after)
	for index: int in now.size():
		var more: int = now[index] - (before[index] if index < before.size() else 0)
		if more > 0:
			result.append("%d %s de nivel %d" % [more, "espacio de conjuro" if more == 1 else "espacios de conjuro", index + 1])
	if Hero.pact_slots(after) != Hero.pact_slots(hero):
		result.append("Tus espacios de pacto son ahora %d de nivel %d" % [Hero.pact_slots(after)[-1], Hero.pact_slots(after).size()])
	var old: Dictionary = {}
	for counter: Dictionary in Hero.counters(hero):
		old[counter.name] = counter.amount
	for counter: Dictionary in Hero.counters(after):
		if counter.amount > old.get(counter.name, 0):
			result.append("%s: %s" % [counter.name, "sin límite" if counter.amount >= 99 else str(counter.amount) + (" usos" if counter.amount > 1 else " uso")])
	var missing: Dictionary = {}
	for decision: Dictionary in Hero.pending(hero):
		missing[decision.kind + decision["class"]] = decision.count
	for decision: Dictionary in Hero.pending(after):
		var more: int = decision.count - missing.get(decision.kind + decision["class"], 0)
		if more > 0:
			result.append("Podrás elegir: %s%s" % [decision.title.to_lower().trim_prefix("elige "), " (%d)" % more if more > 1 else ""])
	return result


func _set_class(id: String) -> void:
	_class = id
	_rolled = 0
	refresh()


func _take_average() -> void:
	_rolled = 0
	refresh()


func _roll() -> void:
	if _rolled == 0:
		_rolled = Table.roll("1d%d" % Hero.job_of(_class).die, "Puntos de golpe del nuevo nivel", Dice.Mode.NORMAL, [], Table.get_hero(_id).name).total
		refresh()


func _confirm() -> void:
	App.close_page()
	Table.changed.connect(ChoicePage.open_next.bind(_id), CONNECT_ONE_SHOT | CONNECT_DEFERRED)
	Table.submit({"type": "level_up", "id": _id, "class": _class, "rolled": _rolled})
