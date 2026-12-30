extends Node
## Rules and table state. Run: godot --headless --path . res://tests/run_tests.tscn

const GOBLIN: Dictionary = {"id": "m1", "name": "Goblin", "hp": 7, "ac": 15, "scores": [8, 14, 10, 10, 8, 8], "cr": "1/4"}

var _failed: int = 0
var _count: int = 0


func _ready() -> void:
	var books: Node = Compendium
	while not books.get("is_loaded"):
		await get_tree().process_frame
	for method: Dictionary in get_method_list():
		if (method.name as String).begins_with("test_"):
			call(method.name)
	print("%d comprobaciones, %d fallos" % [_count, _failed])
	get_tree().quit(mini(1, _failed))


func _equal(what: String, actual: Variant, expected: Variant) -> void:
	_count += 1
	if actual != expected:
		_failed += 1
		printerr("FALLA %s: %s, se esperaba %s" % [what, actual, expected])


func _hero(state: TableState) -> Dictionary:
	var data: Dictionary = TableState._with_whole_numbers(JSON.parse_string(FileAccess.get_file_as_string("res://data/heroes.json")))
	var job: Dictionary = data.classes.filter(func(one: Dictionary) -> bool: return one.id == "clerigo")[0]
	var scores: Dictionary = {"fue": 14, "des": 12, "con": 14, "int": 8, "sab": 16, "car": 10}
	state.apply({"type": "character_create", "character": CharacterBuilder.build("Nara", data.races[0], job, 3, scores)})
	return state.data.characters.values()[-1]


func test_rules() -> void:
	_equal("modificador 8", Rules.modifier(8), -1)
	_equal("modificador 15", Rules.modifier(15), 2)
	_equal("competencia 4 y 5", [Rules.proficiency(4), Rules.proficiency(5), Rules.proficiency(20)], [2, 3, 6])
	_equal("espacios de mago 5", Rules.spell_slots("full", 5), [4, 3, 2])
	_equal("espacios de paladín 1, 2 y 5", [Rules.spell_slots("half", 1), Rules.spell_slots("half", 2), Rules.spell_slots("half", 5)], [[], [2], [4, 2]])
	_equal("espacios de brujo 5", Rules.spell_slots("pact", 5), [0, 0, 2])
	_equal("vida de guerrero 3", Rules.max_health(10, 3, 14), 10 + 2 + 2 * (6 + 2))
	var four: Array[int] = [1, 1, 1, 1]
	var goblins: Array[int] = [50, 50, 50, 50]
	_equal("cuatro goblins contra cuatro de nivel 1", Rules.DIFFICULTY_NAMES[Rules.difficulty(four, goblins)], "Mortal")


func test_dice() -> void:
	_equal("términos", Dice.parse("2d6 + 3 − 1d4").map(func(term: Dictionary) -> Array: return [term.sign, term.count, term.sides]), [[1, 2, 6], [1, 3, 0], [-1, 1, 4]])
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	for index: int in 200:
		var roll: Dictionary = Dice.roll("2d6+3", Dice.Mode.NORMAL, rng)
		if roll.total < 5 or roll.total > 15:
			_equal("rango de 2d6+3", roll.total, "5 a 15")
	var kept: Dictionary = Dice.roll("1d20+5", Dice.Mode.ADVANTAGE, rng)
	_equal("ventaja usa el dado elegido", kept.total, kept.natural + 5)


func test_combat() -> void:
	var state: TableState = TableState.new()
	_equal("no empieza vacío", state.apply({"type": "combat_start", "initiatives": {}}), "Añade primero algún enemigo")
	var hero: Dictionary = _hero(state)
	state.apply({"type": "combat_add", "monster": GOBLIN, "count": 2})
	var ids: Array = state.data.combat.list.map(func(one: Dictionary) -> String: return one.id)
	state.apply({"type": "combat_start", "initiatives": {hero.id: 12, ids[0]: 20, ids[1]: 5}})
	_equal("orden", state.data.combat.list.map(func(one: Dictionary) -> int: return one.initiative), [20, 12, 5])
	state.apply({"type": "health", "id": ids[1], "amount": -50})
	_equal("la vida no baja de cero", state.get_fighter(ids[1]).hp, 0)
	state.apply({"type": "combat_step", "amount": 1})
	state.apply({"type": "combat_step", "amount": 1})
	_equal("salta al derrotado y cambia de ronda", [state.data.combat.round, state.data.combat.turn], [2, 0])
	state.apply({"type": "combat_step", "amount": -1})
	_equal("se puede volver atrás", [state.data.combat.round, state.get_current_fighter().get("hero", "")], [1, hero.id])
	state.apply({"type": "combat_add", "monster": GOBLIN, "count": 1})
	_equal("numeración seguida", state.data.combat.list.map(func(one: Dictionary) -> int: return one.number).max(), 3)
	_equal("sigue siendo su turno", state.get_current_fighter().get("hero", ""), hero.id)
	state.apply({"type": "combat_remove", "id": ids[0]})
	_equal("quitar no cambia el turno", state.get_current_fighter().get("hero", ""), hero.id)
	state.apply({"type": "combat_end"})
	_equal("fin", state.data.combat.list.size(), 0)


func test_hero_health_is_shared_with_combat() -> void:
	var state: TableState = TableState.new()
	var hero: Dictionary = _hero(state)
	_equal("vida y armadura del clérigo", [hero.max_hp, Hero.armour_class(hero)], [8 + 2 + 2 * 7, 17])
	hero.temp = 5
	state.apply({"type": "health", "id": hero.id, "amount": -8})
	_equal("primero los temporales", [hero.temp, hero.hp], [0, 21])
	state.apply({"type": "slot", "id": hero.id, "level": 1, "amount": 1})
	state.apply({"type": "rest", "id": hero.id, "is_long": true})
	_equal("descanso largo", [hero.hp, hero.slots_used[0]], [24, 0])


func test_saved_game_comes_back_the_same() -> void:
	var state: TableState = TableState.new()
	_hero(state)
	state.apply({"type": "combat_add", "monster": GOBLIN, "count": 1})
	var copy: TableState = TableState.new()
	copy.load_data(JSON.parse_string(JSON.stringify(state.data)))
	_equal("guardar y cargar", copy.data, state.data)
	for index: int in 12:
		_hero(state)
	copy.load_data(JSON.parse_string(JSON.stringify(state.data)))
	_equal("el grupo vuelve en el mismo orden", copy.data.characters.keys(), state.data.characters.keys())
	var home: Dictionary = Table.state.data
	Table.show_visit(JSON.parse_string(JSON.stringify(state.create_view())))
	_equal("y los jugadores lo ven igual", Table.state.data.characters.keys(), state.data.characters.keys())
	Table.state.data = home


func test_books() -> void:
	var beasts: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/compendium/monsters.json"))
	var art: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/compendium/art.json"))
	_equal("monstruos completos", beasts.filter(func(one: Dictionary) -> bool: return one.scores.size() != 6 or one.hp < 1 or one.name.length() < 3).size(), 0)
	_equal("dibujos en su sitio", art.values().filter(func(id: String) -> bool: return not FileAccess.file_exists("res://data/art/monsters/%s.art" % id)).size(), 0)
	var heroes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/heroes.json"))
	for one: Dictionary in heroes.classes + heroes.races:
		_equal("retrato de " + one.name, FileAccess.file_exists("res://data/art/heroes/%s.art" % one.id), true)


func _fresh(job_id: String, level: int, race_index: int = 0, background: int = 0) -> Dictionary:
	var books: Node = Compendium
	var job: Dictionary = Hero.job_of(job_id)
	var race: Dictionary = books.get("heroes").races[race_index]
	return CharacterBuilder.build("Prueba", race, job, level, CharacterBuilder.suggest_scores(race, job), {}, books.get("options").backgrounds[background])


func test_armour_and_attacks() -> void:
	var fighter: Dictionary = _fresh("guerrero", 1)
	fighter.scores = {"fue": 16, "des": 14, "con": 14, "int": 8, "sab": 10, "car": 10}
	fighter.items = [{"name": "Cota de malla", "count": 1, "equipped": true}, {"name": "Escudo", "count": 1, "equipped": true}, {"name": "Espada larga", "count": 1, "equipped": true, "bonus": 1}]
	_equal("cota de malla y escudo", Hero.armour_class(fighter), 18)
	var sword: Dictionary = Hero.attacks(fighter)[0]
	_equal("espada larga +1", [sword.hit, sword.damage], [6, "1d8+4"])
	fighter.choices.estilo = ["Defensa"]
	_equal("estilo Defensa", Hero.armour_class(fighter), 19)
	HeroActions.apply(fighter, {"type": "item_add", "item": {"name": "Armadura de placas", "count": 1}})
	HeroActions.apply(fighter, {"type": "item_edit", "index": 3, "values": {"equipped": true}})
	_equal("ponerse otra armadura quita la primera", [fighter.items[0].equipped, Hero.armour_class(fighter)], [false, 21])
	var barbarian: Dictionary = _fresh("barbaro", 1)
	barbarian.scores.merge({"des": 14, "con": 16}, true)
	barbarian.items = []
	_equal("bárbaro sin armadura", Hero.armour_class(barbarian), 15)
	var monk: Dictionary = _fresh("monje", 5)
	monk.scores.merge({"des": 16, "sab": 14, "fue": 10}, true)
	monk.items = []
	_equal("monje de nivel 5", [Hero.armour_class(monk), Hero.speed(monk) - monk.speed, Hero.attacks(monk)[0].damage], [15, 10, "1d6+3"])


func test_level_up() -> void:
	var wizard: Dictionary = _fresh("mago", 1)
	var before: int = wizard.max_hp
	HeroActions.apply(wizard, {"type": "level_up", "class": "mago", "rolled": 0})
	_equal("vida media de mago", wizard.max_hp - before, 4 + Hero.modifier(wizard, "con"))
	_equal("mago 2 elige tradición", Hero.pending(wizard).any(func(one: Dictionary) -> bool: return one.kind == "subclase"), true)
	_equal("espacios de mago 2", Hero.slots(wizard), [3])
	HeroActions.apply(wizard, {"type": "level_up", "class": "mago", "rolled": 6})
	_equal("tirar el dado", wizard.max_hp - before, 10 + 2 * Hero.modifier(wizard, "con"))
	wizard.scores.merge({"fue": 13, "int": 16}, true)
	_equal("requisito de multiclase", [Hero.why_not_class(wizard, "guerrero").is_empty(), Hero.why_not_class(wizard, "paladin").is_empty()], [true, wizard.scores.car >= 13])
	var paladin: Dictionary = _fresh("paladin", 5)
	HeroActions.apply(paladin, {"type": "level_up", "class": "hechicero", "rolled": 0})
	_equal("multiclase paladín 5 y hechicero 1", [paladin.level, Hero.slots(paladin)], [6, [4, 2]])


## Every class, from 1 to 20, with every decision taken: nothing may be left hanging or repeated.
func test_every_class_to_twenty() -> void:
	for job: Dictionary in Compendium.get("heroes").classes:
		var hero: Dictionary = _fresh(job.id, 1, 1)
		for level: int in range(1, 21):
			for step: int in 40:
				var left: Array = Hero.pending(hero)
				if left.is_empty():
					break
				HeroActions.apply(hero, Choices.suggest(hero, left[0]))
			var hanging: Array = Hero.pending(hero).map(func(one: Dictionary) -> String: return "%s %d" % [one.kind, one.count])
			if not hanging.is_empty():
				_equal("%s %d sin decisiones pendientes" % [job.name, level], hanging, [])
			if level < 20:
				HeroActions.apply(hero, {"type": "level_up", "class": job.id, "rolled": 0})
		var names: Array = hero.spells.map(func(one: Dictionary) -> String: return one.name)
		_equal("%s llega a 20" % job.name, [hero.level, Hero.attacks(hero).is_empty(), names.size() == Array(names).reduce(func(seen: Array, one: String) -> Array: return seen if seen.has(one) else seen + [one], []).size()], [20, false, true])


func test_kits_exist() -> void:
	var books: Node = Compendium
	var unknown: Array = []
	for job: Dictionary in books.get("heroes").classes:
		for group: Array in job.kit:
			for option: String in group:
				var hero: Dictionary = {"items": []}
				CharacterBuilder.add_bundle(hero, option)
				unknown += hero.items.filter(func(item: Dictionary) -> bool: return books.call("get_gear", item.name).is_empty()).map(func(item: Dictionary) -> String: return item.name)
	_equal("todo el equipo inicial está en el catálogo", unknown, [])


func test_rest_and_death() -> void:
	var monk: Dictionary = _fresh("monje", 4)
	HeroActions.apply(monk, {"type": "counter", "name": "Ki", "amount": 3})
	_equal("gastar ki", Hero.counters(monk)[0].used, 3)
	HeroActions.apply(monk, {"type": "rest", "is_long": false})
	_equal("el ki vuelve con un descanso corto", Hero.counters(monk)[0].used, 0)
	monk.hp = 0
	for natural: int in [12, 1, 5]:
		HeroActions.apply(monk, {"type": "death", "natural": natural})
	_equal("un 1 cuenta doble", monk.death, [1, 3])
	monk.death = [0, 0]
	HeroActions.apply(monk, {"type": "death", "natural": 20})
	_equal("un 20 levanta", monk.hp, 1)


func test_players_see_only_what_they_may() -> void:
	var state: TableState = TableState.new()
	var hero: Dictionary = _hero(state)
	hero.owner = "ana"
	state.apply({"type": "combat_add", "monster": GOBLIN, "count": 1})
	var goblin: Dictionary = state.data.combat.list[-1]
	state.apply({"type": "note_add", "list": "people", "note": {"title": "Traidor", "text": "", "is_secret": true}})
	state.apply({"type": "request", "skill": "Sigilo", "dc": 17})
	state.apply({"type": "roll", "roll": {"total": 9, "reason": "", "detail": "", "natural": 9, "is_secret": true}})
	_equal("la emboscada no se ve antes de empezar", state.create_view().combat.list.size(), 0)
	state.apply({"type": "combat_start", "initiatives": {}})
	state.apply({"type": "health", "id": goblin.id, "amount": -5})
	var view: Dictionary = state.create_view()
	var seen: Dictionary = view.combat.list.filter(func(one: Dictionary) -> bool: return not one.has("hero"))[0]
	_equal("vida y armadura del enemigo ocultas", [seen.hp, seen.max_hp, seen.ac], [2, 4, 0])
	_equal("secretos fuera", [view.people.size(), view.request.has("dc"), view.rolls.size()], [0, false, 0])
	var link: GDScript = load("res://src/core/link.gd")
	var allowed: Callable = func(action: Dictionary, who: String) -> bool: return link.is_allowed(action, who, state)
	_equal("cada cual lo suyo", [allowed.call({"type": "health", "id": hero.id, "amount": -1}, "ana"), allowed.call({"type": "health", "id": hero.id, "amount": -1}, "luis"), allowed.call({"type": "health", "id": goblin.id, "amount": -1}, "ana")], [true, false, false])
	_equal("nadie se hace GM", [allowed.call({"type": "combat_end"}, "ana"), allowed.call({"type": "character_edit", "id": hero.id, "values": {"owner": "luis"}}, "ana")], [false, false])


func test_coming_back_to_the_table() -> void:
	var state: TableState = TableState.new()
	var mine: Dictionary = _fresh("picaro", 1)
	mine.merge({"id": "h2", "changes": 3}, true)
	_equal("entra", [state.welcome(mine, "ana"), state.data.characters.size()], [true, 1])
	mine.changes = 5
	mine.coins.po = 99
	state.welcome(mine, "ana")
	var here: Dictionary = state.data.characters.values()[0]
	_equal("vuelve con lo hecho en casa y sin repetirse", [state.data.characters.size(), here.coins.po, here.owner], [1, 99, "ana"])
	mine.changes = 1
	mine.coins.po = 0
	state.welcome(mine, "ana")
	_equal("lo más antiguo no pisa lo nuevo", state.data.characters.values()[0].coins.po, 99)


func test_old_characters_are_upgraded() -> void:
	var state: TableState = TableState.new()
	state.load_data({"characters": {"h2": {"id": "h2", "name": "Borin", "race": "Enano", "job": "Guerrero", "portrait": "guerrero", "level": 3, "scores": {"fue": 16, "des": 10, "con": 16, "int": 8, "sab": 12, "car": 8}, "hp": 20, "max_hp": 31, "temp": 0, "slots_used": [0, 0, 0, 0, 0, 0, 0, 0, 0], "dice_used": 1, "conditions": [], "skills": ["Atletismo", "Percepción"], "saves": ["fue", "con"], "ac": 18, "attacks": []}}})
	var hero: Dictionary = state.data.characters.h2
	_equal("personaje de la primera versión", [hero.version, hero.name, hero.hp, hero.max_hp, hero.level, hero.classes[0].level], [2, "Borin", 20, 31, 3, 3])


func test_adventure() -> void:
	var books: Node = Compendium
	var lost: Array = []
	for scene: String in books.get("guide").scenes:
		for foe: Array in books.get("guide").scenes[scene].get("foes", []):
			if books.call("get_monster_named", foe[0]).is_empty():
				lost.append(foe[0])
	_equal("todos los enemigos de la aventura tienen ficha", lost, [])
	var pictures: Array = books.get("adventure").places.map(func(place: Dictionary) -> String: return place.map).filter(func(map: String) -> bool: return not map.is_empty())
	_equal("todos los mapas están", pictures.filter(func(map: String) -> bool: return not FileAccess.file_exists("res://data/art/adventure/%s.art" % map)), [])


func test_campaigns() -> void:
	var books: Node = Compendium
	var broken: Array = []
	for campaign: Dictionary in books.get("catalogue").campaigns:
		books.call("open_campaign", campaign.id)
		var story: Dictionary = books.get("adventure")
		if story.id != campaign.id or not FileAccess.file_exists("res://data/art/%s.art" % campaign.get("art", "campaigns/%s-portada" % campaign.id)):
			broken.append(campaign.id)
		var ids: Array = story.places.map(func(place: Dictionary) -> String: return place.id)
		for id: String in campaign.get("tips", {}):
			if not ids.has(id):
				broken.append("%s: consejo de %s" % [campaign.id, id])
		for place: Dictionary in story.places:
			var titles: Dictionary = {}
			for scene: Dictionary in place.scenes:
				if titles.has(scene.title) or scene.body.is_empty():
					broken.append("%s/%s" % [place.id, scene.title])
				titles[scene.title] = true
				for foe: Array in scene.get("foes", []):
					if books.call("get_monster_named", foe[0]).is_empty():
						broken.append(foe[0])
			for map: Dictionary in place.maps:
				for size: String in ["", "-s"] if campaign.id != Edition.get_first() else [""]:
					if not FileAccess.file_exists("res://data/art/%s%s.art" % [map.art, size]):
						broken.append(map.art)
	_equal("la aventura se abre entera", broken, [])
	var state: TableState = TableState.new()
	state.load_data({"scene": "camino/1. El farol", "scenes_done": [], "characters": {}})
	_equal("una partida sin campaña empieza en Vadogrís", [state.data.campaign, state.data.scene], ["vadogris", "camino/1. El farol"])


## The fights of the adventure must be fair for the four characters it says.
func test_fights_are_fair() -> void:
	var levels: Dictionary = {"camino": 1, "vadogris": 1, "molino": 2, "torre": 3}
	var hard: Array = []
	for scene: String in Compendium.guide.scenes:
		var foes: Array[int] = []
		for foe: Array in Compendium.guide.scenes[scene].get("foes", []):
			for index: int in int(foe[1]):
				foes.append(Rules.XP_BY_CR[str(Compendium.get_monster_named(foe[0]).cr)])
		var level: int = levels.get(scene.get_slice("/", 0), 1)
		if not foes.is_empty():
			var grade: int = Rules.difficulty([level, level, level, level] as Array[int], foes)
			print("  %s: dificultad %d de 4" % [scene, grade])
			if grade == 4 and not scene.begins_with("torre"):
				hard.append(scene)
	_equal("ningún combate es mortal antes de la torre", hard, [])


## The licence asks for these exact words.
func test_credits() -> void:
	var words: String = " ".join(Edition.list("credits").map(func(part: Array) -> String: return part[1]))
	_equal("la atribución del SRD está", words.contains("Esta obra incluye materiales extraídos del Documento de referencia del sistema 5.1 (\"SRD 5.1\") de Wizards of the Coast LLC") and words.contains("https://creativecommons.org/licenses/by/4.0/legalcode.es"), true)


## A mistake in a screen nobody opened must also be noticed.
func test_every_script_loads() -> void:
	var bad: Array[String] = []
	for folder: String in ["core", "ui", "screens"]:
		for file: String in DirAccess.get_files_at("res://src/" + folder):
			if file.ends_with(".gd"):
				var script: GDScript = load("res://src/%s/%s" % [folder, file])
				if script == null or not script.can_instantiate():
					bad.append(file)
	_equal("todos los scripts cargan", bad, [] as Array[String])


func test_granted_spells() -> void:
	var lost: Array = []
	for group: String in ["always", "terrain"]:
		for rows: Array in Compendium.granted[group].values():
			lost += rows.filter(func(row: Array) -> bool: return Compendium.get_spell(row[1]).is_empty())
	_equal("todos los conjuros de dominio existen", lost, [])
	var cleric: Dictionary = _fresh("clerigo", 3)
	var before: int = Hero.pending(cleric).filter(func(one: Dictionary) -> bool: return one.kind == "conjuros")[0].count
	HeroActions.apply(cleric, {"type": "choose", "kind": "subclase", "class": "clerigo", "picks": ["vida"]})
	_equal("dominio de la vida a nivel 3", Hero.granted_spells(cleric), ["Bendición", "Curar heridas", "Arma espiritual", "Restablecimiento menor"] as Array[String])
	HeroActions.apply(cleric, {"type": "choose", "kind": "conjuros", "class": "extra", "picks": ["Escudo"]})
	_equal("ni el dominio ni los añadidos gastan preparados", Hero.pending(cleric).filter(func(one: Dictionary) -> bool: return one.kind == "conjuros")[0].count, before)


func test_arriving_late_to_a_fight() -> void:
	var state: TableState = TableState.new()
	state.apply({"type": "combat_add", "monster": GOBLIN, "count": 2})
	state.apply({"type": "combat_start", "initiatives": {}})
	var turn: String = state.get_current_fighter().id
	var late: Dictionary = _fresh("picaro", 1)
	late.id = "h9"
	state.welcome(late, "ana")
	_equal("entra en el orden sin cambiar el turno", [state.data.combat.list.size(), state.get_current_fighter().id], [3, turn])


func test_the_master_can_undo() -> void:
	var state: TableState = TableState.new()
	state.keeps_history = true
	var hero: Dictionary = _hero(state)
	hero.owner = "ana"
	var do: Callable = func(action: Dictionary) -> void: state.apply(action.merged({"id": hero.id}), true)
	var entry: Callable = func(kind: String) -> String: return state.data.history.filter(func(one: Dictionary) -> bool: return one.type == kind)[0].id
	do.call({"type": "health", "amount": 0})
	_equal("lo que no cambia nada no se apunta", state.data.history.size(), 0)
	do.call({"type": "coins", "coin": "po", "amount": 500})
	do.call({"type": "health", "amount": -10})
	do.call({"type": "coins", "coin": "po", "amount": -5})
	state.apply({"type": "undo", "entry": state.data.history[-1].id})
	_equal("quitar el oro inventado respeta lo gastado y el daño", [hero.coins.po, hero.hp, state.data.history.size()], [5, 14, 2])
	var original: Dictionary = hero.duplicate(true)
	do.call({"type": "level_up", "class": "clerigo", "rolled": 8})
	do.call({"type": "choose", "kind": "mejora", "class": "", "picks": [], "scores": {"con": 2}})
	_equal("subió de nivel y de Constitución", [hero.level, hero.scores.con], [4, 16])
	_equal("la mejora depende del nivel", History.find_group(state.data.history, entry.call("level_up")).size(), 2)
	state.apply({"type": "undo", "entry": entry.call("level_up")})
	_equal("todo vuelve como estaba", History.compare(original, hero), [])
	do.call({"type": "item_add", "item": {"name": "Placas", "count": 1}})
	do.call({"type": "slot", "level": 1, "amount": 1})
	state.apply({"type": "undo", "entry": entry.call("item_add")})
	_equal("se va el objeto y no el conjuro gastado", [hero["items"].any(func(one: Dictionary) -> bool: return one.name == "Placas"), hero.slots_used[0]], [false, 1])
	_equal("el jugador ni lo ve ni lo puede usar", [state.create_view().has("history"), load("res://src/core/link.gd").is_allowed({"type": "undo", "id": hero.id, "entry": "c1"}, "ana", state)], [false, false])
	var home: Dictionary = hero.duplicate(true)
	hero.home_id = "h2"
	home.merge({"id": "h2", "changes": hero.changes + 1}, true)
	home.coins.po = 9999
	state.welcome(home, "ana")
	_equal("los cambios hechos en casa se apuntan", [hero.coins.po, state.data.history[0].type], [9999, "home"])
	state.apply({"type": "undo", "entry": state.data.history[0].id})
	state.welcome(home, "ana")
	_equal("y al deshacerlos no vuelven", hero.coins.po, 5)
	var copy: TableState = TableState.new()
	copy.load_data(JSON.parse_string(JSON.stringify(state.data)))
	_equal("el historial se guarda", copy.data.history, state.data.history)


func test_photos() -> void:
	var picture: Image = Image.create_empty(300, 200, false, Image.FORMAT_RGB8)
	picture.fill_rect(Rect2i(200, 0, 100, 200), Color.RED)
	var id: String = Photos.keep(picture, Rect2(0.7, 0.0, 0.3, 0.45))
	_equal("la foto se guarda y se lee", [Photos.is_id(id), Photos.get_texture(id).get_size(), Photos.get_id(Photos.read(id))], [true, Vector2(640, 640), id])
	_equal("recorta donde se le dice", Photos.get_texture(id).get_image().get_pixel(320, 320).r > 0.9, true)
	_equal("no se sale de su carpeta", [Photos.has("../table"), Photos.has("")], [false, false])
	var bytes: PackedByteArray = picture.save_jpg_to_buffer()
	_equal("una foto derecha", Photos.decode(bytes).get_size(), Vector2i(300, 200))
	# What a camera adds when the phone is held upright.
	var turned: PackedByteArray = PackedByteArray([0xFF, 0xD8, 0xFF, 0xE1, 0, 34, 0x45, 0x78, 0x69, 0x66, 0, 0, 0x4D, 0x4D, 0, 42, 0, 0, 0, 8, 0, 1, 1, 0x12, 0, 3, 0, 0, 0, 1, 0, 6, 0, 0, 0, 0, 0, 0]) + bytes.slice(2)
	_equal("endereza la foto de una cámara", Photos.decode(turned).get_size(), Vector2i(200, 300))
	_equal("lo que no es una foto no rompe nada", [Photos.decode("esto no es una foto, ni mucho menos".to_utf8_buffer()), Photos.get_orientation(PackedByteArray([0xFF, 0xD8, 0xFF, 0xE1, 0, 9, 0x45, 0x78, 0x69, 0x66, 0]))], [null, 1])


func test_printed_sheet() -> void:
	for id: String in ["mago", "brujo", "guerrero"]:
		var hero: Dictionary = _fresh(id, 5)
		hero.name = "<script>alert(1)</script>"
		var short: String = SheetWriter.write(hero, false)
		var whole: String = SheetWriter.write(hero, true)
		_equal("la hoja de %s escapa los textos" % id, [short.contains("<script>"), short.contains("&lt;script&gt;")], [false, true])
		_equal("la completa de %s trae más" % id, whole.length() > short.length() + 2000, true)
		_equal("no falta ningún objeto en la de %s" % id, hero["items"].filter(func(item: Dictionary) -> bool: return not short.contains(item.name.xml_escape(true))), [])


func test_race_traits() -> void:
	var names: Callable = func(race: String, subrace: String) -> Array: return Hero.race_traits(race, subrace).map(func(part: Array) -> String: return part[0])
	_equal("el humano normal no tiene dote ni habilidad", [names.call("humano", "").has("Dote"), names.call("humano", "").has("Habilidades"), names.call("humano", "").has("Idiomas")], [false, false, true])
	_equal("el enano suma los de su tipo", names.call("enano", "colinas").size() > names.call("enano", "").size(), true)


func test_versions_and_copies() -> void:
	_equal("compara versiones por números", [Backup.compare_versions("0.10.0", "0.9.2"), Backup.compare_versions("0.3.0", "0.3.0"), Backup.compare_versions("0.2.0", "0.3.0"), Backup.compare_versions("rara", "0.3.0")], [1, 0, -1, -1])
	var state: TableState = TableState.new()
	var hero: Dictionary = _hero(state)
	var picture: Image = Image.create_empty(32, 32, false, Image.FORMAT_RGB8)
	hero.photo = Photos.keep(picture, Rect2(0, 0, 1, 1))
	var text: String = Backup.pack(state.data, "yo")
	DirAccess.remove_absolute(Photos.FOLDER.path_join(hero.photo + ".jpg"))
	var copy: Dictionary = Backup.unpack(text)
	var other: TableState = TableState.new()
	other.load_data(copy.table)
	_equal("la copia lo trae todo, con la foto", [other.data.characters, copy.token, Photos.has(hero.photo)], [state.data.characters, "yo", true])
	_equal("un archivo cualquiera no vale", [Backup.unpack("hola"), Backup.unpack("[]"), Backup.unpack("{\"la_mesa\":1}")], [{}, {}, {}])


## What happens to someone who installs this version over the previous one, and if the file got damaged.
func test_updating_keeps_everything() -> void:
	var saved: TableState = TableState.new()
	var hero: Dictionary = _hero(saved)
	var before: String = FileAccess.get_file_as_string(Table.SAVE_PATH)
	var file: FileAccess = FileAccess.open(Table.SAVE_PATH, FileAccess.WRITE)
	var old: Dictionary = saved.data.duplicate(true)
	old.erase("history")
	file.store_string(JSON.stringify(old))
	file.close()
	var table: Node = (load("res://src/core/table.gd") as GDScript).new()
	add_child(table)
	_equal("la partida de la 0.2.0 sigue", table.state.data.characters, saved.data.characters)
	_equal("y queda una copia aparte", Backup.get_copies()[-1].contains("antes-de-" + Backup.get_version()), true)
	table.free()
	file = FileAccess.open(Table.SAVE_PATH, FileAccess.WRITE)
	file.store_string("{\"characters\":{\"h1\":{\"na")
	file.close()
	table = (load("res://src/core/table.gd") as GDScript).new()
	add_child(table)
	_equal("si el archivo se estropea, vuelve la copia", table.state.data.characters.keys(), [hero.id])
	table.free()
	file = FileAccess.open(Table.SAVE_PATH, FileAccess.WRITE)
	file.store_string(before)
	file.close()


func test_long_lists_are_cut_in_pages() -> void:
	var sizes: Callable = func(count: int) -> Array: return PagedList.cut(range(count)).map(func(page: Array) -> int: return page.size())
	_equal("listas de una página", [sizes.call(0), sizes.call(20), sizes.call(25)], [[0], [20], [25]])
	_equal("la última página no queda casi vacía", [sizes.call(26), sizes.call(45), sizes.call(46)], [[20, 6], [20, 25], [20, 20, 6]])
	for list: Array in [Compendium.monsters, Compendium.spells, Compendium.items, Compendium.gear]:
		var found: Array = Compendium.find(list, "")
		var shown: Array = []
		for page: Array in PagedList.cut(found):
			shown += page
		_equal("se llega a todo lo que hay", [found.size(), shown == found], [list.size(), true])
	var pages: Array[Array] = PagedList.cut(range(50))
	_equal("página de cada cosa", [0, 19, 20, 49, 99].map(func(index: int) -> int: return PagedList.find_page(pages, index)), [0, 0, 1, 2, 2])


func test_long_texts_are_cut_in_pages() -> void:
	var blocks: Array = []
	for index: int in 30:
		blocks.append(["h", "Título"] if index % 5 == 3 else ["p", "a".repeat(997)])
	var pages: Array[Array] = PagedList.cut_text(blocks)
	var joined: Array = []
	for page: Array in pages:
		joined += page
	_equal("el texto queda entero y en orden", joined, blocks)
	_equal("varias páginas y ningún título al final", [pages.size() > 2, pages.any(func(page: Array) -> bool: return page[-1][0] == "h")], [true, false])
	_equal("un texto corto no se corta", PagedList.cut_text(blocks.slice(0, 5)).size(), 1)


func test_open_page_is_remembered() -> void:
	var memory: Dictionary[String, int] = {}
	var row: Callable = func(index: int) -> Control: return Ui.label(str(index))
	var list: PagedList = PagedList.new(PagedList.cut(range(50)), row, 0, memory, "a", 21)
	_equal("empieza donde está el grupo", list._page, 1)
	list.free()
	memory["a"] = 2
	list = PagedList.new(PagedList.cut(range(50)), row, 0, memory, "a", 21)
	_equal("vuelve a la página que se dejó", list._page, 2)
	list.free()
	list = PagedList.new(PagedList.cut(range(3)), row, 0, memory, "a")
	_equal("si la lista encoge no se sale", [list._page, list.get_child_count()], [0, 1])
	list.free()


func test_records_can_be_erased() -> void:
	var state: TableState = TableState.new()
	state.keeps_history = true
	var one: Dictionary = _hero(state)
	var other: Dictionary = _hero(state)
	for id: String in [one.id, other.id]:
		state.apply({"type": "coins", "id": id, "coin": "po", "amount": 5})
	state.apply({"type": "roll", "roll": {"total": 9, "reason": "", "detail": "", "natural": 9}})
	state.apply({"type": "note_add", "list": "journal", "note": {"title": "Sesión 1", "text": ""}})
	state.apply({"type": "note_add", "list": "quests", "note": {"title": "Rescate", "text": ""}})
	state.apply({"type": "scene_open", "scene": "cueva/1"})
	state.apply({"type": "scene_done", "scene": "cueva/1"})
	state.apply({"type": "fog", "map": "cueva", "cells": [1, 2]})
	var link: GDScript = load("res://src/core/link.gd")
	_equal("un jugador no borra el historial de la mesa", link.is_allowed({"type": "clear", "parts": ["rolls"], "id": one.id}, one.get("owner", "-"), state), false)
	state.apply({"type": "clear", "parts": ["history"], "hero": one.id})
	_equal("solo los cambios de un personaje", state.data.history.map(func(entry: Dictionary) -> String: return entry.hero), [other.id])
	state.apply({"type": "clear", "parts": ["rolls"]})
	_equal("solo las tiradas", [state.data.rolls.size(), state.data.history.size(), state.data.journal.size()], [0, 1, 1])
	var heroes: Dictionary = state.data.characters.duplicate(true)
	state.apply({"type": "clear", "parts": ["rolls", "history", "journal", "progress"]})
	_equal("todo el historial", [state.data.history, state.data.journal, state.data.scenes_done, state.data.scene, state.data.marks, state.data.bookmarks], [[], [], [], "", {}, {}])
	_equal("personajes y misiones siguen", [state.data.characters == heroes, state.data.quests.size()], [true, 1])


func test_automatic_copies_can_be_erased() -> void:
	var file: FileAccess = FileAccess.open("user://prueba.json", FileAccess.WRITE)
	file.store_string("{}")
	file.close()
	Backup.set_aside("user://prueba.json", "prueba")
	_equal("hay copias", Backup.get_copies().is_empty(), false)
	Backup.clear_copies()
	_equal("ya no hay copias", Backup.get_copies().size(), 0)
	DirAccess.remove_absolute("user://prueba.json")
