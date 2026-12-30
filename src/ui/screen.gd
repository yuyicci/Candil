class_name Screen
extends ScrollContainer
## A page that scrolls. Subclasses fill "content" in _build(), which runs again when the table changes.

const MAX_WIDTH: float = 720.0

var content: VBoxContainer = VBoxContainer.new()
var follows_table: bool = true
## The page open in each long list of this screen.
var open_pages: Dictionary[String, int] = {}
var _frame: MarginContainer = MarginContainer.new()
var _is_build_pending: bool = false


func _init() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	follow_focus = true
	Ui.fill(self)
	_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_frame.mouse_filter = Control.MOUSE_FILTER_PASS
	content.add_theme_constant_override("separation", 14)
	content.mouse_filter = Control.MOUSE_FILTER_PASS
	_frame.add_child(content)
	add_child(_frame)


func _ready() -> void:
	resized.connect(_center)
	if follows_table:
		Table.changed.connect(refresh)
	_center()
	_build()


## Builds again once per frame at most. The scroll position stays.
func refresh() -> void:
	if not _is_build_pending:
		_is_build_pending = true
		_rebuild.call_deferred()


func _rebuild() -> void:
	_is_build_pending = false
	if not is_inside_tree():
		return
	var at: int = scroll_vertical
	Ui.clear(content)
	_build()
	await get_tree().process_frame
	if is_inside_tree():
		scroll_vertical = at


func _build() -> void:
	pass


## Keeps lines readable on tablets and computers.
func _center() -> void:
	var side: int = maxi(0, int((size.x - MAX_WIDTH) / 2.0))
	_frame.add_theme_constant_override("margin_left", side)
	_frame.add_theme_constant_override("margin_right", side)
