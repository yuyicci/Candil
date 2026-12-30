class_name TableState
extends RefCounted
## Everything that happens at the table, as plain data. It only changes through apply().
## It knows nothing about screens or the network, so the same action can come from any device.

signal changed

const MAX_ROLLS: int = 40

var data: Dictionary = create_empty()
## Only the master's device needs to be able to go back.
var keeps_history: bool = false


static func create_empty() -> Dictionary:
	return {"next_id": 1, "characters": {}, "combat": {"round": 0, "turn": 0, "list": []}, "rolls": [], "quests": [], "people": [], "journal": [], "scenes_done": [], "scene": "", "campaign": Edition.get_first(), "bookmarks": {}, "shared": {}, "request": {}, "marks": {}, "history": []}


func load_data(saved: Dictionary) -> void:
	data = create_empty()
	data.merge(_with_whole_numbers(saved), true)
	data.characters = in_order(data.characters)
	for id: String in data.characters:
		data.characters[id] = CharacterBuilder.upgrade(data.characters[id])
	changed.emit()


## The characters as they were created. A saved or received table brings them by the letters of their id: h10 before h2.
static func in_order(characters: Dictionary) -> Dictionary:
	var ids: Array = characters.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return a.to_int() < b.to_int())
	var result: Dictionary = {}
	for id: String in ids:
		result[id] = characters[id]
	return result


## Applies {type, ...} and returns an error for the person, or "".
## "by_player" tells the history whether it came from another phone.
func apply(action: Dictionary, by_player: bool = false) -> String:
	var before: Dictionary = data.characters.get(str(action.get("id", "")), {}).duplicate(true) if keeps_history else {}
	var error: String = _apply(action)
	if error.is_empty():
		var hero: Dictionary = data.characters.get(str(action.get("id", "")), {})
		_remember(action, before, hero, by_player)
		if not hero.is_empty():
			hero.changes = hero.get("changes", 0) + 1
		changed.emit()
	return error


func get_fighter(id: String) -> Dictionary:
	for one: Dictionary in data.combat.list:
		if one.id == id:
			return one
	return {}


## Health of a fighter. Heroes keep it in their character, so both always agree.
func get_body(fighter: Dictionary) -> Dictionary:
	return data.characters.get(fighter.get("hero", ""), fighter)


func get_current_fighter() -> Dictionary:
	var list: Array = data.combat.list
	return list[data.combat.turn] if data.combat.round > 0 and data.combat.turn < list.size() else {}


## Takes in the character of someone who joins. If it was already here, the one with more changes stays:
## the person may have levelled up at home.
func welcome(hero: Dictionary, owner: String) -> bool:
	if hero.get("version", 0) != 2 or not hero.has_all(["name", "id", "classes", "scores", "items", "spells", "choices"]):
		return false
	for mine: Dictionary in data.characters.values():
		if mine.get("owner", "") == owner and mine.get("home_id", "") == hero.id:
			if hero.get("changes", 0) > mine.get("changes", 0):
				var before: Dictionary = mine.duplicate(true) if keeps_history else {}
				mine.merge(hero.duplicate(true).merged({"id": mine.id, "home_id": hero.id, "owner": owner}, true), true)
				_remember({"type": "home"}, before, mine, true)
			return true
	var guest: Dictionary = hero.duplicate(true)
	guest.home_id = hero.id
	guest.owner = owner
	guest.id = _take_id("h")
	data.characters[guest.id] = guest
	_join_fight(guest.id)
	return true


## What the players may see: no enemy numbers, no secret notes, no hidden scenes.
func create_view() -> Dictionary:
	var view: Dictionary = {"characters": data.characters, "rolls": data.rolls.filter(func(roll: Dictionary) -> bool: return not roll.get("is_secret", false)), "shared": data.shared, "journal": data.journal}
	var list: Array = []
	for one: Dictionary in data.combat.list:
		if one.has("hero"):
			list.append(one)
			continue
		var seen: Dictionary = {"id": one.id, "name": one.name, "number": one.number, "monster": one.monster, "initiative": one.initiative, "bonus": 0, "conditions": one.conditions, "is_hidden": true, "ac": 0, "cr": ""}
		seen.hp = 0 if one.hp <= 0 else ceili(4.0 * one.hp / maxi(1, one.max_hp))
		seen.max_hp = 4
		list.append(seen)
	view.combat = {"round": data.combat.round, "turn": data.combat.turn, "list": list if data.combat.round > 0 else []}
	for key: String in ["quests", "people"]:
		view[key] = data[key].filter(func(note: Dictionary) -> bool: return not note.get("is_secret", false))
	view.request = data.request.duplicate(true)
	view.request.erase("dc")
	return view


func _remember(action: Dictionary, before: Dictionary, hero: Dictionary, by_player: bool) -> void:
	if before.is_empty() or hero.is_empty():
		return
	var changes: Array = History.compare(before, hero)
	if not changes.is_empty():
		data.history.push_front({"id": _take_id("c"), "hero": hero.id, "type": action.type, "text": History.describe(action, before, hero), "by_player": by_player, "time": Time.get_time_string_from_system().left(5), "changes": changes})
		data.history.resize(mini(data.history.size(), History.MAX_ENTRIES))


func _undo(id: String) -> void:
	for entry: Dictionary in History.find_group(data.history, id):
		var hero: Dictionary = data.characters.get(entry.hero, {})
		if not hero.is_empty():
			History.revert(hero, entry)
			# One more change: it also wins over the copy on the player's phone.
			hero.changes = hero.get("changes", 0) + 1
		data.history.erase(entry)


## Forgets something that was being written down. With a character, only their changes.
func _clear(part: String, hero_id: String) -> void:
	match part:
		"rolls", "journal":
			data[part] = []
		"history":
			data.history = data.history.filter(func(entry: Dictionary) -> bool: return not hero_id.is_empty() and entry.hero != hero_id)
		"progress":
			data.merge({"scenes_done": [], "scene": "", "bookmarks": {}, "marks": {}}, true)


func _apply(action: Dictionary) -> String:
	match action.get("type", ""):
		"character_create":
			var id: String = _take_id("h")
			var character: Dictionary = action.character.duplicate(true)
			character.id = id
			data.characters[id] = character
			_join_fight(id)
		"character_edit":
			if not data.characters.has(action.id):
				return "Ese personaje ya no existe"
			data.characters[action.id].merge(action.values, true)
		"character_delete":
			data.characters.erase(action.id)
			_remove_fighters(func(one: Dictionary) -> bool: return one.get("hero", "") == action.id)
		"health":
			return _change_health(action.id, action.amount)
		"condition":
			var body: Dictionary = _find_body(action.id)
			if body.is_empty():
				return "Ya no está en el combate"
			var conditions: Array = body.conditions
			if conditions.has(action.condition):
				conditions.erase(action.condition)
			else:
				conditions.append(action.condition)
		"slot", "pact", "counter", "death", "hit_die", "rest", "level_up", "choose", "unlearn", "item_add", "item_edit", "coins":
			if not data.characters.has(action.id):
				return "Ese personaje ya no existe"
			return HeroActions.apply(data.characters[action.id], action)
		"undo":
			_undo(action.entry)
		"clear":
			for part: String in action.parts:
				_clear(part, action.get("hero", ""))
		"grant_level":
			for hero: Dictionary in data.characters.values():
				hero.can_rise = hero.level < 20
		"note_add":
			var note: Dictionary = action.note.duplicate(true)
			note.id = _take_id("n")
			data[action.list].push_front(note)
		"note_edit":
			for note: Dictionary in data[action.list]:
				if note.id == action.id:
					note.merge(action.values, true)
		"note_remove":
			data[action.list] = data[action.list].filter(func(note: Dictionary) -> bool: return note.id != action.id)
		"scene_done":
			if data.scenes_done.has(action.scene):
				data.scenes_done.erase(action.scene)
			else:
				data.scenes_done.append(action.scene)
		"scene_open":
			data.scene = action.scene
		"campaign":
			# Each campaign remembers where it was, so they can leave one and come back.
			data.bookmarks[data.campaign] = data.scene
			data.campaign = action.campaign
			data.scene = data.bookmarks.get(action.campaign, "")
		"share":
			data.shared = action.shared.duplicate(true)
		"fog":
			if action.cells is Array:
				data.marks[action.map] = action.cells
			else:
				data.marks.erase(action.map)
			if action.cells is Array and data.shared.get("map", "") == action.map:
				data.shared.cells = action.cells
		"request":
			data.request = {"id": _take_id("r"), "skill": action.skill, "dc": action.dc, "results": {}}
		"request_answer":
			if data.request.is_empty() or not data.characters.has(action.id):
				return ""
			data.request.results[action.id] = action.total
		"request_end":
			data.request = {}
		"combat_add":
			_add_enemies(action.monster, action.count)
		"combat_remove":
			_remove_fighters(func(one: Dictionary) -> bool: return one.id == action.id)
		"combat_start":
			return _start_combat(action.initiatives)
		"combat_step":
			_step_turn(action.amount)
		"combat_end":
			data.combat = {"round": 0, "turn": 0, "list": []}
		"roll":
			data.rolls.push_front(action.roll)
			data.rolls.resize(mini(data.rolls.size(), MAX_ROLLS))
		_:
			return "Acción desconocida"
	return ""


func _take_id(prefix: String) -> String:
	data.next_id += 1
	return "%s%d" % [prefix, data.next_id]


func _find_body(id: String) -> Dictionary:
	return data.characters[id] if data.characters.has(id) else get_body(get_fighter(id))


func _change_health(id: String, amount: int) -> String:
	var body: Dictionary = _find_body(id)
	if body.is_empty():
		return "Ya no está en el combate"
	if amount < 0:
		var absorbed: int = mini(body.get("temp", 0), -amount)
		body.temp = body.get("temp", 0) - absorbed
		amount += absorbed
	body.hp = clampi(body.hp + amount, 0, body.max_hp)
	if body.hp > 0 and body.has("death"):
		body.death = [0, 0]
	return ""


func _add_enemies(monster: Dictionary, count: int) -> void:
	var same: int = 0
	for one: Dictionary in data.combat.list:
		if one.get("monster", "") == monster.id:
			same = maxi(same, one.number)
	for index: int in count:
		data.combat.list.append({
			"id": _take_id("e"), "monster": monster.id, "number": same + index + 1, "name": monster.name, "initiative": 0,
			"bonus": Rules.modifier(monster.scores[1]), "hp": monster.hp, "max_hp": monster.hp, "ac": monster.ac, "conditions": [], "cr": monster.cr,
		})
	if data.combat.round > 0:
		for one: Dictionary in data.combat.list.slice(-count):
			one.initiative = Dice.roll("1d20").total + one.bonus
		_sort_keeping_turn()


## Heroes join by themselves. "initiatives" holds the results of those who rolled with real dice.
func _start_combat(initiatives: Dictionary) -> String:
	var list: Array = data.combat.list
	if list.is_empty():
		return "Añade primero algún enemigo"
	for id: String in data.characters:
		var hero: Dictionary = data.characters[id]
		if not list.any(func(one: Dictionary) -> bool: return one.get("hero", "") == id):
			list.append({"id": _take_id("e"), "hero": id, "name": hero.name, "number": 0, "initiative": 0, "bonus": Hero.initiative(hero)})
	for one: Dictionary in list:
		var key: String = one.get("hero", one.id)
		one.initiative = initiatives[key] if initiatives.has(key) else Dice.roll("1d20").total + one.bonus
	data.combat.round = 1
	data.combat.turn = 0
	list.sort_custom(_is_faster)
	return ""


## Whoever arrives with the fight already going rolls initiative and takes their place.
func _join_fight(id: String) -> void:
	if data.combat.round == 0 or data.combat.list.any(func(one: Dictionary) -> bool: return one.get("hero", "") == id):
		return
	var bonus: int = Hero.initiative(data.characters[id])
	data.combat.list.append({"id": _take_id("e"), "hero": id, "name": data.characters[id].name, "number": 0, "initiative": Dice.roll("1d20").total + bonus, "bonus": bonus})
	_sort_keeping_turn()


func _is_faster(a: Dictionary, b: Dictionary) -> bool:
	if a.initiative != b.initiative:
		return a.initiative > b.initiative
	return a.bonus > b.bonus if a.bonus != b.bonus else a.id < b.id


func _sort_keeping_turn() -> void:
	var current: Dictionary = get_current_fighter()
	data.combat.list.sort_custom(_is_faster)
	data.combat.turn = maxi(0, data.combat.list.find(current))


## Skips enemies already dead. Fallen heroes keep their turn: they roll against death.
func _step_turn(amount: int) -> void:
	var list: Array = data.combat.list
	for attempt: int in list.size():
		data.combat.turn += amount
		if data.combat.turn >= list.size():
			data.combat.turn = 0
			data.combat.round += 1
		elif data.combat.turn < 0:
			if data.combat.round <= 1:
				data.combat.turn = 0
				return
			data.combat.turn = list.size() - 1
			data.combat.round -= 1
		var one: Dictionary = list[data.combat.turn]
		if one.has("hero") or one.hp > 0:
			return


func _remove_fighters(condition: Callable) -> void:
	var current: Dictionary = get_current_fighter()
	var list: Array = data.combat.list
	for index: int in range(list.size() - 1, -1, -1):
		if condition.call(list[index]):
			list.remove_at(index)
			if index < data.combat.turn:
				data.combat.turn -= 1
	if list.is_empty() or not list.any(func(one: Dictionary) -> bool: return not one.has("hero")) and current.is_empty():
		data.combat = {"round": 0, "turn": 0, "list": []}
	data.combat.turn = clampi(data.combat.turn, 0, maxi(0, data.combat.list.size() - 1))


## JSON turns every number into a float: this gives back the whole ones.
static func _with_whole_numbers(value: Variant) -> Variant:
	if value is float and value == floorf(value):
		return int(value)
	if value is Array:
		return value.map(_with_whole_numbers)
	if value is Dictionary:
		var result: Dictionary = {}
		for key: Variant in value:
			result[key] = _with_whole_numbers(value[key])
		return result
	return value
