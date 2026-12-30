extends Node
## Opens the real app, uses it and saves pictures of each screen.
## godot --path . res://tests/capture.tscn -- output_folder [width height]

var _out: String


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_out = args[0]
	OS.low_processor_usage_mode = false
	var root: Window = get_window()
	await get_tree().process_frame
	root.size = Vector2i(int(args[1]), int(args[2])) if args.size() > 2 else Vector2i(412, 690)
	var table: Node = root.get_node("Table")
	table.set("_is_save_pending", true)
	var state: TableState = table.get("state")
	state.load_data({})
	var main: Main = (load("res://src/main.tscn") as PackedScene).instantiate() as Main
	root.add_child(main)
	var books: Node = root.get_node("Compendium")
	var app: Node = root.get_node("App")
	var started: int = Time.get_ticks_msec()
	while not books.get("is_loaded"):
		await get_tree().process_frame
	print("libros abiertos en %d ms" % (Time.get_ticks_msec() - started))
	await _shot("01-inicio")
	main._open_table(true)
	await _shot("02-aventura")
	var shell: Shell = main.get_child(0)
	shell._show_tab(1)
	await _shot("03-combate-vacio")
	shell._show_tab(2)
	await _shot("04-grupo-vacio")
	var heroes: Dictionary = books.get("heroes")
	var options: Dictionary = books.get("options")
	for one: Array in [["Nara", 1, 3, 4], ["Borin", 2, 6, 2], ["Lía", 6, 10, 6]]:
		var job: Dictionary = heroes.classes[one[2]]
		var race: Dictionary = heroes.races[one[1]]
		var subraces: Array = options.races[race.id].subraces
		var subrace: Dictionary = subraces[0] if not subraces.is_empty() else {}
		var scores: Dictionary = CharacterBuilder.suggest_scores(race, job, subrace)
		state.apply({"type": "character_create", "character": CharacterBuilder.build(one[0], race, job, 3, scores, subrace, options.backgrounds[one[3]])})
	var ids: Array = state.data.characters.keys()
	var sheet: CharacterPage = CharacterPage.new(ids[0])
	app.call("open", "Personaje", sheet)
	await _shot("05-ficha")
	ChoicePage.open_next(ids[0])
	await _shot("06-elegir")
	app.call("close_page")
	for decision: Dictionary in Hero.pending(state.data.characters[ids[0]]):
		if decision.kind == "conjuros":
			ChoicePage.open_decision(ids[0], decision)
			await _shot("07-elegir-conjuros")
			app.call("close_page")
	for id: String in ids:
		ChoicePage.decide_all(id)
	sheet.scroll_vertical = 250
	await _shot("08-ficha-abajo")
	sheet.scroll_vertical = 900
	await _shot("09-ficha-mas-abajo")
	for part: String in ["Rasgos", "Magia", "Equipo", "Historia"]:
		sheet._part = part
		sheet.refresh()
		sheet.scroll_vertical = 230
		await _shot("10-" + part.to_lower())
	for id: String in ids:
		for is_complete: bool in [false, true]:
			var file: FileAccess = FileAccess.open("%s/hoja-%s%s.html" % [_out, state.data.characters[id].name, "-todo" if is_complete else ""], FileAccess.WRITE)
			file.store_string(SheetWriter.write(state.data.characters[id], is_complete))
	app.call("open", "Retrato", PortraitPage.new(ids[0]))
	await _shot("10-retrato")
	app.call("close_page")
	CropPage.open_for((books.call("get_art", "scenes/viaje") as Texture2D).get_image(), func(_values: Dictionary) -> void: pass)
	await _shot("10-encuadrar")
	app.call("close_page")
	PrintSheet.open_for(ids[0])
	await _shot("10-imprimir")
	app.call("close_sheet")
	app.call("show_sheet", ItemSheet.new(ids[0], 0))
	await _shot("11-objeto")
	app.call("close_sheet")
	app.call("open", "Añadir objetos", ItemsScreen.new(ids[0]))
	await _shot("12-catalogo")
	app.call("close_page")
	app.call("open", "Añadir objetos", ItemsScreen.new(ids[0], 3))
	await _shot("13-magicos")
	app.call("close_page")
	LevelPage.open_for(ids[0])
	await _shot("14-subir-nivel")
	(app.get("_pages")[-1].find_children("*", "ScrollContainer", true, false)[0] as ScrollContainer).scroll_vertical = 420
	await _shot("15-subir-nivel-abajo")
	app.call("close_all")
	shell._show_tab(2)
	await _shot("16-grupo")
	var places: Array = books.get("adventure").places
	app.call("open", places[3].title, PlacePage.new(places[3]))
	await _shot("17-lugar")
	var at: int = 0
	for index: int in places[3].scenes.size():
		if places[3].scenes[index].title.begins_with("2."):
			at = index
	ScenePage.open_scene(places[3], at)
	await _shot("18-escena")
	(app.get("_pages")[-1].find_children("*", "ScrollContainer", true, false)[0] as ScrollContainer).scroll_vertical = 560
	await _shot("19-escena-abajo")
	MapPage.open_map(places[3].maps[0])
	var map: MapView = app.get("_pages")[-1].find_children("*", "MapView", true, false)[0]
	map.tool = MapView.Tool.REVEAL
	await _shot("20-mapa-tapado")
	for spot: Vector2 in [Vector2(120, 330), Vector2(140, 310), Vector2(160, 290), Vector2(170, 270)]:
		map._use(spot, Vector2.ZERO)
	map.cells_changed.emit(map._cells.keys())
	SharedPage.share({"title": places[3].title, "art": "adventure/molino", "map": "molino", "has_mist": true, "cells": state.data.marks.molino})
	await _shot("21-mapa")
	app.call("close_page")
	app.call("open", "Mapa", SharedPage.new())
	await _shot("22-mapa-jugador")
	app.call("close_all")
	ScenePage.new(places[3], at)._prepare([["Goblin", 3], ["Lobo", 1]])
	await _shot("23-preparar")
	state.apply({"type": "combat_start", "initiatives": {}})
	var foes: Array = state.data.combat.list.filter(func(one: Dictionary) -> bool: return not one.has("hero"))
	state.apply({"type": "health", "id": foes[0].id, "amount": -4})
	state.apply({"type": "condition", "id": foes[1].id, "condition": "Derribado"})
	state.apply({"type": "roll", "roll": {"total": 9, "reason": "Daño: Espada larga", "who": "Borin", "detail": "[6] + 3", "natural": 0}})
	await _shot("24-combate")
	app.call("show_sheet", TargetSheet.new(9))
	await _shot("25-repartir-dano")
	app.call("show_sheet", FighterSheet.new(foes[0], "Goblin 1"))
	await _shot("26-golpe")
	app.call("close_sheet")
	for one: Array in [["27-dado-d20", {"reason": "Ataque: Espada larga", "total": 26, "detail": "[20] + 6", "natural": 20, "dice": [{"sides": 20, "value": 20, "kept": true}]}, ["Tirar el daño", func(_r: Dictionary) -> void: pass]],
		["28-dado-ventaja", {"reason": "Sigilo", "total": 19, "detail": "(8 y 16) [16] + 3", "natural": 16, "dice": [{"sides": 20, "value": 8, "kept": false}, {"sides": 20, "value": 16, "kept": true}]}, []],
		["29-dados-varios", {"reason": "Tirada libre", "total": 40, "detail": "", "natural": 0, "dice": [{"sides": 4, "value": 3}, {"sides": 6, "value": 6}, {"sides": 8, "value": 5}, {"sides": 10, "value": 7}, {"sides": 12, "value": 9}, {"sides": 100, "value": 42}]}, []]]:
		app.call("show_roll", one[1], one[2])
		for frame: int in 22:
			await get_tree().process_frame
		await _shot(one[0] + "-a")
		var dice: DiceView = app.get("_roll_view").find_children("*", "DiceView", true, false)[0]
		dice.skip()
		for frame: int in 25:
			await get_tree().process_frame
		await _shot(one[0] + "-b")
		app.call("go_back")
	shell._show_tab(4)
	await _shot("30-mesa")
	state.apply({"type": "coins", "id": ids[0], "coin": "po", "amount": 500}, true)
	state.apply({"type": "item_add", "id": ids[1], "item": {"name": "Armadura de placas", "count": 1}}, true)
	app.call("open", "Cambios", HistoryPage.new())
	await _shot("30-cambios")
	app.call("close_page")
	app.call("open", "Conexión", LinkPage.new(true))
	await _shot("31-conectar")
	app.call("close_page")
	app.call("show_sheet", RequestSheet.new())
	await _shot("32-pedir")
	app.call("close_sheet")
	state.apply({"type": "request", "skill": "Percepción", "dc": 15})
	state.apply({"type": "request_answer", "id": ids[0], "total": 18})
	state.apply({"type": "request_answer", "id": ids[1], "total": 9})
	app.call("open", "Tirada de grupo", RequestPage.new())
	await _shot("33-tirada-grupo")
	app.call("close_page")
	app.call("open", "Guía de la sesión", GuidePage.new())
	await _shot("34-guia")
	app.call("close_page")
	app.call("open", "Créditos y licencias", CreditsPage.new())
	await _shot("34-creditos")
	app.call("close_page")
	app.call("open", "Inventar algo", InventPage.new())
	await _shot("35-inventar")
	app.call("close_page")
	var notes: NotesPage = NotesPage.new(1)
	app.call("open", "Notas de la campaña", notes)
	notes._load_people()
	await _shot("36-notas")
	NotesPage.write("quests")
	await _shot("37-escribir")
	app.call("close_all")
	shell._show_tab(3)
	for index: int in 5:
		(shell._area.get_child(0) as ConsultScreen)._show(index)
		await _shot("38-consultar-%d" % index)
	var maker: CharacterMaker = CharacterMaker.new()
	app.call("open", "Nuevo personaje", maker)
	await _shot("40-crear-raza")
	maker._choose_race(heroes.races[1])
	await _shot("41-crear-subraza")
	maker._choose_subrace(options.races.elfo.subraces[0])
	await _shot("42-crear-clase")
	maker._choose_job(heroes.classes[6])
	await _shot("43-crear-trasfondo")
	maker._choose_background(options.backgrounds[4])
	await _shot("44-crear-nombre")
	maker._go_on()
	await _shot("45-crear-equipo")
	app.call("close_page")
	app.call("show_notice", "Nara mantenía un conjuro: salvación de Constitución CD 10 o lo pierde")
	await _shot("46-aviso")
	main._open_table(false)
	shell = main.get_child(0)
	await _shot("47-jugador")
	shell._show_tab(3)
	await _shot("48-mesa-jugador")
	get_tree().quit()


func _shot(title: String) -> void:
	for frame: int in 14:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_window().get_texture().get_image().save_png("%s/%s.png" % [_out, title])
