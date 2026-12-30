class_name PagedList
extends VBoxContainer
## A long list cut in pages, with buttons to go through them. A list that fits in one page looks like any other.

const PER_PAGE: int = 20
## A last page with this few things or less joins the one before.
const SPARE: int = 5
## Letters of the books in each page: some four screens of a phone.
const LETTERS: int = 6000

var _pages: Array[Array]
var _build_row: Callable
var _gap: int
var _head_of: Callable
var _open_pages: Dictionary[String, int]
var _id: String
var _page: int = 0


## "open_pages" belongs to the screen and remembers the open page by "id" when everything is built again.
## Until somebody turns the page, the one with the item number "start" is shown.
## "head_of" gives the [title, note] an item goes under; it is written again on top of each page.
func _init(pages: Array[Array], build_row: Callable, gap: int, open_pages: Dictionary[String, int], id: String, start: int = 0, head_of: Callable = Callable()) -> void:
	_pages = pages
	_build_row = build_row
	_gap = gap
	_open_pages = open_pages
	_id = id
	_head_of = head_of
	_page = clampi(open_pages.get(id, find_page(pages, start)), 0, maxi(0, pages.size() - 1))
	add_theme_constant_override("separation", 12)
	mouse_filter = Control.MOUSE_FILTER_PASS
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fill()


## Pages with the same number of things.
static func cut(items: Array) -> Array[Array]:
	var pages: Array[Array] = []
	var count: int = maxi(1, ceili((items.size() - SPARE) / float(PER_PAGE)))
	for index: int in count:
		pages.append(items.slice(index * PER_PAGE, items.size() if index == count - 1 else (index + 1) * PER_PAGE))
	return pages


## Pages of about the same length for the [kind, text] blocks of the books. A heading ("h") never ends a page.
static func cut_text(blocks: Array) -> Array[Array]:
	var pages: Array[Array] = []
	var page: Array = []
	var length: int = 0
	var left: int = blocks.reduce(func(sum: int, block: Array) -> int: return sum + block[1].length(), 0)
	for block: Array in blocks:
		var is_after_heading: bool = not page.is_empty() and page[-1][0] == "h"
		if length >= LETTERS and left > LETTERS / 3 and not is_after_heading:
			pages.append(page)
			page = []
			length = 0
		page.append(block)
		length += block[1].length()
		left -= block[1].length()
	pages.append(page)
	return pages


## The page that holds the item number "index".
static func find_page(pages: Array[Array], index: int) -> int:
	for page: int in pages.size():
		index -= pages[page].size()
		if index < 0:
			return page
	return maxi(0, pages.size() - 1)


func _fill() -> void:
	Ui.clear(self)
	var rows: VBoxContainer = null
	var last_head: Array = []
	for item: Variant in _pages[_page]:
		var head: Array = _head_of.call(item) if _head_of.is_valid() else []
		if rows == null or head != last_head:
			if not head.is_empty():
				add_child(Ui.column([Ui.label(head[0], "Heading"), null if head[1].is_empty() else Ui.label(head[1], "Small")], 0))
			rows = Ui.column([], _gap)
			add_child(rows)
			last_head = head
		rows.add_child(_build_row.call(item))
	if _pages.size() > 1:
		add_child(_bar())


func _bar() -> Control:
	var back: Button = Ui.button("Anterior", _turn.bind(-1), "Button")
	var next: Button = Ui.button("Siguiente", _turn.bind(1), "Button")
	back.disabled = _page == 0
	next.disabled = _page == _pages.size() - 1
	var place: Label = Ui.label("Página %d de %d" % [_page + 1, _pages.size()], "Small")
	place.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return Ui.row([back, place, next], 8)


## Shows another page from its beginning.
func _turn(by: int) -> void:
	_page = clampi(_page + by, 0, _pages.size() - 1)
	_open_pages[_id] = _page
	_fill()
	await get_tree().process_frame
	var frame: Node = get_parent()
	while frame != null and not frame is ScrollContainer:
		frame = frame.get_parent()
	if frame == null:
		return
	var above: float = global_position.y - maxf((frame as Control).global_position.y, App.get_insets().x) - 10.0
	if above < 0.0:
		(frame as ScrollContainer).scroll_vertical += int(above)
