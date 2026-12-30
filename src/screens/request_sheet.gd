class_name RequestSheet
extends VBoxContainer
## The master asks everybody for a roll. Each phone shows a button with the right bonus.

const EASY: Array[Array] = [["Fácil 10", 10], ["Media 15", 15], ["Difícil 20", 20]]
const COMMON: Array[String] = ["Percepción", "Sigilo", "Investigación", "Perspicacia", "Atletismo", "Acrobacias", "Persuasión", "Supervivencia"]

var _what: String = "Percepción"
var _dc: int = 15
var _shows_all: bool = false


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	_build()


func _build() -> void:
	Ui.clear(self)
	add_child(Ui.label("Pedir una tirada a todos", "Heading"))
	var options: Array = COMMON.duplicate()
	if _shows_all:
		options = Rules.SKILLS.keys()
	else:
		options.append_array(["Salvación de Destreza", "Salvación de Constitución", "Salvación de Sabiduría"])
	if not options.has(_what):
		options.push_front(_what)
	var chips: Array = options.map(func(what: String) -> Control: return Ui.button(what, func() -> void:
		_what = what
		_build(), "ChipOn" if what == _what else "Chip"))
	chips.append(Ui.button("Menos" if _shows_all else "Más…", func() -> void:
		_shows_all = not _shows_all
		_build(), "Chip"))
	add_child(Ui.flow(chips, 6))
	add_child(Ui.row([Ui.label("Dificultad"), Ui.stepper(str(_dc), func(by: int) -> void:
		_dc = clampi(_dc + by, 5, 30)
		_build())], 8))
	add_child(Ui.tabs(EASY.map(func(one: Array) -> String: return one[0]), EASY.map(func(one: Array) -> int: return one[1]).find(_dc), func(index: int) -> void:
		_dc = EASY[index][1]
		_build()))
	add_child(Ui.button("Pedir %s" % _what, func() -> void:
		App.close_sheet()
		Table.submit({"type": "request", "skill": _what, "dc": _dc})
		App.open("Tirada de grupo", RequestPage.new()), "Primary", "dices"))
