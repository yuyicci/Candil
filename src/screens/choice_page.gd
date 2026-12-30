class_name ChoicePage
extends Screen
## One decision of a character: skills, spells, speciality… Tapping an option marks it; its text can be read there.

var _id: String
var _decision: Dictionary
var _options: Array = []
var _picks: Array = []
var _scores: Dictionary[String, int] = {}
var _wants_feat: bool = false
var _query: String = ""
var _group: String = ""
var _list: VBoxContainer = Ui.column([], 8)
var _confirm_button: Button


## Opens the first decision left, if any.
static func open_next(id: String) -> void:
	var hero: Dictionary = Table.get_hero(id)
	if hero.is_empty():
		return
	var left: Array = Hero.pending(hero)
	if not left.is_empty():
		open_decision(id, left[0])


static func open_decision(id: String, decision: Dictionary) -> void:
	var page: ChoicePage = ChoicePage.new(id, decision)
	App.open(decision.title, page, page._confirm_button)


## Takes every decision left with sensible answers.
static func decide_all(id: String) -> void:
	var copy: Dictionary = Table.get_hero(id).duplicate(true)
	for step: int in 40:
		var left: Array = Hero.pending(copy)
		if left.is_empty():
			return
		var action: Dictionary = Choices.suggest(copy, left[0])
		if action.picks.is_empty() and not action.has("scores"):
			return
		HeroActions.apply(copy, action)
		Table.submit(action)


func _init(id: String, decision: Dictionary) -> void:
	super()
	_id = id
	_decision = decision
	follows_table = false
	_confirm_button = Ui.button("Confirmar", _confirm, "Primary", "check")


func _build() -> void:
	var hero: Dictionary = Table.get_hero(_id)
	_options = Choices.list(hero, _decision)
	var lines: Array = [Ui.label(_explain(), "Small")]
	if _decision.kind == "mejora":
		lines.append(Ui.tabs(["Subir características", "Elegir una dote"], int(_wants_feat), func(index: int) -> void:
			_wants_feat = index == 1
			_picks.clear()
			_scores.clear()
			refresh()))
	if _decision.kind == "mejora" and not _wants_feat:
		for id: String in Rules.ABILITIES:
			var value: int = hero.scores[id] + _scores.get(id, 0)
			lines.append(Ui.row([Ui.label(Rules.ABILITY_NAMES[id], "Strong"), Ui.label("%s" % Rules.signed(Rules.modifier(value)), "Small", false), Ui.stepper(str(value), _change_score.bind(id))], 10))
	else:
		if _options.size() > 14:
			var search: LineEdit = LineEdit.new()
			search.placeholder_text = "Buscar por nombre"
			search.text = _query
			search.text_changed.connect(func(text: String) -> void:
				_query = text
				_fill())
			lines.append(search)
		lines.append(_groups())
		lines.append(_list)
	content.add_child(Ui.margin(Ui.column(lines, 12), 16, 4))
	_fill()
	_show_count()


func _explain() -> String:
	match _decision.kind:
		"mejora":
			return "Reparte 2 puntos entre tus características o, en su lugar, elige una dote."
		"conjuros":
			return "Toca para marcarlos. Los que ya conoces no aparecen." if _decision.title == "Elige conjuros" else "Son los que tendrás listos hoy. Puedes cambiarlos tras cada descanso largo."
		"subclase":
			return "Es la especialidad de tu clase. Te da rasgos ahora y también en los próximos niveles."
	return "Toca para marcar. El signo + muestra la explicación."


func _groups() -> Control:
	var names: Array = []
	for one: Dictionary in _options:
		if one.has("group") and not names.has(one.group):
			names.append(one.group)
	if names.size() < 2:
		return null
	names.push_front("Todos")
	return Ui.tabs(names, maxi(0, names.find(_group)), func(index: int) -> void:
		_group = "" if index == 0 else names[index]
		refresh())


func _fill() -> void:
	if _list.get_parent() == null:
		return
	Ui.clear(_list)
	var wanted: String = Compendium.simplify(_query)
	var shown: Array = _options.filter(func(one: Dictionary) -> bool:
		return (wanted.is_empty() or Compendium.simplify(one.name).contains(wanted)) and (_group.is_empty() or one.group == _group))
	if shown.is_empty():
		_list.add_child(Ui.label("No hay ninguna opción así.", "Small"))
	_list.add_child(PagedList.new(PagedList.cut(shown), _option, 8, open_pages, "%s/%s" % [_group, wanted]))


func _option(one: Dictionary) -> Control:
	var is_picked: bool = _picks.has(one.id)
	var mark: TextureRect = Ui.picture("check" if is_picked else "circle", 22, Ink.MOSS if is_picked else Ink.LINE.darkened(0.15))
	var head: Button = Ui.tappable(Ui.row([mark, Ui.column([Ui.label(one.name, "Strong"), null if one.note.is_empty() else Ui.label(one.note, "Small")], 0)], 12), _pick.bind(one.id), 4)
	var card: PanelContainer = Ui.card([head], 6)
	card.add_theme_stylebox_override("panel", Ink.box(Ink.SHEET, 12, Ink.MOSS if is_picked else Ink.LINE, 8, 10, 2 if is_picked else 1))
	if not one.text.is_empty():
		var column: VBoxContainer = card.get_child(0)
		var body: VBoxContainer = Ui.column([])
		body.visible = false
		var open: Button = Ui.button("", Callable(func() -> void:
			if body.get_child_count() == 0:
				body.add_child(Ui.prose(one.text))
			body.visible = not body.visible), "Row", "plus")
		open.custom_minimum_size = Vector2(40, 40)
		column.remove_child(head)
		column.add_child(Ui.row([head, open], 4))
		column.add_child(body)
	return card


func _pick(id: String) -> void:
	if _picks.has(id):
		_picks.erase(id)
	else:
		_picks.append(id)
		if _picks.size() > _wanted():
			_picks.pop_front()
	_fill()
	_show_count()


func _wanted() -> int:
	return 1 if _decision.kind == "mejora" else _decision.count


func _change_score(by: int, id: String) -> void:
	var hero: Dictionary = Table.get_hero(_id)
	var spent: int = _scores.values().reduce(func(sum: int, value: int) -> int: return sum + value, 0)
	if by < 0 and _scores.get(id, 0) > 0 or by > 0 and spent < 2 and hero.scores[id] + _scores.get(id, 0) < 20:
		_scores[id] = _scores.get(id, 0) + by
		refresh()


func _show_count() -> void:
	var done: int = _picks.size()
	var total: int = _wanted()
	if _decision.kind == "mejora" and not _wants_feat:
		total = 2
		done = _scores.values().reduce(func(sum: int, value: int) -> int: return sum + value, 0)
	_confirm_button.text = "Confirmar" if done >= total else "Elegidos %d de %d" % [done, total]
	# Spells may be left half chosen: the sheet keeps reminding of the rest.
	_confirm_button.disabled = done == 0 or (done < total and not _decision.kind in ["conjuros", "trucos", "habilidades"])


func _confirm() -> void:
	var action: Dictionary = {"type": "choose", "id": _id, "kind": _decision.kind, "class": _decision["class"], "picks": _picks.duplicate()}
	if _decision.kind == "mejora":
		action.scores = _scores.duplicate()
		for one: Dictionary in _options:
			if _picks.has(one.id):
				var raised: String = Choices.feat_ability(Table.get_hero(_id), one)
				if not raised.is_empty():
					action.scores[raised] = 1
	App.close_page()
	Table.changed.connect(ChoicePage.open_next.bind(_id), CONNECT_ONE_SHOT | CONNECT_DEFERRED)
	Table.submit(action)
