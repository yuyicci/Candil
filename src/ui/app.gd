extends CanvasLayer
## Everything that floats over the screens: pages on top, bottom sheets, dice results and messages.

signal tab_wanted(title: String)
signal home_wanted

var _pages: Array[Control] = []
var _root: Control = Control.new()
var _page_area: Control = Control.new()
var _sheet_area: Control = Control.new()
var _roll_view: Control
var _notice: Control
var _insets: Vector2 = Vector2.ZERO


const BACK_ECHO: int = 250
var _last_back: int = -BACK_ECHO


func _ready() -> void:
	layer = 10
	_root.theme = Ink.create_theme()
	add_child(_root)
	for area: Control in [_root, _page_area, _sheet_area]:
		Ui.fill(area)
		area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_page_area)
	_root.add_child(_sheet_area)
	get_window().size_changed.connect(_measure)
	_measure()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_on_phone_back()
	elif what in [NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN]:
		Phone.restore_icons()


## Recent versions of Android tell of a single press twice: the second one is not attended to.
func _on_phone_back() -> void:
	var now: int = Time.get_ticks_msec()
	var is_echo: bool = now - _last_back < BACK_ECHO
	_last_back = now
	if not is_echo and not go_back() and not Phone.minimize():
		get_tree().quit()


func _unhandled_key_input(event: InputEvent) -> void:
	# Android also sends its back button as a key: attending to both would go back twice.
	if event.is_action_pressed("ui_cancel") and not OS.has_feature("android"):
		go_back()


## Space taken by the notch and the gesture bar, in our units.
func get_insets() -> Vector2:
	return _insets


## Opens a page with a back button over the current one. The footer stays in view while it scrolls.
func open(title: String, screen: Control, footer: Control = null) -> void:
	var page: PanelContainer = PanelContainer.new()
	Ui.fill(page)
	page.add_theme_stylebox_override("panel", Ink.box(Ink.PAPER, 0, Ink.PAPER, 0, 0, 0))
	var bar: HBoxContainer = Ui.row([Ui.button("", close_page, "Row", "arrow-left"), Ui.colored(title, "Strong", Ink.TEXT, false)], 4)
	screen.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var column: VBoxContainer = Ui.column([_spacer(_insets.x), Ui.margin(bar, 8, 4), screen, null if footer == null else Ui.margin(footer, 16, 10), _spacer(_insets.y)], 0)
	page.add_child(column)
	_page_area.add_child(page)
	page.set_meta("screen", screen)
	_pages.append(page)


func close_page() -> void:
	if not _pages.is_empty():
		_pages.pop_back().queue_free()


func close_all() -> void:
	close_sheet()
	while not _pages.is_empty():
		close_page()


func go_back() -> bool:
	if _roll_view != null:
		_close_roll()
	elif _sheet_area.get_child_count() > 0:
		close_sheet()
	elif not _pages.is_empty():
		var screen: Control = _pages[-1].get_meta("screen")
		if not (screen.has_method("step_back") and screen.call("step_back")):
			close_page()
	else:
		return false
	return true


## Shows content in a panel that rises from the bottom. Tapping outside closes it.
func show_sheet(content: Control) -> void:
	close_sheet()
	var shade: Button = Button.new()
	Ui.fill(shade)
	for state: String in ["normal", "hover", "pressed", "focus"]:
		shade.add_theme_stylebox_override(state, Ink.box(Color(Ink.TEXT, 0.32 if state != "focus" else 0.0), 0, Color.TRANSPARENT, 0, 0, 0))
	shade.pressed.connect(close_sheet)
	_sheet_area.add_child(shade)
	var panel: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = Ink.box(Ink.SHEET, 20, Ink.SHEET, 18, 18, 0)
	style.corner_radius_bottom_left = 0
	style.corner_radius_bottom_right = 0
	style.content_margin_bottom = 18 + _insets.y
	panel.add_theme_stylebox_override("panel", style)
	var width: float = minf(_root.size.x, 560.0)
	panel.custom_minimum_size.x = width
	# A long sheet scrolls instead of growing out of the screen.
	var frame: ScrollContainer = ScrollContainer.new()
	frame.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	frame.follow_focus = true
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.add_child(content)
	panel.add_child(frame)
	var measure: Callable = func() -> void: frame.custom_minimum_size.y = minf(content.get_combined_minimum_size().y, _root.size.y * 0.86 - _insets.x)
	content.minimum_size_changed.connect(measure)
	_sheet_area.add_child(panel)
	measure.call()
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = (_root.size.x - width) / 2.0
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.modulate.a = 0.0
	create_tween().tween_property(panel, "modulate:a", 1.0, 0.12)


func close_sheet() -> void:
	Ui.clear(_sheet_area)


## A quiet strip of paper under the top edge, as tall as its text. It does not block touches and leaves by itself.
func show_notice(text: String) -> void:
	if _notice != null and is_instance_valid(_notice):
		_notice.queue_free()
	var strip: PanelContainer = Ui.strip([Ui.label(text, "Strong")], Ink.GOLD)
	# The column gives the strip the height of its text and no more.
	var place: VBoxContainer = Ui.column([strip], 0)
	_root.add_child(place)
	Ui.fill(place)
	var side: float = maxf(12.0, (_root.size.x - 520.0) / 2.0)
	place.offset_left = side
	place.offset_right = -side
	place.offset_top = _insets.x + 8.0
	Ui.let_touches_through(place)
	_notice = place
	var leaving: Tween = place.create_tween()
	leaving.tween_interval(2.4)
	leaving.tween_property(place, "modulate:a", 0.0, 0.3)
	leaving.tween_callback(place.queue_free)


## Throws the dice over a page of their own. "follow" is [text, action]: what usually comes next.
func show_roll(result: Dictionary, follow: Array = []) -> void:
	_close_roll()
	var page: Button = Button.new()
	Ui.fill(page)
	for state: String in ["normal", "hover", "pressed", "focus"]:
		page.add_theme_stylebox_override(state, Ink.box(Ink.PAPER if state != "focus" else Color.TRANSPARENT, 0, Color.TRANSPARENT, 0, 0, 0))
	var dice: DiceView = DiceView.new(result.get("dice", []))
	dice.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dice.custom_minimum_size.y = 180
	page.pressed.connect(func() -> void:
		if dice.is_settled():
			_close_roll()
		else:
			dice.skip())
	var note: String = "¡20 natural!" if result.natural == 20 else ("1 natural…" if result.natural == 1 else " ")
	var total: Label = Ui.label(str(result.total), "Huge")
	var lines: Array = [Ui.label(result.reason, "Heading"), dice, total, Ui.label(result.detail, "Small"), Ui.colored(note, "Heading", Ink.GOLD if result.natural == 20 else Ink.SOFT)]
	if not follow.is_empty():
		var next: Button = Ui.button(follow[0], func() -> void:
			_close_roll()
			(follow[1] as Callable).call(result), "Primary", "swords")
		next.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		lines.append(next)
	lines.append(Ui.label("Toca para cerrar", "Caption"))
	var column: VBoxContainer = Ui.column(lines, 4)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for line: Control in lines:
		if line is Label:
			(line as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(column)
	Ui.fill(column)
	column.offset_top = 40 + _insets.x
	column.offset_bottom = -30 - _insets.y
	_root.add_child(page)
	_roll_view = page
	for line: Control in lines.slice(2):
		line.modulate.a = 0.0
	total.pivot_offset = Vector2(_root.size.x / 2.0, 50)
	dice.settled.connect(func() -> void:
		var showing: Tween = page.create_tween().set_parallel()
		for line: Control in lines.slice(2):
			showing.tween_property(line, "modulate:a", 1.0, 0.18)
		total.scale = Vector2(0.6, 0.6)
		showing.tween_property(total, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if result.natural in [1, 20]:
			_mark_natural(result.natural, dice, total, lines[4]))
	if dice.is_settled():
		for line: Control in lines:
			line.modulate.a = 1.0


## A small celebration, or a small shiver.
func _mark_natural(natural: int, dice: DiceView, total: Label, note: Label) -> void:
	dice.mark_natural(natural)
	total.add_theme_color_override("font_color", Ink.GOLD if natural == 20 else Ink.SOFT)
	var moving: Tween = total.create_tween()
	if natural == 20:
		note.pivot_offset = Vector2(note.size.x / 2.0, note.size.y / 2.0)
		for beat: int in 2:
			moving.tween_property(note, "scale", Vector2.ONE * 1.22, 0.16).set_ease(Tween.EASE_OUT)
			moving.tween_property(note, "scale", Vector2.ONE, 0.22).set_ease(Tween.EASE_IN)
	else:
		for step: int in 7:
			moving.tween_property(total, "rotation", (0.05 if step % 2 == 0 else -0.05) * (1.0 - step / 7.0), 0.05)
		moving.tween_property(total, "rotation", 0.0, 0.05)


func _close_roll() -> void:
	if _roll_view != null:
		_roll_view.queue_free()
		_roll_view = null


## Lifts everything above the keyboard of the phone.
func _process(_delta: float) -> void:
	if OS.has_feature("mobile"):
		_root.offset_bottom = -DisplayServer.virtual_keyboard_get_height() / get_window().content_scale_factor


## One unit of the design is one Android dp: it looks the same size on any phone.
func _measure() -> void:
	var window: Window = get_window()
	if OS.has_feature("mobile"):
		window.content_scale_factor = maxf(1.0, DisplayServer.screen_get_dpi() / 160.0)
		var safe: Rect2i = DisplayServer.get_display_safe_area()
		var top: float = safe.position.y
		var bottom: float = maxf(0.0, DisplayServer.screen_get_size().y - safe.end.y)
		_insets = Vector2(top, bottom) / window.content_scale_factor


func _spacer(height: float) -> Control:
	var result: Control = Control.new()
	result.custom_minimum_size.y = height
	return result
