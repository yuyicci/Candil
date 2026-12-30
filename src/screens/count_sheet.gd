class_name CountSheet
extends VBoxContainer
## How many of this monster join the fight.

var _monster: Dictionary
var _count: int = 1


func _init(monster: Dictionary) -> void:
	_monster = monster


func _ready() -> void:
	add_theme_constant_override("separation", 14)
	_build()


func _build() -> void:
	Ui.clear(self)
	var amount: Label = Ui.label(str(_count), "Title")
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(Ui.row([BestiaryScreen.create_portrait(_monster, 76), Ui.column([Ui.label(_monster.name, "Heading"), Ui.label("¿Cuántos se unen al combate?", "Small")], 0)], 14))
	add_child(Ui.row([Ui.button("", _change.bind(-1), "Button", "minus"), amount, Ui.button("", _change.bind(1), "Button", "plus")]))
	add_child(Ui.button("Añadir %d" % _count, _confirm, "Primary"))


func _change(by: int) -> void:
	_count = clampi(_count + by, 1, 20)
	_build()


func _confirm() -> void:
	if Table.submit({"type": "combat_add", "monster": _monster, "count": _count}):
		App.close_sheet()
