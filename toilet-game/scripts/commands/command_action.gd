class_name CommandAction
extends RefCounted

var _direction := Vector2i.ZERO
var _source_line := 1

var direction: Vector2i:
	get:
		return _direction

var source_line: int:
	get:
		return _source_line


func _init(p_direction: Vector2i, p_source_line: int) -> void:
	_direction = p_direction
	_source_line = p_source_line
