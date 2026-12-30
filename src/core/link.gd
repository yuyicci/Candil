extends Node
## Joins the phones of one table over the same wifi. The master's device holds the real table:
## the others send what they want to do and receive what they may see.

signal changed
signal rolled(roll: Dictionary)

enum Role { ALONE, MASTER, GUEST }

const PORT: int = 28460
const SEARCH_PORT: int = 28461
## Networks that never lead to the table: mobile data, private tunnels, virtual ones.
const FOREIGN: Array[String] = ["rmnet", "ccmni", "pdp", "tun", "docker", "virbr", "veth", "br-", "lo"]
const MAX_MESSAGE: int = 400000
const HERO_ACTIONS: Array[String] = ["health", "condition", "slot", "pact", "counter", "death", "hit_die", "rest", "choose", "unlearn", "item_add", "item_edit", "coins", "character_edit", "level_up", "request_answer"]

var role: Role = Role.ALONE
var status: String = ""
var table_name: String = ""
## Names of the people connected, by network id. Only on the master's device.
var guests: Dictionary[int, String] = {}
var found: Array[Dictionary] = []
var sharer: AppShare = AppShare.new()
var _tokens: Dictionary[int, String] = {}
var _listener: UDPServer = null
var _seeker: PacketPeerUDP = null
var _address: String = ""
var _is_send_pending: bool = false
## Photos already asked for, and on the master's device who is waiting for each.
var _asked: Dictionary[String, bool] = {}
var _waiting: Dictionary[String, Array] = {}
var _retry: float = 0.0


func _ready() -> void:
	add_child(sharer)
	multiplayer.peer_disconnected.connect(_on_peer_left)
	multiplayer.connected_to_server.connect(_on_joined)
	multiplayer.connection_failed.connect(func() -> void: _on_lost("No contesta. Comprueba que estáis en el mismo wifi."))
	multiplayer.server_disconnected.connect(func() -> void: _on_lost("Se ha perdido la conexión. Reintentando…"))
	Table.changed.connect(_send_soon)
	Table.changed.connect(_ask_photos)
	# A sleeping phone would drop out of the table.
	changed.connect(func() -> void: DisplayServer.screen_set_keep_on(role != Role.ALONE))


func _process(delta: float) -> void:
	if _listener != null:
		_listener.poll()
		while _listener.is_connection_available():
			var asking: PacketPeerUDP = _listener.take_connection()
			if asking.get_packet().get_string_from_utf8() == Edition.text("search_word"):
				asking.put_packet(JSON.stringify({"mesa": table_name, "version": Backup.get_version()}).to_utf8_buffer())
	if _seeker != null:
		while _seeker.get_available_packet_count() > 0:
			var answer: Variant = JSON.parse_string(_seeker.get_packet().get_string_from_utf8())
			var from: String = _seeker.get_packet_ip()
			if answer is Dictionary and answer.has("mesa") and not found.any(func(one: Dictionary) -> bool: return one.address == from):
				found.append({"address": from, "name": str(answer.mesa).left(40), "version": str(answer.get("version", "0.2.0")).left(12)})
				changed.emit()
	if _retry > 0.0:
		_retry -= delta
		if _retry <= 0.0 and role == Role.GUEST:
			_connect()


func is_guest() -> bool:
	return role == Role.GUEST


func is_connected_to_table() -> bool:
	return role == Role.GUEST and multiplayer.multiplayer_peer is ENetMultiplayerPeer and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


## Last number of this device's address: what the others type if the search does not find it.
func get_code() -> String:
	return " o ".join(get_addresses().slice(0, 2).map(func(address: String) -> String: return address.get_slice(".", 3)))


static func get_addresses() -> Array[String]:
	var result: Array[String] = []
	for network: Dictionary in IP.get_local_interfaces():
		if not Array(FOREIGN).any(func(start: String) -> bool: return str(network.name).begins_with(start)):
			result.append_array(network.addresses.filter(_is_private))
	result.sort_custom(func(a: String, b: String) -> bool: return a.begins_with("192.168.") and not b.begins_with("192.168."))
	return result


static func _is_private(address: String) -> bool:
	return address.begins_with("192.168.") or address.begins_with("10.") or (address.begins_with("172.") and address.get_slice(".", 1).to_int() in range(16, 32))


func open_table(given: String) -> String:
	leave()
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	if peer.create_server(PORT, 12) != OK:
		return "No se ha podido abrir la mesa. ¿Está ya abierta en otra ventana?"
	peer.host.compress(ENetConnection.COMPRESS_ZLIB)
	multiplayer.multiplayer_peer = peer
	role = Role.MASTER
	table_name = given
	_listener = UDPServer.new()
	_listener.listen(SEARCH_PORT)
	# Whoever arrives with an older app can take this one.
	sharer.open(AppShare.find_app())
	changed.emit()
	return ""


## Asks every device of the wifi whether it holds a table.
func search() -> void:
	found.clear()
	_seeker = PacketPeerUDP.new()
	_seeker.bind(0)
	for mine: String in get_addresses():
		var prefix: String = mine.rsplit(".", true, 1)[0]
		for last: int in range(1, 255):
			_seeker.set_dest_address("%s.%d" % [prefix, last], SEARCH_PORT)
			_seeker.put_packet(Edition.text("search_word").to_utf8_buffer())
	changed.emit()


## "code" is a whole address or just its last number.
func join(code: String) -> void:
	var address: String = code.strip_edges()
	if not address.contains("."):
		var mine: Array[String] = get_addresses()
		if mine.is_empty():
			status = "Este móvil no está en ningún wifi"
			changed.emit()
			return
		address = "%s.%s" % [mine[0].rsplit(".", true, 1)[0], address]
	leave()
	_address = address
	role = Role.GUEST
	Table.start_visit()
	_connect()


func leave() -> void:
	var was_guest: bool = role == Role.GUEST
	var peer: ENetMultiplayerPeer = multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if peer != null:
		if role == Role.MASTER:
			# The last changes need a moment to arrive before the door closes.
			_send_all()
			peer.host.flush()
			# A function that names the peer keeps it alive until then.
			get_tree().create_timer(0.3).timeout.connect(func() -> void: peer.close())
		else:
			peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	role = Role.ALONE
	status = ""
	_retry = 0.0
	guests.clear()
	_tokens.clear()
	_asked.clear()
	_waiting.clear()
	if _listener != null:
		_listener.stop()
	_listener = null
	_seeker = null
	sharer.close()
	if was_guest:
		Table.end_visit()
	changed.emit()


func send_action(action: Dictionary) -> void:
	if is_connected_to_table():
		_receive_action.rpc_id(1, JSON.stringify(action))


## Tells the others about a roll. The master's rolls stay on the master's device.
func announce(roll: Dictionary) -> void:
	if role == Role.GUEST:
		send_action({"type": "roll", "roll": roll})


func _connect() -> void:
	status = "Conectando…"
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	if peer.create_client(_address, PORT) != OK:
		_on_lost("Ese número no es correcto. Cópialo tal como sale en el móvil del GM.")
		return
	peer.host.compress(ENetConnection.COMPRESS_ZLIB)
	multiplayer.multiplayer_peer = peer
	changed.emit()


func _on_joined() -> void:
	_asked.clear()
	status = ""
	_hello.rpc_id(1, JSON.stringify({"token": Table.token, "heroes": Table.get_own_heroes()}))
	changed.emit()


func _on_lost(reason: String) -> void:
	if role != Role.GUEST:
		return
	status = reason
	_retry = 3.0
	changed.emit()


func _on_peer_left(id: int) -> void:
	guests.erase(id)
	_tokens.erase(id)
	changed.emit()


## Someone arrives with their characters. Those already at the table keep the state they had here.
@rpc("any_peer", "call_remote", "reliable")
func _hello(message: String) -> void:
	var from: int = multiplayer.get_remote_sender_id()
	var arrived: Dictionary = _read(message)
	var token: String = str(arrived.get("token", "")).left(40)
	if role != Role.MASTER or token.is_empty():
		return
	_tokens[from] = token
	_asked.clear()
	var names: PackedStringArray = PackedStringArray()
	for hero: Variant in arrived.get("heroes", []):
		if hero is Dictionary and Table.state.welcome(hero, token):
			names.append(str(hero.name).left(40))
	guests[from] = "Alguien sin personaje" if names.is_empty() else ", ".join(names)
	Table.state.changed.emit()
	_send_to(from)
	changed.emit()


@rpc("any_peer", "call_remote", "reliable")
func _receive_action(message: String) -> void:
	var from: int = multiplayer.get_remote_sender_id()
	if role != Role.MASTER or not _tokens.has(from):
		return
	var action: Dictionary = _read(message)
	if not is_allowed(action, _tokens[from], Table.state):
		return
	if action.type == "character_create":
		action.character.owner = _tokens[from]
	Table.state.apply(action, true)
	if action.type == "roll":
		rolled.emit(action.roll)


## A guest may only touch their own character, roll, and end their own turn.
static func is_allowed(action: Dictionary, token: String, state: TableState) -> bool:
	var type: String = str(action.get("type", ""))
	if type == "roll":
		return action.get("roll") is Dictionary and action.roll.has_all(["total", "reason", "detail", "natural"])
	if type == "character_create":
		return action.get("character") is Dictionary and action.character.get("version", 0) == 2
	if type == "combat_step":
		var current: Dictionary = state.get_current_fighter()
		return action.get("amount") == 1 and state.data.characters.get(current.get("hero", ""), {}).get("owner", "") == token
	if type == "character_edit" and (not action.get("values") is Dictionary or action.values.has("owner") or action.values.has("id")):
		return false
	return type in HERO_ACTIONS and state.data.characters.get(str(action.get("id", "")), {}).get("owner", "-") == token


func _send_soon() -> void:
	if role == Role.MASTER and not guests.is_empty() and not _is_send_pending:
		_is_send_pending = true
		_send_all.call_deferred()


func _send_all() -> void:
	_is_send_pending = false
	for id: int in _tokens:
		_send_to(id)


func _send_to(id: int) -> void:
	_receive_table.rpc_id(id, JSON.stringify(Table.state.create_view()).to_utf8_buffer().compress(FileAccess.COMPRESSION_DEFLATE))


@rpc("authority", "call_remote", "reliable")
func _receive_table(packed: PackedByteArray) -> void:
	if role != Role.GUEST:
		return
	var text: String = packed.decompress_dynamic(8000000, FileAccess.COMPRESSION_DEFLATE).get_string_from_utf8()
	var view: Variant = JSON.parse_string(text)
	if view is Dictionary:
		Table.show_visit(view)


## Photos travel apart from the table, once each. A guest asks the master, and the master asks the owner.
func _ask_photos() -> void:
	if role == Role.ALONE or role == Role.GUEST and not is_connected_to_table():
		return
	for hero: Dictionary in Table.state.data.characters.values():
		var photo: String = str(hero.get("photo", ""))
		if not Photos.is_id(photo) or _asked.has(photo) or Photos.has(photo):
			continue
		var from: int = 1 if role == Role.GUEST else int(_tokens.find_key(hero.get("owner", "-")) if _tokens.values().has(hero.get("owner", "-")) else 0)
		if from > 0:
			_asked[photo] = true
			_want_photo.rpc_id(from, photo)


@rpc("any_peer", "call_remote", "reliable")
func _want_photo(photo: String) -> void:
	var from: int = multiplayer.get_remote_sender_id()
	if role == Role.MASTER and not _tokens.has(from) or role == Role.GUEST and from != 1:
		return
	if Photos.has(photo):
		_receive_photo.rpc_id(from, Photos.read(photo))
	elif role == Role.MASTER and Photos.is_id(photo):
		_waiting.get_or_add(photo, []).append(from)


## Only photos that were asked for are kept.
@rpc("any_peer", "call_remote", "reliable")
func _receive_photo(bytes: PackedByteArray) -> void:
	var photo: String = Photos.get_id(bytes)
	if not _asked.has(photo) or bytes.size() > Photos.MAX_BYTES:
		return
	Photos.store(bytes)
	for id: int in _waiting.get(photo, []):
		if _tokens.has(id):
			_receive_photo.rpc_id(id, bytes)
	_waiting.erase(photo)
	Table.changed.emit()


static func _read(message: String) -> Dictionary:
	if message.length() > MAX_MESSAGE:
		return {}
	var value: Variant = JSON.parse_string(message)
	return TableState._with_whole_numbers(value) if value is Dictionary else {}
