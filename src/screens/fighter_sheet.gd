class_name FighterSheet
extends VBoxContainer
## Damage, healing and conditions of one fighter or hero.

var _id: String
var _fighter: Dictionary
var _title: String
var _amount: int = 0


func _init(fighter: Dictionary, title: String) -> void:
	_fighter = fighter
	_id = fighter.get("hero", fighter.id)
	_title = title


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	_build()


func _build() -> void:
	Ui.clear(self)
	var body: Dictionary = Table.state.get_body(_fighter)
	add_child(Ui.row([Ui.label(_title, "Heading"), Ui.label("%d / %d" % [body.hp, body.max_hp], "Number", false)]))
	add_child(Ui.health_bar(body.hp, body.max_hp))
	var amount: Label = Ui.label(str(_amount), "Title")
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(amount)
	var keys: Array = []
	for text: String in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "Borrar", "0", "+10"]:
		keys.append(Ui.expand(Ui.button(text, _press.bind(text), "Chip")))
	add_child(Ui.grid(3, keys))
	if _fighter.has("hero"):
		add_child(Ui.row([Ui.label("Puntos temporales"), Ui.stepper(str(body.temp), func(by: int) -> void:
			Table.submit({"type": "character_edit", "id": _id, "values": {"temp": maxi(0, body.temp + by)}})
			_build())], 8))
	add_child(Ui.row([Ui.expand(Ui.button("Daño", _change.bind(-1), "Primary", "swords")), Ui.expand(Ui.button("Curar", _change.bind(1), "Good", "heart"))]))
	var conditions: Array = []
	for one: Dictionary in Compendium.rules.conditions:
		conditions.append(Ui.button(one.name, _toggle.bind(one), "ChipOn" if body.conditions.has(one.name) else "Chip"))
	add_child(Ui.label("Estados", "Caption"))
	add_child(Ui.flow(conditions, 6))
	if _fighter.has("monster"):
		add_child(Ui.row([Ui.expand(Ui.button("Ver ficha", _open_monster, "Button", "book-open")), Ui.button("", _remove, "Button", "trash-2")]))


func _press(text: String) -> void:
	match text:
		"Borrar":
			_amount = 0
		"+10":
			_amount += 10
		_:
			_amount = mini(999, _amount * 10 + text.to_int())
	_build()


func _change(direction: int) -> void:
	if _amount == 0:
		return
	App.close_sheet()
	if direction < 0:
		hurt(_fighter, _title, _amount)
	else:
		Table.submit({"type": "health", "id": _id, "amount": _amount})


## Takes health away and reminds of the concentration, which everybody forgets.
static func hurt(fighter: Dictionary, title: String, amount: int) -> void:
	var is_focused: bool = Table.state.get_body(fighter).conditions.has("Concentrado")
	Table.submit({"type": "health", "id": fighter.get("hero", fighter.id), "amount": -amount})
	if is_focused:
		App.show_notice("%s mantenía un conjuro: salvación de Constitución CD %d o lo pierde" % [title, maxi(10, amount / 2)])


func _toggle(condition: Dictionary) -> void:
	Table.submit({"type": "condition", "id": _id, "condition": condition.name})
	_build()


func _open_monster() -> void:
	var monster: Dictionary = Compendium.get_monster(_fighter.monster)
	App.close_sheet()
	App.open("Bestiario", MonsterPage.new(monster))


func _remove() -> void:
	App.close_sheet()
	Table.submit({"type": "combat_remove", "id": _id})
