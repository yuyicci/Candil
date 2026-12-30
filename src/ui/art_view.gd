class_name ArtView
extends Control
## Draws an illustration covering its area, anchored to the top, and melts its lower edge into the page.

var texture: Texture2D
var page: Color = Ink.PAPER
var fade: float = 0.35
## Height of the picture that matters (a face), as a fraction. 0 shows it from the top.
var focus_y: float = 0.0
## Point (x, y) and width to show, as fractions of the picture. Zero width shows it all.
var close_up: Vector3 = Vector3.ZERO


func _init(picture: Texture2D, height: float, page_color: Color = Ink.PAPER, fade_size: float = 0.35, focus: float = 0.0) -> void:
	texture = picture
	page = page_color
	fade = fade_size
	focus_y = focus
	custom_minimum_size.y = height
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_PASS
	resized.connect(queue_redraw)


func _draw() -> void:
	if texture == null or size.x <= 0.0:
		return
	var picture: Vector2 = texture.get_size()
	var scale_by: float = maxf(size.x / picture.x, size.y / picture.y)
	var seen: Vector2 = size / scale_by
	var from: Vector2 = Vector2((picture.x - seen.x) / 2.0, clampf(picture.y * focus_y - seen.y * 0.42, 0.0, picture.y - seen.y))
	if close_up.z > 0.0:
		seen = size * (picture.x * close_up.z / size.x)
		from = Vector2(close_up.x * picture.x, close_up.y * picture.y) - seen / 2.0
		from = from.clamp(Vector2.ZERO, (picture - seen).max(Vector2.ZERO))
	draw_texture_rect_region(texture, Rect2(Vector2.ZERO, size), Rect2(from, seen))
	if fade > 0.0:
		var top: float = size.y * (1.0 - fade)
		var clear: Color = Color(page, 0.0)
		var points: PackedVector2Array = PackedVector2Array([Vector2(0, top), Vector2(size.x, top), Vector2(size.x, size.y + 1), Vector2(0, size.y + 1)])
		draw_polygon(points, PackedColorArray([clear, clear, page, page]))
