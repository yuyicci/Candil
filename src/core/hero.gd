class_name Hero
extends RefCounted
## Everything that is worked out from a character: armour, attacks, spells, uses, and what is still to be chosen.
## A character is plain data (see CharacterBuilder.build), so it can be saved and sent to other devices.

const TITLES: Dictionary[String, String] = {
	"subclase": "Elige tu especialidad", "mejora": "Mejora de característica o dote", "habilidades": "Elige habilidades", "pericia": "Pericia", "estilo": "Estilo de combate",
	"invocaciones": "Invocaciones sobrenaturales", "pacto": "Beneficio del pacto", "metamagia": "Metamagia", "maniobras": "Maniobras", "disciplinas": "Disciplinas elementales",
	"terreno": "Tu terreno", "trucos": "Elige trucos", "conjuros": "Elige conjuros",
}
const DRAGONS: Array[String] = ["Azul: relámpago", "Blanco: frío", "Bronce: relámpago", "Cobre: ácido", "Negro: ácido", "Oro: fuego", "Oropel: fuego", "Plata: frío", "Rojo: fuego", "Verde: veneno"]


static func job_of(id: String) -> Dictionary:
	return _by_id(Compendium.heroes.classes, id)


static func race_of(hero: Dictionary) -> Dictionary:
	return _by_id(Compendium.heroes.races, hero.get("race_id", ""))


static func level_in(hero: Dictionary, id: String) -> int:
	for one: Dictionary in hero.classes:
		if one.id == id:
			return one.level
	return 0


static func subclass_in(hero: Dictionary, id: String) -> String:
	for one: Dictionary in hero.classes:
		if one.id == id:
			return one.sub
	return ""


## "Elfo clérigo, nivel 3", with every class when there are several.
static func describe(hero: Dictionary) -> String:
	var names: PackedStringArray = PackedStringArray()
	for one: Dictionary in hero.classes:
		names.append(job_of(one.id).name.to_lower() + (" %d" % one.level if hero.classes.size() > 1 else ""))
	return "%s %s, nivel %d" % [hero.race, " / ".join(names), hero.level]


static func modifier(hero: Dictionary, ability: String) -> int:
	return Rules.modifier(hero.scores[ability])


static func has_choice(hero: Dictionary, kind: String, wanted: String) -> bool:
	return hero.choices.get(kind, []).has(wanted)


## Skills given by race and background, plus the chosen ones.
static func skills_of(hero: Dictionary) -> Array:
	var result: Array = race_of(hero).get("skills", []).duplicate()
	for skill: String in hero.get("background_skills", []) + hero.choices.get("habilidades", []):
		if not result.has(skill):
			result.append(skill)
	return result


static func skill_bonus(hero: Dictionary, skill: String) -> int:
	var mastery: int = Rules.proficiency(hero.level)
	var bonus: int = modifier(hero, Rules.SKILLS[skill])
	if skills_of(hero).has(skill):
		return bonus + mastery * (2 if has_choice(hero, "pericia", skill) else 1)
	return bonus + (mastery / 2 if level_in(hero, "bardo") >= 2 else 0)


static func save_bonus(hero: Dictionary, ability: String) -> int:
	var bonus: int = modifier(hero, ability) + (Rules.proficiency(hero.level) if hero.saves.has(ability) else 0)
	return bonus + (maxi(1, modifier(hero, "car")) if level_in(hero, "paladin") >= 6 else 0)


## Bonus for anything the master may ask for: a skill, an ability or "Salvación de …".
static func check_bonus(hero: Dictionary, what: String) -> int:
	if Rules.SKILLS.has(what):
		return skill_bonus(hero, what)
	for id: String in Rules.ABILITIES:
		if what == Rules.ABILITY_NAMES[id]:
			return modifier(hero, id)
		if what == "Salvación de " + Rules.ABILITY_NAMES[id]:
			return save_bonus(hero, id)
	return 0


static func passive_perception(hero: Dictionary) -> int:
	return 10 + skill_bonus(hero, "Percepción") + (5 if has_feat(hero, "Observador") else 0)


static func initiative(hero: Dictionary) -> int:
	return modifier(hero, "des") + (5 if has_feat(hero, "Alerta") else 0)


static func has_feat(hero: Dictionary, feat: String) -> bool:
	return hero.get("feats", []).has(feat)


## Armour worn, or the best defence without it. "ac_extra" holds rings, cloaks and anything else.
static func armour_class(hero: Dictionary) -> int:
	var agility: int = modifier(hero, "des")
	var worn: Dictionary = {}
	var shield: int = 0
	for item: Dictionary in hero.items:
		if not item.get("equipped", false):
			continue
		var facts: Dictionary = Compendium.get_gear(item.get("base", item.name))
		if facts.get("kind", "") == "armadura":
			worn = facts.merged({"bonus": item.get("bonus", 0)})
		elif facts.get("kind", "") == "escudo":
			shield = 2 + item.get("bonus", 0)
	var total: int = 10 + agility
	if not worn.is_empty():
		total = worn.base + mini(agility, worn.dex) + worn.bonus + (1 if has_choice(hero, "estilo", "Defensa") else 0)
	else:
		if level_in(hero, "barbaro") > 0:
			total = maxi(total, 10 + agility + modifier(hero, "con"))
		if level_in(hero, "monje") > 0 and shield == 0:
			total = maxi(total, 10 + agility + modifier(hero, "sab"))
		if subclass_in(hero, "hechicero") == "draconico":
			total = maxi(total, 13 + agility)
	return total + shield + hero.get("ac_extra", 0)


## Feet per turn, with what armour and classes change.
static func speed(hero: Dictionary) -> int:
	var worn: Dictionary = {}
	for item: Dictionary in hero.items:
		var facts: Dictionary = Compendium.get_gear(item.get("base", item.name)) if item.get("equipped", false) else {}
		if facts.get("kind", "") == "armadura":
			worn = facts
	var total: int = hero.speed + (10 if has_feat(hero, "Móvil") else 0)
	if level_in(hero, "barbaro") >= 5 and worn.get("group", "") != "pesada":
		total += 10
	if level_in(hero, "monje") >= 2 and worn.is_empty():
		total += 10 + 5 * ((level_in(hero, "monje") - 2) / 4)
	if hero.scores.fue < worn.get("strength", 0) and hero.race_id != "enano":
		total -= 10
	return total


## Every way of hurting someone, ready to roll: {name, note, hit or dc, damage}.
static func attacks(hero: Dictionary) -> Array:
	var result: Array = []
	var mastery: int = Rules.proficiency(hero.level)
	var monk: int = level_in(hero, "monje")
	for item: Dictionary in hero.items:
		var facts: Dictionary = Compendium.get_gear(item.get("base", item.name))
		if item.get("equipped", false) and facts.get("kind", "") == "arma" and not facts.damage.is_empty():
			result.append(_weapon_attack(hero, item, facts, mastery, monk))
	if monk > 0 or result.is_empty():
		var fist: int = maxi(modifier(hero, "fue"), modifier(hero, "des") if monk > 0 else -5)
		result.append({"name": "Golpe sin armas", "note": "Contundente", "hit": fist + mastery, "damage": _sum("1d%d" % _monk_die(monk) if monk > 0 else "1", fist)})
	if level_in(hero, "picaro") > 0:
		result.append({"name": "Ataque furtivo", "note": "Una vez por turno: con ventaja, o con un aliado junto al objetivo", "damage": "%dd6" % ceili(level_in(hero, "picaro") / 2.0)})
	for known: Dictionary in hero.spells:
		var spell: Dictionary = Compendium.get_spell(known.name)
		if spell.get("level", 1) == 0:
			var attack: Dictionary = _cantrip_attack(hero, spell, known)
			if not attack.is_empty():
				result.append(attack)
	return result


static func _weapon_attack(hero: Dictionary, item: Dictionary, facts: Dictionary, mastery: int, monk: int) -> Dictionary:
	var notes: String = facts.notes.to_lower()
	var is_monk_weapon: bool = monk > 0 and not facts.ranged and not notes.contains("dos manos") and (facts.group == "sencilla" or facts.name == "Espada corta")
	var bonus: int = modifier(hero, "des") if facts.ranged else modifier(hero, "fue")
	if notes.contains("sutil") or is_monk_weapon:
		bonus = maxi(modifier(hero, "fue"), modifier(hero, "des"))
	var magic: int = item.get("bonus", 0)
	var hit: int = bonus + magic + (mastery if is_trained(hero, facts) else 0) + (2 if facts.ranged and has_choice(hero, "estilo", "Tiro con arco") else 0)
	var die: String = "1d%d" % maxi(_monk_die(monk), facts.damage.get_slice("d", 1).to_int()) if is_monk_weapon else facts.damage
	var is_one_handed: bool = not facts.ranged and not notes.contains("dos manos")
	var extra: int = 2 if is_one_handed and has_choice(hero, "estilo", "Duelo") else 0
	var note: String = facts.damage_kind.capitalize() + ("" if facts.notes.is_empty() else ". " + facts.notes)
	return {"name": item.name, "note": note, "hit": hit, "damage": _sum(die, bonus + magic + extra)}


static func _cantrip_attack(hero: Dictionary, spell: Dictionary, known: Dictionary) -> Dictionary:
	var text: String = " ".join(spell.text)
	var found: RegExMatch = RegEx.create_from_string("(\\d)d(\\d+)").search(text)
	if found == null or not text.to_lower().contains("daño"):
		return {}
	var tier: int = 1 + int(hero.level >= 5) + int(hero.level >= 11) + int(hero.level >= 17)
	var dice: String = "%dd%s" % [found.get_string(1).to_int() * tier, found.get_string(2)]
	var casting: Dictionary = casting_of(hero, known.get("class", "") if level_in(hero, known.get("class", "")) > 0 else "")
	if casting.is_empty():
		return {}
	var save: RegExMatch = RegEx.create_from_string("(?i)salvaci[oó]n de (Fuerza|Destreza|Constituci[oó]n|Inteligencia|Sabidur[ií]a|Carisma)").search(text)
	if save != null and not text.to_lower().contains("ataque de conjuro"):
		return {"name": spell.name, "note": "Truco. El objetivo tira salvación de %s" % save.get_string(1), "dc": casting.dc, "damage": dice, "spell": spell.name}
	return {"name": spell.name, "note": "Truco, %s" % spell.range.to_lower(), "hit": casting.attack, "damage": dice, "spell": spell.name}


static func is_trained(hero: Dictionary, facts: Dictionary) -> bool:
	if race_of(hero).get("weapons", []).has(facts.name):
		return true
	for index: int in hero.classes.size():
		var weapons: Array = job_of(hero.classes[index].id).weapons
		if weapons.has(facts.name) or weapons.has(facts.group):
			return true
	return hero.get("feats", []).has("Maestro de armas")


## {class, name, ability, dc, attack} of a class that casts spells, or {}.
static func casting_of(hero: Dictionary, id: String) -> Dictionary:
	for one: Dictionary in casters(hero):
		if one.id == id or id.is_empty():
			return one
	return {}


static func casters(hero: Dictionary) -> Array:
	var result: Array = []
	for one: Dictionary in hero.classes:
		var job: Dictionary = job_of(one.id)
		var ability: String = job.casting
		var is_third: bool = Compendium.heroes.third.subs.has(one.sub)
		if is_third:
			ability = "int"
		if ability.is_empty() or (job.caster == "half" and one.level < 2):
			continue
		var bonus: int = modifier(hero, ability) + Rules.proficiency(hero.level)
		result.append({"id": one.id, "name": job.name, "ability": ability, "dc": 8 + bonus, "attack": bonus, "kind": "third" if is_third else job.caster, "level": one.level, "list": "Mago" if is_third else job.name})
	return result


## Slots by spell level, adding up the classes as the multiclass table says. Warlocks keep theirs apart.
static func slots(hero: Dictionary) -> Array:
	var all: Array = casters(hero).filter(func(one: Dictionary) -> bool: return one.kind != "pact")
	if all.is_empty():
		return []
	if all.size() == 1:
		return Rules.spell_slots(all[0].kind, all[0].level)
	var total: int = 0
	for one: Dictionary in all:
		total += one.level / {"full": 1, "half": 2, "third": 3}[one.kind]
	return Rules.spell_slots("full", maxi(1, total))


static func pact_slots(hero: Dictionary) -> Array:
	return Rules.spell_slots("pact", level_in(hero, "brujo")) if level_in(hero, "brujo") > 0 else []


static func highest_spell(caster: Dictionary) -> int:
	return Rules.spell_slots(caster.kind, caster.level).size()


## Spells that are always ready thanks to the speciality, besides the chosen ones.
static func granted_spells(hero: Dictionary) -> Array[String]:
	var result: Array[String] = []
	for one: Dictionary in hero.classes:
		var rows: Array = Compendium.granted.always.get("%s/%s" % [one.id, one.sub], [])
		if one.sub == "tierra" and hero.choices.has("terreno"):
			rows = Compendium.granted.terrain[hero.choices.terreno[0]]
		for row: Array in rows:
			if one.level >= row[0]:
				result.append(row[1])
	return result


## How many cantrips and spells a class may have now: {cantrips, spells, is_prepared}.
static func spell_limits(hero: Dictionary, caster: Dictionary) -> Dictionary:
	var job: Dictionary = job_of(caster.id)
	var at: int = caster.level - 1
	if caster.kind == "third":
		return {"cantrips": Compendium.heroes.third.cantrips[at], "spells": Compendium.heroes.third.known[at], "is_prepared": false}
	var cantrips: int = job.cantrips[at] if not job.cantrips.is_empty() else 0
	if not job.known.is_empty():
		return {"cantrips": cantrips, "spells": job.known[at], "is_prepared": false}
	var base: int = caster.level / 2 if job.caster == "half" else caster.level
	return {"cantrips": cantrips, "spells": maxi(1, base + modifier(hero, job.prepared)), "is_prepared": true}


## Things that run out: [{name, amount, used, rest}].
static func counters(hero: Dictionary) -> Array:
	var result: Array = []
	for one: Dictionary in hero.classes:
		for counter: Dictionary in job_of(one.id).counters:
			var amount: int = _amount(hero, counter.amount, one.level)
			var rest: String = counter.rest
			if rest.contains(":"):
				rest = "short" if one.level >= 5 else "long"
			if amount > 0:
				result.append({"name": counter.name, "amount": amount, "used": mini(amount, hero.used.get(counter.name, 0)), "rest": rest})
	if subclass_in(hero, "guerrero") == "maestro":
		var level: int = level_in(hero, "guerrero")
		result.append({"name": "Dados de supremacía (d%d)" % (8 if level < 10 else (10 if level < 18 else 12)), "amount": 4 + int(level >= 7) + int(level >= 15), "used": hero.used.get("Dados de supremacía (d%d)" % (8 if level < 10 else (10 if level < 18 else 12)), 0), "rest": "short"})
	if hero.race_id == "draconido":
		result.append({"name": "Ataque de aliento", "amount": 1, "used": hero.used.get("Ataque de aliento", 0), "rest": "short"})
	if hero.race_id == "semiorco":
		result.append({"name": "Aguante incansable", "amount": 1, "used": hero.used.get("Aguante incansable", 0), "rest": "long"})
	return result


static func _amount(hero: Dictionary, rule: Variant, level: int) -> int:
	if rule is Array:
		return rule[level - 1]
	match str(rule):
		"car":
			return maxi(1, modifier(hero, "car"))
		"car+1":
			return maxi(1, modifier(hero, "car") + 1)
		"level*5":
			return level * 5
		"level 2":
			return level if level >= 2 else 0
	return 0


## Features gained by a class exactly at one level, with those of its subclass.
static func features_at(id: String, sub: String, level: int) -> Array:
	var book: Dictionary = Compendium.options.classes[id]
	var result: Array = book.features.filter(func(one: Dictionary) -> bool: return one.level == level)
	if job_of(id).improvements.has(level) and level != 4:
		result.append({"level": level, "name": "Mejora de característica", "text": ["+2 a una característica, +1 a dos, o una dote."]})
	for one: Dictionary in book.subclasses:
		if one.id == sub:
			result += one.features.filter(func(feature: Dictionary) -> bool: return feature.level == level)
	return result


## Decisions the person still has to make: [{kind, class, count, title}].
static func pending(hero: Dictionary) -> Array:
	var result: Array = []
	var chosen: Dictionary = hero.choices
	var improvements: int = 0
	for one: Dictionary in hero.classes:
		var job: Dictionary = job_of(one.id)
		if one.sub.is_empty() and one.level >= Compendium.options.classes[one.id].sub_level:
			result.append(_decision("subclase", one.id, 1, Compendium.options.classes[one.id].sub_title))
		improvements += job.improvements.filter(func(level: int) -> bool: return level <= one.level).size()
	improvements += 1 if hero.get("subrace_id", "") == "alternativo" else 0
	if improvements > hero.get("improvements", 0):
		result.append(_decision("mejora", "", improvements - hero.get("improvements", 0)))
	var first: Dictionary = job_of(hero.classes[0].id)
	var skills: int = first.skill_count + race_of(hero).get("extra_skills", 0) + (1 if hero.get("subrace_id", "") == "alternativo" else 0) + (3 if subclass_in(hero, "bardo") == "conocimiento" else 0)
	_want(result, chosen, "habilidades", first.id, skills)
	var rogue: int = level_in(hero, "picaro")
	var bard: int = level_in(hero, "bardo")
	_want(result, chosen, "pericia", "", (2 if rogue > 0 else 0) + (2 if rogue >= 6 else 0) + (2 if bard >= 3 else 0) + (2 if bard >= 10 else 0))
	_want(result, chosen, "estilo", "", int(level_in(hero, "guerrero") > 0) + int(level_in(hero, "paladin") >= 2) + int(level_in(hero, "explorador") >= 2) + int(subclass_in(hero, "guerrero") == "campeon" and level_in(hero, "guerrero") >= 10))
	var warlock: int = level_in(hero, "brujo")
	_want(result, chosen, "pacto", "", int(warlock >= 3))
	_want(result, chosen, "invocaciones", "", _steps(warlock, [2, 2, 5, 7, 9, 12, 15, 18]))
	_want(result, chosen, "metamagia", "", _steps(level_in(hero, "hechicero"), [3, 3, 10, 17]))
	if subclass_in(hero, "guerrero") == "maestro":
		_want(result, chosen, "maniobras", "", _steps(level_in(hero, "guerrero"), [3, 3, 3, 7, 7, 10, 10, 15, 15]))
	_want(result, chosen, "terreno", "", int(subclass_in(hero, "druida") == "tierra"))
	if subclass_in(hero, "monje") == "elementos":
		_want(result, chosen, "disciplinas", "", _steps(level_in(hero, "monje"), [3, 6, 11, 17]))
	for caster: Dictionary in casters(hero):
		var limits: Dictionary = spell_limits(hero, caster)
		var mine: Array = hero.spells.filter(func(known: Dictionary) -> bool: return known.get("class", "") == caster.id)
		var cantrips: int = mine.filter(func(known: Dictionary) -> bool: return Compendium.get_spell(known.name).get("level", 1) == 0).size()
		if cantrips < limits.cantrips:
			result.append(_decision("trucos", caster.id, limits.cantrips - cantrips))
		if mine.size() - cantrips < limits.spells:
			var spell_title: String = "Conjuros preparados" if limits.is_prepared else "Elige conjuros"
			result.append(_decision("conjuros", caster.id, limits.spells - mine.size() + cantrips, spell_title))
	return result


static func _want(result: Array, chosen: Dictionary, kind: String, id: String, total: int) -> void:
	var left: int = total - chosen.get(kind, []).size()
	if left > 0:
		result.append(_decision(kind, id, left))


static func _decision(kind: String, id: String, count: int, title: String = "") -> Dictionary:
	return {"kind": kind, "class": id, "count": count, "title": title if not title.is_empty() else TITLES[kind]}


static func _steps(level: int, levels: Array) -> int:
	return levels.filter(func(one: int) -> bool: return one <= level).size()


## Hit points won when a class goes up, before adding a roll: the average of the die, plus toughness.
static func health_gain(hero: Dictionary, id: String, rolled: int = 0) -> int:
	var die: int = job_of(id).die
	return maxi(1, (rolled if rolled > 0 else die / 2 + 1) + modifier(hero, "con")) + _tough(hero)


static func _tough(hero: Dictionary) -> int:
	return (1 if hero.get("subrace_id", "") == "colinas" else 0) + (1 if subclass_in(hero, "hechicero") == "draconico" else 0) + (2 if has_feat(hero, "Resistente") else 0)


## Why a class cannot be added to this character, or "".
static func why_not_class(hero: Dictionary, id: String) -> String:
	if level_in(hero, id) > 0:
		return ""
	for wanted: String in [id] + hero.classes.map(func(one: Dictionary) -> String: return one.id):
		for rule: String in Compendium.heroes.multiclass[wanted]:
			if not Array(rule.split("|")).any(func(ability: String) -> bool: return hero.scores[ability] >= 13):
				return "Necesita 13 en " + " o ".join(Array(rule.split("|")).map(func(ability: String) -> String: return Rules.ABILITY_NAMES[ability]))
	return ""


static func weight(hero: Dictionary) -> float:
	var total: float = 0.0
	for item: Dictionary in hero.items:
		total += float(Compendium.get_gear(item.get("base", item.name)).get("weight", 0.0)) * item.count
	return total


static func _monk_die(level: int) -> int:
	return 4 if level < 5 else (6 if level < 11 else (8 if level < 17 else 10))


static func _sum(dice: String, bonus: int) -> String:
	return dice if bonus == 0 else "%s%+d" % [dice, bonus]


static func _by_id(list: Array, id: String) -> Dictionary:
	for one: Dictionary in list:
		if one.id == id:
			return one
	return {}


## What the race and its variety give. The book tells of the two kinds of human one after the other:
## each has its own ability increase, and only the optional one gets a skill and a feat.
static func race_traits(race_id: String, subrace_id: String) -> Array:
	var race: Dictionary = Compendium.options.races.get(race_id, {})
	var traits: Array = race.get("traits", []).duplicate()
	if race_id == "humano":
		var optional: int = traits.rfind_custom(func(part: Array) -> bool: return part[0] == "Mejora de Característica")
		if optional > 0:
			return traits.slice(1) if subrace_id == "alternativo" else traits.slice(0, optional)
	for subrace: Dictionary in race.get("subraces", []):
		if subrace.id == subrace_id:
			traits += subrace.traits
	return traits


## The optional kind of human, with a feat, is only in some books.
static func has_talented_human() -> bool:
	return Compendium.options.races.humano.traits.any(func(part: Array) -> bool: return part[0] == "Dote")
