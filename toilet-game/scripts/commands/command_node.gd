class_name CommandNode
extends RefCounted

var _source_line := 1

var source_line: int:
	get:
		return _source_line


func _init(p_source_line := 1) -> void:
	_source_line = p_source_line


func step_frame(_frame_state: Dictionary, _context: CommandContext, _stack: Array[Dictionary]) -> CommandAction:
	return null
