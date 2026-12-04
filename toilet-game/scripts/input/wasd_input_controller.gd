class_name WasdInputController
extends StepInputSource

@export var enable_wasd_test_controls := true
@export var repeat_interval := 0.22

var _held_keys: Dictionary = {}
var _cooldown := 0.0


func set_repeat_interval(seconds: float) -> void:
	repeat_interval = maxf(0.05, seconds)


func clear_held_keys() -> void:
	_held_keys.clear()
	_cooldown = 0.0


func _on_input_blocked_changed(blocked: bool) -> void:
	if blocked:
		clear_held_keys()


func _physics_process(delta: float) -> void:
	if not _is_active():
		return
	_cooldown = maxf(0.0, _cooldown - delta)
	if is_input_blocked() or _cooldown > 0.0:
		return
	var direction := _held_direction()
	if direction != Vector2i.ZERO:
		step_requested.emit(direction)
		_cooldown = repeat_interval


func _input(event: InputEvent) -> void:
	if not _is_active() or not event is InputEventKey:
		return
	if is_input_blocked():
		_held_keys.clear()
		return
	var key_event := event as InputEventKey
	var key: Key = key_event.keycode
	if key == KEY_NONE:
		key = DisplayServer.keyboard_get_keycode_from_physical(key_event.physical_keycode)
	if key == KEY_NONE:
		key = key_event.physical_keycode
	if key in [KEY_W, KEY_A, KEY_S, KEY_D]:
		_held_keys[key] = key_event.pressed
	if not key_event.pressed or key_event.echo:
		return
	if key == KEY_R:
		reset_requested.emit()
		get_viewport().set_input_as_handled()
		return
	var direction := _direction_for_key(key)
	if direction != Vector2i.ZERO:
		if _cooldown <= 0.0:
			step_requested.emit(direction)
			_cooldown = repeat_interval
		get_viewport().set_input_as_handled()


func _held_direction() -> Vector2i:
	if _held_keys.get(KEY_W, false):
		return Vector2i.UP
	if _held_keys.get(KEY_S, false):
		return Vector2i.DOWN
	if _held_keys.get(KEY_A, false):
		return Vector2i.LEFT
	if _held_keys.get(KEY_D, false):
		return Vector2i.RIGHT
	return Vector2i.ZERO


func _direction_for_key(key: Key) -> Vector2i:
	match key:
		KEY_W:
			return Vector2i.UP
		KEY_S:
			return Vector2i.DOWN
		KEY_A:
			return Vector2i.LEFT
		KEY_D:
			return Vector2i.RIGHT
	return Vector2i.ZERO


func _is_active() -> bool:
	return OS.is_debug_build() and enable_wasd_test_controls
