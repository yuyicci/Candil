class_name PrintSheet
extends RefCounted
## Asks how much of the character goes on paper.


static func open_for(id: String) -> void:
	App.show_sheet(Ui.column([
		Ui.label("Imprimir la hoja", "Heading"),
		Ui.label("Se abrirá la ventana de impresión del móvil. Ahí eliges la impresora o «Guardar como PDF»."),
		Ui.button("Lo esencial, para jugar", _print.bind(id, false), "Primary", "printer"),
		Ui.button("Todo, con el texto de rasgos y conjuros", _print.bind(id, true), "Button", "scroll-text"),
	], 12))


static func _print(id: String, is_complete: bool) -> void:
	App.close_sheet()
	var hero: Dictionary = Table.get_hero(id)
	var error: String = Printer.print_page(hero.name, SheetWriter.write(hero, is_complete))
	if not error.is_empty():
		App.show_notice(error)
