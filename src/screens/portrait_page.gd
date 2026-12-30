class_name PortraitPage
extends Screen
## Chooses the picture of a character: a photo of the phone or one of the books.

const TYPES: Array[String] = ["image/jpeg", "image/png", "image/webp"]

var _id: String


func _init(id: String) -> void:
	super()
	_id = id


func _build() -> void:
	var hero: Dictionary = Table.get_hero(_id)
	if hero.is_empty():
		return
	var now: Control = PartyScreen.create_portrait(hero, 190)
	now.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var pictures: Array = []
	for one: Dictionary in Compendium.heroes.classes + Compendium.heroes.races:
		var button: Button = Ui.tappable(PartyScreen.create_portrait({"portrait": one.id}, 104), _choose.bind({"portrait": one.id, "photo": ""}), 3)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pictures.append(button)
	content.add_child(Ui.margin(Ui.column([
		now,
		Ui.button("Elegir una foto mía", _pick, "Primary", "camera"),
		Ui.label("La verán en su móvil los demás de la mesa.", "Small"),
		Ui.label(Edition.text("pictures"), "Heading"),
		Ui.grid(maxi(3, int((get_viewport_rect().size.x - 32) / 110)), pictures, 4),
		Ui.space(14),
	], 12), 16, 8))


func _choose(values: Dictionary) -> void:
	Table.submit({"type": "character_edit", "id": _id, "values": values})


func _pick() -> void:
	var filters: PackedStringArray = PackedStringArray(TYPES) if OS.has_feature("android") else PackedStringArray(["*.jpg,*.jpeg,*.png,*.webp;Fotos"])
	if DisplayServer.file_dialog_show("Elige una foto", "", "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE, filters, _on_picked) != OK:
		App.show_notice("No se ha podido abrir la galería")


func _on_picked(is_ok: bool, paths: PackedStringArray, _filter: int) -> void:
	if not is_ok or paths.is_empty():
		return
	var picture: Image = Photos.open(paths[0])
	if picture == null:
		App.show_notice("Esa foto no se puede abrir. Prueba con una JPG o PNG, o con una captura de pantalla.")
		return
	CropPage.open_for(picture, _choose)
