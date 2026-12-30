class_name GuidePage
extends Screen
## How to run a good session: before, during and after, and what to do when something goes wrong.

const MASTER: Array[Array] = [["Antes de jugar", "before"], ["Los primeros minutos", "start"], ["Mientras jugáis", "during"], ["¿Y si…?", "stuck"], ["Para terminar", "end"]]

var _is_master: bool
var _part: int = 0


func _init(is_master: bool = true) -> void:
	super()
	_is_master = is_master
	follows_table = false


func _build() -> void:
	var lines: Array = []
	if _is_master:
		lines.append(Ui.tabs(MASTER.map(func(one: Array) -> String: return one[0]), _part, func(index: int) -> void:
			_part = index
			refresh()))
		if MASTER[_part][1] == "before":
			lines.append(_next_scene())
			lines.append(Ui.label(describe_levelling(), "Small"))
	var list: Array = Compendium.session[MASTER[_part][1] if _is_master else "player"]
	for index: int in list.size():
		lines.append(Ui.card([Ui.label(list[index][0], "Heading"), Ui.label(list[index][1])], 2))
	if _is_master:
		lines.append(Ui.button("Inventar algo", func() -> void: App.open("Inventar algo", InventPage.new()), "Button", "wand-sparkles"))
	content.add_child(Ui.margin(Ui.column(lines, 12), 16, 6))


func _next_scene() -> Control:
	var now: Array = AdventureScreen.get_current()
	var place: Dictionary = now[0]
	var rows: Array = [Ui.label("Lo próximo que vais a jugar", "Caption")]
	for index: int in range(now[1], mini(now[1] + 3, place.scenes.size())):
		var tip: String = Compendium.get_guide(place, place.scenes[index]).get("tip", "")
		rows.append(Ui.tappable(Ui.column([Ui.label(place.scenes[index].title, "Strong"), null if tip.is_empty() else Ui.label(tip, "Small")], 0), ScenePage.open_scene.bind(place, index), 4))
	return Ui.strip(rows, Ink.GOLD)


static func describe_levelling() -> String:
	return Compendium.session.party_xp if Table.state.data.campaign == Edition.get_first() else Compendium.session.party_level
