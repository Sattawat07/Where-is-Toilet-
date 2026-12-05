class_name IfBlockedCommand
extends CommandNode

var _direction := Vector2i.ZERO
var _then_body: Array[CommandNode] = []
var _else_body: Array[CommandNode] = []


func _init(
	p_direction: Vector2i,
	p_then_body: Array[CommandNode],
	p_else_body: Array[CommandNode],
	p_source_line: int
) -> void:
	super._init(p_source_line)
	_direction = p_direction
	_then_body = p_then_body
	_else_body = p_else_body


func step_frame(_frame_state: Dictionary, context: CommandContext, stack: Array[Dictionary]) -> CommandAction:
	stack.pop_back()
	var chosen := _then_body if context.is_direction_blocked(_direction) else _else_body
	var feature_mask := int(_frame_state.get("feature_mask", 0)) | CommandAction.FEATURE_IF
	for idx in range(chosen.size() - 1, -1, -1):
		stack.push_back({
			"node": chosen[idx],
			"feature_mask": feature_mask,
			"repeat_count": int(_frame_state.get("repeat_count", 0)),
		})
	return null
