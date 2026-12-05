class_name StepInputSource
extends Node

@warning_ignore("unused_signal")
signal step_requested(direction: Vector2i)
@warning_ignore("unused_signal")
signal reset_requested

var _input_blocked := false


func set_input_blocked(blocked: bool) -> void:
	if _input_blocked == blocked:
		return
	_input_blocked = blocked
	_on_input_blocked_changed(blocked)


func is_input_blocked() -> bool:
	return _input_blocked


func _on_input_blocked_changed(_blocked: bool) -> void:
	pass
