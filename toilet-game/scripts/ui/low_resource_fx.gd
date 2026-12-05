class_name LowResourceFx
extends Control

const VIGNETTE_SHADER := preload("res://shaders/danger_vignette.gdshader")
const WARN_RATIO := 0.30
const CRIT_RATIO := 0.15
const CRIT_UNITS := 5
const DROP_FILL := Color(0.46, 0.80, 0.98, 0.92)
const DROP_OUTLINE := Color(0.16, 0.38, 0.56, 0.85)
const DROP_HIGHLIGHT := Color(0.92, 0.98, 1.0, 0.90)

var _player: Node3D
var _camera: Camera3D
var _vignette_rect: ColorRect
var _shader_mat: ShaderMaterial
var _sweat_canvas: Control
var _drops: Array[Dictionary] = []
var _target_intensity := 0.0
var _current_intensity := 0.0
var _urgency := 0.0
var _suppressed := false


func configure(player_node: Node3D, map_camera: Camera3D) -> void:
	_player = player_node
	_camera = map_camera


func _ready() -> void:
	name = "LowResourceFx"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_shader_mat = ShaderMaterial.new()
	_shader_mat.shader = VIGNETTE_SHADER
	_shader_mat.set_shader_parameter("intensity", 0.0)
	_shader_mat.set_shader_parameter("pulse_speed", 4.2)

	_vignette_rect = ColorRect.new()
	_vignette_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vignette_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette_rect.material = _shader_mat
	_vignette_rect.hide()
	add_child(_vignette_rect)

	_sweat_canvas = Control.new()
	_sweat_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sweat_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sweat_canvas.draw.connect(_draw_sweat_drops)
	add_child(_sweat_canvas)

	set_process(false)


func update_levels(time_left: int, time_max: int, stamina_left: int, stamina_max: int, is_round_over: bool) -> void:
	if is_round_over or time_max <= 0 or stamina_max <= 0:
		_urgency = 0.0
		_target_intensity = 0.0
		_ensure_processing()
		return

	var t_ratio := float(maxi(0, time_left)) / float(maxi(1, time_max))
	var s_ratio := float(maxi(0, stamina_left)) / float(maxi(1, stamina_max))
	var min_ratio := minf(t_ratio, s_ratio)
	var is_crit := min_ratio <= CRIT_RATIO or time_left <= CRIT_UNITS or stamina_left <= CRIT_UNITS

	if is_crit:
		var unit_factor := 1.0 - clampf(float(mini(time_left, stamina_left)) / float(CRIT_UNITS + 1), 0.0, 1.0)
		var ratio_factor := 1.0 - clampf(min_ratio / CRIT_RATIO, 0.0, 1.0)
		_urgency = clampf(maxf(unit_factor, ratio_factor), 0.25, 1.0)
		_target_intensity = lerpf(0.52, 0.95, _urgency)
		_shader_mat.set_shader_parameter("tint_color", Color(0.82, 0.12, 0.10, 1.0))
		_shader_mat.set_shader_parameter("pulse_speed", lerpf(5.2, 8.6, _urgency))
	elif min_ratio < WARN_RATIO:
		var warn_t := 1.0 - clampf((min_ratio - CRIT_RATIO) / (WARN_RATIO - CRIT_RATIO), 0.0, 1.0)
		_urgency = warn_t * 0.22
		_target_intensity = lerpf(0.14, 0.34, warn_t)
		_shader_mat.set_shader_parameter("tint_color", Color(0.86, 0.36, 0.10, 1.0))
		_shader_mat.set_shader_parameter("pulse_speed", 3.4)
	else:
		_urgency = 0.0
		_target_intensity = 0.0

	_ensure_processing()


func set_suppressed(suppressed: bool) -> void:
	_suppressed = suppressed
	_ensure_processing()


func clear_all() -> void:
	_urgency = 0.0
	_target_intensity = 0.0
	_current_intensity = 0.0
	_drops.clear()
	if _shader_mat != null:
		_shader_mat.set_shader_parameter("intensity", 0.0)
	if _vignette_rect != null:
		_vignette_rect.hide()
	if _sweat_canvas != null:
		_sweat_canvas.queue_redraw()
	set_process(false)


func spawn_sweat_burst(extra_intense := false) -> void:
	if _player == null or _camera == null or _suppressed:
		return
	var world_head := _player.global_position + Vector3.UP * 2.85
	if _camera.is_position_behind(world_head):
		return
	var center_2d := _camera.unproject_position(world_head)
	var count := 3 if extra_intense else 2
	for i in range(count):
		var side := -1.0 if i % 2 == 0 else 1.0
		var vx := side * randf_range(34.0, 68.0)
		var vy := randf_range(-95.0, -52.0)
		_drops.append({
			"pos": center_2d + Vector2(side * randf_range(10.0, 20.0), randf_range(-10.0, 4.0)),
			"vel": Vector2(vx, vy),
			"size": randf_range(6.5, 9.0) if extra_intense else randf_range(5.5, 7.5),
			"age": 0.0,
			"life": randf_range(0.42, 0.58),
		})
	_ensure_processing()


func _ensure_processing() -> void:
	var goal := 0.0 if _suppressed else _target_intensity
	var need_proc := absf(_current_intensity - goal) > 0.005 or goal > 0.005 or not _drops.is_empty()
	if need_proc:
		set_process(true)


func _process(delta: float) -> void:
	var goal := 0.0 if _suppressed else _target_intensity
	_current_intensity = move_toward(_current_intensity, goal, delta * 2.4)
	if _current_intensity > 0.004:
		_vignette_rect.show()
		_shader_mat.set_shader_parameter("intensity", _current_intensity)
	else:
		_vignette_rect.hide()

	if not _drops.is_empty():
		var any_alive := false
		for item in _drops:
			var age := float(item["age"]) + delta
			item["age"] = age
			if age < float(item["life"]):
				any_alive = true
				var vel := item["vel"] as Vector2
				vel.y += 320.0 * delta
				item["vel"] = vel
				item["pos"] = (item["pos"] as Vector2) + vel * delta
		if not any_alive:
			_drops.clear()
		_sweat_canvas.queue_redraw()

	if _current_intensity <= 0.004 and goal <= 0.004 and _drops.is_empty():
		set_process(false)


func _draw_sweat_drops() -> void:
	for item in _drops:
		var age := float(item["age"])
		var life := float(item["life"])
		if age >= life:
			continue
		var alpha := clampf(1.0 - maxf(0.0, (age - life * 0.45) / (life * 0.55)), 0.0, 1.0)
		var pos := item["pos"] as Vector2
		var vel := item["vel"] as Vector2
		var r := float(item["size"])
		var dir := vel.normalized() if vel.length_squared() > 1.0 else Vector2.DOWN
		var tip := pos - dir * (r * 1.45)
		var perp := Vector2(-dir.y, dir.x)

		var outline_pts := _make_teardrop_polygon(pos, tip, perp, r + 1.3)
		var fill_pts := _make_teardrop_polygon(pos, tip, perp, r)
		var out_col := Color(DROP_OUTLINE.r, DROP_OUTLINE.g, DROP_OUTLINE.b, DROP_OUTLINE.a * alpha)
		var fill_col := Color(DROP_FILL.r, DROP_FILL.g, DROP_FILL.b, DROP_FILL.a * alpha)
		var hi_col := Color(DROP_HIGHLIGHT.r, DROP_HIGHLIGHT.g, DROP_HIGHLIGHT.b, DROP_HIGHLIGHT.a * alpha)
		_sweat_canvas.draw_colored_polygon(outline_pts, out_col)
		_sweat_canvas.draw_colored_polygon(fill_pts, fill_col)
		_sweat_canvas.draw_circle(pos - perp * (r * 0.25) - dir * (r * 0.15), maxf(1.2, r * 0.24), hi_col)


static func _make_teardrop_polygon(bulb: Vector2, tip: Vector2, perp: Vector2, radius: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.append(tip)
	var forward := (bulb - tip).normalized()
	for step in range(-4, 5):
		var ang := float(step) / 4.0 * (PI * 0.58)
		var dir := forward * cos(ang) + perp * sin(ang)
		pts.append(bulb + dir * radius)
	return pts
