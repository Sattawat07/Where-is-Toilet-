class_name CommandRunner
extends Node

signal step_requested(direction: Vector2i)
signal action_started(action: CommandAction)
signal reset_requested
signal execution_state_changed(running: bool)
signal line_highlight_requested(line: int, is_error: bool)
signal highlight_clear_requested
signal status_requested(message: String, is_alert: bool)

enum Mode {
	IDLE,
	AUTO_RUN,
	STEP_PAUSED,
}

const MAX_TOTAL_STEPS := 100
const MAX_EVAL_OPS := 2000
const BETWEEN_STEP_PAUSE := 0.04

var _parser := CommandParser.new()
var _level_map: LevelMap
var _context: CommandContext
var _stack: Array[Dictionary] = []
var _mode := Mode.IDLE
var _attempted_steps := 0
var _last_executed_line := 0
var _awaiting_step := false
var _code_dirty := true
var _source_revision := 0
var _loaded_source := ""
var _speed_multiplier := 1.0
var _pending_pre_step_snapshot: Dictionary = {}
var _delay_tween: Tween


func configure(level_map: LevelMap, state: GameState) -> void:
	_level_map = level_map
	_context = CommandContext.new(level_map, state)


func is_running() -> bool:
	return _mode != Mode.IDLE


func source_changed_since(snap: Dictionary) -> bool:
	return int(snap.get("source_revision", -1)) != _source_revision


func set_speed_multiplier(multiplier: float) -> void:
	_speed_multiplier = maxf(0.25, multiplier)


func consume_pre_step_snapshot() -> Dictionary:
	var snap := _pending_pre_step_snapshot
	_pending_pre_step_snapshot = {}
	return snap


func pause_for_step_back() -> void:
	_kill_delay()
	_awaiting_step = false
	if _mode == Mode.AUTO_RUN:
		_mode = Mode.STEP_PAUSED
		execution_state_changed.emit(false)


func restore_snapshot(snap: Dictionary) -> bool:
	_kill_delay()
	_awaiting_step = false
	_pending_pre_step_snapshot = {}
	if snap.is_empty() or not bool(snap.get("active", false)) or int(snap.get("source_revision", -1)) != _source_revision:
		stop_execution(false)
		return false
	_stack = _clone_stack(snap["stack"] as Array)
	_attempted_steps = int(snap["attempted_steps"])
	_last_executed_line = int(snap["last_line"])
	_code_dirty = bool(snap.get("code_dirty", false))
	_mode = Mode.STEP_PAUSED
	if _last_executed_line > 0:
		line_highlight_requested.emit(_last_executed_line, false)
	else:
		highlight_clear_requested.emit()
	execution_state_changed.emit(false)
	return true


func start_auto_run(source: String, is_director_busy: bool, is_game_over: bool) -> bool:
	if is_director_busy:
		return false
	if _can_resume(source, is_game_over):
		_mode = Mode.AUTO_RUN
		execution_state_changed.emit(true)
		_dispatch_next_step()
		return true

	var parsed := _validate_code(source)
	if parsed == null:
		return false
	_kill_delay()
	_awaiting_step = false
	reset_requested.emit()
	_load_program(parsed.commands, source)
	_mode = Mode.AUTO_RUN
	execution_state_changed.emit(true)
	_dispatch_next_step()
	return true


func step_once(source: String, is_director_busy: bool, is_game_over: bool) -> bool:
	if is_director_busy:
		return false
	if _mode == Mode.AUTO_RUN:
		_kill_delay()
		_mode = Mode.STEP_PAUSED
		status_requested.emit("Paused at step %d — click Step, Step Back, or Run." % _attempted_steps, false)
		execution_state_changed.emit(false)
		return true

	if _can_resume(source, is_game_over):
		_dispatch_next_step()
		return true

	var parsed := _validate_code(source)
	if parsed == null:
		return false
	_kill_delay()
	_awaiting_step = false
	reset_requested.emit()
	_load_program(parsed.commands, source)
	_mode = Mode.STEP_PAUSED
	_dispatch_next_step()
	return true


func stop_execution(show_message: bool) -> void:
	_kill_delay()
	if show_message and _mode == Mode.AUTO_RUN:
		_mode = Mode.STEP_PAUSED
		_awaiting_step = false
		status_requested.emit("Paused at step %d — Step Back, Step, Run, or Reset." % _attempted_steps, false)
		execution_state_changed.emit(false)
		return

	var was_active := _mode != Mode.IDLE
	_mode = Mode.IDLE
	_awaiting_step = false
	_pending_pre_step_snapshot = {}
	_stack.clear()
	highlight_clear_requested.emit()
	if show_message and was_active:
		status_requested.emit("Execution stopped.", false)
	if was_active:
		execution_state_changed.emit(false)


func on_step_completed(moved: bool, is_game_over: bool, current_cell: Vector2i) -> void:
	if not _awaiting_step:
		return
	_awaiting_step = false

	if not moved:
		var failed_line := _last_executed_line
		_mode = Mode.IDLE
		_stack.clear()
		if failed_line > 0:
			line_highlight_requested.emit(failed_line, true)
		execution_state_changed.emit(false)
		return

	if is_game_over:
		_mode = Mode.IDLE
		_stack.clear()
		highlight_clear_requested.emit()
		execution_state_changed.emit(false)
		return

	if _stack.is_empty():
		_finish_without_goal(current_cell)
		return

	if _mode == Mode.AUTO_RUN:
		var wait_time := BETWEEN_STEP_PAUSE / _speed_multiplier
		_delay_tween = create_tween()
		_delay_tween.tween_interval(wait_time)
		_delay_tween.tween_callback(_dispatch_next_step)
	elif _mode == Mode.STEP_PAUSED:
		status_requested.emit("Step %d done — click Step or Step Back." % _attempted_steps, false)


func _validate_code(source: String) -> ParseResult:
	if source.strip_edges().is_empty():
		stop_execution(false)
		status_requested.emit("Write at least one command before running.", true)
		return null
	var result := _parser.parse(source)
	if not result.ok:
		stop_execution(false)
		line_highlight_requested.emit(result.error_line, true)
		status_requested.emit("Line %d: %s" % [result.error_line, result.error_message], true)
		return null
	if result.commands.is_empty():
		stop_execution(false)
		status_requested.emit("Write at least one command before running.", true)
		return null
	return result


func _can_resume(source: String, is_game_over: bool) -> bool:
	return _mode == Mode.STEP_PAUSED and not _code_dirty and source == _loaded_source and not is_game_over and not _stack.is_empty()


func _load_program(commands: Array[CommandNode], source: String) -> void:
	_stack.clear()
	for idx in range(commands.size() - 1, -1, -1):
		_stack.push_back({"node": commands[idx]})
	_attempted_steps = 0
	_last_executed_line = 0
	_pending_pre_step_snapshot = {}
	_code_dirty = false
	_loaded_source = source


func _dispatch_next_step() -> void:
	var pre_snapshot := {
		"active": true,
		"stack": _clone_stack(_stack),
		"attempted_steps": _attempted_steps,
		"last_line": _last_executed_line,
		"code_dirty": _code_dirty,
		"source_revision": _source_revision,
	}
	var eval_ops := 0
	while not _stack.is_empty():
		eval_ops += 1
		if eval_ops > MAX_EVAL_OPS:
			_halt_with_error(1, "Stopped: too many empty loop evaluations.")
			return
		var frame: Dictionary = _stack.back()
		var node: CommandNode = frame["node"]
		var action := node.step_frame(frame, _context, _stack)
		if action != null:
			if _attempted_steps >= MAX_TOTAL_STEPS:
				_halt_with_error(action.source_line, "Stopped: exceeded %d-step limit per run." % MAX_TOTAL_STEPS)
				return
			_attempted_steps += 1
			_last_executed_line = action.source_line
			_pending_pre_step_snapshot = pre_snapshot
			line_highlight_requested.emit(action.source_line, false)
			_awaiting_step = true
			action_started.emit(action)
			step_requested.emit(action.direction)
			return

	var cell := _context.current_cell if _context != null else Vector2i.ZERO
	_finish_without_goal(cell)


static func _clone_stack(source_stack: Array) -> Array[Dictionary]:
	var copy: Array[Dictionary] = []
	for item in source_stack:
		if item is Dictionary:
			copy.append((item as Dictionary).duplicate())
	return copy


func _halt_with_error(line: int, message: String) -> void:
	_kill_delay()
	_mode = Mode.IDLE
	_awaiting_step = false
	_pending_pre_step_snapshot = {}
	_stack.clear()
	line_highlight_requested.emit(line, true)
	status_requested.emit(message, true)
	execution_state_changed.emit(false)


func _finish_without_goal(current_cell: Vector2i) -> void:
	_kill_delay()
	_mode = Mode.IDLE
	_awaiting_step = false
	_pending_pre_step_snapshot = {}
	_stack.clear()
	highlight_clear_requested.emit()
	var where := _level_map.cell_name(current_cell) if _level_map != null and _level_map.contains(current_cell) else "map"
	status_requested.emit("Commands finished at %s — haven't reached the toilet yet." % where, false)
	execution_state_changed.emit(false)


func on_source_modified() -> void:
	_source_revision += 1
	_code_dirty = true
	if _mode == Mode.STEP_PAUSED:
		stop_execution(false)


func _kill_delay() -> void:
	if _delay_tween != null:
		_delay_tween.kill()
		_delay_tween = null
