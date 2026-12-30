class_name History
extends RefCounted
## Remembers what each action changed in a character, so that the master can take it back.
## Numbers are undone by their difference: later damage or healing is not lost.

const MAX_ENTRIES: int = 150
const IGNORED: Array[String] = ["changes", "id", "home_id", "owner"]
const COINS: Dictionary[String, String] = {"ppt": "de platino", "po": "de oro", "pe": "de electro", "pp": "de plata", "pc": "de cobre"}


## Differences between two states: [[path, before, after]]. Missing values are null.
static func compare(before: Dictionary, after: Dictionary, path: Array = []) -> Array:
	var result: Array = []
	var keys: Array = before.keys()
	for key: Variant in after:
		if not before.has(key):
			keys.append(key)
	for key: Variant in keys:
		if path.is_empty() and IGNORED.has(key):
			continue
		var old: Variant = before.get(key)
		var new: Variant = after.get(key)
		if old is Dictionary and new is Dictionary:
			result.append_array(compare(old, new, path + [key]))
		elif typeof(old) != typeof(new) or old != new:
			result.append([path + [key], _copy(old), _copy(new)])
	return result


## The entry and the later ones that cannot stay without it, newest first.
static func find_group(history: Array, id: String) -> Array:
	var at: int = -1
	for index: int in history.size():
		if history[index].id == id:
			at = index
	if at < 0:
		return []
	var group: Array = [history[at]]
	# The newest entries are at the front.
	for index: int in range(at - 1, -1, -1):
		var later: Dictionary = history[index]
		if later.hero == history[at].hero and group.any(func(one: Dictionary) -> bool: return _depends(later, one)):
			group.push_front(later)
	return group


static func _depends(later: Dictionary, earlier: Dictionary) -> bool:
	if earlier.type in ["level_up", "home"] and later.type in ["level_up", "choose"]:
		return true
	for change: Array in later.changes:
		for other: Array in earlier.changes:
			if change[0] == other[0] and not (_is_countable(change) and _is_countable(other)):
				return true
	return false


static func revert(hero: Dictionary, entry: Dictionary) -> void:
	for change: Array in entry.changes:
		var place: Variant = hero
		for key: Variant in change[0].slice(0, -1):
			place = place.get(key) if place is Dictionary else null
		if not place is Dictionary:
			continue
		var last: Variant = change[0][-1]
		if change[1] == null:
			place.erase(last)
		elif change[1] is int and change[2] is int and place.get(last) is int:
			place[last] += change[1] - change[2]
			if last != "ac_extra":
				place[last] = maxi(0, place[last])
		elif _is_countable(change) and place.get(last) is Array and place[last].size() == change[1].size():
			for index: int in change[1].size():
				place[last][index] = maxi(0, place[last][index] + change[1][index] - change[2][index])
		else:
			place[last] = _copy(change[1])
	hero.hp = clampi(hero.hp, 0, hero.max_hp)


## In words, for the list of the master.
static func describe(action: Dictionary, before: Dictionary, after: Dictionary) -> String:
	var amount: int = action.get("amount", 0) if action.get("amount", 0) is int else 0
	match action.type:
		"health":
			return "Recibe %d de daño" % -amount if amount < 0 else "Se cura %d" % amount
		"condition":
			return ("Estado: %s" if after.conditions.has(action.condition) else "Se quita el estado: %s") % action.condition
		"slot", "pact":
			return "Gasta un espacio de conjuro" if amount > 0 else "Recupera un espacio de conjuro"
		"counter":
			return ("Gasta: %s" if amount > 0 else "Recupera: %s") % action.name
		"death":
			return "Tirada contra la muerte: %d" % action.natural
		"hit_die":
			return "Se cura con un dado de golpe"
		"rest":
			return "Descanso largo" if action.is_long else "Descanso corto"
		"level_up":
			return "Sube a nivel %d" % after.level
		"choose":
			var picks: Array = action.picks.duplicate()
			for ability: String in action.get("scores", {}):
				picks.append("+%d %s" % [action.scores[ability], Rules.ABILITY_NAMES[ability]])
			if action.kind == "subclase":
				picks = Compendium.options.classes[action["class"]].subclasses.filter(func(one: Dictionary) -> bool: return picks.has(one.id)).map(func(one: Dictionary) -> String: return one.name)
			return "Elige: " + ", ".join(picks)
		"unlearn":
			return "Quita el conjuro " + str(action.name)
		"item_add":
			return "Añade %d × %s" % [action.item.count, action.item.name]
		"item_edit":
			return _describe_item(before, action)
		"coins":
			return "%s %d monedas %s" % ["Gana" if amount > 0 else "Gasta", absi(amount), COINS[action.coin]]
		"home":
			return "Trae cambios hechos sin conexión (nivel %d, %d objetos)" % [after.level, after["items"].size()]
	return _describe_edit(action.get("values", {}), after)


static func _describe_item(before: Dictionary, action: Dictionary) -> String:
	if action.index < 0 or action.index >= before["items"].size():
		return "Cambia el equipo"
	var item: Dictionary = before["items"][action.index]
	var values: Dictionary = action.values
	if values.has("count"):
		return "Quita %s" % item.name if values.count <= 0 else "%s: de %d a %d" % [item.name, item.count, values.count]
	if values.has("bonus"):
		return "%s pasa a +%d" % [item.name, values.bonus]
	return ("Se pone %s" if values.get("equipped", false) else "Guarda %s") % item.name


static func _describe_edit(values: Dictionary, after: Dictionary) -> String:
	if values.has("inspired"):
		return "Gana inspiración" if after.inspired else "Gasta la inspiración"
	if values.has("temp"):
		return "Puntos de golpe temporales: %d" % after.temp
	if values.has("ac_extra"):
		return "Otras mejoras de armadura: %s" % Rules.signed(after.ac_extra)
	if values.has("portrait") or values.has("photo"):
		return "Cambia el retrato"
	if values.has("about") or values.has("notes"):
		return "Escribe en su historia"
	return "Cambia su ficha"


static func _is_countable(change: Array) -> bool:
	if change[1] is int and change[2] is int:
		return true
	return change[1] is Array and change[2] is Array and change[1].size() == change[2].size() and (change[1] + change[2]).all(func(one: Variant) -> bool: return one is int)


static func _copy(value: Variant) -> Variant:
	return value.duplicate(true) if value is Dictionary or value is Array else value
