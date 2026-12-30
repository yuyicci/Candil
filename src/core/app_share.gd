class_name AppShare
extends Node
## Hands this very app to the other phones of the wifi: they open an address in their browser and install it.
## It only ever gives out the app itself, whatever is asked for.

const PORT: int = 28462
const LINK: String = "user://app.apk"
const PIECE: int = 262144
const MAX_VISITORS: int = 12

var _door: TCPServer = null
var _path: String = ""
## Each one is {peer, asked, head, file}.
var _visitors: Array[Dictionary] = []


## The file this app was installed from, or "" where there is none (on a computer).
static func find_app() -> String:
	if not OS.has_feature("android") or not Engine.has_singleton("AndroidRuntime"):
		return ""
	return reach(str(Engine.get_singleton("AndroidRuntime").call("getApplicationContext").call("getPackageCodePath")))


## Godot refuses to read the folder where Android keeps the installed apps, but not what is in our own:
## a link there leads to it without copying a hundred megas. The folder changes with every update.
static func reach(path: String) -> String:
	var ours: DirAccess = DirAccess.open("user://")
	if ours.is_link(LINK):
		ours.remove(LINK)
	return LINK if ours.create_link(path, LINK) == OK else ""


func open(path: String) -> bool:
	close()
	if path.is_empty() or not FileAccess.file_exists(path):
		return false
	_path = path
	_door = TCPServer.new()
	if _door.listen(PORT) != OK:
		_door = null
		return false
	return true


func close() -> void:
	if _door != null:
		_door.stop()
	_door = null
	_visitors.clear()


func is_open() -> bool:
	return _door != null


func _process(_delta: float) -> void:
	if _door == null:
		return
	while _door.is_connection_available():
		var peer: StreamPeerTCP = _door.take_connection()
		if _visitors.size() < MAX_VISITORS:
			_visitors.append({"peer": peer, "asked": "", "rest": PackedByteArray(), "file": null, "end": Time.get_ticks_msec() + 15000})
	for index: int in range(_visitors.size() - 1, -1, -1):
		if not _attend(_visitors[index]):
			_visitors[index].peer.disconnect_from_host()
			_visitors.remove_at(index)


## False when there is nothing left to do for this visitor.
func _attend(visitor: Dictionary) -> bool:
	var peer: StreamPeerTCP = visitor.peer
	peer.poll()
	if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		return false
	if visitor.file == null and visitor.rest.is_empty():
		if peer.get_available_bytes() > 0:
			visitor.asked += peer.get_string(mini(peer.get_available_bytes(), 4096))
		if not visitor.asked.contains("\r\n\r\n"):
			return visitor.asked.length() < 16000 and Time.get_ticks_msec() < visitor.end
		_answer(visitor)
	# As much as the wifi takes, a few pieces each time so that the app stays smooth.
	for piece: int in 6:
		if visitor.rest.is_empty():
			if visitor.file == null or visitor.file.get_position() >= visitor.file.get_length():
				return visitor.file == null and visitor.asked.is_empty()
			visitor.rest = visitor.file.get_buffer(PIECE)
		var result: Array = peer.put_partial_data(visitor.rest)
		if result[0] != OK:
			return false
		visitor.rest = visitor.rest.slice(result[1])
		if not visitor.rest.is_empty():
			break
	return true


func _answer(visitor: Dictionary) -> void:
	var wanted: String = visitor.asked.get_slice(" ", 1)
	var is_app: bool = wanted.begins_with("/%s.apk" % Edition.text("file_name"))
	var page: PackedByteArray = _write_page().to_utf8_buffer()
	var file: FileAccess = FileAccess.open(_path, FileAccess.READ) if is_app else null
	var length: int = file.get_length() if file != null else page.size()
	var kind: String = "application/vnd.android.package-archive\r\nContent-Disposition: attachment; filename=\"%s-%s.apk\"" % [Edition.text("file_name"), Backup.get_version()] if is_app else "text/html; charset=utf-8"
	visitor.rest = ("HTTP/1.1 200 OK\r\nContent-Type: %s\r\nContent-Length: %d\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n" % [kind, length]).to_utf8_buffer()
	if visitor.asked.begins_with("HEAD"):
		return
	if file == null:
		visitor.rest.append_array(page)
	else:
		visitor.file = file


func _write_page() -> String:
	return ("<!DOCTYPE html><html lang=es><meta charset=utf-8><meta name=viewport content='width=device-width'><title>{name}</title><style>body{font:18px/1.45 sans-serif;background:#e9ece2;color:#1c2427;max-width:30em;margin:auto;padding:28px}h1{color:#8a1c1c;font-family:serif}a{display:block;background:#8a1c1c;color:#fff;text-align:center;padding:16px;border-radius:12px;text-decoration:none;font-weight:bold;margin:24px 0}</style><h1>{name}</h1><p>Versión {version}. Si ya la tienes, se instala encima y tus personajes se quedan como están.</p><a href='/{file}.apk'>Descargar e instalar</a><p>Al terminar, abre el archivo descargado. La primera vez, Android te pedirá permiso para instalar desde el navegador.</p><p>No cierres la app en el móvil del GM hasta que acabe la descarga.</p></html>").format({"name": Edition.text("name").xml_escape(), "version": Backup.get_version(), "file": Edition.text("file_name")})
