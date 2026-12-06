extends Node

const SIZE := 32
const SCALE := 2
const OUTLINE := Color("263b2b")
const FILL := Color("fffaf0")


func _ready() -> void:
	Input.set_custom_mouse_cursor(_make_arrow(), Input.CURSOR_ARROW, Vector2(2, 2))
	Input.set_custom_mouse_cursor(_make_hand(), Input.CURSOR_POINTING_HAND, Vector2(11, 3))
	Input.set_custom_mouse_cursor(_make_ibeam(), Input.CURSOR_IBEAM, Vector2(16, 16))


func _new_image() -> Image:
	var image := Image.create_empty(SIZE * SCALE, SIZE * SCALE, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	return image


func _texture(image: Image) -> ImageTexture:
	image.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(image)


func _make_arrow() -> ImageTexture:
	var image := _new_image()
	_fill_polygon(image, PackedVector2Array([Vector2(2, 1), Vector2(2, 27), Vector2(8, 21), Vector2(13, 31), Vector2(18, 29), Vector2(13, 19), Vector2(23, 18)]), OUTLINE)
	_fill_polygon(image, PackedVector2Array([Vector2(5, 5), Vector2(5, 22), Vector2(9, 17), Vector2(14, 27), Vector2(15, 26), Vector2(10, 16), Vector2(18, 15)]), FILL)
	return _texture(image)


func _make_hand() -> ImageTexture:
	var image := _new_image()
	_fill_polygon(image, PackedVector2Array([Vector2(6, 16), Vector2(9, 18), Vector2(9, 5), Vector2(11, 2), Vector2(14, 3), Vector2(16, 6), Vector2(16, 15), Vector2(19, 14), Vector2(22, 16), Vector2(25, 16), Vector2(28, 19), Vector2(29, 23), Vector2(26, 30), Vector2(12, 30), Vector2(8, 27), Vector2(3, 20), Vector2(3, 17)]), OUTLINE)
	_fill_polygon(image, PackedVector2Array([Vector2(6, 18), Vector2(11, 23), Vector2(11, 5), Vector2(12, 4), Vector2(14, 6), Vector2(14, 19), Vector2(17, 17), Vector2(19, 17), Vector2(20, 20), Vector2(22, 18), Vector2(24, 19), Vector2(25, 21), Vector2(27, 21), Vector2(27, 24), Vector2(25, 28), Vector2(13, 28), Vector2(10, 25), Vector2(5, 19)]), FILL)
	return _texture(image)


func _make_ibeam() -> ImageTexture:
	var image := _new_image()
	_fill_rect(image, Rect2i(8, 2, 16, 5), FILL)
	_fill_rect(image, Rect2i(13, 3, 6, 27), FILL)
	_fill_rect(image, Rect2i(8, 25, 16, 5), FILL)
	_fill_rect(image, Rect2i(10, 4, 12, 2), OUTLINE)
	_fill_rect(image, Rect2i(15, 5, 2, 23), OUTLINE)
	_fill_rect(image, Rect2i(10, 26, 12, 2), OUTLINE)
	return _texture(image)


func _fill_rect(image: Image, rect: Rect2i, color: Color) -> void:
	image.fill_rect(Rect2i(rect.position * SCALE, rect.size * SCALE), color)


func _fill_polygon(image: Image, points: PackedVector2Array, color: Color) -> void:
	var scaled := PackedVector2Array()
	for point in points:
		scaled.append(point * SCALE)
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), scaled):
				image.set_pixel(x, y, color)
