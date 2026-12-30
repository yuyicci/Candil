class_name MapPage
extends VBoxContainer
## The master's map: wipe the mist as the group explores and show it to the players.

## {id, art, title}
var _map: Dictionary
var _view: MapView
var _tools: HFlowContainer = Ui.flow([], 6)


static func open_map(map: Dictionary) -> void:
	App.open("Mapa: " + map.title, MapPage.new(map))


func _init(map: Dictionary) -> void:
	_map = map
	# Regions and towns are not explored room by room, so they carry no mist; nor do the maps of the other campaigns.
	var has_mist: bool = Table.state.data.marks.has(map.id) or not map.art.begins_with("campaigns/") and not Edition.list("open_maps").has(map.id)
	_view = MapView.new(Compendium.get_art(map.art), Table.state.data.marks.get(map.id, []), has_mist, true)
	_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_view.cells_changed.connect(func(cells: Array) -> void: Table.submit({"type": "fog", "map": _map.id, "cells": cells}))


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	add_child(_view)
	add_child(Ui.margin(_tools, 12, 8))
	Table.changed.connect(_fill)
	_fill()


func _fill() -> void:
	Ui.clear(_tools)
	if _view.has_mist:
		for option: Array in [["Mover", MapView.Tool.MOVE, "hand"], ["Descubrir", MapView.Tool.REVEAL, "eye"], ["Tapar", MapView.Tool.HIDE, "eye-off"]]:
			_tools.add_child(Ui.button(option[0], func() -> void:
				_view.tool = option[1]
				_fill(), "ChipOn" if _view.tool == option[1] else "Chip"))
		_tools.add_child(Ui.button("Descubrir todo", _view.set_all.bind(true), "Chip"))
		_tools.add_child(Ui.button("Tapar todo", _view.set_all.bind(false), "Chip"))
	if _map.art.begins_with("campaigns/"):
		_tools.add_child(Ui.button("Quitar la niebla" if _view.has_mist else "Poner niebla", _switch_mist, "Chip"))
	_tools.add_child(Ui.button("", _view.zoom_by.bind(1.4), "Chip", "plus"))
	_tools.add_child(Ui.button("", _view.zoom_by.bind(1.0 / 1.4), "Chip", "minus"))
	if Table.state.data.shared.get("map", "") == _map.id:
		_tools.add_child(Ui.button("Dejar de enseñar", SharedPage.share.bind({}), "Good", "eye-off"))
	else:
		_tools.add_child(Ui.button("Enseñar a los jugadores", SharedPage.share.bind({"title": _map.title, "art": _map.art, "map": _map.id, "has_mist": _view.has_mist, "cells": Table.state.data.marks.get(_map.id, [])}), "Primary", "eye"))


func _switch_mist() -> void:
	Table.submit({"type": "fog", "map": _map.id, "cells": null if _view.has_mist else []})
	var shared: Dictionary = Table.state.data.shared
	if shared.get("map", "") == _map.id:
		Table.submit({"type": "share", "shared": shared.merged({"has_mist": not _view.has_mist, "cells": []}, true)})
	App.close_page()
	open_map(_map)
