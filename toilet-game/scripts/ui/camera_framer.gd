class_name CameraFramer
extends Node

signal camera_framed
signal quick_right_clicked

const DEFAULT_PIVOT := Vector3(24.01873, 6.0, 18.048714)
const ORBIT_DISTANCE := 73.24646
const DEFAULT_PITCH_DEG := 35.0
const MIN_PITCH_DEG := 25.0
const MAX_PITCH_DEG := 75.0
const MIN_ZOOM := 0.45
const MAX_ZOOM := 1.45
const ZOOM_STEP := 0.10
const ORBIT_SENSITIVITY := 0.0065
const KEY_ROTATE_RAD := PI * 0.25
const DRAG_THRESHOLD_PX := 5.0
const MAX_PAN_X := 22.0
const MAX_PAN_Z := 18.0
const SMOOTH_SPEED := 14.0

const COLLAPSED_SIZE := 59.0
const MIN_OPEN_SIZE := 69.0
const MAP_WORLD_SPAN := 53.0

@export var camera: Camera3D
@export var panel: GamePanel
@export var touch_blocker: TutorialOverlayUI

var _right_strip := 0.0
var _collapsed := false
var _input_blocked := false
var _pivot := DEFAULT_PIVOT
var _world_span := MAP_WORLD_SPAN
var _collapsed_size := COLLAPSED_SIZE
var _min_open_size := MIN_OPEN_SIZE

var _yaw := 0.0
var _target_yaw := 0.0
var _pitch := deg_to_rad(DEFAULT_PITCH_DEG)
var _target_pitch := deg_to_rad(DEFAULT_PITCH_DEG)
var _zoom := 1.0
var _target_zoom := 1.0
var _pan := Vector3.ZERO
var _target_pan := Vector3.ZERO
var _panel_ratio := 1.0
var _target_panel_ratio := 1.0

var _drag_button: MouseButton = MOUSE_BUTTON_NONE
var _drag_start := Vector2.ZERO
var _drag_active := false
var _pan_mode := false
var _touch_points: Dictionary = {}
var _touch_gesture_active := false
var _touch_start := Vector2.ZERO
var _single_touch_blocked := false
var _touch_center := Vector2.ZERO
var _touch_distance := 0.0


func _ready() -> void:
	_apply_transform()


func is_dragging_camera() -> bool:
	return _drag_active or _touch_gesture_active


func suppress_single_touch() -> void:
	# A long press has claimed this touch for tile selection.
	if _touch_points.size() == 1:
		_single_touch_blocked = true
		_touch_gesture_active = false


func set_input_blocked(blocked: bool) -> void:
	_input_blocked = blocked
	if blocked:
		_cancel_drag()
		_touch_points.clear()
		_touch_gesture_active = false
		_single_touch_blocked = false


func apply_frame(right_strip: float, collapsed: bool, animated: bool) -> void:
	_right_strip = right_strip
	_collapsed = collapsed
	_target_panel_ratio = 0.0 if collapsed else 1.0
	if not animated:
		_panel_ratio = _target_panel_ratio
		_apply_transform()


func reset_view() -> void:
	_target_yaw = 0.0
	_yaw = wrapf(_yaw, -PI, PI)
	_target_pitch = deg_to_rad(DEFAULT_PITCH_DEG)
	_target_zoom = 1.0
	_target_pan = Vector3.ZERO


func rotate_left() -> void:
	_target_yaw -= KEY_ROTATE_RAD


func rotate_right() -> void:
	_target_yaw += KEY_ROTATE_RAD


func get_focus_world_point() -> Vector3:
	return _pivot + _pan


func set_custom_framing(pivot: Vector3, world_span: float, collapsed_size: float, min_open_size: float) -> void:
	_pivot = pivot
	_world_span = world_span
	_collapsed_size = collapsed_size
	_min_open_size = min_open_size
	_target_pan = Vector3.ZERO
	_pan = Vector3.ZERO
	_apply_transform()


func _process(delta: float) -> void:
	if camera == null:
		return
	var blend := clampf(delta * SMOOTH_SPEED, 0.0, 1.0)
	var changed := false
	if not is_equal_approx(_yaw, _target_yaw):
		_yaw = lerpf(_yaw, _target_yaw, blend)
		if absf(_yaw - _target_yaw) < 0.0004:
			_yaw = _target_yaw
		changed = true
	if not is_equal_approx(_pitch, _target_pitch):
		_pitch = lerpf(_pitch, _target_pitch, blend)
		if absf(_pitch - _target_pitch) < 0.0004:
			_pitch = _target_pitch
		changed = true
	if not is_equal_approx(_zoom, _target_zoom):
		_zoom = lerpf(_zoom, _target_zoom, blend)
		if absf(_zoom - _target_zoom) < 0.0004:
			_zoom = _target_zoom
		changed = true
	if _pan.distance_squared_to(_target_pan) > 0.00001:
		_pan = _pan.lerp(_target_pan, blend)
		if _pan.distance_to(_target_pan) < 0.002:
			_pan = _target_pan
		changed = true
	if not is_equal_approx(_panel_ratio, _target_panel_ratio):
		_panel_ratio = lerpf(_panel_ratio, _target_panel_ratio, clampf(delta * 12.0, 0.0, 1.0))
		if absf(_panel_ratio - _target_panel_ratio) < 0.002:
			_panel_ratio = _target_panel_ratio
		changed = true
	if changed:
		_apply_transform()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		_handle_touch(event)
		return
	if _touch_gesture_active:
		return
	if _drag_button == MOUSE_BUTTON_NONE:
		return
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if not _drag_active and motion.position.distance_to(_drag_start) > DRAG_THRESHOLD_PX:
			_drag_active = true
		if _drag_active:
			if _pan_mode:
				_pan_by_pixels(motion.relative)
			else:
				_orbit_by_pixels(motion.relative)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var btn := event as InputEventMouseButton
		if btn.button_index == _drag_button and not btn.pressed:
			var was_right_click := _drag_button == MOUSE_BUTTON_RIGHT and not _drag_active
			_cancel_drag()
			if was_right_click:
				quick_right_clicked.emit()
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if camera == null:
		return
	if event is InputEventMouseButton:
		var mouse_btn := event as InputEventMouseButton
		if _touch_gesture_active:
			return
		if _is_over_panel(mouse_btn.position):
			return
		if mouse_btn.pressed:
			if mouse_btn.button_index == MOUSE_BUTTON_WHEEL_UP:
				_zoom_by(-ZOOM_STEP)
				get_viewport().set_input_as_handled()
			elif mouse_btn.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_zoom_by(ZOOM_STEP)
				get_viewport().set_input_as_handled()
			elif mouse_btn.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
				get_viewport().gui_release_focus()
				_drag_button = mouse_btn.button_index
				_drag_start = mouse_btn.position
				_drag_active = false
				_pan_mode = mouse_btn.shift_pressed
				get_viewport().set_input_as_handled()
	elif event is InputEventKey and not _input_blocked:
		var key_event := event as InputEventKey
		if not key_event.pressed or key_event.echo:
			return
		var key: Key = key_event.keycode
		if key == KEY_NONE:
			key = DisplayServer.keyboard_get_keycode_from_physical(key_event.physical_keycode)
		if key == KEY_Q:
			rotate_left()
			get_viewport().set_input_as_handled()
		elif key == KEY_E:
			rotate_right()
			get_viewport().set_input_as_handled()
		elif key == KEY_HOME:
			reset_view()
			get_viewport().set_input_as_handled()


func _orbit_by_pixels(delta_px: Vector2) -> void:
	_target_yaw -= delta_px.x * ORBIT_SENSITIVITY
	var min_rad := deg_to_rad(MIN_PITCH_DEG)
	var max_rad := deg_to_rad(MAX_PITCH_DEG)
	_target_pitch = clampf(_target_pitch + delta_px.y * ORBIT_SENSITIVITY, min_rad, max_rad)


func _pan_by_pixels(delta_px: Vector2) -> void:
	var viewport_size := camera.get_viewport().get_visible_rect().size
	if viewport_size.x <= 0.0:
		return
	var units_per_px := camera.size / viewport_size.x
	var right_flat := Vector3(cos(_yaw), 0.0, -sin(_yaw))
	var back_flat := Vector3(sin(_yaw), 0.0, cos(_yaw))
	var pitch_scale := 1.0 / maxf(0.35, sin(_pitch))
	var world_delta := (-right_flat * delta_px.x + -back_flat * (delta_px.y * pitch_scale)) * units_per_px
	_target_pan.x = clampf(_target_pan.x + world_delta.x, -MAX_PAN_X, MAX_PAN_X)
	_target_pan.z = clampf(_target_pan.z + world_delta.z, -MAX_PAN_Z, MAX_PAN_Z)


func _zoom_by(step_delta: float) -> void:
	_target_zoom = clampf(_target_zoom + step_delta, MIN_ZOOM, MAX_ZOOM)


func _apply_transform() -> void:
	if camera == null:
		return
	var viewport_size := camera.get_viewport().get_visible_rect().size
	var vw := maxf(1.0, viewport_size.x)
	var active_strip := _right_strip * _panel_ratio
	var map_width := maxf(1.0, vw - active_strip)
	var open_base_size := maxf(_min_open_size, _world_span * vw / map_width)
	var base_size := lerpf(_collapsed_size, open_base_size, _panel_ratio)
	var effective_size := base_size * _zoom

	var cam_basis := Basis.from_euler(Vector3(-_pitch, _yaw, 0.0), EULER_ORDER_YXZ)
	var focus := _pivot + _pan
	var orbit_offset := cam_basis.z * ORBIT_DISTANCE
	var panel_shift := cam_basis.x * (active_strip * 0.5 * effective_size / vw)

	camera.global_transform = Transform3D(cam_basis, focus + orbit_offset + panel_shift)
	camera.size = effective_size
	camera_framed.emit()


func _is_over_panel(screen_point: Vector2) -> bool:
	return (panel != null and panel.is_pointer_over_panel(screen_point)) or (touch_blocker != null and touch_blocker.is_blocking_point(screen_point))


func _handle_touch(event: InputEvent) -> void:
	if camera == null or _input_blocked:
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if _is_over_panel(touch.position):
				return
			_touch_points[touch.index] = touch.position
			if _touch_points.size() == 1:
				_touch_start = touch.position
				_single_touch_blocked = false
		else:
			_touch_points.erase(touch.index)
		if _touch_points.size() >= 2:
			_begin_touch_gesture()
		else:
			_touch_gesture_active = false
			if not touch.pressed:
				_single_touch_blocked = _touch_points.size() == 1
		return
	if event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if not _touch_points.has(drag.index):
			return
		var previous_position := _touch_points[drag.index] as Vector2
		_touch_points[drag.index] = drag.position
		if _touch_points.size() == 1:
			if _single_touch_blocked:
				return
			if not _touch_gesture_active and drag.position.distance_to(_touch_start) > DRAG_THRESHOLD_PX:
				_touch_gesture_active = true
			if _touch_gesture_active:
				_orbit_by_pixels(drag.position - previous_position)
				get_viewport().set_input_as_handled()
			return
		var points := _touch_pair()
		var center := (points[0] + points[1]) * 0.5
		var separation := points[1] - points[0]
		var distance := maxf(1.0, separation.length())
		if _touch_gesture_active:
			_pan_by_pixels(center - _touch_center)
			_target_zoom = clampf(_target_zoom * _touch_distance / distance, MIN_ZOOM, MAX_ZOOM)
		_touch_center = center
		_touch_distance = distance
		_touch_gesture_active = true
		get_viewport().set_input_as_handled()


func _begin_touch_gesture() -> void:
	var points := _touch_pair()
	_touch_center = (points[0] + points[1]) * 0.5
	var separation := points[1] - points[0]
	_touch_distance = maxf(1.0, separation.length())
	_touch_gesture_active = true
	_cancel_drag()
	get_viewport().set_input_as_handled()


func _touch_pair() -> Array[Vector2]:
	var indices := _touch_points.keys()
	indices.sort()
	return [_touch_points[indices[0]] as Vector2, _touch_points[indices[1]] as Vector2]


func _cancel_drag() -> void:
	_drag_button = MOUSE_BUTTON_NONE
	_drag_active = false
	_pan_mode = false
