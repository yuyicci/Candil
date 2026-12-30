class_name CropPage
extends VBoxContainer
## Moves and enlarges a photo until the face is where it should be.

var _picture: Image
var _view: MapView
var _on_done: Callable


## "on_done" receives {photo} when the person is happy with it.
static func open_for(picture: Image, on_done: Callable) -> void:
	var page: CropPage = CropPage.new(picture, on_done)
	App.open("Encuadrar la foto", page, Ui.button("Usar esta foto", page.accept, "Primary", "check"))


func _init(picture: Image, on_done: Callable) -> void:
	_picture = picture
	_on_done = on_done


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	alignment = BoxContainer.ALIGNMENT_CENTER
	_view = MapView.new(ImageTexture.create_from_image(_picture), [], false, false)
	_view.fills_area = true
	var frame: AspectRatioContainer = AspectRatioContainer.new()
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_child(_view)
	add_child(Ui.margin(Ui.label("Arrastra la foto y acércala con dos dedos."), 16, 4))
	add_child(frame)
	add_child(Ui.margin(Ui.row([
		Ui.expand(Ui.button("Girar", _turn, "Button", "rotate-cw")), Ui.button("", _view.zoom_by.bind(1.25), "Button", "plus"), Ui.button("", _view.zoom_by.bind(1.0 / 1.25), "Button", "minus"),
	], 8), 16, 8))


func accept() -> void:
	var id: String = Photos.keep(_picture, _view.get_seen())
	if id.is_empty():
		App.show_notice("No se ha podido guardar la foto")
		return
	App.close_page()
	_on_done.call({"photo": id})


func _turn() -> void:
	_picture.rotate_90(CLOCKWISE)
	_view.texture = ImageTexture.create_from_image(_picture)
	_view.queue_redraw()
