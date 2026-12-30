extends Node
## Uses the app with real taps, as a person would: make a character, add things, level up, play a scene and fight.
## XDG_DATA_HOME=$(mktemp -d) godot --headless --path . res://tests/flow_test.tscn

var _failed: int = 0
var _root: Window


func _ready() -> void:
	_root = get_window()
	_root.size = Vector2i(412, 860)
	while not Compendium.is_loaded:
		await get_tree().process_frame
	var main: Main = (load("res://src/main.tscn") as PackedScene).instantiate() as Main
	_root.add_child.call_deferred(main)
	await _wait(5)
	await _play()
	print("recorrido: %d fallos" % _failed)
	get_tree().quit(mini(1, _failed))


func _play() -> void:
	await _tap("Soy jugador")
	await _tap("Crear personaje")
	await _tap("Enano")
	await _tap("Enano de las Colinas")
	await _tap("Clérigo")
	await _tap("Acólito")
	App.go_back()
	await _wait(3)
	_check("«atrás» al crear un personaje vuelve un solo paso", App._pages.size() == 1)
	await _tap("Acólito")
	await _tap("Seguir con el equipo")
	await _tap("Crear y añadir más objetos")
	var hero: Dictionary = Table.get_my_heroes()[0]
	_check("personaje creado con nombre inventado", hero.name.length() > 3 and hero.items.size() > 5)
	await _tap("Equipo")
	var before: int = hero.items.size()
	await _tap_icon_beside("Abrojos (bolsa de 20)")
	_check("objeto añadido del catálogo", hero.items.size() == before + 1)
	App.go_back()
	await _wait(3)
	await _tap("Foto")
	_check("abre el retrato", _find("Elegir una foto mía") != null)
	var photo: Image = Image.create_empty(400, 300, false, Image.FORMAT_RGB8)
	CropPage.open_for(photo, func(values: Dictionary) -> void: Table.submit({"type": "character_edit", "id": hero.id, "values": values}))
	await _tap("Girar")
	await _tap("Usar esta foto")
	_check("la foto queda puesta", Photos.has(hero.get("photo", "")))
	App.go_back()
	await _tap("Dominio divino")
	await _tap("Dominio de la Vida")
	await _tap("Confirmar")
	_check("dominio elegido", hero.classes[0].sub == "vida")
	await _wait(4)
	App.go_back()
	await _wait(3)
	await _tap("Elegir por mí")
	_check("nada por decidir", Hero.pending(hero).is_empty())
	await _tap("Subir de nivel")
	await _tap("Subir a nivel 2")
	_check("nivel 2", hero.level == 2 and hero.max_hp > 10)
	await _wait(4)
	if App._pages.size() > 0 and App._pages[-1].find_children("*", "ChoicePage", true, false).size() > 0:
		App.go_back()
		await _wait(3)
	await _tap("Magia")
	await _tap("Bendición")
	await _tap("Nivel 1 (quedan 3)")
	_check("conjuro lanzado", hero.slots_used[0] == 1 and hero.conditions.has("Concentrado"))
	App.open("Añadir un conjuro", SpellsScreen.new(hero.id))
	await _tap("Siguiente")
	var first: Dictionary = Compendium.find(Compendium.spells, "")[PagedList.PER_PAGE]
	_check("la segunda página de conjuros empieza arriba", _find(first.name) != null and _root.get_visible_rect().encloses(_find(first.name).get_global_rect()))
	await _tap("Anterior")
	_check("y se vuelve a la primera", _find(Compendium.spells[0].name) != null and _find(first.name) == null)
	App.go_back()
	await _wait(3)
	await _tap("Ficha")
	await _tap("Sabiduría")
	await _tap("Ventaja")
	var dice: Array = App._roll_view.find_children("*", "DiceView", true, false)
	_check("dos dados en pantalla", dice.size() == 1 and dice[0]._dice.size() == 2)
	await get_tree().create_timer(2.6).timeout
	_check("los dados se paran", dice[0].is_settled())
	await _tap("Toca para cerrar")
	_check("la tirada se cierra", App._roll_view == null)
	await _tap("Mesa")
	await _tap("Volver a la portada")
	await _tap("Dirijo la partida")
	await _tap("Empezar")
	await _tap("Hecho, siguiente")
	_check("escena marcada y siguiente abierta", Table.state.data.scenes_done.size() == 1 and App._pages.size() == 1)
	App.close_all()
	await _wait(3)
	ScenePage.open_scene(AdventureScreen.get_places()[1], 1)
	await _wait(4)
	await _tap("Preparar este combate")
	_check("goblins listos", Table.state.data.combat.list.size() == 3)
	await _tap("Tirar iniciativa y empezar")
	_check("combate en marcha con el personaje", Table.state.data.combat.list.size() == 4)
	await _tap("Siguiente turno")
	Table.roll("2d6+3", "Daño: prueba", Dice.Mode.NORMAL, TargetSheet.create_follow())
	await get_tree().create_timer(2.6).timeout
	await _tap("Aplicar el daño")
	await _tap("Goblin 1")
	_check("daño aplicado", Table.state.data.combat.list.any(func(one: Dictionary) -> bool: return one.get("number", 0) == 1 and one.hp < one.max_hp))
	await _tap("Mesa")
	var health: int = hero.hp
	Table.state.apply({"type": "health", "id": hero.id, "amount": -4}, true)
	await _tap("Cambios de los jugadores")
	await _tap("Deshacer")
	_check("el GM deshace un cambio", hero.hp == health)
	App.go_back()
	await _wait(3)
	Table.state.apply({"type": "health", "id": hero.id, "amount": -1}, true)
	await _tap("Borrar")
	await _tap("Dejarlo como está")
	_check("sin confirmar no se borra", not Table.state.data.rolls.is_empty())
	await _tap("Borrar")
	await _tap("Sí, borrar")
	_check("tiradas borradas", Table.state.data.rolls.is_empty() and not Table.state.data.history.is_empty())
	await _tap("Cambios de los jugadores")
	await _tap("Borrar todos los cambios")
	await _tap("Sí, borrar")
	_check("cambios borrados y el personaje igual", Table.state.data.history.is_empty() and hero.hp == health - 1)
	App.go_back()
	await _wait(3)
	await _tap("Subir de nivel a todos")
	await _tap("Sí, se lo han ganado")
	_check("aviso de nivel", hero.can_rise)
	App.open("Guía de la sesión", GuidePage.new())
	App.open("Créditos y licencias", CreditsPage.new())
	App._on_phone_back()
	App._on_phone_back()
	_check("un «atrás» que llega dos veces cierra una sola página", App._pages.size() == 1)
	App.close_all()
	await _wait(3)
	await _tap("Mesa")
	await _tap("Pedir tirada")
	await _tap("Pedir Percepción")
	await _tap("Tirar por " + hero.name)
	await get_tree().create_timer(2.6).timeout
	await _tap("Toca para cerrar")
	_check("respuesta anotada", Table.state.data.request.results.size() == 1)
	await _tap("Terminar")
	_check("tirada cerrada", Table.state.data.request.is_empty())
	App.close_all()
	await _wait(3)
	await _tap("Borrar historial")
	await _tap("Borrar todo el historial")
	await _tap("Sí, borrar")
	_check("todo borrado menos el personaje", Table.state.data.rolls.is_empty() and Table.state.data.scenes_done.is_empty() and Table.state.data.characters.has(hero.id) and _find("No hay nada guardado.") != null)


func _check(what: String, is_right: bool) -> void:
	if not is_right:
		_failed += 1
	print("  %s %s" % ["bien" if is_right else "FALLA", what])


func _wait(frames: int) -> void:
	for frame: int in frames:
		await get_tree().process_frame


## The last thing on screen that shows this text, on top of everything else.
func _find(text: String) -> Control:
	var found: Control = null
	for node: Node in _root.find_children("*", "Control", true, false):
		var control: Control = node as Control
		if control.is_visible_in_tree() and (control is Label or control is Button) and control.get("text") == text and not control.is_queued_for_deletion():
			var top: Node = _root
			if App._roll_view != null:
				top = App._roll_view
			elif App._sheet_area.get_child_count() > 0:
				top = App._sheet_area
			elif not App._pages.is_empty():
				top = App._pages[-1]
			if top.is_ancestor_of(control):
				found = control
	return found


func _tap(text: String) -> void:
	await _wait(3)
	var target: Control = _find(text)
	if target == null:
		_failed += 1
		print("  FALLA no encuentro «%s»" % text)
		return
	await _press(target)


## Presses the button at the right of the row that shows this text.
func _tap_icon_beside(text: String) -> void:
	var row: Node = _find(text)
	while row != null and not (row is HBoxContainer and row.get_child(row.get_child_count() - 1) is Button):
		row = row.get_parent()
	await _press(row.get_child(row.get_child_count() - 1) as Control)


func _press(target: Control) -> void:
	var parent: Node = target.get_parent()
	while parent != null:
		if parent is ScrollContainer:
			(parent as ScrollContainer).ensure_control_visible(target)
		parent = parent.get_parent()
	await _wait(3)
	var at: Vector2 = target.get_global_rect().get_center()
	for is_down: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = is_down
		event.position = at
		event.global_position = at
		_root.push_input(event, true)
		await _wait(1)
	await _wait(5)
