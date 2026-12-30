class_name SharedPage
extends VBoxContainer
## The picture or map the master is showing. It changes by itself when the master uncovers more.

var _view: MapView


## Shows a picture to the players, or takes it away with {}.
static func share(shared: Dictionary) -> void:
	Table.submit({"type": "share", "shared": shared})


func _ready() -> void:
	add_theme_constant_override("separation", 6)
	Table.changed.connect(_show)
	_show()


func _show() -> void:
	var shared: Dictionary = Table.state.data.shared
	if shared.is_empty():
		return
	var art: Texture2D = Compendium.get_art(shared.art)
	if _view != null and _view.texture == art:
		_view.set_cells(shared.get("cells", []))
		return
	Ui.clear(self)
	_view = MapView.new(art, shared.get("cells", []), shared.get("has_mist", false), false)
	_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_view)
	add_child(Ui.margin(Ui.label(shared.title, "Heading"), 16, 10))
