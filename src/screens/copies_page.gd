class_name CopiesPage
extends Screen
## Keeping the campaign safe, and moving the app to other phones.


func _init() -> void:
	super()
	follows_table = false


func _build() -> void:
	var lines: Array = [
		Ui.label("Tu partida", "Heading"),
		Ui.label("Se guarda sola en este móvil y sigue ahí al actualizar la app. Haz una copia antes de cambiar de móvil o de desinstalarla."),
		Ui.button("Guardar una copia", _save, "Primary", "arrow-up"),
		Ui.button("Recuperar una copia", _pick, "Button", "undo-2") if not Link.is_guest() else Ui.label("Para recuperar una copia, sal antes de la mesa del GM.", "Small"),
		Ui.label("La app", "Heading"),
		Ui.label("Tienes la versión %s." % Backup.get_version()),
	]
	if Table.is_master and Link.sharer.is_open():
		lines.append(Ui.card([Ui.label("En el otro móvil, abre el navegador y escribe", "Caption"), Ui.colored("%s:%d" % [Link.get_addresses()[0], AppShare.PORT] if not Link.get_addresses().is_empty() else "Sin wifi", "Heading", Ink.CRIMSON)], 2))
		lines.append(Ui.label("Tiene que estar en el mismo wifi. Quien ya tenga una versión anterior verá el botón «Actualizar» al buscar tu mesa.", "Small"))
	elif Table.is_master:
		lines.append(Ui.button("Pasarla a otro móvil", _share, "Button", "wifi"))
	content.add_child(Ui.margin(Ui.column(lines, 12), 16, 6))


func _share() -> void:
	if not Link.sharer.open(AppShare.find_app()):
		App.show_notice("Solo se puede pasar desde un móvil Android")
	refresh()


func _save() -> void:
	var name: String = "%s %s.json" % [Edition.text("copy_name"), Time.get_date_string_from_system()]
	var filters: PackedStringArray = PackedStringArray(["application/json"]) if OS.has_feature("android") else PackedStringArray(["*.json;Copia de " + Edition.text("name")])
	DisplayServer.file_dialog_show("Guardar una copia", "", name, false, DisplayServer.FILE_DIALOG_MODE_SAVE_FILE, filters, func(is_ok: bool, paths: PackedStringArray, _filter: int) -> void:
		if is_ok and not paths.is_empty():
			var file: FileAccess = FileAccess.open(paths[0], FileAccess.WRITE)
			var is_saved: bool = file != null and file.store_string(Table.create_copy())
			App.show_notice("Copia guardada" if is_saved else "No se ha podido guardar la copia"))


func _pick() -> void:
	# Some file managers do not know what a JSON is, so any file can be chosen.
	var filters: PackedStringArray = PackedStringArray(["*/*"]) if OS.has_feature("android") else PackedStringArray(["*.json;Copia de " + Edition.text("name")])
	DisplayServer.file_dialog_show("Elige la copia", "", "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE, filters, func(is_ok: bool, paths: PackedStringArray, _filter: int) -> void:
		if is_ok and not paths.is_empty():
			ask_restore(paths[0]))


static func ask_restore(path: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	var copy: Dictionary = Backup.unpack(file.get_as_text()) if file != null and file.get_length() < Backup.MAX_FILE else {}
	if copy.is_empty():
		App.show_notice("Ese archivo no es una copia de esta app")
		return
	var names: Array = copy.table.characters.values().map(func(hero: Dictionary) -> String: return str(hero.get("name", "")))
	App.show_sheet(Ui.column([
		Ui.label("¿Recuperar esta copia?", "Heading"),
		Ui.label("Trae: %s." % (", ".join(names) if not names.is_empty() else "una partida sin personajes")),
		Ui.label("Lo que hay ahora en este móvil se borrará y quedará lo de la copia.", "Small"),
		Ui.button("Recuperar", func() -> void:
			App.close_sheet()
			Table.restore(copy)
			App.home_wanted.emit(), "Primary", "undo-2"),
		Ui.button("Dejarlo como está", App.close_sheet),
	], 12))
