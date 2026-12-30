class_name Sparks
extends Control
## A burst from the middle of the area: golden sparks for a natural twenty, falling dust for a natural one.

const LIFE: float = 1.5

var _bits: Array[Dictionary] = []
var _is_triumph: bool
var _clock: float = 0.0


func _init(is_triumph: bool) -> void:
	_is_triumph = is_triumph
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for index: int in 54 if is_triumph else 22:
		var angle: float = randf_range(0.0, TAU) if is_triumph else randf_range(0.15, 0.85) * PI
		_bits.append({
			"speed": Vector2.from_angle(angle) * (randf_range(150.0, 420.0) if is_triumph else randf_range(20.0, 90.0)), "size": randf_range(2.5, 6.5),
			"turn": randf_range(-6.0, 6.0), "life": randf_range(0.55, 1.0) * LIFE, "from": Vector2(0, 0) if is_triumph else Vector2(randf_range(-70.0, 70.0), 40.0),
			"color": [Ink.GOLD, Color("e2b654"), Color("f3dc9a"), Ink.CRIMSON].pick_random() if is_triumph else Color(Ink.SOFT, 0.55),
		})


func _process(delta: float) -> void:
	_clock += delta
	queue_redraw()
	if _clock > LIFE:
		queue_free()


func _draw() -> void:
	var middle: Vector2 = size / 2.0
	if _is_triumph and _clock < 0.6:
		# One ring that opens like a wave.
		var far: float = 1.0 - pow(1.0 - _clock / 0.6, 3.0)
		draw_arc(middle, 60.0 + far * 190.0, 0.0, TAU, 64, Color(Ink.GOLD, 0.7 * (1.0 - far)), 5.0 * (1.0 - far) + 1.0, true)
	for bit: Dictionary in _bits:
		var left: float = 1.0 - _clock / bit.life
		if left <= 0.0:
			continue
		# The air slows them down and then they fall.
		var gone: float = (1.0 - exp(-2.4 * _clock)) / 2.4
		var at: Vector2 = middle + bit.from + bit.speed * gone + Vector2(0, 150.0 * _clock * _clock)
		draw_set_transform(at, bit.turn * _clock, Vector2.ONE * minf(1.0, left * 2.0))
		draw_colored_polygon(PackedVector2Array([Vector2(0, -bit.size * 1.6), Vector2(bit.size * 0.8, 0), Vector2(0, bit.size * 1.6), Vector2(-bit.size * 0.8, 0)]), Color(bit.color, bit.color.a * minf(1.0, left * 3.0)))
	draw_set_transform(Vector2.ZERO)
