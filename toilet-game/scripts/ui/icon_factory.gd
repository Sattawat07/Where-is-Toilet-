class_name IconFactory
extends RefCounted


static func create_icon(kind: String, icon_size: int, color: Color) -> ImageTexture:
	var oversample := 2
	var s := icon_size * oversample
	var img := Image.create_empty(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	match kind:
		"chevron_left":
			_fill_triangle(img, Vector2(s * 0.22, s * 0.50), Vector2(s * 0.76, s * 0.16), Vector2(s * 0.76, s * 0.84), color)
		"chevron_right":
			_fill_triangle(img, Vector2(s * 0.78, s * 0.50), Vector2(s * 0.24, s * 0.16), Vector2(s * 0.24, s * 0.84), color)
		"play":
			_fill_triangle(img, Vector2(s * 0.30, s * 0.18), Vector2(s * 0.30, s * 0.82), Vector2(s * 0.82, s * 0.50), color)
		"exec_arrow":
			_fill_triangle(img, Vector2(s * 0.22, s * 0.18), Vector2(s * 0.22, s * 0.82), Vector2(s * 0.84, s * 0.50), color)
		"step_back":
			_fill_rect(img, int(s * 0.18), int(s * 0.22), int(s * 0.30), int(s * 0.78), color)
			_fill_triangle(img, Vector2(s * 0.78, s * 0.22), Vector2(s * 0.78, s * 0.78), Vector2(s * 0.34, s * 0.50), color)
		"step":
			_fill_triangle(img, Vector2(s * 0.22, s * 0.22), Vector2(s * 0.22, s * 0.78), Vector2(s * 0.66, s * 0.50), color)
			_fill_rect(img, int(s * 0.70), int(s * 0.22), int(s * 0.82), int(s * 0.78), color)
		"stop":
			_fill_rect(img, int(s * 0.24), int(s * 0.24), int(s * 0.76), int(s * 0.76), color)
		"reset":
			_fill_ring_arc(img, Vector2(s * 0.50, s * 0.52), s * 0.21, s * 0.32, deg_to_rad(-55.0), deg_to_rad(235.0), color)
			_fill_triangle(img, Vector2(s * 0.50, s * 0.10), Vector2(s * 0.50, s * 0.40), Vector2(s * 0.78, s * 0.25), color)
		"rotate_left", "rotate_right":
			_fill_ring_arc(img, Vector2(s * 0.50, s * 0.52), s * 0.24, s * 0.34, deg_to_rad(-115.0), deg_to_rad(155.0), color)
			if kind == "rotate_left":
				_fill_triangle(img, Vector2(s * 0.12, s * 0.35), Vector2(s * 0.43, s * 0.35), Vector2(s * 0.29, s * 0.64), color)
			else:
				_fill_triangle(img, Vector2(s * 0.88, s * 0.35), Vector2(s * 0.57, s * 0.35), Vector2(s * 0.71, s * 0.64), color)
		"gear":
			_fill_gear(img, Vector2(s * 0.50, s * 0.50), s * 0.15, s * 0.31, s * 0.42, 8, color)
		"clock":
			_fill_ring_arc(img, Vector2(s * 0.50, s * 0.54), s * 0.30, s * 0.41, 0.0, TAU - 0.001, color)
			_fill_rect(img, int(s * 0.40), int(s * 0.08), int(s * 0.60), int(s * 0.16), color)
			_fill_rect(img, int(s * 0.46), int(s * 0.30), int(s * 0.54), int(s * 0.56), color)
			_fill_rect(img, int(s * 0.48), int(s * 0.50), int(s * 0.69), int(s * 0.58), color)
		"bolt":
			_fill_triangle(img, Vector2(s * 0.58, s * 0.08), Vector2(s * 0.22, s * 0.54), Vector2(s * 0.52, s * 0.54), color)
			_fill_triangle(img, Vector2(s * 0.42, s * 0.92), Vector2(s * 0.78, s * 0.44), Vector2(s * 0.48, s * 0.44), color)
		"home":
			_fill_triangle(img, Vector2(s * 0.50, s * 0.14), Vector2(s * 0.12, s * 0.50), Vector2(s * 0.88, s * 0.50), color)
			_fill_rect(img, int(s * 0.24), int(s * 0.48), int(s * 0.42), int(s * 0.86), color)
			_fill_rect(img, int(s * 0.58), int(s * 0.48), int(s * 0.76), int(s * 0.86), color)
			_fill_rect(img, int(s * 0.24), int(s * 0.48), int(s * 0.76), int(s * 0.64), color)
		"next":
			_fill_triangle(img, Vector2(s * 0.26, s * 0.18), Vector2(s * 0.26, s * 0.82), Vector2(s * 0.78, s * 0.50), color)
		"star_filled":
			_fill_star(img, Vector2(s * 0.50, s * 0.52), s * 0.42, s * 0.18, color)
		"star_empty":
			_fill_star_outline(img, Vector2(s * 0.50, s * 0.52), s * 0.42, s * 0.18, s * 0.29, s * 0.11, color)
		"bulb":
			_fill_ring_arc(img, Vector2(s * 0.50, s * 0.39), 0.0, s * 0.29, 0.0, TAU - 0.001, color)
			_fill_rect(img, int(s * 0.36), int(s * 0.56), int(s * 0.64), int(s * 0.73), color)
			_fill_rect(img, int(s * 0.38), int(s * 0.77), int(s * 0.62), int(s * 0.84), color)
			_fill_rect(img, int(s * 0.42), int(s * 0.87), int(s * 0.58), int(s * 0.93), color)
	img.resize(icon_size, icon_size, Image.INTERPOLATE_BILINEAR)
	return ImageTexture.create_from_image(img)


static func _fill_rect(img: Image, x0: int, y0: int, x1: int, y1: int, color: Color) -> void:
	for py in range(maxi(0, y0), mini(img.get_height(), y1)):
		for px in range(maxi(0, x0), mini(img.get_width(), x1)):
			img.set_pixel(px, py, color)


static func _fill_triangle(img: Image, a: Vector2, b: Vector2, c: Vector2, color: Color) -> void:
	var min_x := maxi(0, floori(minf(a.x, minf(b.x, c.x))))
	var max_x := mini(img.get_width() - 1, ceili(maxf(a.x, maxf(b.x, c.x))))
	var min_y := maxi(0, floori(minf(a.y, minf(b.y, c.y))))
	var max_y := mini(img.get_height() - 1, ceili(maxf(a.y, maxf(b.y, c.y))))
	for py in range(min_y, max_y + 1):
		for px in range(min_x, max_x + 1):
			if Geometry2D.point_is_inside_triangle(Vector2(px + 0.5, py + 0.5), a, b, c):
				img.set_pixel(px, py, color)


static func _fill_ring_arc(
	img: Image,
	center: Vector2,
	inner_r: float,
	outer_r: float,
	start_rad: float,
	end_rad: float,
	color: Color
) -> void:
	var span := TAU if end_rad - start_rad >= TAU - 0.01 else wrapf(end_rad - start_rad, 0.0, TAU)
	for py in range(img.get_height()):
		for px in range(img.get_width()):
			var rel := Vector2(px + 0.5, py + 0.5) - center
			var dist := rel.length()
			if dist < inner_r or dist > outer_r:
				continue
			var ang := wrapf(rel.angle() - start_rad, 0.0, TAU)
			if ang <= span:
				img.set_pixel(px, py, color)


static func _fill_gear(
	img: Image,
	center: Vector2,
	hole_r: float,
	body_r: float,
	tooth_r: float,
	teeth: int,
	color: Color
) -> void:
	var step_ang := TAU / float(teeth)
	var half_tooth := step_ang * 0.24
	for py in range(img.get_height()):
		for px in range(img.get_width()):
			var rel := Vector2(px + 0.5, py + 0.5) - center
			var dist := rel.length()
			if dist < hole_r or dist > tooth_r:
				continue
			if dist <= body_r:
				img.set_pixel(px, py, color)
				continue
			var wrapped := fposmod(rel.angle() + half_tooth, step_ang) - half_tooth
			if absf(wrapped) <= half_tooth:
				img.set_pixel(px, py, color)


static func _star_polygon(center: Vector2, outer_r: float, inner_r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(10):
		var rad := -PI * 0.5 + float(i) * PI * 0.2
		var r := outer_r if i % 2 == 0 else inner_r
		pts.append(center + Vector2(cos(rad), sin(rad)) * r)
	return pts


static func _fill_star(img: Image, center: Vector2, outer_r: float, inner_r: float, color: Color) -> void:
	var poly := _star_polygon(center, outer_r, inner_r)
	for py in range(img.get_height()):
		for px in range(img.get_width()):
			if Geometry2D.is_point_in_polygon(Vector2(px + 0.5, py + 0.5), poly):
				img.set_pixel(px, py, color)


static func _fill_star_outline(
	img: Image,
	center: Vector2,
	outer_r: float,
	inner_r: float,
	cut_outer_r: float,
	cut_inner_r: float,
	color: Color
) -> void:
	var outer_poly := _star_polygon(center, outer_r, inner_r)
	var inner_poly := _star_polygon(center, cut_outer_r, cut_inner_r)
	for py in range(img.get_height()):
		for px in range(img.get_width()):
			var pt := Vector2(px + 0.5, py + 0.5)
			if Geometry2D.is_point_in_polygon(pt, outer_poly) and not Geometry2D.is_point_in_polygon(pt, inner_poly):
				img.set_pixel(px, py, color)
