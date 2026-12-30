class_name ScenePage
extends Screen
## One scene: my advice first, then what to read aloud, who is there, and the text of the book.

var _place: Dictionary
var _index: int
var _footer: Button


static func open_scene(place: Dictionary, index: int) -> void:
	var page: ScenePage = ScenePage.new(place, index)
	App.open(place.title, page, page._footer)
	if Table.state.data.scene != AdventureScreen.key_of(place, place.scenes[index]):
		Table.submit({"type": "scene_open", "scene": AdventureScreen.key_of(place, place.scenes[index])})


func _init(place: Dictionary, index: int) -> void:
	super()
	_place = place
	_index = index
	follows_table = false
	_footer = Ui.button("Hecho, siguiente" if _find_next().size() > 0 else "Terminar la aventura", _go_on, "Primary", "check")


func _build() -> void:
	var scene: Dictionary = _place.scenes[_index]
	var guide: Dictionary = Compendium.get_guide(_place, scene)
	var lines: Array = [Ui.colored(scene.title, "Title", Ink.CRIMSON)]
	if guide.has("tip"):
		lines.append(Ui.strip([Ui.row([Ui.picture("lightbulb", 20, Ink.GOLD), Ui.label("Consejo", "Caption")], 6), Ui.label(guide.tip)], Ink.GOLD))
	if guide.has("picture"):
		lines.append(_picture(guide.picture, scene.title))
	if guide.has("foes"):
		lines.append(_foes(guide.foes, guide.has("is_guess")))
	if guide.has("quest"):
		lines.append(_quest(guide.quest))
	lines.append(PagedList.new(PagedList.cut_text(scene.body), _block, 14, open_pages, ""))
	if guide.has("stuck"):
		lines.append(Ui.strip([Ui.label("Si se atascan", "Caption"), Ui.label(guide.stuck)], Ink.MOSS))
	var map: Dictionary = _find_map(scene)
	if not map.is_empty():
		lines.append(Ui.button("Abrir el mapa" if _place.maps.size() == 1 else "Mapa: " + map.title, MapPage.open_map.bind(map), "Button", "map"))
	lines.append(Ui.row([Ui.expand(Ui.button("Pedir tirada", func() -> void: App.show_sheet(RequestSheet.new()), "Button", "dices")), Ui.expand(Ui.button("Apuntar", NotesPage.write.bind("journal"), "Button", "notebook-pen"))], 8))
	if not Edition.text("scene_note").is_empty():
		lines.append(Ui.label(Edition.text("scene_note") % scene.page, "Caption"))
	content.add_child(Ui.margin(Ui.column(lines, 14), 16, 4))


## A piece of the text of the book: [kind, text].
func _block(block: Array) -> Control:
	match block[0]:
		"read":
			return Ui.strip([Ui.row([Ui.picture("message-circle", 20, Ink.CRIMSON), Ui.label("Lee en voz alta", "Caption")], 6), _large(block[1])], Ink.CRIMSON)
		"note":
			return Ui.card([Ui.label(block[1], "Small")])
		"h":
			return Ui.label(block[1], "Heading")
	return Ui.dice_text("", block[1], func(dice: String) -> void: Table.roll(dice, _place.scenes[_index].title, Dice.Mode.NORMAL, [] if dice.contains("d20") else TargetSheet.create_follow()))


func _large(text: String) -> Label:
	var result: Label = Ui.label(text)
	result.add_theme_font_size_override("font_size", 19)
	return result


func _picture(id: String, title: String) -> Control:
	var texture: Texture2D = Compendium.get_art("adventure/" + id)
	var height: float = minf(320.0, 360.0 * texture.get_height() / texture.get_width())
	return Ui.column([ArtView.new(texture, height, Ink.PAPER, 0.0), Ui.button("Enseñar a los jugadores", SharedPage.share.bind({"title": title.trim_prefix(title.get_slice(" ", 0) + " ") if title[0].is_valid_int() else title, "art": "adventure/" + id}), "Button", "eye")], 6)


func _foes(foes: Array, is_guess: bool) -> Control:
	var rows: Array = [Ui.label("El texto nombra a" if is_guess else "Quién hay", "Caption")]
	for foe: Array in foes:
		var monster: Dictionary = Compendium.get_monster_named(foe[0])
		if not monster.is_empty():
			rows.append(Ui.tappable(Ui.row([BestiaryScreen.create_portrait(monster, 48), Ui.label(foe[0] if is_guess else "%d × %s" % [foe[1], foe[0]], "Strong"), Ui.picture("chevron-right", 20, Ink.SOFT)], 12), func() -> void: App.open("Bestiario", MonsterPage.new(monster)), 3))
	if is_guess:
		rows.append(Ui.label("Puede que alguno solo se mencione. Lee la escena antes de sacarlos.", "Small"))
	rows.append(Ui.button("Preparar un combate con ellos" if is_guess else "Preparar este combate", _prepare.bind(foes), "Button" if is_guess else "Primary", "swords"))
	return Ui.card(rows, 6)


func _prepare(foes: Array) -> void:
	if not Table.state.data.combat.list.is_empty():
		Table.submit({"type": "combat_end"})
	for foe: Array in foes:
		var monster: Dictionary = Compendium.get_monster_named(foe[0])
		if not monster.is_empty():
			Table.submit({"type": "combat_add", "monster": monster, "count": foe[1]})
	App.close_all()
	App.tab_wanted.emit("Combate")


func _quest(quest: String) -> Control:
	var is_known: bool = Table.state.data.quests.any(func(note: Dictionary) -> bool: return note.title == quest)
	return Ui.card([Ui.label("Misión", "Caption"), Ui.label(quest, "Strong"), Ui.label("Ya está en vuestras misiones.", "Small") if is_known else Ui.button("Añadir a las misiones", func() -> void:
		Table.submit({"type": "note_add", "list": "quests", "note": {"title": quest, "text": "", "is_done": false}})
		refresh(), "Button", "plus")], 4)


## The map printed closest to the scene; the ones for the players come apart.
func _find_map(scene: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	for map: Dictionary in _place.maps:
		if not map.title.contains("para los jugadores") and (best.is_empty() or absf(map.page - scene.page) < absf(best.page - scene.page)):
			best = map
	return best


## Next scene of this place or the first of the following one: [place, index], or [] at the end.
func _find_next() -> Array:
	if _index + 1 < _place.scenes.size():
		return [_place, _index + 1]
	var places: Array = AdventureScreen.get_places()
	var at: int = places.find(_place)
	return [places[at + 1], 0] if at + 1 < places.size() else []


func _go_on() -> void:
	var key: String = AdventureScreen.key_of(_place, _place.scenes[_index])
	if not Table.state.data.scenes_done.has(key):
		Table.submit({"type": "scene_done", "scene": key})
	App.close_page()
	var next: Array = _find_next()
	if next.is_empty() and Compendium.catalogue.campaigns.size() < 2:
		App.show_notice("¡Habéis terminado la aventura!")
	elif next.is_empty():
		CampaignsPage.open_page()
	else:
		open_scene(next[0], next[1])
