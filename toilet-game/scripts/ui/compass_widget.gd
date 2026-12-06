class_name CompassWidget
extends Control

signal reset_requested

const BG_NORMAL := Color("fbf8f2")
const BG_HOVER := Color("fcf2d6")
const BG_PRESSED := Color("ede6d8")
const BORDER_NORMAL := Color("e4dcce")
const BORDER_HOVER := Color("e8a859")
const SHADOW_COLOR := Color(0.22, 0.17, 0.12, 0.16)
const INK := Color("3b2f25")
const MUTED := Color("9c8d7c")
const UP_NEEDLE := Color("e05a3a")
const SOUTH_NEEDLE := Color("cfc4b2")
const HOVER_TIPS := preload("res://scripts/ui/hover_tips.gd")

@export var camera: Camera3D
@export var camera_framer: CameraFramer

var _up_angle := -PI * 0.5
var _hovered := false
var _pressed := false


func _ready() -> void:
	position = Vector2(16.0, 16.0)
	custom_minimum_size = Vector2(60.0, 60.0)
	size = Vector2(60.0, 60.0)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	HOVER_TIPS.set_tip(self, "Red needle points toward moveUp()\nClick (or press Home) to reset camera")
	mouse_entered.connect(func() -> void:
		_hovered = true
		queue_redraw()
	)
	mouse_exited.connect(func() -> void:
		_hovered = false
		_pressed = false
		queue_redraw()
	)
	if camera_framer != null:
		camera_framer.camera_framed.connect(update_from_camera)
		reset_requested.connect(camera_framer.reset_view)
		if OS.has_feature("web") and DisplayServer.is_touchscreen_available():
			_add_touch_rotation_buttons()
	call_deferred("update_from_camera")


func _add_touch_rotation_buttons() -> void:
	for direction in [-1, 1]:
		var button := Button.new()
		button.icon = IconFactory.create_icon("rotate_left" if direction < 0 else "rotate_right", 23, INK)
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.tooltip_text = "Rotate map 45°"
		button.position = position + Vector2(66.0 if direction < 0 else 114.0, 8.0)
		button.custom_minimum_size = Vector2(44.0, 44.0)
		button.size = button.custom_minimum_size
		button.mouse_filter = Control.MOUSE_FILTER_STOP
		button.pressed.connect(camera_framer.rotate_left if direction < 0 else camera_framer.rotate_right)
		get_parent().add_child(button)


func update_from_camera() -> void:
	if camera == null:
		return
	var origin_3d := camera_framer.get_focus_world_point() if camera_framer != null else Vector3(24.01873, 2.0, 18.048714)
	var p0 := camera.unproject_position(origin_3d)
	var p_up := camera.unproject_position(origin_3d + Vector3(0.0, 0.0, -4.0))
	var delta := p_up - p0
	if delta.length_squared() > 0.0001:
		_up_angle = delta.angle()
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var btn := event as InputEventMouseButton
		if btn.button_index == MOUSE_BUTTON_LEFT:
			if btn.pressed:
				_pressed = true
				queue_redraw()
			else:
				var should_trigger := _pressed and Rect2(Vector2.ZERO, size).has_point(btn.position)
				_pressed = false
				queue_redraw()
				if should_trigger:
					reset_requested.emit()
			accept_event()


func _draw() -> void:
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.5 - 3.0

	draw_circle(center + Vector2(0.0, 2.0), radius + 0.5, SHADOW_COLOR)
	var fill := BG_PRESSED if _pressed else (BG_HOVER if _hovered else BG_NORMAL)
	var border := BORDER_HOVER if _hovered else BORDER_NORMAL
	draw_circle(center, radius, fill)
	draw_arc(center, radius, 0.0, TAU, 48, border, 1.6, true)

	for step in range(4):
		var tick_angle := _up_angle + float(step) * PI * 0.5
		var dir := Vector2.from_angle(tick_angle)
		var inner := radius - (7.0 if step == 0 else 5.0)
		var tick_color := UP_NEEDLE if step == 0 else MUTED
		var tick_width := 2.2 if step == 0 else 1.4
		draw_line(center + dir * inner, center + dir * (radius - 2.2), tick_color, tick_width, true)

	var forward := Vector2.from_angle(_up_angle)
	var perp := Vector2(-forward.y, forward.x)
	var tip_len := radius - 9.0
	var tail_len := radius - 11.0
	var half_w := 4.4

	var north_poly := PackedVector2Array([
		center + forward * tip_len,
		center + perp * half_w,
		center - perp * half_w,
	])
	var south_poly := PackedVector2Array([
		center - forward * tail_len,
		center - perp * half_w,
		center + perp * half_w,
	])
	draw_colored_polygon(south_poly, SOUTH_NEEDLE)
	draw_colored_polygon(north_poly, UP_NEEDLE)
	draw_circle(center, 3.0, INK)

	var font := get_theme_default_font()
	if font != null:
		var label_pos := center + forward * (radius - 5.5)
		var label_str := "U"
		var font_size := 10
		var str_size := font.get_string_size(label_str, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
		var draw_pos := label_pos - Vector2(str_size.x * 0.5, -str_size.y * 0.32)
		draw_string_outline(font, draw_pos, label_str, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 3, fill)
		draw_string(font, draw_pos, label_str, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, UP_NEEDLE)
