class_name Shell
extends PanelContainer
## Tabs at the bottom (at the side on wide screens), with the dice among them.

var _is_master: bool
var _area: Control = Control.new()
var _bar: BoxContainer = BoxContainer.new()
var _box: BoxContainer = BoxContainer.new()
var _tabs: Array[Dictionary] = []
var _current: int = 0
## What the player has already been shown, to open each thing only once.
var _shared: String = ""
var _request: String = ""
var _round: int = 0


func _init(is_master: bool) -> void:
	_is_master = is_master


func _ready() -> void:
	add_theme_stylebox_override("panel", Ink.box(Ink.PAPER, 0, Ink.PAPER, 0, 0, 0))
	if _is_master:
		_tabs = [_tab("Aventura", "compass", AdventureScreen), _tab("Combate", "swords", CombatScreen), _tab("Grupo", "users", PartyScreen), _tab("Consultar", "book-open", ConsultScreen), _tab("Mesa", "wifi", TableScreen)]
	else:
		_tabs = [_tab("Personaje", "user", PlayerScreen), _tab("Combate", "swords", CombatScreen), _tab("Consultar", "book-open", ConsultScreen), _tab("Mesa", "wifi", TableScreen)]
	_shared = str(Table.state.data.shared.get("art", ""))
	App.tab_wanted.connect(func(title: String) -> void:
		for index: int in _tabs.size():
			if _tabs[index].title == title:
				_show_tab(index))
	Table.changed.connect(_notice_news)
	_area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_area.clip_contents = true
	_box.add_theme_constant_override("separation", 0)
	add_child(_box)
	_veil_clock()
	resized.connect(_arrange)
	_arrange()
	_show_tab(0)


## Behind the clock of the phone, so that it can be read over the pictures that pass under it.
func _veil_clock() -> void:
	var height: float = App.get_insets().x
	if height <= 0.0:
		return
	var fade: Gradient = Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.65, 1.0])
	fade.colors = PackedColorArray([Color(Ink.PAPER, 0.92), Color(Ink.PAPER, 0.8), Color(Ink.PAPER, 0.0)])
	var paint: GradientTexture2D = GradientTexture2D.new()
	paint.gradient = fade
	paint.width = 4
	paint.height = 64
	paint.fill_to = Vector2(0, 1)
	var veil: TextureRect = TextureRect.new()
	veil.texture = paint
	veil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	veil.custom_minimum_size.y = height * 1.25
	veil.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)


## On a player's phone, what the master shows or asks for comes forward by itself.
func _notice_news() -> void:
	if not Link.is_guest():
		return
	var data: Dictionary = Table.state.data
	# The fight goes first: it clears the screen, and the rest opens over it.
	if data.combat.round > 0 and _round == 0 and _tabs[_current].title != "Combate":
		App.close_all()
		_show_tab(1)
	_round = data.combat.round
	var shared: String = str(data.shared.get("art", ""))
	if shared != _shared:
		_shared = shared
		if not shared.is_empty():
			App.open(data.shared.title, SharedPage.new())
	var request: String = str(data.request.get("id", ""))
	if request != _request:
		_request = request
		if not request.is_empty():
			_offer_roll()


func _offer_roll() -> void:
	var what: String = Table.state.data.request.skill
	var lines: Array = [Ui.label("El GM pide una tirada", "Caption"), Ui.label(what, "Title")]
	for hero: Dictionary in Table.get_my_heroes():
		lines.append(Ui.button("Tirar por %s (%s)" % [hero.name, Rules.signed(Hero.check_bonus(hero, what))], func() -> void:
			App.close_sheet()
			RequestPage.answer_for(hero), "Primary", "dices"))
	App.show_sheet(Ui.column(lines, 12))


func _tab(title: String, icon_name: String, screen: GDScript) -> Dictionary:
	return {"title": title, "icon": icon_name, "screen": screen}


func _show_tab(index: int) -> void:
	_current = index
	Ui.clear(_area)
	_area.add_child(_tabs[index].screen.new())
	_fill_bar()


func _arrange() -> void:
	var is_wide: bool = size.x > 760.0
	_box.vertical = not is_wide
	_bar.vertical = is_wide
	for child: Node in _box.get_children():
		_box.remove_child(child)
	var insets: Vector2 = App.get_insets()
	var frame: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = Ink.box(Ink.SHEET, 0, Ink.LINE, 4, 4, 0)
	style.border_width_right = 1 if is_wide else 0
	style.border_width_top = 0 if is_wide else 1
	style.content_margin_bottom = 4 + insets.y
	frame.add_theme_stylebox_override("panel", style)
	if _bar.get_parent() != null:
		_bar.get_parent().remove_child(_bar)
	frame.add_child(_bar)
	_bar.add_theme_constant_override("separation", 0)
	_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	for child: Control in ([frame, _area] if is_wide else [_area, frame]) as Array[Control]:
		_box.add_child(child)
	_fill_bar()


func _fill_bar() -> void:
	Ui.clear(_bar)
	for index: int in _tabs.size():
		var color: Color = Ink.CRIMSON if index == _current else Ink.SOFT
		var name_label: Label = Ui.colored(_tabs[index].title, "Caption", color, false)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var column: VBoxContainer = Ui.column([Ui.picture(_tabs[index].icon, 23, color), name_label], 1)
		var button: Button = Ui.tappable(column, _show_tab.bind(index), 7)
		_bar.add_child(button)
		if index == (_tabs.size() - 1) / 2:
			_bar.add_child(_dice_button())


## The dice live in the middle of the bar, always at hand and never over anything.
func _dice_button() -> Control:
	var dice: Button = Ui.button("", func() -> void: App.show_sheet(DiceSheet.new()), "Primary", "dices")
	dice.custom_minimum_size = Vector2(50, 50)
	dice.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dice.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for state: String in ["normal", "hover", "pressed"]:
		dice.add_theme_stylebox_override(state, Ink.box(Ink.CRIMSON.darkened(0.15) if state == "pressed" else Ink.CRIMSON, 25, Ink.CRIMSON, 11, 11))
	return dice
