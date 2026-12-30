class_name PlacePage
extends Screen
## The scenes of one place, with its maps. Long chapters come folded by sections and can be searched.

const LONG: int = 25

var _place: Dictionary
var _query: String = ""
var _opened: Dictionary[int, bool] = {}
var _rows: VBoxContainer


func _init(place: Dictionary) -> void:
	super()
	_place = place


func _build() -> void:
	var lines: Array = []
	var tip: String = Compendium.get_campaign(Table.state.data.campaign).get("tips", {}).get(_place.id, "")
	if not tip.is_empty():
		lines.append(Ui.strip([Ui.row([Ui.picture("lightbulb", 20, Ink.GOLD), Ui.label("Consejo", "Caption")], 6), Ui.label(tip)], Ink.GOLD))
	if _place.maps.size() == 1:
		var map: ArtView = ArtView.new(Compendium.get_art(_place.maps[0].art), 190, Ink.PAPER, 0.0, 0.45)
		lines.append(Ui.tappable(map, MapPage.open_map.bind(_place.maps[0]), 0))
		lines.append(Ui.button("Abrir el mapa", MapPage.open_map.bind(_place.maps[0]), "Button", "map"))
	elif not _place.maps.is_empty():
		lines.append(Ui.fold("Mapas", str(_place.maps.size()), _maps, _place.maps.size() < 5))
	if _place.scenes.size() > LONG:
		var search: LineEdit = LineEdit.new()
		search.placeholder_text = "Buscar en este capítulo"
		search.text = _query
		search.clear_button_enabled = true
		search.text_changed.connect(func(text: String) -> void:
			_query = Compendium.simplify(text)
			_fill())
		lines.append(search)
	_rows = Ui.column([], 0)
	lines.append(_rows)
	_fill()
	content.add_child(Ui.margin(Ui.column(lines, 12), 16, 6))


func _maps() -> Control:
	return Ui.column(_place.maps.map(func(map: Dictionary) -> Control:
		var picture: ArtView = ArtView.new(Compendium.get_art(map.art + "-s"), 58, Ink.PAPER, 0.0, 0.5)
		picture.custom_minimum_size.x = 78
		return Ui.tappable(Ui.row([picture, Ui.label(map.title, "Strong"), Ui.picture("chevron-right", 20, Ink.SOFT)], 12), MapPage.open_map.bind(map), 3)), 4)


func _fill() -> void:
	Ui.clear(_rows)
	var scenes: Array = _place.scenes
	if not _query.is_empty():
		var found: Array = range(scenes.size()).filter(func(index: int) -> bool: return Compendium.simplify(scenes[index].title).contains(_query))
		_rows.add_child(PagedList.new(PagedList.cut(found), _scene_row, 0, open_pages, "/" + _query))
		if found.is_empty():
			_rows.add_child(Ui.label("Ningún apartado se llama así. Prueba con otra palabra o con el número del mapa.", "Small"))
		return
	var starts: Array = range(scenes.size()).filter(func(index: int) -> bool: return index == 0 or scenes[index].get("section", false))
	if starts.size() < 3 or scenes.size() <= LONG:
		_rows.add_child(PagedList.new(PagedList.cut(range(scenes.size())), _scene_row, 0, open_pages, "", _find_now()))
		return
	var now: int = starts.filter(func(first: int) -> bool: return first <= _find_now()).size() - 1
	_rows.add_child(PagedList.new(PagedList.cut(range(starts.size())), func(at: int) -> Control:
		var first: int = starts[at]
		var last: int = starts[at + 1] if at + 1 < starts.size() else scenes.size()
		return Ui.column([_scene_row(first), _section(first, last) if last - first > 1 else null], 0), 0, open_pages, "", maxi(0, now)))


## Where the group is, or the first scene when it is somewhere else.
func _find_now() -> int:
	for index: int in _place.scenes.size():
		if AdventureScreen.key_of(_place, _place.scenes[index]) == Table.state.data.scene:
			return index
	return 0


## What belongs to a section, folded unless the group is there now.
func _section(first: int, last: int) -> Control:
	var now: String = Table.state.data.scene
	var done: int = 0
	for index: int in range(first + 1, last):
		var key: String = AdventureScreen.key_of(_place, _place.scenes[index])
		done += int(Table.state.data.scenes_done.has(key))
		if key == now and not _opened.has(first):
			_opened[first] = true
	var is_open: bool = _opened.get(first, false)
	var rows: Array = [Ui.button("Cerrar" if is_open else "Ver %d %s%s" % [last - first - 1, "apartado" if last - first == 2 else "apartados", " · %d hechos" % done if done > 0 else ""], func() -> void:
		_opened[first] = not is_open
		_fill(), "Chip")]
	(rows[0] as Control).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	if is_open:
		rows.append(PagedList.new(PagedList.cut(range(first + 1, last)), _scene_row, 0, open_pages, str(first), maxi(0, _find_now() - first - 1)))
	var inside: MarginContainer = Ui.margin(Ui.column(rows, 0), 0, 0)
	inside.add_theme_constant_override("margin_left", 44)
	inside.add_theme_constant_override("margin_bottom", 8)
	return inside


func _scene_row(index: int) -> Control:
	var scene: Dictionary = _place.scenes[index]
	var key: String = AdventureScreen.key_of(_place, scene)
	var is_done: bool = Table.state.data.scenes_done.has(key)
	var guide: Dictionary = Compendium.get_guide(_place, scene)
	var hints: PackedStringArray = PackedStringArray()
	# In the other campaigns the names come from the text, so they may not be there to fight.
	var is_guess: bool = guide.has("is_guess")
	for foe: Array in guide.get("foes", []):
		hints.append(foe[0] if is_guess else "%d × %s" % [foe[1], foe[0]])
	var mark: Button = Ui.button("", func() -> void: Table.submit({"type": "scene_done", "scene": key}), "Row", "check" if is_done else "circle")
	for state: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		mark.add_theme_color_override(state, Ink.MOSS if is_done else Ink.LINE.darkened(0.15))
	var texts: Array = [Ui.label(scene.title, "Strong"), null if hints.is_empty() else Ui.colored(", ".join(hints), "Caption", Ink.SOFT if is_guess else Ink.CRIMSON)]
	return Ui.row([mark, Ui.tappable(Ui.row([Ui.column(texts, 0), Ui.picture("chevron-right", 20, Ink.SOFT)], 6), ScenePage.open_scene.bind(_place, index), 8)], 6)
