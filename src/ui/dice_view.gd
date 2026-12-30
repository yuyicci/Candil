class_name DiceView
extends SubViewportContainer
## Real dice that roll across the page and stop showing the result.

signal settled

const MAX_DICE: int = 12
## Long enough to hold one's breath. Touching the screen jumps to the end.
const TIME: float = 1.85
## Between the dice stopping and the total appearing.
const PAUSE: float = 0.3

static var _shapes: Dictionary[int, Dictionary] = {}

var _dice: Array[Dictionary] = []
var _clock: float = 0.0
var _is_settled: bool = false
var _world: Node3D = Node3D.new()
var _sound: AudioStreamPlayer = AudioStreamPlayer.new()


## "results" is a list of {sides, value, kept}.
func _init(results: Array) -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var viewport: SubViewport = SubViewport.new()
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	add_child(viewport)
	viewport.add_child(_world)
	var shown: Array = _split_hundreds(results).slice(0, MAX_DICE)
	var columns: int = mini(shown.size(), 2 if shown.size() == 4 else (3 if shown.size() < 10 else 4))
	var rows: int = ceili(float(shown.size()) / maxi(1, columns))
	var camera: Camera3D = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	# The whole group fits, whatever the shape of the screen.
	var wide: float = maxf(columns * 2.7, 4.4)
	var high: float = maxf(rows * 2.7, 3.6)
	resized.connect(func() -> void:
		var is_narrow: bool = size.x / maxf(1.0, size.y) < wide / high
		camera.keep_aspect = Camera3D.KEEP_WIDTH if is_narrow else Camera3D.KEEP_HEIGHT
		camera.size = wide if is_narrow else high)
	camera.position.z = 20.0
	_world.add_child(camera)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, -32, 0)
	sun.light_energy = 1.5
	_world.add_child(sun)
	var air: WorldEnvironment = WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.background_mode = Environment.BG_CLEAR_COLOR
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color = Color.WHITE
	air.environment.ambient_light_energy = 0.55
	_world.add_child(air)
	for index: int in shown.size():
		var row: int = index / columns
		var in_row: int = mini(columns, shown.size() - row * columns)
		_add_die(shown[index], Vector3((index % columns - (in_row - 1) / 2.0) * 2.6, ((rows - 1) / 2.0 - row) * 2.6, 0.0), index)
	_sound.stream = load("res://assets/sounds/dados.wav")
	add_child(_sound)


func _ready() -> void:
	if _dice.is_empty():
		_finish()
	else:
		_sound.play()


func _process(delta: float) -> void:
	if _is_settled:
		return
	_clock += delta
	var is_moving: bool = false
	for die: Dictionary in _dice:
		var progress: float = clampf((_clock - die.delay) / TIME, 0.0, 1.0)
		_place(die, progress)
		is_moving = is_moving or progress < 1.0
	if not is_moving and _clock > TIME + _dice[-1].delay + PAUSE:
		_finish()


## Jumps to the result.
func skip() -> void:
	if not _is_settled:
		for die: Dictionary in _dice:
			_place(die, 1.0)
		_finish()


func is_settled() -> bool:
	return _is_settled


func _finish() -> void:
	_is_settled = true
	set_process(false)
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(35)
	settled.emit()


## The detail of a natural twenty or a natural one: the die turns to gold, or goes out and sinks.
func mark_natural(natural: int) -> void:
	var is_triumph: bool = natural == 20
	for die: Dictionary in _dice:
		if die.sides != 20 or die.value != natural or not die.kept:
			continue
		var change: Tween = create_tween().set_parallel()
		change.tween_property(die.paint, "albedo_color", Color("c8932f") if is_triumph else Color("343b3d"), 0.45)
		if is_triumph:
			change.tween_property(die.node, "scale", Vector3.ONE * 1.2, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			change.chain().tween_property(die.node, "scale", Vector3.ONE * 1.06, 0.35)
		else:
			change.tween_property(die.node, "position:y", die.to.y - 0.25, 0.5).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
			change.tween_property(die.node, "scale", Vector3.ONE * 0.9, 0.5)
	var sparks: Sparks = Sparks.new(is_triumph)
	add_child(sparks)
	Ui.fill(sparks)
	_sound.stream = load("res://assets/sounds/%s.wav" % ("veinte" if is_triumph else "uno"))
	_sound.play()
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(220 if is_triumph else 90)


func _place(die: Dictionary, progress: float) -> void:
	var slow: float = 1.0 - pow(1.0 - progress, 3.0)
	var node: Node3D = die.node
	node.position = die.from.lerp(die.to, slow)
	var hop: float = absf(cos(progress * PI * 3.5)) * pow(1.0 - progress, 1.3)
	node.position.y += hop * 1.6
	node.scale = Vector3.ONE * (1.0 + hop * 0.25)
	node.quaternion = Quaternion(die.axis, die.turns * (1.0 - slow)) * die.rest


func _add_die(result: Dictionary, spot: Vector3, index: int) -> void:
	var sides: int = result.sides
	var shape: Dictionary = _shape_of(sides if sides in [4, 6, 8, 10, 12, 20] else 6)
	var is_kept: bool = result.get("kept", true)
	var node: Node3D = Node3D.new()
	var body: MeshInstance3D = MeshInstance3D.new()
	body.mesh = shape.mesh
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.albedo_color = Ink.CRIMSON if is_kept else Color("a9aea3")
	paint.roughness = 0.32
	paint.metallic_specular = 0.6
	body.material_override = paint
	node.add_child(body)
	var edges: MeshInstance3D = MeshInstance3D.new()
	edges.mesh = shape.edges
	var gilt: StandardMaterial3D = StandardMaterial3D.new()
	gilt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gilt.albedo_color = Color("d9a94e") if is_kept else Color("8d9389")
	edges.material_override = gilt
	edges.scale = Vector3.ONE * 1.004
	node.add_child(edges)
	var faces: Array = shape.faces
	var wanted: int = 0
	for at: int in faces.size():
		var value: String = _face_text(result, at, sides, faces.size())
		if value == str(result.get("text", result.value)):
			wanted = at
	for at: int in faces.size():
		node.add_child(_number(faces[at], _face_text(result, at, sides, faces.size()), shape.number_size, is_kept))
	# A face none of the numbers match (odd dice such as d3 or d7) simply shows the result.
	if _face_text(result, wanted, sides, faces.size()) != str(result.get("text", result.value)):
		(node.get_child(2 + wanted) as Label3D).text = str(result.value)
	var tilt: Basis = Basis.from_euler(Vector3(deg_to_rad(randf_range(-9, -5)), deg_to_rad(randf_range(6, 11)), deg_to_rad(randf_range(-9, 9))))
	_world.add_child(node)
	var die: Dictionary = {
		"node": node, "paint": paint, "sides": sides, "value": result.value, "kept": is_kept, "to": spot, "from": spot + Vector3(randf_range(-7, -4), randf_range(-9, -6), 0), "delay": index * 0.05,
		"axis": Vector3(randf_range(-1, 1), randf_range(0.4, 1), randf_range(-0.6, 0.6)).normalized(), "turns": randf_range(17, 24), "rest": (tilt * (faces[wanted].basis as Basis).inverse()).get_rotation_quaternion(),
	}
	_dice.append(die)
	_place(die, 0.0)


func _face_text(result: Dictionary, at: int, sides: int, count: int) -> String:
	if result.has("text"):
		return "%d0" % at if result.text.length() == 2 else str(at)
	return str(at + 1) if at < sides else str(at % maxi(1, sides) + 1) if count > sides else str(at + 1)


func _number(face: Dictionary, text: String, size: float, is_kept: bool) -> Label3D:
	var label: Label3D = Label3D.new()
	label.text = text + ("." if text in ["6", "9"] else "")
	label.font = load("res://assets/fonts/alegreya-sans-latin-700-normal.woff2")
	label.font_size = 96
	label.pixel_size = size / 96.0
	label.outline_size = 0
	label.modulate = Color("fbf3df") if is_kept else Color("4c524c")
	label.double_sided = false
	label.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	label.transform = Transform3D(face.basis, face.center * 1.012)
	return label


## A d100 is rolled with two ten-sided dice, tens and units.
static func _split_hundreds(results: Array) -> Array:
	var shown: Array = []
	for one: Dictionary in results:
		if one.sides != 100:
			shown.append(one)
			continue
		var value: int = one.value % 100
		shown.append({"sides": 10, "value": value / 10, "text": "%d0" % (value / 10), "kept": true})
		shown.append({"sides": 10, "value": value % 10, "text": str(value % 10), "kept": true})
	return shown


## Mesh, golden edges and the position of each face, worked out from the corners of the solid.
static func _shape_of(sides: int) -> Dictionary:
	if _shapes.has(sides):
		return _shapes[sides]
	var corners: PackedVector3Array = _corners(sides)
	var faces: Array = []
	var solid: SurfaceTool = SurfaceTool.new()
	solid.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lines: SurfaceTool = SurfaceTool.new()
	lines.begin(Mesh.PRIMITIVE_LINES)
	for a: int in corners.size():
		for b: int in range(a + 1, corners.size()):
			for c: int in range(b + 1, corners.size()):
				var normal: Vector3 = (corners[b] - corners[a]).cross(corners[c] - corners[a]).normalized()
				if normal.dot(corners[a]) < 0.0:
					normal = -normal
				var height: float = normal.dot(corners[a])
				var flat: Array = Array(corners).filter(func(corner: Vector3) -> bool: return absf(normal.dot(corner) - height) < 0.004)
				var is_outside: bool = Array(corners).all(func(corner: Vector3) -> bool: return normal.dot(corner) < height + 0.004)
				if not is_outside or faces.any(func(face: Dictionary) -> bool: return face.basis.z.dot(normal) > 0.999):
					continue
				faces.append(_face(flat, normal, solid, lines))
	var opposite: Array = _pair_opposites(faces)
	_shapes[sides] = {"mesh": solid.commit(), "edges": lines.commit(), "faces": opposite, "number_size": {4: 0.62, 6: 0.95, 8: 0.66, 10: 0.52, 12: 0.56, 20: 0.42}[sides]}
	return _shapes[sides]


static func _face(flat: Array, normal: Vector3, solid: SurfaceTool, lines: SurfaceTool) -> Dictionary:
	var center: Vector3 = flat.reduce(func(sum: Vector3, corner: Vector3) -> Vector3: return sum + corner, Vector3.ZERO) / flat.size()
	# The number stands towards the sharpest corner of the face.
	var top: Vector3 = flat.reduce(func(far: Vector3, corner: Vector3) -> Vector3: return corner if corner.distance_to(center) > far.distance_to(center) + 0.001 else far, flat[0])
	var up: Vector3 = (top - center).normalized()
	if flat.size() == 4 and absf(flat[0].distance_to(center) - flat[1].distance_to(center)) < 0.01:
		up = ((flat[0] + _nearest(flat, flat[0])) / 2.0 - center).normalized()
	var right: Vector3 = up.cross(normal).normalized()
	flat.sort_custom(func(a: Vector3, b: Vector3) -> bool: return atan2((a - center).dot(up), (a - center).dot(right)) > atan2((b - center).dot(up), (b - center).dot(right)))
	for index: int in flat.size():
		var next: Vector3 = flat[(index + 1) % flat.size()]
		for corner: Vector3 in [center, flat[index], next] as Array[Vector3]:
			solid.set_normal(normal)
			solid.add_vertex(corner)
		lines.add_vertex(flat[index])
		lines.add_vertex(next)
	return {"center": center, "basis": Basis(right, up, normal)}


static func _nearest(points: Array, from: Vector3) -> Vector3:
	var best: Vector3 = Vector3.INF
	for point: Vector3 in points:
		if point != from and point.distance_to(from) < best.distance_to(from):
			best = point
	return best


## Orders the faces so that opposite ones add up to the same, as in real dice.
static func _pair_opposites(faces: Array) -> Array:
	var low: Array = []
	var high: Array = []
	for face: Dictionary in faces:
		if low.has(face) or high.has(face):
			continue
		low.append(face)
		for other: Dictionary in faces:
			if other.basis.z.dot(face.basis.z) < -0.999:
				high.push_front(other)
	return low + high


static func _corners(sides: int) -> PackedVector3Array:
	var golden: float = (1.0 + sqrt(5.0)) / 2.0
	var points: PackedVector3Array = PackedVector3Array()
	var radius: float = 1.25
	match sides:
		4:
			points = PackedVector3Array([Vector3(1, 1, 1), Vector3(1, -1, -1), Vector3(-1, 1, -1), Vector3(-1, -1, 1)])
			radius = 1.4
		6:
			for index: int in 8:
				points.append(Vector3(1 if index & 1 else -1, 1 if index & 2 else -1, 1 if index & 4 else -1))
			radius = 1.4
		8:
			points = PackedVector3Array([Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK])
			radius = 1.35
		10:
			var ring: float = (1.0 - cos(PI / 5.0)) / (1.0 + cos(PI / 5.0))
			points = PackedVector3Array([Vector3(0, 1, 0), Vector3(0, -1, 0)])
			for index: int in 10:
				points.append(Vector3(cos(index * PI / 5.0), ring if index % 2 == 0 else -ring, sin(index * PI / 5.0)))
			for index: int in points.size():
				points[index] *= Vector3(1.22, 1.3, 1.22)
			return points
		12:
			for index: int in 8:
				points.append(Vector3(1 if index & 1 else -1, 1 if index & 2 else -1, 1 if index & 4 else -1))
			for a: float in [-1.0, 1.0]:
				for b: float in [-1.0, 1.0]:
					points.append_array([Vector3(0, a / golden, b * golden), Vector3(a / golden, b * golden, 0), Vector3(a * golden, 0, b / golden)])
		_:
			for a: float in [-1.0, 1.0]:
				for b: float in [-1.0, 1.0]:
					points.append_array([Vector3(0, a, b * golden), Vector3(a, b * golden, 0), Vector3(a * golden, 0, b)])
	for index: int in points.size():
		points[index] = points[index].normalized() * radius
	return points
