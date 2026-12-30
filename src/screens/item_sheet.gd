class_name ItemSheet
extends VBoxContainer
## One object of the pack: wear it, count it, use it.

const POTIONS: Dictionary[String, String] = {"Poción de curación": "2d4+2", "Poción de sanación": "2d4+2", "Poción de curación mayor": "4d4+4", "Poción de curación superior": "8d4+8"}

var _id: String
var _index: int


func _init(id: String, index: int) -> void:
	_id = id
	_index = index


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	_build()
	Table.changed.connect(_build)


func _build() -> void:
	Ui.clear(self)
	var items: Array = Table.get_hero(_id).get("items", [])
	if _index >= items.size():
		App.close_sheet.call_deferred()
		return
	var item: Dictionary = items[_index]
	var facts: Dictionary = Compendium.get_gear(item.name)
	var magic: Dictionary = Compendium.get_magic_item(item.name) if item.get("magic", false) else {}
	add_child(Ui.label(item.name, "Heading"))
	var note: String = ItemsScreen.describe(facts)
	if not note.is_empty():
		add_child(Ui.label(note, "Small"))
	if not magic.is_empty():
		add_child(Ui.button("Leer qué hace", func() -> void:
			App.close_sheet()
			App.open(magic.name, ReadPage.new(magic.name, magic.kind, [["", magic.text]])), "Button", "book-open"))
	if POTIONS.has(item.name):
		add_child(Ui.button("Beber: cura %s" % POTIONS[item.name], _drink.bind(item), "Good", "heart"))
	var is_worn: bool = item.get("equipped", false)
	if facts.get("kind", "") in ["arma", "armadura", "escudo"] or not magic.is_empty():
		add_child(Ui.button("Guardar en la mochila" if is_worn else "Llevar puesto o en la mano", _change.bind({"equipped": not is_worn}), "Button" if is_worn else "Primary"))
	if facts.get("kind", "") in ["arma", "armadura", "escudo"]:
		add_child(Ui.row([Ui.label("Mejora mágica"), Ui.stepper("+%d" % item.get("bonus", 0), func(by: int) -> void: _change({"bonus": clampi(item.get("bonus", 0) + by, 0, 3)}))], 8))
	add_child(Ui.row([Ui.label("Cantidad"), Ui.stepper(str(item.count), func(by: int) -> void: _change({"count": item.count + by}))], 8))
	add_child(Ui.button("Quitar", _change.bind({"count": 0}), "Row", "trash-2"))


func _change(values: Dictionary) -> void:
	Table.submit({"type": "item_edit", "id": _id, "index": _index, "values": values})


func _drink(item: Dictionary) -> void:
	App.close_sheet()
	var result: Dictionary = Table.roll(POTIONS[item.name], item.name, Dice.Mode.NORMAL, [], Table.get_hero(_id).name)
	Table.submit({"type": "health", "id": _id, "amount": result.total})
	_change({"count": item.count - 1})
