class_name Photos
extends RefCounted
## The photos people choose for their characters. Each one is a small square picture named after its own content,
## so it is copied between phones only once, and nobody can pass one off as another.

const FOLDER: String = "user://fotos"
const SIDE: int = 640
const MAX_BYTES: int = 400000
## Larger than this the phone would run out of memory opening it.
const MAX_FILE: int = 40000000

static var _textures: Dictionary[String, Texture2D] = {}


static func is_id(id: String) -> bool:
	return id.length() == 64 and id.is_valid_hex_number()


static func has(id: String) -> bool:
	return is_id(id) and FileAccess.file_exists(_path(id))


static func read(id: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(_path(id)) if has(id) else PackedByteArray()


## Null if it has not arrived yet.
static func get_texture(id: String) -> Texture2D:
	if _textures.has(id):
		return _textures[id]
	var image: Image = Image.new()
	if not has(id) or image.load_jpg_from_buffer(read(id)) != OK:
		return null
	image.generate_mipmaps()
	_textures[id] = ImageTexture.create_from_image(image)
	return _textures[id]


## Cuts the chosen square (as fractions of the picture) and keeps it. Returns its id, or "" if it could not be saved.
static func keep(picture: Image, square: Rect2) -> String:
	var size: Vector2 = picture.get_size()
	var cut: Image = picture.get_region(Rect2i(Vector2i(square.position * size), Vector2i((square.size * size).max(Vector2.ONE))))
	cut.resize(SIDE, SIDE, Image.INTERPOLATE_LANCZOS)
	cut.convert(Image.FORMAT_RGB8)
	return store(cut.save_jpg_to_buffer(0.82))


## Saves a photo made here or arrived from another phone.
static func store(bytes: PackedByteArray) -> String:
	if bytes.is_empty() or bytes.size() > MAX_BYTES:
		return ""
	var id: String = get_id(bytes)
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var file: FileAccess = FileAccess.open(_path(id), FileAccess.WRITE)
	if file == null:
		return ""
	file.store_buffer(bytes)
	return id


static func get_id(bytes: PackedByteArray) -> String:
	var hash: HashingContext = HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	return hash.finish().hex_encode()


## Opens any picture of the phone, upright and at a comfortable size. Null if it is not one we can read.
static func open(path: String) -> Image:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_FILE:
		return null
	return decode(file.get_buffer(file.get_length()))


static func decode(bytes: PackedByteArray) -> Image:
	if bytes.size() < 16:
		return null
	var image: Image = Image.new()
	var error: Error = ERR_FILE_UNRECOGNIZED
	if bytes[0] == 0xFF and bytes[1] == 0xD8:
		error = image.load_jpg_from_buffer(bytes)
	elif bytes[0] == 0x89 and bytes[1] == 0x50:
		error = image.load_png_from_buffer(bytes)
	elif bytes.slice(8, 12).get_string_from_ascii() == "WEBP":
		error = image.load_webp_from_buffer(bytes)
	if error != OK or image.is_empty():
		return null
	var largest: int = maxi(image.get_width(), image.get_height())
	if largest > 1600:
		image.resize(maxi(1, image.get_width() * 1600 / largest), maxi(1, image.get_height() * 1600 / largest), Image.INTERPOLATE_BILINEAR)
	if image.detect_alpha() != Image.ALPHA_NONE:
		var paper: Image = Image.create_empty(image.get_width(), image.get_height(), false, Image.FORMAT_RGBA8)
		paper.fill(Color.WHITE)
		image.convert(Image.FORMAT_RGBA8)
		paper.blend_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i.ZERO)
		image = paper
	image.convert(Image.FORMAT_RGB8)
	match get_orientation(bytes):
		3:
			image.rotate_180()
		6:
			image.rotate_90(CLOCKWISE)
		8:
			image.rotate_90(COUNTERCLOCKWISE)
	return image


## How the phone was held, which cameras write inside the file instead of turning the picture. 1 is upright.
static func get_orientation(bytes: PackedByteArray) -> int:
	if bytes.size() < 4 or bytes[0] != 0xFF or bytes[1] != 0xD8:
		return 1
	var at: int = 2
	while at + 4 < bytes.size() and bytes[at] == 0xFF and bytes[at + 1] != 0xDA:
		var length: int = bytes[at + 2] << 8 | bytes[at + 3]
		if bytes[at + 1] == 0xE1 and bytes.slice(at + 4, at + 8).get_string_from_ascii() == "Exif":
			return _read_orientation(bytes.slice(at + 10, mini(at + 2 + length, bytes.size())))
		at += 2 + maxi(2, length)
	return 1


static func _read_orientation(exif: PackedByteArray) -> int:
	if exif.size() < 14:
		return 1
	var is_little: bool = exif[0] == 0x49
	var number: Callable = func(from: int, count: int) -> int:
		var result: int = 0
		for index: int in count:
			result = result << 8 | exif[from + (count - 1 - index if is_little else index)]
		return result
	var start: int = number.call(4, 4)
	if start + 2 > exif.size():
		return 1
	for index: int in number.call(start, 2):
		var entry: int = start + 2 + index * 12
		if entry + 12 > exif.size():
			break
		if number.call(entry, 2) == 0x0112:
			return number.call(entry + 8, 2)
	return 1


static func _path(id: String) -> String:
	return FOLDER.path_join(id + ".jpg")
