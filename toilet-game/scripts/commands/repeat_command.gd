class_name RepeatCommand
extends CommandNode

var _count := 1
var _body: Array[CommandNode] = []


func _init(p_count: int, p_body: Array[CommandNode], p_source_line: int) -> void:
	super._init(p_source_line)
	_count = maxi(1, p_count)
	_body = p_body


func step_frame(frame_state: Dictionary, _context: CommandContext, stack: Array[Dictionary]) -> CommandAction:
	var iteration: int = frame_state.get("iteration", 0)
	if iteration >= _count or _body.is_empty():
		stack.pop_back()
		return null
	frame_state["iteration"] = iteration + 1
	var feature_mask := int(frame_state.get("feature_mask", 0)) | CommandAction.FEATURE_REPEAT
	var repeat_count := maxi(_count, int(frame_state.get("repeat_count", 0)))
	for idx in range(_body.size() - 1, -1, -1):
		stack.push_back({"node": _body[idx], "feature_mask": feature_mask, "repeat_count": repeat_count})
	return null
