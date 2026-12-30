class_name MapView
extends Control
## A map that can be moved and zoomed, under a mist that the master wipes with a finger.

signal cells_changed(cells: Array)

enum Tool { MOVE, REVEAL, HIDE }

const COLUMNS: int = 32

var texture: Texture2D
var has_mist: bool = false
var tool: Tool = Tool.MOVE
## Covers the whole area, leaving no empty border.
var fills_area: bool = false
var _cells: Dictionary[int, bool] = {}
var _sees_through: bool
var _zoom: float = 1.0
var _offset: Vector2 = Vector2.ZERO
var _touches: Dictionary[int, Vector2] = {}
var _is_pressed: bool = false
var _has_painted: bool = false


## The master sees through the mist; the players do not.
func _init(picture: Texture2D, cells: Array, mist: bool, sees_through: bool) -> void:
	texture = picture
	has_mist = mist
	_sees_through = sees_through
	set_cells(cells)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(queue_redraw)


func set_cells(cells: Array) -> void:
	_cells.clear()
	for cell: int in cells:
		_cells[cell] = true
	queue_redraw()


func zoom_by(factor: float, around: Vector2 = size / 2.0) -> void:
	var before: float = _zoom
	_zoom = clampf(_zoom * factor, 1.0, 6.0)
	_offset = around - (around - _offset) * (_zoom / before)
	queue_redraw()


func set_all(is_open: bool) -> void:
	_cells.clear()
	if is_open:
		for cell: int in COLUMNS * _rows():
			_cells[cell] = true
	queue_redraw()
	cells_changed.emit(_cells.keys())


func _rows() -> int:
	return ceili(COLUMNS * texture.get_height() / float(texture.get_width()))


func _area() -> Rect2:
	var picture: Vector2 = texture.get_size()
	var fit: Vector2 = size / picture
	var shown: Vector2 = picture * (maxf(fit.x, fit.y) if fills_area else minf(fit.x, fit.y)) * _zoom
	for axis: int in 2:
		_offset[axis] = (size[axis] - shown[axis]) / 2.0 if shown[axis] <= size[axis] else clampf(_offset[axis], size[axis] - shown[axis], 0.0)
	return Rect2(_offset, shown)


## The part of the picture in view, as fractions of it.
func get_seen() -> Rect2:
	var area: Rect2 = _area()
	return Rect2(-area.position / area.size, size / area.size)


func _draw() -> void:
	if size.x <= 0.0:
		return
	var area: Rect2 = _area()
	draw_texture_rect(texture, area, false)
	if not has_mist:
		return
	var side: float = area.size.x / COLUMNS
	var color: Color = Color(Ink.SHEET, 0.62) if _sees_through else Color("c9cdbf")
	for row: int in _rows():
		var from: int = -1
		for column: int in COLUMNS + 1:
			var is_covered: bool = column < COLUMNS and not _cells.has(row * COLUMNS + column)
			if is_covered and from < 0:
				from = column
			elif not is_covered and from >= 0:
				# Whole pixels: neighbours neither overlap nor leave a gap.
				var start: Vector2 = (area.position + Vector2(from, row) * side).round()
				var end: Vector2 = (area.position + Vector2(column, row + 1) * side).round().min(area.end.ceil())
				draw_rect(Rect2(start, end - start), color)
				from = -1


func _gui_input(event: InputEvent) -> void:
	accept_event()
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
		else:
			_touches.erase(event.index)
	elif event is InputEventScreenDrag:
		_pinch(event)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_is_pressed = event.pressed
			if event.pressed:
				_use(event.position, Vector2.ZERO)
			elif _has_painted:
				_has_painted = false
				cells_changed.emit(_cells.keys())
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			zoom_by(1.15 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15, event.position)
	elif event is InputEventMouseMotion and _is_pressed and _touches.size() < 2:
		_use(event.position, event.relative)


func _pinch(event: InputEventScreenDrag) -> void:
	if _touches.size() == 2 and _touches.has(event.index):
		var other: Vector2 = _touches[_touches.keys()[1 - _touches.keys().find(event.index)]]
		var before: float = maxf(10.0, _touches[event.index].distance_to(other))
		_offset += event.relative / 2.0
		zoom_by(event.position.distance_to(other) / before, (event.position + other) / 2.0)
	_touches[event.index] = event.position


func _use(at: Vector2, moved: Vector2) -> void:
	if tool == Tool.MOVE or not has_mist:
		_offset += moved
		queue_redraw()
		return
	var area: Rect2 = _area()
	var spot: Vector2 = (at - area.position) / (area.size.x / COLUMNS)
	for row: int in range(maxi(0, int(spot.y) - 2), mini(_rows(), int(spot.y) + 3)):
		for column: int in range(maxi(0, int(spot.x) - 2), mini(COLUMNS, int(spot.x) + 3)):
			if Vector2(column + 0.5, row + 0.5).distance_to(spot) < 1.6:
				if tool == Tool.REVEAL:
					_cells[row * COLUMNS + column] = true
				else:
					_cells.erase(row * COLUMNS + column)
	_has_painted = true
	queue_redraw()
