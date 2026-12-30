class_name CharacterPage
extends Screen
## The sheet of a character, in five parts. Everything with a bonus can be tapped to roll it.

const PARTS: Array[String] = ["Ficha", "Rasgos", "Magia", "Equipo", "Historia"]
const COINS: Array[Array] = [["ppt", "Platino"], ["po", "Oro"], ["pe", "Electro"], ["pp", "Plata"], ["pc", "Cobre"]]

var _id: String
var _part: String = "Ficha"
var _is_tab: bool


## "is_tab" is for the player's own tab, which has no bar over it.
func _init(id: String, is_tab: bool = false) -> void:
	super()
	_id = id
	_is_tab = is_tab


func _build() -> void:
	var hero: Dictionary = Table.get_hero(_id)
	if hero.is_empty():
		return
	content.add_child(_picture(hero))
	var parts: Array = PARTS.filter(func(part: String) -> bool: return part != "Magia" or not Hero.casters(hero).is_empty() or not hero.spells.is_empty())
	var lines: Array = [
		Ui.row([Ui.column([Ui.colored(hero.name, "Title", Ink.CRIMSON), Ui.label(Hero.describe(hero), "Small")], 0), _inspiration(hero)], 8),
		_news(hero),
		Ui.tabs(parts, parts.find(_part), func(index: int) -> void:
			_part = parts[index]
			refresh()),
	]
	match _part:
		"Ficha":
			lines.append_array(_build_sheet(hero))
		"Rasgos":
			lines.append_array(_build_features(hero))
		"Magia":
			lines.append_array(_build_magic(hero))
		"Equipo":
			lines.append_array(_build_items(hero))
		"Historia":
			lines.append_array(_build_story(hero))
	lines.append(Ui.space(14))
	content.add_child(Ui.margin(Ui.column(lines, 14), 16, 0))


## The portrait, which can be tapped to change it.
func _picture(hero: Dictionary) -> Control:
	var top: float = App.get_insets().x if _is_tab else 0.0
	var view: ArtView = ArtView.new(PartyScreen.get_picture(hero), 250 + top, Ink.PAPER, 0.35, PartyScreen.get_face(hero).y)
	var change: Button = Ui.button("Foto", _open_portrait, "Chip", "camera")
	change.size_flags_horizontal = Control.SIZE_SHRINK_END
	change.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var frame: MarginContainer = Ui.margin(change, 14, 0)
	frame.add_theme_constant_override("margin_top", int(top + 12))
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return view


func _open_portrait() -> void:
	App.open("Retrato", PortraitPage.new(_id))


func _inspiration(hero: Dictionary) -> Control:
	var star: Button = Ui.button("", _edit.bind({"inspired": not hero.inspired}), "Row", "star")
	for state: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		star.add_theme_color_override(state, Ink.GOLD if hero.inspired else Ink.LINE.darkened(0.1))
	var result: VBoxContainer = Ui.column([star, Ui.colored("Inspirado" if hero.inspired else "Inspiración", "Caption", Ink.GOLD if hero.inspired else Ink.SOFT, false)], 0)
	result.size_flags_horizontal = Control.SIZE_SHRINK_END
	return result


## What is waiting for the person: a new level or decisions to take.
func _news(hero: Dictionary) -> Control:
	var lines: Array = []
	if hero.get("can_rise", false):
		lines.append(Ui.label("¡Has ganado un nivel!", "Heading"))
		lines.append(Ui.button("Ver qué gano", LevelPage.open_for.bind(_id), "Primary", "arrow-up"))
	var left: Array = Hero.pending(hero)
	if not left.is_empty():
		lines.append(Ui.label("Te queda por elegir", "Heading"))
		for decision: Dictionary in left:
			var count: String = "" if decision.count == 1 else "%d" % decision.count
			lines.append(Ui.tappable(Ui.row([Ui.label(decision.title, "Strong"), Ui.colored(count, "Strong", Ink.CRIMSON, false), Ui.picture("chevron-right", 20, Ink.SOFT)], 8), ChoicePage.open_decision.bind(_id, decision), 5))
		lines.append(Ui.button("Elegir por mí", ChoicePage.decide_all.bind(_id), "Chip", "wand-sparkles"))
	return null if lines.is_empty() else Ui.strip(lines, Ink.GOLD, 8)


# --- Ficha

func _build_sheet(hero: Dictionary) -> Array:
	var lines: Array = [_health(hero)]
	if hero.hp <= 0:
		lines.append(_death(hero))
	var initiative: int = Hero.initiative(hero)
	lines.append(Ui.row([
		_fact("Armadura", str(Hero.armour_class(hero)), _open_armour), _fact("Iniciativa", Rules.signed(initiative), _roll.bind("Iniciativa", initiative)),
		_fact("Velocidad", Edition.describe_distance(Hero.speed(hero))), _fact("Percep. pasiva", str(Hero.passive_perception(hero))), _fact("Competencia", Rules.signed(Rules.proficiency(hero.level))),
	], 4))
	lines.append(Ui.label("Ataques", "Heading"))
	for attack: Dictionary in Hero.attacks(hero):
		lines.append(_attack(attack))
	var counters: Array = Hero.counters(hero)
	if not counters.is_empty():
		lines.append(Ui.label("Usos", "Heading"))
		for counter: Dictionary in counters:
			lines.append(_counter(counter))
	lines.append(Ui.label("Características", "Heading"))
	lines.append(Ui.grid(3, Rules.ABILITIES.map(func(id: String) -> Control: return _ability(hero, id))))
	lines.append(Ui.label("Salvaciones", "Heading"))
	lines.append(Ui.grid(2, Rules.ABILITIES.map(func(id: String) -> Control: return _check(Rules.ABILITY_NAMES[id], Hero.save_bonus(hero, id), hero.saves.has(id), "Salvación de "))))
	lines.append(Ui.label("Habilidades", "Heading"))
	var trained: Array = Hero.skills_of(hero)
	lines.append(Ui.grid(2, Rules.SKILLS.keys().map(func(skill: String) -> Control: return _check(skill, Hero.skill_bonus(hero, skill), trained.has(skill), ""))))
	lines.append(Ui.label("Descansar", "Heading"))
	lines.append(Ui.row([Ui.expand(Ui.button("Corto", _open_short_rest, "Button", "sun")), Ui.expand(Ui.button("Largo", _ask_long_rest, "Button", "moon"))]))
	lines.append(Ui.button("Imprimir la hoja", PrintSheet.open_for.bind(_id), "Button", "printer"))
	if hero.level < 20 and not hero.get("can_rise", false):
		lines.append(Ui.button("Subir de nivel", LevelPage.open_for.bind(_id), "Button", "arrow-up"))
	if Table.is_master:
		lines.append(Ui.button("Ver y deshacer cambios", func() -> void: App.open("Cambios de " + hero.name, HistoryPage.new(_id)), "Button", "scroll-text"))
	if not Link.is_guest():
		lines.append(Ui.button("Borrar personaje", _ask_delete, "Row", "trash-2"))
	return lines


func _health(hero: Dictionary) -> Control:
	var total: String = "de %d puntos de golpe" % hero.max_hp + ("\n+%d temporales" % hero.temp if hero.temp > 0 else "")
	var states: Label = null if hero.conditions.is_empty() else Ui.colored(", ".join(hero.conditions), "Strong", Ink.CRIMSON)
	return Ui.card([Ui.row([Ui.label("%d" % hero.hp, "Title", false), Ui.label(total, "Small"), Ui.button("Daño o cura", _open_health.bind(hero), "Good", "heart")]), Ui.health_bar(hero.hp, hero.max_hp), states], 8)


func _death(hero: Dictionary) -> Control:
	var text: String = "Éxitos %d de 3    Fallos %d de 3" % hero.death
	if hero.death[0] >= 3:
		text = "Estable: ya no corre peligro, pero sigue inconsciente."
	elif hero.death[1] >= 3:
		text = "Ha muerto. Habla con el GM: quizá haya una forma de volver."
	var is_over: bool = hero.death[0] >= 3 or hero.death[1] >= 3
	return Ui.strip([Ui.label("Entre la vida y la muerte", "Heading"), Ui.label(text, "Strong"), null if is_over else Ui.button("Tirada contra la muerte", _roll_death, "Primary", "skull")], Ink.CRIMSON)


func _roll_death() -> void:
	var result: Dictionary = Table.roll("1d20", "Contra la muerte", Dice.Mode.NORMAL, [], Table.get_hero(_id).name)
	_do({"type": "death", "natural": result.natural})


func _fact(title: String, value: String, action: Callable = Callable()) -> Control:
	var column: VBoxContainer = Ui.column([Ui.label(value, "Strong", false), Ui.label(title, "Caption", false)], 0)
	for child: Label in column.get_children():
		child.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	(column.get_child(1) as Label).add_theme_font_size_override("font_size", 11)
	return Ui.tappable(column, action if action.is_valid() else func() -> void: pass, 2)


func _ability(hero: Dictionary, id: String) -> Control:
	var bonus: int = Hero.modifier(hero, id)
	var column: VBoxContainer = Ui.column([Ui.label(Rules.ABILITY_NAMES[id], "Caption", false), Ui.colored(Rules.signed(bonus), "Title", Ink.CRIMSON, false), Ui.label(str(hero.scores[id]), "Small", false)], 0)
	for child: Label in column.get_children():
		child.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return _framed(Ui.tappable(column, _roll.bind(Rules.ABILITY_NAMES[id], bonus), 8))


func _attack(attack: Dictionary) -> Control:
	var hit: Button = null
	if attack.has("hit"):
		hit = Ui.button(Rules.signed(attack.hit), _roll_attack.bind(attack), "Primary")
	elif attack.has("dc"):
		hit = Ui.button("CD %d" % attack.dc, _explain_save.bind(attack), "Primary")
	return Ui.card([Ui.row([Ui.column([Ui.label(attack.name, "Strong"), Ui.label(attack.note, "Caption")], 0), hit, Ui.button(attack.damage, _roll_damage.bind(attack, false), "Button")], 8)])


func _roll_attack(attack: Dictionary) -> void:
	var follow: Array = ["Tirar el daño", func(result: Dictionary) -> void: _roll_damage(attack, result.natural == 20)]
	_ask_mode("Ataque: " + attack.name, attack.hit, follow)


func _roll_damage(attack: Dictionary, is_critical: bool) -> void:
	var dice: String = attack.damage
	if is_critical:
		dice = dice.replace(dice.get_slice("d", 0) + "d", "%dd" % (dice.get_slice("d", 0).to_int() * 2)) if dice.contains("d") else dice
	Table.roll(dice, ("Daño crítico: " if is_critical else "Daño: ") + attack.name, Dice.Mode.NORMAL, TargetSheet.create_follow(), Table.get_hero(_id).name)


func _explain_save(attack: Dictionary) -> void:
	App.show_sheet(Ui.column([
		Ui.label(attack.name, "Heading"), Ui.label(attack.note.trim_prefix("Truco. ")),
		Ui.label("El objetivo tira la salvación. Si saca menos de %d, sufre el daño." % attack.dc),
		Ui.button("Tirar el daño", func() -> void:
			App.close_sheet()
			_roll_damage(attack, false), "Primary", "dices"),
	], 12))


func _counter(counter: Dictionary) -> Control:
	var left: int = counter.amount - counter.used
	var note: String = "Vuelve con un descanso %s" % ("corto" if counter.rest == "short" else "largo")
	if counter.amount >= 99:
		return Ui.row([Ui.label(counter.name, "Strong"), Ui.label("Sin límite", "Small", false)], 8)
	var title: Control = Ui.column([Ui.label(counter.name, "Strong"), Ui.label(note, "Caption")], 0)
	if counter.amount > 6:
		return Ui.row([title, Ui.label("%d / %d" % [left, counter.amount], "Strong", false), Ui.stepper("", func(by: int) -> void: _do({"type": "counter", "name": counter.name, "amount": -by}))], 8)
	var marks: Array = []
	for number: int in counter.amount:
		marks.append(_mark("zap", number < left, func() -> void: _do({"type": "counter", "name": counter.name, "amount": 1 if number < left else -1})))
	return Ui.row([title] + marks, 0)


func _mark(icon_name: String, is_on: bool, action: Callable) -> Button:
	var mark: Button = Ui.button("", action, "Row", icon_name)
	for state: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		mark.add_theme_color_override(state, Ink.MOSS if is_on else Color(Ink.SOFT, 0.3))
	mark.custom_minimum_size = Vector2(38, 40)
	return mark


func _check(title: String, bonus: int, is_trained: bool, prefix: String) -> Control:
	var number: Label = Ui.colored(Rules.signed(bonus), "Strong", Ink.CRIMSON if is_trained else Ink.SOFT, false)
	number.custom_minimum_size.x = 28
	return Ui.tappable(Ui.row([number, Ui.label(title, "Strong" if is_trained else "", false)], 6), _roll.bind(prefix + title, bonus), 7)


func _framed(button: Button) -> Button:
	button.add_theme_stylebox_override("normal", Ink.box(Ink.SHEET, 12, Ink.LINE, 0, 0))
	return button


func _roll(reason: String, bonus: int) -> void:
	_ask_mode(reason, bonus, [])


## Asks for advantage first, because it is what people forget.
func _ask_mode(reason: String, bonus: int, follow: Array) -> void:
	var hero: Dictionary = Table.get_hero(_id)
	var options: Array = []
	for option: Array in [["Ventaja", Dice.Mode.ADVANTAGE, "Button"], ["Normal", Dice.Mode.NORMAL, "Primary"], ["Desventaja", Dice.Mode.DISADVANTAGE, "Button"]]:
		options.append(Ui.expand(Ui.button(option[0], func() -> void:
			App.close_sheet()
			Table.roll("1d20%+d" % bonus, reason, option[1], follow, hero.name), option[2])))
	var lines: Array = [Ui.label(reason, "Heading"), Ui.label("1d20 %s" % Rules.signed(bonus)), Ui.row(options, 8)]
	if hero.inspired:
		lines.append(Ui.button("Gastar la inspiración: ventaja", func() -> void:
			App.close_sheet()
			_edit({"inspired": false})
			Table.roll("1d20%+d" % bonus, reason, Dice.Mode.ADVANTAGE, follow, hero.name), "Good", "star"))
	App.show_sheet(Ui.column(lines, 12))


func _open_health(hero: Dictionary) -> void:
	App.show_sheet(FighterSheet.new({"id": hero.id, "hero": hero.id}, hero.name))


func _open_armour() -> void:
	var hero: Dictionary = Table.get_hero(_id)
	App.show_sheet(Ui.column([
		Ui.label("Armadura %d" % Hero.armour_class(hero), "Heading"),
		Ui.label("Se calcula con tu Destreza y con la armadura y el escudo que lleves puestos. Puedes cambiarlos en «Equipo»."),
		Ui.row([Ui.label("Otras mejoras (anillos, conjuros…)"), Ui.stepper(Rules.signed(hero.ac_extra), func(by: int) -> void:
			_edit({"ac_extra": Table.get_hero(_id).ac_extra + by})
			App.close_sheet())], 8),
	], 12))


func _open_short_rest() -> void:
	var hero: Dictionary = Table.get_hero(_id)
	var die: int = Hero.job_of(hero.classes[0].id).die
	var left: int = hero.level - hero.dice_used
	App.show_sheet(Ui.column([
		Ui.label("Descanso corto", "Heading"),
		Ui.label("Una hora de calma. Puedes gastar dados de golpe para curarte: te quedan %d de %d." % [left, hero.level]),
		Ui.button("Curarme con un d%d" % die, func() -> void:
			App.close_sheet()
			var result: Dictionary = Table.roll("1d%d%+d" % [die, Hero.modifier(hero, "con")], "Dado de golpe", Dice.Mode.NORMAL, ["Volver al descanso", func(_result: Dictionary) -> void: _open_short_rest()], hero.name)
			_do({"type": "hit_die", "total": result.total}), "Good", "heart") if left > 0 and hero.hp < hero.max_hp else null,
		Ui.button("Terminar el descanso", func() -> void:
			App.close_sheet()
			_do({"type": "rest", "is_long": false}), "Primary", "sun"),
	], 12))


func _ask_long_rest() -> void:
	App.show_sheet(Ui.column([Ui.label("Descanso largo", "Heading"), Ui.label("Ocho horas. Recuperas toda la vida, los conjuros, los usos y la mitad de tus dados de golpe."), Ui.button("Dormir", func() -> void:
		App.close_sheet()
		_do({"type": "rest", "is_long": true}), "Primary", "moon")], 12))


# --- Rasgos

func _build_features(hero: Dictionary) -> Array:
	var lines: Array = []
	for group: Array in get_features(hero):
		lines.append(Ui.label(group[0], "Heading"))
		lines.append(_folds(group[0], group[1]))
	return lines


## Everything the character can do, as [[title, [[name, text, note], ...]], ...].
static func get_features(hero: Dictionary) -> Array:
	var groups: Array = []
	var chosen: Array = []
	for kind: String in hero.choices:
		if not kind in ["habilidades", "pericia", "terreno"]:
			for pick: String in hero.choices[kind]:
				chosen.append([pick, _text_of(kind, pick)])
	for feat: String in hero.feats:
		chosen.append([feat, _text_of("mejora", feat)])
	groups.append(["Elegido por ti", chosen])
	for one: Dictionary in hero.classes:
		var parts: Array = []
		for level: int in range(1, one.level + 1):
			for feature: Dictionary in Hero.features_at(one.id, one.sub, level):
				if feature.name != "Mejora de característica":
					parts.append([feature.name, feature.text, "Nivel %d" % level])
		groups.append([Hero.job_of(one.id).name, parts])
	var traits: Array = Hero.race_traits(hero.race_id, hero.subrace_id)
	groups.append([hero.race, traits.map(func(part: Array) -> Array: return [part[0], part[1] if part[1] is Array else [part[1]]])])
	var background: Dictionary = Compendium.get_background(hero.background)
	if not background.is_empty():
		groups.append([background.name, [[background.feature, background.feature_text]]])
	return groups.filter(func(group: Array) -> bool: return not group[1].is_empty())


func _folds(title: String, parts: Array) -> Control:
	return Ui.card([PagedList.new(PagedList.cut(parts), func(part: Array) -> Control: return Ui.fold(part[0], part[2] if part.size() > 2 else "", func() -> Control: return Ui.prose(part[1])), 2, open_pages, "Rasgos/" + title)])


static func _text_of(kind: String, pick: String) -> Array:
	var book: Dictionary = Compendium.options
	var lists: Dictionary = {"mejora": book.feats, "invocaciones": book.invocations, "metamagia": book.metamagic, "maniobras": book.manoeuvres, "disciplinas": book.disciplines}
	for one: Dictionary in lists.get(kind, []):
		if one.name == pick:
			return one.text
	for one: Array in Compendium.heroes.styles + Compendium.heroes.pacts:
		if one[0] == pick:
			return [one[1]]
	return []


# --- Magia

func _build_magic(hero: Dictionary) -> Array:
	var lines: Array = []
	for caster: Dictionary in Hero.casters(hero):
		lines.append(Ui.card([Ui.label(caster.name, "Caption"), Ui.row([Ui.label("Dificultad para resistir tus conjuros", "Small"), Ui.label(str(caster.dc), "Number", false)]), Ui.row([Ui.label("Ataque de conjuro", "Small"), Ui.button(Rules.signed(caster.attack), _roll.bind("Ataque de conjuro", caster.attack), "Primary")])], 4))
	var slots: Array = Hero.slots(hero)
	if not slots.is_empty() or not Hero.pact_slots(hero).is_empty():
		lines.append(Ui.label("Espacios", "Heading"))
	for index: int in slots.size():
		lines.append(_slots("Nivel %d" % (index + 1), slots[index], hero.slots_used[index], {"type": "slot", "level": index + 1}))
	var pact: Array = Hero.pact_slots(hero)
	if not pact.is_empty():
		lines.append(_slots("Pacto, nivel %d" % pact.size(), pact[-1], hero.pact_used, {"type": "pact"}))
	lines.append(Ui.label("Toca una llama al gastar un espacio, o para recuperarlo.", "Small"))
	var by_level: Dictionary[int, Array] = {}
	var granted: Array[String] = Hero.granted_spells(hero)
	for spell_name: String in granted + hero.spells.map(func(known: Dictionary) -> String: return known.name):
		var level: int = Compendium.get_spell(spell_name).get("level", 0)
		if not by_level.has(level):
			by_level[level] = []
		if not by_level[level].has(spell_name):
			by_level[level].append(spell_name)
	var levels: Array = by_level.keys()
	levels.sort()
	var known_spells: Array = []
	for level: int in levels:
		by_level[level].sort()
		known_spells += by_level[level].map(func(spell_name: String) -> Array: return [level, spell_name])
	lines.append(PagedList.new(PagedList.cut(known_spells), func(one: Array) -> Control: return _spell_row(one[1], granted.has(one[1])), 0, open_pages, "Magia", 0, func(one: Array) -> Array: return ["Trucos" if one[0] == 0 else "Conjuros de nivel %d" % one[0], ""]))
	lines.append(Ui.button("Añadir otro conjuro", func() -> void: App.open("Añadir un conjuro", SpellsScreen.new(_id)), "Button", "plus"))
	return lines


func _slots(title: String, total: int, used: int, action: Dictionary) -> Control:
	var name_label: Label = Ui.label(title, "Strong", false)
	name_label.custom_minimum_size.x = 74
	var marks: Array = [name_label]
	for number: int in total:
		var is_free: bool = number < total - used
		marks.append(_mark("flame", is_free, func() -> void: _do(action.merged({"amount": 1 if is_free else -1}))))
	return Ui.row(marks, 2)


func _spell_row(spell_name: String, is_granted: bool) -> Control:
	var spell: Dictionary = Compendium.get_spell(spell_name)
	var note: String = "%s, %s%s" % [spell.time, spell.range.to_lower(), ", concentración" if spell.concentration else ""] if not spell.is_empty() else ""
	if is_granted:
		note += ". Siempre preparado"
	return Ui.tappable(Ui.row([Ui.column([Ui.label(spell_name, "Strong"), Ui.label(note, "Small")], 0), Ui.picture("chevron-right", 20, Ink.SOFT)], 8), func() -> void: App.open("Conjuro", SpellPage.new(spell, _id)), 7)


# --- Equipo

func _build_items(hero: Dictionary) -> Array:
	var coins: Array = []
	for coin: Array in COINS:
		coins.append(_fact(coin[1], str(hero.coins[coin[0]]), _open_coins.bind(coin[0], coin[1])))
	var lines: Array = [Ui.card([Ui.row(coins, 4)]), Ui.button("Añadir objetos", func() -> void: App.open("Añadir objetos", ItemsScreen.new(_id)), "Primary", "backpack")]
	var is_worn: Callable = func(index: int) -> bool: return hero.items[index].get("equipped", false)
	var all: Array = range(hero.items.size())
	var sorted: Array = all.filter(is_worn) + all.filter(func(index: int) -> bool: return not is_worn.call(index))
	lines.append(PagedList.new(PagedList.cut(sorted), func(index: int) -> Control: return _item_row(hero.items[index], index), 0, open_pages, "Equipo", 0, func(index: int) -> Array: return ["Lo que llevas puesto o en la mano" if is_worn.call(index) else "En la mochila", ""]))
	var carried: float = Hero.weight(hero)
	var limit: int = hero.scores.fue * 15
	lines.append(Ui.label("Peso: %d de %d kg%s" % [roundi(carried / 2.0), limit / 2, ". Vas demasiado cargado" if carried > limit else ""], "Small"))
	return lines


func _item_row(item: Dictionary, index: int) -> Control:
	var facts: Dictionary = Compendium.get_gear(item.name)
	var magic: Dictionary = Compendium.get_magic_item(item.name) if item.get("magic", false) else {}
	var note: String = item.get("note", "")
	if note.is_empty():
		note = magic.kind if not magic.is_empty() else ItemsScreen.describe(facts)
	var title: String = item.name + (" +%d" % item.bonus if item.get("bonus", 0) > 0 else "")
	var icon_name: String = {"arma": "swords", "armadura": "shield", "escudo": "shield"}.get(facts.get("kind", ""), "sparkles" if item.get("magic", false) else "backpack")
	return Ui.tappable(Ui.row([Ui.picture(icon_name, 22, Ink.GOLD if item.get("magic", false) else Ink.SOFT), Ui.column([Ui.label(title, "Strong"), null if note.is_empty() else Ui.label(note, "Small")], 0), Ui.label("×%d" % item.count, "Strong", false) if item.count > 1 else null], 12), func() -> void: App.show_sheet(ItemSheet.new(_id, index)), 7)


func _open_coins(coin: String, title: String) -> void:
	var edit: LineEdit = LineEdit.new()
	edit.placeholder_text = "Cuántas"
	edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	var change: Callable = func(direction: int) -> void:
		_do({"type": "coins", "coin": coin, "amount": edit.text.to_int() * direction})
		App.close_sheet()
	App.show_sheet(Ui.column([Ui.label("Monedas de " + title.to_lower(), "Heading"), edit, Ui.row([Ui.expand(Ui.button("Gastar", change.bind(-1), "Button", "minus")), Ui.expand(Ui.button("Ganar", change.bind(1), "Good", "plus"))], 8)], 12))
	edit.grab_focus()


# --- Historia

func _build_story(hero: Dictionary) -> Array:
	var background: Dictionary = Compendium.get_background(hero.background)
	var lines: Array = [Ui.label("Con cuatro frases ya sabes cómo interpretarlo. Toca el dado y saldrá una idea.", "Small")]
	for one: Array in [["rasgo", "Cómo soy", "traits"], ["ideal", "En qué creo", "ideals"], ["vinculo", "Qué me importa", "bonds"], ["defecto", "Mi defecto", "flaws"]]:
		var edit: TextEdit = _writing(hero.about.get(one[0], ""), 84, func(text: String) -> void: _edit({"about": Table.get_hero(_id).about.merged({one[0]: text}, true)}))
		var ideas: Array = background.get(one[2], [])
		var roll: Button = null
		if not ideas.is_empty():
			roll = Ui.button("", func() -> void: _edit({"about": Table.get_hero(_id).about.merged({one[0]: str(ideas.pick_random())}, true)}), "Row", "dices")
		lines.append(Ui.column([Ui.row([Ui.label(one[1], "Heading"), roll], 4), edit], 0))
	lines.append(Ui.label("Notas", "Heading"))
	lines.append(_writing(hero.notes, 150, func(text: String) -> void: _edit({"notes": text})))
	if not background.is_empty():
		lines.append(_folds("Trasfondo", [["Tu trasfondo: " + background.name, background.text]]))
	lines.append(Ui.button("Cambiar el retrato", _open_portrait, "Button", "camera"))
	return lines


## A box to write in. It is saved on leaving it.
func _writing(text: String, height: float, on_done: Callable) -> TextEdit:
	var edit: TextEdit = TextEdit.new()
	edit.text = text
	edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	edit.custom_minimum_size.y = height
	edit.focus_exited.connect(func() -> void:
		if edit.text != text:
			on_done.call(edit.text))
	return edit


func _edit(values: Dictionary) -> void:
	Table.submit({"type": "character_edit", "id": _id, "values": values})


func _do(action: Dictionary) -> void:
	Table.submit(action.merged({"id": _id}))


func _ask_delete() -> void:
	App.show_sheet(Ui.column([Ui.label("¿Borrar este personaje?", "Heading"), Ui.label("No se puede deshacer."), Ui.button("Borrar", _delete, "Primary"), Ui.button("Conservarlo", App.close_sheet)], 12))


func _delete() -> void:
	App.close_sheet()
	if not _is_tab:
		App.close_page()
	Table.submit({"type": "character_delete", "id": _id})
