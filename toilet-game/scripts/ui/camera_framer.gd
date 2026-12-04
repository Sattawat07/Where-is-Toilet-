class_name CameraFramer
extends Node

signal camera_framed

const MAP_CENTER_X := 24.01873
const COLLAPSED_SIZE := 59.0
const MIN_OPEN_SIZE := 69.0
const MAP_WORLD_SPAN := 53.0

@export var camera: Camera3D

var _tween: Tween


func apply_frame(right_strip: float, collapsed: bool, animated: bool) -> void:
	if camera == null:
		return
	var viewport_size := camera.get_viewport().get_visible_rect().size
	if viewport_size.x <= 0.0:
		return
	if _tween != null:
		_tween.kill()
	var map_width := viewport_size.x if collapsed else maxf(1.0, viewport_size.x - right_strip)
	var target_size := COLLAPSED_SIZE if collapsed else maxf(MIN_OPEN_SIZE, MAP_WORLD_SPAN * viewport_size.x / map_width)
	var target_x := MAP_CENTER_X if collapsed else MAP_CENTER_X + right_strip * 0.5 * target_size / viewport_size.x
	var target_pos := Vector3(target_x, camera.position.y, camera.position.z)
	if animated:
		_tween = create_tween().set_parallel(true)
		_tween.tween_method(_set_camera_x, camera.position.x, target_pos.x, 0.2)
		_tween.tween_method(_set_camera_size, camera.size, target_size, 0.2)
		_tween.chain().tween_callback(func() -> void: camera_framed.emit())
	else:
		camera.position = target_pos
		camera.size = target_size
		camera_framed.emit()


func _set_camera_x(next_x: float) -> void:
	if camera != null:
		camera.position.x = next_x
		camera_framed.emit()


func _set_camera_size(next_size: float) -> void:
	if camera != null:
		camera.size = next_size
