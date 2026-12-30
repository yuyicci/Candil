extends Node
## Keeps the state of the table, saves it on this device and offers the usual actions.
## While visiting another table it shows that one, and the own table waits untouched.

signal changed

const SAVE_PATH: String = "user://table.json"
const TOKEN_PATH: String = "user://token.txt"

var state: TableState = TableState.new()
## Identifies this device, so that each person only moves their own characters.
var token: String = ""
## The master rolls in secret unless they say otherwise.
var is_master: bool = true
var _home: Dictionary = {}
var _is_save_pending: bool = false


func _ready() -> void:
	token = FileAccess.get_file_as_string(TOKEN_PATH) if FileAccess.file_exists(TOKEN_PATH) else ""
	if token.is_empty():
		token = Crypto.new().generate_random_bytes(12).hex_encode()
		_save_token()
	var saved: Dictionary = _read_saved()
	if not saved.is_empty():
		var version: String = str(saved.get("app_version", "0.2.0"))
		if version != Backup.get_version():
			Backup.set_aside(SAVE_PATH, "antes-de-%s" % Backup.get_version())
		state.load_data(saved)
	state.changed.connect(_on_changed)


## The saved table or, if it got damaged, the last copy that can be read.
func _read_saved() -> Dictionary:
	var paths: Array = [SAVE_PATH]
	var copies: Array = Array(Backup.get_copies())
	copies.reverse()
	for path: String in paths + copies:
		if FileAccess.file_exists(path):
			var value: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if value is Dictionary and value.get("characters") is Dictionary:
				return value
			Backup.set_aside(path, "ilegible")
	return {}


## Everything of this person on this device, as text for a file.
func create_copy() -> String:
	return Backup.pack(state.data if _home.is_empty() else _home, token)


## Changes what is on this device for a copy made before.
func restore(copy: Dictionary) -> void:
	Backup.set_aside(SAVE_PATH, "antes-de-recuperar")
	if not str(copy.token).is_empty():
		token = copy.token
		_save_token()
	state.load_data(copy.table)


func _save_token() -> void:
	var file: FileAccess = FileAccess.open(TOKEN_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(token)


func submit(action: Dictionary) -> bool:
	if Link.is_guest():
		if action.type == "character_create":
			action.character.home_id = "v%d" % int(Time.get_unix_time_from_system() * 1000.0)
		Link.send_action(action)
		return true
	if action.type == "character_create" and not is_master:
		action.character.owner = token
	var error: String = state.apply(action)
	if not error.is_empty():
		App.show_notice(error)
	return error.is_empty()


## Rolls, writes it down and shows the dice. "follow" is [text, action]: what usually comes next; the action receives the result.
func roll(expression: String, reason: String, mode: Dice.Mode = Dice.Mode.NORMAL, follow: Array = [], who: String = "") -> Dictionary:
	var result: Dictionary = Dice.roll(expression, mode)
	result.reason = reason
	result.who = who
	result.is_secret = is_master and not Link.is_guest()
	submit({"type": "roll", "roll": result})
	App.show_roll(result, follow)
	return result


## Characters this person plays: at home those made as a player, on a visit those they own.
func get_own_heroes() -> Array:
	var all: Array = (_home if Link.is_guest() and not _home.is_empty() else state.data).characters.values()
	return all.filter(func(hero: Dictionary) -> bool: return hero.get("owner", "") in ["", token])


## The characters to show to this person among those at the current table.
func get_my_heroes() -> Array:
	return state.data.characters.values().filter(func(hero: Dictionary) -> bool: return can_edit(hero))


func get_hero(id: String) -> Dictionary:
	return state.data.characters.get(id, {})


func can_edit(hero: Dictionary) -> bool:
	return not Link.is_guest() or hero.get("owner", "") == token


func start_visit() -> void:
	_home = state.data.duplicate(true)


## Shows the table received from the master, and keeps a copy of the own characters at home.
func show_visit(view: Dictionary) -> void:
	state.data = TableState.create_empty()
	state.data.merge(TableState._with_whole_numbers(view), true)
	state.data.characters = TableState.in_order(state.data.characters)
	for hero: Dictionary in state.data.characters.values():
		if hero.get("owner", "") == token:
			_home.characters[hero.get("home_id", hero.id)] = hero.merged({"id": hero.get("home_id", hero.id), "owner": ""}, true)
	state.changed.emit()


func end_visit() -> void:
	if not _home.is_empty():
		state.data = _home
		_home = {}
		state.changed.emit()


func _on_changed() -> void:
	changed.emit()
	if not _is_save_pending:
		_is_save_pending = true
		_save.call_deferred()


## Writes beside the old file first, so that a crash never loses the campaign.
func _save() -> void:
	_is_save_pending = false
	var file: FileAccess = FileAccess.open(SAVE_PATH + ".new", FileAccess.WRITE)
	if file == null:
		App.show_notice("No se ha podido guardar la partida")
		return
	var is_written: bool = file.store_string(JSON.stringify((state.data if _home.is_empty() else _home).merged({"app_version": Backup.get_version()}, true)))
	file.close()
	if not is_written:
		App.show_notice("No queda sitio para guardar la partida")
		return
	DirAccess.rename_absolute(SAVE_PATH + ".new", SAVE_PATH)
