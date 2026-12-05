class_name CommandAction
extends RefCounted

const FEATURE_REPEAT := 1
const FEATURE_IF := 2

var _direction := Vector2i.ZERO
var _source_line := 1
var _feature_mask := 0
var _repeat_count := 0

var direction: Vector2i:
	get:
		return _direction

var source_line: int:
	get:
		return _source_line

var feature_mask: int:
	get:
		return _feature_mask

var repeat_count: int:
	get:
		return _repeat_count


func _init(p_direction: Vector2i, p_source_line: int, p_feature_mask := 0, p_repeat_count := 0) -> void:
	_direction = p_direction
	_source_line = p_source_line
	_feature_mask = p_feature_mask
	_repeat_count = p_repeat_count
