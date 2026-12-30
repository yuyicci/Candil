class_name DiceSheet
extends VBoxContainer
## Free rolls: tap dice to build the roll, then throw.

var _dice: Dictionary[int, int] = {}
var _bonus: int = 0
var _mode: Dice.Mode = Dice.Mode.NORMAL


func _ready() -> void:
	add_theme_constant_override("separation", 14)
	_build()


func _build() -> void:
	Ui.clear(self)
	add_child(Ui.label("Tirar dados", "Heading"))
	add_child(Ui.label("Toca los dados que quieras lanzar.", "Small"))
	var dice: Array = []
	for sides: int in [4, 6, 8, 10, 12, 20, 100]:
		var count: int = _dice.get(sides, 0)
		dice.append(Ui.expand(Ui.button("%sd%d" % [str(count) if count > 0 else "", sides], _add.bind(sides), "ChipOn" if count > 0 else "Chip")))
	dice.append(Ui.expand(Ui.button("Borrar", _reset, "Chip")))
	add_child(Ui.grid(4, dice))
	add_child(Ui.row([Ui.label("Sumar o restar"), Ui.button("", _change_bonus.bind(-1), "Chip", "minus"), Ui.label(Rules.signed(_bonus), "Number", false), Ui.button("", _change_bonus.bind(1), "Chip", "plus")]))
	add_child(Ui.row([_mode_button("Normal", Dice.Mode.NORMAL), _mode_button("Ventaja", Dice.Mode.ADVANTAGE), _mode_button("Desventaja", Dice.Mode.DISADVANTAGE)], 8))
	add_child(Ui.button("Lanzar " + _expression(), _throw, "Primary", "dices"))
	if not Table.state.data.rolls.is_empty():
		add_child(Ui.label("Últimas tiradas", "Caption"))
		for roll: Dictionary in Table.state.data.rolls.slice(0, 4):
			add_child(Ui.row([Ui.label(roll.reason, "Small"), Ui.label(str(roll.total), "Strong", false)]))


func _mode_button(title: String, mode: Dice.Mode) -> Control:
	return Ui.expand(Ui.button(title, func() -> void: _set_mode(mode), "ChipOn" if _mode == mode else "Chip"))


func _set_mode(mode: Dice.Mode) -> void:
	_mode = mode
	_build()


func _add(sides: int) -> void:
	_dice[sides] = _dice.get(sides, 0) + 1
	_build()


func _change_bonus(amount: int) -> void:
	_bonus += amount
	_build()


func _reset() -> void:
	_dice.clear()
	_bonus = 0
	_mode = Dice.Mode.NORMAL
	_build()


func _expression() -> String:
	var parts: PackedStringArray = PackedStringArray()
	for sides: int in _dice:
		parts.append("%dd%d" % [_dice[sides], sides])
	if parts.is_empty():
		parts.append("1d20")
	return "+".join(parts) + ("" if _bonus == 0 else "%+d" % _bonus)


func _throw() -> void:
	Table.roll(_expression(), "Tirada libre", _mode, TargetSheet.create_follow() if not _expression().contains("d20") else [])
	_build()
