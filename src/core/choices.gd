class_name Choices
extends RefCounted
## The options for each decision of a character: [{id, name, note, text, art}].


static func list(hero: Dictionary, decision: Dictionary) -> Array:
	var book: Dictionary = Compendium.options
	match decision.kind:
		"subclase":
			return book.classes[decision["class"]].subclasses.map(func(one: Dictionary) -> Dictionary:
				var gains: Array = one.features.map(func(feature: Dictionary) -> String: return "Nivel %d: %s" % [feature.level, feature.name])
				return {"id": one.id, "name": one.name, "note": "Es opcional: pregunta al GM si te deja usarla" if one.get("master", false) else "", "text": one.text + ["\n".join(gains)]})
		"mejora":
			return _without(book.feats, hero.feats)
		"habilidades":
			return _skills(hero, decision)
		"pericia":
			return Hero.skills_of(hero).filter(func(skill: String) -> bool: return not Hero.has_choice(hero, "pericia", skill)).map(func(skill: String) -> Dictionary:
				return {"id": skill, "name": skill, "note": "Sumarás el doble de competencia: %s" % Rules.signed(Hero.skill_bonus(hero, skill) + Rules.proficiency(hero.level)), "text": []})
		"estilo":
			return _pairs(Compendium.heroes.styles.filter(func(one: Array) -> bool:
				return not Hero.has_choice(hero, "estilo", one[0]) and Array(one[2].split(",")).any(func(id: String) -> bool: return Hero.level_in(hero, id) > 0)))
		"pacto":
			return _pairs(Compendium.heroes.pacts)
		"terreno":
			return Compendium.granted.terrain.keys().map(func(land: String) -> Dictionary:
				return {"id": land, "name": land, "note": ", ".join(Compendium.granted.terrain[land].map(func(row: Array) -> String: return row[1])), "text": []})
		"invocaciones":
			return _without(book.invocations, hero.choices.get("invocaciones", []))
		"metamagia":
			return _without(book.metamagic, hero.choices.get("metamagia", []))
		"maniobras":
			return _without(book.manoeuvres, hero.choices.get("maniobras", []))
		"disciplinas":
			return _without(book.disciplines, hero.choices.get("disciplinas", []))
		"trucos", "conjuros":
			return _spells(hero, decision)
	return []


static func _spells(hero: Dictionary, decision: Dictionary) -> Array:
	var caster: Dictionary = Hero.casting_of(hero, decision["class"])
	var highest: int = 0 if decision.kind == "trucos" else Hero.highest_spell(caster)
	var known: Array = hero.spells.map(func(one: Dictionary) -> String: return one.name) + Hero.granted_spells(hero)
	var also: Array = Compendium.granted.also.get("%s/%s" % [caster.id, Hero.subclass_in(hero, caster.id)], [])
	return Compendium.spells.filter(func(spell: Dictionary) -> bool:
		return (spell.classes.has(caster.list) or also.has(spell.name)) and not known.has(spell.name) and (spell.level == 0 if decision.kind == "trucos" else spell.level >= 1 and spell.level <= highest)).map(func(spell: Dictionary) -> Dictionary:
			return {"id": spell.name, "name": spell.name, "group": "Trucos" if spell.level == 0 else "Nivel %d" % spell.level, "note": "%s, %s%s" % [spell.school.capitalize(), spell.time.to_lower(), ", concentración" if spell.concentration else ""], "text": spell.text})


static func _skills(hero: Dictionary, decision: Dictionary) -> Array:
	var mine: Array = Hero.skills_of(hero)
	var job: Dictionary = Hero.job_of(decision["class"])
	var allowed: Array = job.skill_options
	var is_free: bool = allowed.is_empty() or hero.choices.get("habilidades", []).size() >= job.skill_count
	if is_free or Hero.race_of(hero).get("extra_skills", 0) > 0:
		allowed = Rules.SKILLS.keys()
	return allowed.filter(func(skill: String) -> bool: return not mine.has(skill)).map(func(skill: String) -> Dictionary:
		return {"id": skill, "name": skill, "note": "%s. Tendrás %s" % [Rules.ABILITY_NAMES[Rules.SKILLS[skill]], Rules.signed(Hero.skill_bonus(hero, skill) + Rules.proficiency(hero.level))], "text": []})


static func _without(options: Array, taken: Array) -> Array:
	return options.filter(func(one: Dictionary) -> bool: return not taken.has(one.name)).map(func(one: Dictionary) -> Dictionary: return {"id": one.name, "name": one.name, "note": "", "text": one.text})


static func _pairs(options: Array) -> Array:
	return options.map(func(one: Array) -> Dictionary: return {"id": one[0], "name": one[0], "note": one[1], "text": []})


## A sensible answer to a decision, for whoever does not want to choose: the action to apply.
static func suggest(hero: Dictionary, decision: Dictionary) -> Dictionary:
	var advice: Dictionary = Compendium.suggested
	var action: Dictionary = {"type": "choose", "id": hero.get("id", ""), "kind": decision.kind, "class": decision["class"], "picks": []}
	if decision.kind == "mejora":
		action.scores = _best_scores(hero)
		return action
	var ids: Array = list(hero, decision).map(func(one: Dictionary) -> String: return one.id)
	var wanted: Array = []
	match decision.kind:
		"subclase":
			wanted = [advice.subclass[decision["class"]]]
		"habilidades":
			wanted = Hero.job_of(decision["class"]).skills
		"pericia":
			ids.sort_custom(func(a: String, b: String) -> bool: return Hero.skill_bonus(hero, a) > Hero.skill_bonus(hero, b))
		"estilo":
			wanted = advice.style.slice(0 if hero.scores.des > hero.scores.fue else 1)
		"trucos", "conjuros":
			wanted = advice.spells.get(decision["class"], [])
	for id: String in wanted + ids:
		if action.picks.size() < decision.count and ids.has(id) and not action.picks.has(id):
			action.picks.append(id)
	return action


## +2 to the most useful ability of the class, or +1 to two when one is nearly at its limit.
static func _best_scores(hero: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	var left: int = 2
	for ability: String in Hero.job_of(hero.classes[0].id).priority:
		var amount: int = mini(left, 20 - hero.scores[ability])
		if amount > 0:
			result[ability] = amount
			left -= amount
	return result


## Which ability a feat raises, when it names one: the best of those it offers.
static func feat_ability(hero: Dictionary, feat: Dictionary) -> String:
	var text: String = " ".join(feat.text)
	var found: RegExMatch = RegEx.create_from_string("(?i)puntuaci[oó]n de ([^.]{4,40}?) (?:aumenta|en 1)").search(text)
	if found == null:
		return ""
	var best: String = ""
	for ability: String in Rules.ABILITIES:
		if found.get_string(1).contains(Rules.ABILITY_NAMES[ability]) and hero.scores[ability] < 20 and (best.is_empty() or hero.scores[ability] > hero.scores[best]):
			best = ability
	return best
