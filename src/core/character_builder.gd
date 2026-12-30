class_name CharacterBuilder
extends RefCounted
## Works out a new character from the few things the person chooses.

const SUGGESTED: Array[int] = [15, 14, 13, 12, 10, 8]


## The standard scores in the best order for the class, with the race already added.
static func suggest_scores(race: Dictionary, job: Dictionary, subrace: Dictionary = {}) -> Dictionary:
	var scores: Dictionary = {}
	for index: int in 6:
		var id: String = job.priority[index]
		scores[id] = SUGGESTED[index] + int(race.bonus.get(id, 0)) + int(subrace.get("bonus", {}).get(id, 0))
	if race.id == "semielfo":
		for id: String in job.priority.filter(func(one: String) -> bool: return one != "car").slice(0, 2):
			scores[id] += 1
	if subrace.get("id", "") == "alternativo":
		for index: int in 6:
			scores[job.priority[index]] = SUGGESTED[index] + int(index < 2)
	return scores


static func build(given: String, race: Dictionary, job: Dictionary, level: int, scores: Dictionary, subrace: Dictionary = {}, background: Dictionary = {}, kit: Array = []) -> Dictionary:
	var hero: Dictionary = {
		"name": given, "race": subrace.get("name", race.name) if subrace.get("id", "") != "alternativo" else race.name, "race_id": race.id, "subrace_id": subrace.get("id", ""), "portrait": job.id,
		"level": 1, "classes": [{"id": job.id, "level": 1, "sub": ""}], "scores": scores.duplicate(), "speed": 35 if subrace.get("id", "") == "bosques" else int(race.speed),
		"hp": 0, "max_hp": 0, "temp": 0, "dice_used": 0, "saves": job.saves.duplicate(), "background": background.get("name", ""), "background_skills": background.get("skills", []).duplicate(),
		"choices": {}, "feats": [], "improvements": 0, "spells": [], "items": [], "coins": {"po": 0, "pp": 0, "pc": 0, "pe": 0, "ppt": 0}, "used": {}, "slots_used": [0, 0, 0, 0, 0, 0, 0, 0, 0], "pact_used": 0,
		"conditions": [], "death": [0, 0], "about": {}, "notes": "", "inspired": false, "ac_extra": 0, "owner": "", "can_rise": false, "version": 2,
	}
	hero.max_hp = maxi(1, int(job.die) + Hero.modifier(hero, "con") + (1 if hero.subrace_id == "colinas" else 0))
	for step: int in level - 1:
		raise(hero, job.id)
	hero.hp = hero.max_hp
	for option: String in kit if not kit.is_empty() else job.kit.map(func(group: Array) -> String: return group[0]):
		add_bundle(hero, option)
	hero.coins.po = 15 if not background.is_empty() else 10
	equip_best(hero)
	return hero


## One more level in a class. "rolled" is the die, or 0 to take the average.
static func raise(hero: Dictionary, id: String, rolled: int = 0) -> void:
	var mine: Array = hero.classes.filter(func(one: Dictionary) -> bool: return one.id == id)
	if mine.is_empty():
		hero.classes.append({"id": id, "level": 1, "sub": ""})
	else:
		mine[0].level += 1
	hero.level += 1
	var gain: int = Hero.health_gain(hero, id, rolled)
	hero.max_hp += gain
	hero.hp += gain


## Adds "Cuero+Daga*2", opening the packs.
static func add_bundle(hero: Dictionary, bundle: String) -> void:
	for part: String in bundle.split("+"):
		var item: String = part.get_slice("*", 0)
		var count: int = maxi(1, part.get_slice("*", 1).to_int()) if part.contains("*") else 1
		var facts: Dictionary = Compendium.get_gear(item)
		if facts.get("kind", "") == "paquete":
			for inside: String in facts.holds:
				add_bundle(hero, inside)
		else:
			add_item(hero, {"name": item, "count": count})


static func add_item(hero: Dictionary, item: Dictionary) -> void:
	for mine: Dictionary in hero.items:
		if mine.name == item.name and mine.get("magic", false) == item.get("magic", false):
			mine.count += item.count
			return
	hero.items.append({"name": item.name, "count": item.count, "equipped": false}.merged(item, true))


## Puts on the first armour and the weapons, as anyone would before leaving home.
static func equip_best(hero: Dictionary) -> void:
	var has_armour: bool = false
	for item: Dictionary in hero.items:
		var facts: Dictionary = Compendium.get_gear(item.name)
		match facts.get("kind", ""):
			"arma":
				item.equipped = true
			"escudo":
				item.equipped = true
			"armadura":
				item.equipped = not has_armour
				has_armour = true


## Brings characters saved by the first version of the app up to date.
static func upgrade(old: Dictionary) -> Dictionary:
	if old.get("version", 1) >= 2:
		return old
	var race: Dictionary = Compendium.heroes.races[0]
	for one: Dictionary in Compendium.heroes.races:
		if one.name == old.race:
			race = one
	var hero: Dictionary = build(old.name, race, Hero.job_of(old.portrait), old.level, old.scores)
	hero.id = old.id
	hero.max_hp = old.max_hp
	for key: String in ["hp", "temp", "dice_used", "slots_used", "conditions"]:
		hero[key] = old[key]
	hero.choices.habilidades = old.skills.slice(0, Hero.job_of(old.portrait).skill_count)
	return hero
