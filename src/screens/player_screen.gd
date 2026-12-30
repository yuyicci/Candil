class_name PlayerScreen
extends Control
## The player's own tab: straight to the sheet when there is one character, or the list to choose.

var _shown: String = "?"


func _ready() -> void:
	Ui.fill(self)
	Table.changed.connect(_choose)
	_choose()


func _choose() -> void:
	var mine: Array = Table.get_my_heroes()
	var wanted: String = mine[0].id if mine.size() == 1 else ""
	if wanted == _shown:
		return
	_shown = wanted
	Ui.clear(self)
	add_child(PartyScreen.new() if wanted.is_empty() else CharacterPage.new(wanted, true))
