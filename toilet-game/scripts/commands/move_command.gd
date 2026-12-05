class_name MoveCommand
extends CommandNode

var _direction := Vector2i.ZERO
var _steps := 1

var direction: Vector2i:
	get:
		return _direction

var steps: int:
	get:
		return _steps


func _init(p_direction: Vector2i, p_steps: int, p_source_line: int) -> void:
	super._init(p_source_line)
	_direction = p_direction
	_steps = maxi(1, p_steps)


func step_frame(frame_state: Dictionary, _context: CommandContext, stack: Array[Dictionary]) -> CommandAction:
	var remaining: int = frame_state.get("remaining", _steps)
	if remaining <= 1:
		stack.pop_back()
	else:
		frame_state["remaining"] = remaining - 1
	return CommandAction.new(
		_direction,
		source_line,
		int(frame_state.get("feature_mask", 0)),
		int(frame_state.get("repeat_count", 0))
	)
