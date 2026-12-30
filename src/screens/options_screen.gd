class_name OptionsScreen
extends Screen
## Everything a character can be, to read before choosing: classes, races, backgrounds, feats and more.

const KINDS: Array[String] = ["Clases", "Razas", "Trasfondos", "Dotes", "Más"]

var _kind: int = 0


func _init() -> void:
	super()
	follows_table = false


func _build() -> void:
	var book: Dictionary = Compendium.options
	var lines: Array = [Ui.tabs(KINDS, _kind, func(index: int) -> void:
		_kind = index
		refresh())]
	match _kind:
		0:
			lines.append(Ui.grid(2, Compendium.heroes.classes.map(_card.bind(_open_class)), 12))
		1:
			lines.append(Ui.grid(2, Compendium.heroes.races.map(_card.bind(_open_race)), 12))
		2:
			for one: Dictionary in book.backgrounds:
				lines.append(Ui.card([Ui.fold(one.name, ", ".join(one.skills), func() -> Control: return Ui.prose(one.text + ["**%s**" % one.feature] + one.feature_text))]))
		3:
			lines.append(_folds("Dotes", book.feats))
		4:
			for group: Array in [["Invocaciones de brujo", book.invocations], ["Maniobras de guerrero", book.manoeuvres], ["Metamagia de hechicero", book.metamagic], ["Disciplinas de monje", book.disciplines]]:
				lines.append(Ui.label(group[0], "Heading"))
				lines.append(_folds(group[0], group[1]))
	content.add_child(Ui.margin(Ui.column(lines, 12), 16, 12))


func _folds(title: String, list: Array) -> Control:
	return Ui.card([PagedList.new(PagedList.cut(list), func(one: Dictionary) -> Control: return Ui.fold(one.name, "", func() -> Control: return Ui.prose(one.text)), 2, open_pages, title)])


func _card(one: Dictionary, open: Callable) -> Control:
	return Ui.tappable(Ui.column([ArtView.new(Compendium.get_art("heroes/" + one.id), 150, Ink.PAPER, 0.3, PartyScreen.get_face({"portrait": one.id}).y), Ui.label(one.name, "Heading"), Ui.label(one.description, "Small")], 2), open.bind(one), 4)


func _open_class(job: Dictionary) -> void:
	var book: Dictionary = Compendium.options.classes[job.id]
	var parts: Array = book.features.map(func(one: Dictionary) -> Array: return ["Nivel %d: %s" % [one.level, one.name], one.text])
	for one: Dictionary in book.subclasses:
		var text: Array = one.text.duplicate()
		for feature: Dictionary in one.features:
			text.append("**Nivel %d: %s**" % [feature.level, feature.name])
			text += feature.text
		parts.append(["%s: %s" % [book.sub_title, one.name], text])
	App.open(job.name, ReadPage.new(job.name, "Dado de golpe d%d. %s" % [job.die, job.description], parts, "heroes/" + job.id))


func _open_race(race: Dictionary) -> void:
	var book: Dictionary = Compendium.options.races[race.id]
	var text: Array = []
	for one: Array in Hero.race_traits(race.id, ""):
		text += ["**%s**" % one[0]] + (one[1] if one[1] is Array else [one[1]])
	var parts: Array = [["", text]]
	if race.id == "humano" and Hero.has_talented_human():
		var other: Array = ["Regla opcional: pregunta al GM. Cambia el +1 a todo por esto."]
		for one: Array in Hero.race_traits(race.id, "alternativo").slice(-3):
			other += ["**%s**" % one[0], one[1]]
		parts.append(["Humano con talento", other])
	for one: Dictionary in book.subraces:
		var inside: Array = [CharacterMaker.describe_bonus(one.bonus)]
		for part: Array in one.traits:
			inside += ["**%s**" % part[0]] + (part[1] if part[1] is Array else [part[1]])
		parts.append([one.name, inside])
	App.open(race.name, ReadPage.new(race.name, CharacterMaker.describe_bonus(race.bonus), parts, "heroes/" + race.id))
