class_name HeroActions
extends RefCounted
## What can happen to one character. Returns an error for the person, or "".


static func apply(hero: Dictionary, action: Dictionary) -> String:
	match action.type:
		"slot":
			hero.slots_used[action.level - 1] = clampi(hero.slots_used[action.level - 1] + action.amount, 0, 9)
		"pact":
			hero.pact_used = clampi(hero.pact_used + action.amount, 0, 9)
		"counter":
			for counter: Dictionary in Hero.counters(hero):
				if counter.name == action.name:
					hero.used[action.name] = clampi(counter.used + action.amount, 0, counter.amount)
		"death":
			_roll_against_death(hero, action.natural)
		"hit_die":
			if hero.dice_used >= hero.level:
				return "No quedan dados de golpe"
			hero.dice_used += 1
			hero.hp = clampi(hero.hp + maxi(0, action.total), 0, hero.max_hp)
		"rest":
			_rest(hero, action.is_long)
		"level_up":
			if hero.level >= 20:
				return "Ya está en el nivel máximo"
			CharacterBuilder.raise(hero, action["class"], action.get("rolled", 0))
			hero.can_rise = false
		"choose":
			_choose(hero, action)
		"unlearn":
			hero.spells = hero.spells.filter(func(known: Dictionary) -> bool: return known.name != action.name)
		"item_add":
			CharacterBuilder.add_item(hero, action.item)
		"item_edit":
			_edit_item(hero, action)
		"coins":
			hero.coins[action.coin] = maxi(0, hero.coins[action.coin] + action.amount)
	return ""


## 10 or more is a success; 1 counts as two failures and 20 wakes the hero up.
static func _roll_against_death(hero: Dictionary, natural: int) -> void:
	if natural == 20:
		hero.hp = 1
		hero.death = [0, 0]
	elif natural >= 10:
		hero.death[0] = mini(3, hero.death[0] + 1)
	else:
		hero.death[1] = mini(3, hero.death[1] + (2 if natural == 1 else 1))


static func _rest(hero: Dictionary, is_long: bool) -> void:
	for counter: Dictionary in Hero.counters(hero):
		if is_long or counter.rest == "short":
			hero.used.erase(counter.name)
	hero.pact_used = 0
	if is_long:
		hero.hp = hero.max_hp
		hero.temp = 0
		hero.death = [0, 0]
		hero.dice_used = maxi(0, hero.dice_used - maxi(1, hero.level / 2))
		hero.slots_used.fill(0)


static func _choose(hero: Dictionary, action: Dictionary) -> void:
	var picks: Array = action.picks
	match action.kind:
		"subclase":
			var before: int = Hero._tough(hero)
			for one: Dictionary in hero.classes:
				if one.id == action["class"]:
					one.sub = picks[0]
			_add_health(hero, (Hero._tough(hero) - before) * hero.level)
		"mejora":
			hero.improvements += 1
			var toughness: int = Hero.modifier(hero, "con")
			for ability: String in action.get("scores", {}):
				hero.scores[ability] = mini(20, hero.scores[ability] + action.scores[ability])
			_add_health(hero, (Hero.modifier(hero, "con") - toughness) * hero.level)
			for feat: String in picks:
				hero.feats.append(feat)
				if feat == "Resistente":
					_add_health(hero, hero.level * 2)
		"trucos", "conjuros":
			for spell: String in picks:
				if not hero.spells.any(func(known: Dictionary) -> bool: return known.name == spell):
					hero.spells.append({"name": spell, "class": action["class"]})
		_:
			if not hero.choices.has(action.kind):
				hero.choices[action.kind] = []
			hero.choices[action.kind].append_array(picks)


static func _add_health(hero: Dictionary, amount: int) -> void:
	hero.max_hp += amount
	hero.hp += amount


static func _edit_item(hero: Dictionary, action: Dictionary) -> void:
	if action.index < 0 or action.index >= hero.items.size():
		return
	var item: Dictionary = hero.items[action.index]
	item.merge(action.values, true)
	if item.count <= 0:
		hero.items.remove_at(action.index)
		return
	var kind: String = Compendium.get_gear(item.get("base", item.name)).get("kind", "")
	if action.values.get("equipped", false) and kind in ["armadura", "escudo"]:
		for other: Dictionary in hero.items:
			if other != item and Compendium.get_gear(other.get("base", other.name)).get("kind", "") == kind:
				other.equipped = false
