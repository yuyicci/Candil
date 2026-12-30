class_name TargetSheet
extends VBoxContainer
## Who receives the damage just rolled. Only the master's device can hand it out.

var _amount: int
var _is_halved: bool = false


## What to offer after a damage roll, or nothing when there is no fight.
static func create_follow() -> Array:
	if Link.is_guest() or Table.state.data.combat.list.is_empty():
		return []
	return ["Aplicar el daño", func(result: Dictionary) -> void: App.show_sheet(TargetSheet.new(result.total))]


func _init(amount: int) -> void:
	_amount = amount


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	_build()


func _build() -> void:
	Ui.clear(self)
	var amount: int = _amount / 2 if _is_halved else _amount
	add_child(Ui.label("%d de daño, ¿para quién?" % amount, "Heading"))
	add_child(Ui.button("Mitad de daño", func() -> void:
		_is_halved = not _is_halved
		_build(), "ChipOn" if _is_halved else "Chip"))
	var rows: Array = []
	for fighter: Dictionary in Table.state.data.combat.list:
		var body: Dictionary = Table.state.get_body(fighter)
		if body.hp > 0:
			rows.append(Ui.tappable(Ui.row([CombatScreen.create_portrait(fighter, 40), Ui.label(CombatScreen.get_name_of(fighter), "Strong"), Ui.label("%d / %d" % [body.hp, body.max_hp], "Small", false)], 10), _apply.bind(fighter, amount), 5))
	var list: ScrollContainer = ScrollContainer.new()
	list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list.custom_minimum_size.y = minf(340.0, rows.size() * 54.0)
	list.add_child(Ui.column(rows, 2))
	add_child(list)


func _apply(fighter: Dictionary, amount: int) -> void:
	App.close_sheet()
	FighterSheet.hurt(fighter, CombatScreen.get_name_of(fighter), amount)
