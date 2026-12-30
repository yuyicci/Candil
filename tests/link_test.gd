extends Node
## Two copies of the app talking over the network, one as master and one as player.
## bash tests/link_test.sh starts both, each with its own save folder.

var _failed: int = 0
var _is_master: bool


func _ready() -> void:
	_is_master = OS.get_cmdline_user_args()[0] == "master"
	while not Compendium.is_loaded:
		await get_tree().process_frame
	if _is_master:
		await _run_master()
	else:
		await _run_guest()
	print("%s: %d fallos" % ["GM" if _is_master else "JUGADOR", _failed])
	get_tree().quit(mini(1, _failed))


func _check(what: String, condition: Callable, seconds: float = 8.0) -> void:
	var end: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while not condition.call():
		if Time.get_ticks_msec() > end:
			_failed += 1
			print("  FALLA [%s] %s" % ["GM" if _is_master else "JUGADOR", what])
			return
		await get_tree().process_frame
	print("  bien [%s] %s" % ["GM" if _is_master else "JUGADOR", what])


func _get_guest_hero() -> Dictionary:
	for hero: Dictionary in Table.state.data.characters.values():
		if not hero.get("owner", "").is_empty():
			return hero
	return {}


func _make_app() -> PackedByteArray:
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(9000000)
	for index: int in range(0, bytes.size(), 5000):
		bytes[index] = index % 251
	return bytes


func _download(path: String, is_right: Callable, what: String) -> void:
	var request: HTTPRequest = HTTPRequest.new()
	add_child(request)
	request.timeout = 10.0
	request.request("http://%s:%d%s" % [Link.found[0].address, AppShare.PORT, path])
	var answer: Array = await request.request_completed
	_check_now(what, answer[1] == 200 and is_right.call(answer[3]))


func _make_photo(color: Color) -> String:
	var picture: Image = Image.create_empty(64, 64, false, Image.FORMAT_RGB8)
	picture.fill(color)
	return Photos.keep(picture, Rect2(0, 0, 1, 1))


func _run_master() -> void:
	Table.is_master = true
	Table.state.keeps_history = true
	_check_now("la mesa se abre", Link.open_table("Mesa de prueba").is_empty())
	var app: FileAccess = FileAccess.open("user://app.bin", FileAccess.WRITE)
	app.store_buffer(_make_app())
	app.close()
	_check_now("ofrece la app a los demás", Link.sharer.open(AppShare.reach("user://viejo.bin")) == false and Link.sharer.open(AppShare.reach(ProjectSettings.globalize_path("user://app.bin"))))
	await _check("llega el jugador con su personaje", func() -> bool: return _get_guest_hero().get("name", "") == "Ana")
	await _check("llega su foto", func() -> bool: return Photos.has(_get_guest_hero().get("photo", "")))
	var other: String = _make_photo(Color.GREEN)
	Table.submit({"type": "character_edit", "id": _get_guest_hero().id, "values": {"photo": other}})
	var goblin: Dictionary = Compendium.get_monster_named("Goblin")
	Table.submit({"type": "combat_add", "monster": goblin, "count": 2})
	Table.submit({"type": "combat_start", "initiatives": {}})
	Table.submit({"type": "share", "shared": {"title": "Molino", "art": "adventure/molino", "map": "molino", "has_mist": true, "cells": [1, 2, 3]}})
	Table.submit({"type": "request", "skill": "Percepción", "dc": 15})
	await _check("el jugador responde a la tirada", func() -> bool: return Table.state.data.request.results.size() == 1)
	await _check("se ve su tirada con su nombre", func() -> bool: return Table.state.data.rolls.any(func(roll: Dictionary) -> bool: return roll.get("who", "") == "Ana"))
	await _check("el jugador se quita vida", func() -> bool: return _get_guest_hero().hp == _get_guest_hero().max_hp - 3)
	await _check("no ha podido tocar al goblin", func() -> bool: return Table.state.data.combat.list.all(func(one: Dictionary) -> bool: return one.has("hero") or one.hp == one.max_hp))
	Table.submit({"type": "grant_level"})
	await _check("sube de nivel en su móvil", func() -> bool: return _get_guest_hero().level == 2)
	await _check("añade un objeto", func() -> bool: return _get_guest_hero()["items"].any(func(item: Dictionary) -> bool: return item.name == "Poción de curación"))
	var added: Array = Table.state.data.history.filter(func(one: Dictionary) -> bool: return one.type == "item_add" and one.by_player)
	_check_now("el cambio del jugador queda en el historial", added.size() == 1)
	Table.submit({"type": "undo", "entry": added[0].id})
	# The wifi goes and comes back.
	Link.leave()
	await get_tree().create_timer(1.5).timeout
	_check_now("la mesa se reabre", Link.open_table("Mesa de prueba").is_empty())
	await _check("el jugador vuelve solo", func() -> bool: return Link.guests.size() == 1, 15.0)
	_check_now("sin personajes repetidos", Table.state.data.characters.size() == 1)
	await _check("crea otro personaje desde su móvil", func() -> bool: return Table.state.data.characters.size() == 2)
	await get_tree().create_timer(1.0).timeout


func _run_guest() -> void:
	Table.is_master = false
	var heroes: Dictionary = Compendium.heroes
	var build: Callable = func(given: String) -> Dictionary: return CharacterBuilder.build(given, heroes.races[1], heroes.classes[9], 1, CharacterBuilder.suggest_scores(heroes.races[1], heroes.classes[9]))
	var first: Dictionary = build.call("Ana")
	first.photo = _make_photo(Color.BLUE)
	Table.submit({"type": "character_create", "character": first})
	await get_tree().create_timer(1.0).timeout
	Link.search()
	await _check("encuentra la mesa en el wifi", func() -> bool: return Link.found.any(func(one: Dictionary) -> bool: return one.name == "Mesa de prueba"))
	_check_now("sabe qué versión tiene el GM", not Link.found.is_empty() and Link.found[0].version == Backup.get_version())
	await _download("/candil.apk", func(body: PackedByteArray) -> bool: return body == _make_app(), "descarga la app entera")
	await _download("/../../table.json", func(body: PackedByteArray) -> bool: return body.get_string_from_utf8().contains("Descargar e instalar"), "y no puede bajarse otra cosa")
	Link.join(Link.found[0].address if not Link.found.is_empty() else "127.0.0.1")
	await _check("entra y ve a su personaje", func() -> bool: return Table.get_my_heroes().size() == 1 and Table.state.data.combat.round > 0)
	var foes: Array = Table.state.data.combat.list.filter(func(one: Dictionary) -> bool: return not one.has("hero"))
	_check_now("ve a los goblins sin sus números", foes.size() == 2 and foes[0].max_hp == 4 and foes[0].ac == 0)
	await _check("recibe la foto que le ha puesto el GM", func() -> bool: return Photos.has(Table.get_my_heroes()[0].photo) and Photos.get_texture(Table.get_my_heroes()[0].photo).get_image().get_pixel(9, 9).g > 0.9)
	await _check("recibe el mapa", func() -> bool: return Table.state.data.shared.get("cells", []) == [1, 2, 3])
	await _check("le piden Percepción sin decirle la dificultad", func() -> bool: return Table.state.data.request.get("skill", "") == "Percepción" and not Table.state.data.request.has("dc"))
	var mine: Dictionary = Table.get_my_heroes()[0]
	RequestPage.answer_for(mine)
	Table.submit({"type": "health", "id": foes[0].id, "amount": -50})
	Table.submit({"type": "health", "id": mine.id, "amount": -3})
	await _check("ve su propia vida bajar", func() -> bool: return Table.get_my_heroes()[0].hp == mine.max_hp - 3)
	await _check("recibe el aviso de nivel", func() -> bool: return Table.get_my_heroes()[0].get("can_rise", false))
	Table.submit({"type": "level_up", "id": mine.id, "class": Table.get_my_heroes()[0].classes[0].id, "rolled": 0})
	Table.submit({"type": "item_add", "id": mine.id, "item": {"name": "Poción de curación", "count": 1}})
	await _check("se corta el wifi", func() -> bool: return not Link.is_connected_to_table(), 15.0)
	_check_now("el GM le ha quitado la poción", not Table.get_own_heroes()[0]["items"].any(func(item: Dictionary) -> bool: return item.name == "Poción de curación"))
	_check_now("conserva su personaje mientras tanto", Table.get_own_heroes().size() == 1 and Table.get_own_heroes()[0].level == 2)
	await _check("vuelve a entrar sola", func() -> bool: return Link.is_connected_to_table(), 20.0)
	await get_tree().create_timer(1.0).timeout
	Table.submit({"type": "character_create", "character": build.call("Bruno")})
	await _check("ve sus dos personajes", func() -> bool: return Table.get_my_heroes().size() == 2)
	Link.leave()
	_check_now("al salir se lleva los dos a casa", Table.state.data.characters.size() == 2 and Table.state.data.combat.list.is_empty())


func _check_now(what: String, condition: bool) -> void:
	await _check(what, func() -> bool: return condition, 0.0)
