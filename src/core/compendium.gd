extends Node
## Monsters, spells and rules carried inside the app. Loads in the background at startup.

signal loaded

const ACCENTS: Dictionary[String, String] = {"á": "a", "é": "e", "í": "i", "ó": "o", "ú": "u", "ü": "u", "ñ": "n"}

var is_loaded: bool = false
var monsters: Array = []
var spells: Array = []
var rules: Dictionary = {}
var heroes: Dictionary = {}
var options: Dictionary = {}
## The campaign being played: {id, title, places: [{id, title, maps: [{id, art, title, page}], scenes}]}.
var adventure: Dictionary = {}
## Every campaign there is, with my advice: {regions, route, campaigns, paper}.
var catalogue: Dictionary = {}
var guide: Dictionary = {}
var session: Dictionary = {}
var suggested: Dictionary = {}
var granted: Dictionary = {}
var gear: Array = []
var items: Array = []
var _gear_by_name: Dictionary = {}
var _spell_by_name: Dictionary = {}
var _monster_by_id: Dictionary = {}
var _art: Dictionary = {}
var _translations: Array = []
var _first_story: Dictionary = {}
var _textures: Dictionary[String, Texture2D] = {}
var _task: int = -1


func _ready() -> void:
	rules = _read("res://data/rules.json")
	heroes = TableState._with_whole_numbers(_read("res://data/heroes.json"))
	options = TableState._with_whole_numbers(_read("res://data/compendium/options.json"))
	guide = TableState._with_whole_numbers(_read("res://data/guides/%s.json" % Edition.get_first()))
	catalogue = TableState._with_whole_numbers(_read("res://data/guides/campaigns.json"))
	session = _read("res://data/guides/session.json")
	suggested = _read("res://data/guides/suggested.json")
	granted = TableState._with_whole_numbers(_read("res://data/guides/granted.json"))
	gear = TableState._with_whole_numbers(_read("res://data/equipment.json"))
	for one: Dictionary in gear:
		one.key = simplify(one.name)
		_gear_by_name[one.name] = one
	_task = WorkerThreadPool.add_task(_load_books)


func _exit_tree() -> void:
	if _task != -1:
		WorkerThreadPool.wait_for_task_completion(_task)


func get_monster(id: String) -> Dictionary:
	return _monster_by_id.get(id, {})


func get_spell(name: String) -> Dictionary:
	return _spell_by_name.get(name, {})


## A monster by its exact name, or {}.
func get_monster_named(name: String) -> Dictionary:
	for one: Dictionary in monsters:
		if one.name == name:
			return one
	return {}


## Opens the books of a campaign. Only one is kept in memory.
func open_campaign(id: String) -> void:
	if adventure.get("id", "") == id or not is_loaded:
		return
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes("res://data/compendium/campaigns/%s.gz" % id)
	if bytes.is_empty():
		adventure = _first_story
		return
	var story: Dictionary = JSON.parse_string(bytes.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP).get_string_from_utf8())
	for place: Dictionary in story.places:
		for map: Dictionary in place.maps:
			map.id = map.art
			map.art = "campaigns/" + map.art
	adventure = story.merged({"id": id})


func get_campaign(id: String) -> Dictionary:
	for one: Dictionary in catalogue.campaigns:
		if one.id == id:
			return one
	return {}


## The cover of a campaign. The small one is for lists.
func get_cover(campaign: Dictionary, is_small: bool = false) -> Texture2D:
	return get_art(campaign.get("art", "campaigns/%s-portada" % campaign.id + ("-s" if is_small else "")))


## My advice for a scene of the adventure: {tip, foes, stuck, quest, picture}, all optional.
## In the other campaigns only the foes, taken from the text of the book.
func get_guide(place: Dictionary, scene: Dictionary) -> Dictionary:
	if adventure.id != Edition.get_first():
		return {"foes": scene.foes, "is_guess": true} if scene.has("foes") else {}
	for key: String in guide.scenes:
		if key.get_slice("/", 0) == place.id:
			var start: String = key.get_slice("/", 1)
			if scene.title.begins_with(start + "." if start.is_valid_int() else start):
				return guide.scenes[key]
	return {}


func get_background(name: String) -> Dictionary:
	for one: Dictionary in options.backgrounds:
		if one.name == name:
			return one
	return {}


## Facts of an ordinary object, or {} when it is something the table made up.
func get_gear(name: String) -> Dictionary:
	return _gear_by_name.get(name, {})


func get_magic_item(name: String) -> Dictionary:
	for one: Dictionary in items:
		if one.name == name:
			return one
	return {}


## Names that match, best first. English words also find their Spanish name, and the other way round.
func find(list: Array, query: String, limit: int, filter: Callable = Callable()) -> Array:
	var wanted: Array[String] = _expand(simplify(query))
	var found: Array[Array] = [[], [], []]
	for one: Dictionary in list:
		if filter.is_valid() and not filter.call(one):
			continue
		var rank: int = 0 if query.is_empty() else 3
		for text: String in wanted:
			var at: int = one.key.find(text)
			if at == 0:
				rank = 0
			elif at > 0:
				rank = mini(rank, 1 if one.key[at - 1] == " " else 2)
		if rank < 3 and found[rank].size() < limit:
			found[rank].append(one)
	return (found[0] + found[1] + found[2]).slice(0, limit)


func has_art(monster: Dictionary) -> bool:
	return not _find_art(monster).is_empty()


## Whether some creatures have a picture and others do not.
func has_plain_monsters() -> bool:
	return monsters.any(func(one: Dictionary) -> bool: return not has_art(one))


func get_monster_art(monster: Dictionary) -> Texture2D:
	var path: String = _find_art(monster)
	return null if path.is_empty() else get_art(path)


## Its own picture, the one printed on its page, or the one of its kind: "Dragón", "Bestia"…
func _find_art(monster: Dictionary) -> String:
	if monster.has("art"):
		return "" if monster.art.is_empty() else "adventure/" + monster.art
	for key: String in [monster.get("name", ""), "%s|%d" % [monster.get("book", ""), monster.get("page", 0)], monster.get("kind", "").get_slice(" ", 0)]:
		if _art.has(key):
			return "monsters/" + _art[key]
	return ""


## Pictures are kept as WebP files to keep the app small, so they are decoded here.
func get_art(path: String) -> Texture2D:
	if _textures.has(path):
		return _textures[path]
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes("res://data/art/%s.art" % path)
	var image: Image = Image.new()
	if bytes.is_empty() or image.load_webp_from_buffer(bytes) != OK:
		return null
	image.generate_mipmaps()
	# The maps are large: a phone cannot hold many at once.
	var is_large: bool = image.get_width() * image.get_height() > 600_000
	var kept: Array = _textures.keys().filter(func(key: String) -> bool: return not is_large or _textures[key].get_width() * _textures[key].get_height() > 600_000)
	if kept.size() > (4 if is_large else 80):
		_textures.erase(kept[0])
	_textures[path] = ImageTexture.create_from_image(image)
	return _textures[path]


static func simplify(text: String) -> String:
	text = text.to_lower().strip_edges()
	for letter: String in ACCENTS:
		text = text.replace(letter, ACCENTS[letter])
	return text


func _expand(query: String) -> Array[String]:
	var wanted: Array[String] = [query]
	if query.length() < 4:
		return wanted
	for pair: Array in _translations:
		if pair[0].begins_with(query) and wanted.size() < 12:
			wanted.append(pair[1])
		elif pair[1].begins_with(query) and wanted.size() < 12:
			wanted.append(pair[0])
	return wanted


func _load_books() -> void:
	var beasts: Array = TableState._with_whole_numbers(_read("res://data/compendium/monsters.json"))
	var magic: Array = TableState._with_whole_numbers(_read("res://data/compendium/spells.json"))
	beasts.append_array(TableState._with_whole_numbers(_read("res://data/guides/monsters.json")))
	var treasure: Array = _read("res://data/compendium/items.json")
	for one: Dictionary in treasure:
		one.key = simplify(one.name)
	var by_id: Dictionary = {}
	for one: Dictionary in beasts:
		one.key = simplify(one.name)
		by_id[one.id] = one
	for one: Dictionary in magic:
		one.key = simplify(one.name)
	beasts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.key < b.key)
	magic.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.key < b.key if a.level == b.level else a.level < b.level)
	var pairs: Array = _read("res://data/compendium/glossary.json")
	for pair: Array in pairs:
		pair[0] = simplify(pair[0])
		pair[1] = simplify(pair[1])
	_finish.call_deferred(beasts, magic, by_id, _read("res://data/compendium/art.json"), pairs, treasure, _read("res://data/compendium/adventure.json"))


func _finish(beasts: Array, magic: Array, by_id: Dictionary, art: Dictionary, pairs: Array, treasure: Array, story: Dictionary) -> void:
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	monsters = beasts
	spells = magic
	_monster_by_id = by_id
	_art = art
	_translations = pairs
	items = treasure
	for place: Dictionary in story.places:
		place.maps = [] if place.map.is_empty() else [{"id": place.map, "art": "adventure/" + place.map, "title": place.title, "page": 0}]
	_first_story = story.merged({"id": Edition.get_first()})
	adventure = _first_story
	for one: Dictionary in magic:
		_spell_by_name[one.name] = one
	is_loaded = true
	loaded.emit()


static func _read(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path))
