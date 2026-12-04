class_name CommandRunner
extends StepInputSource

signal execution_state_changed(running: bool)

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
var _panel: GamePanel
var _context: CommandContext
var _stack: Array[Dictionary] = []
var _mode := Mode.IDLE
var _attempted_steps := 0
var _awaiting_step := false
var _code_dirty := true
var _speed_multiplier := 1.0
var _delay_tween: Tween


func configure(level_map: LevelMap, state: GameState, panel: GamePanel) -> void:
	_level_map = level_map
	_panel = panel
	_context = CommandContext.new(level_map, state)
	if _panel != null and not _panel.code_modified.is_connected(_on_code_modified):
		_panel.code_modified.connect(_on_code_modified)


func is_running() -> bool:
	return _mode != Mode.IDLE


func set_speed_multiplier(multiplier: float) -> void:
	_speed_multiplier = maxf(0.25, multiplier)


func start_auto_run(is_director_busy: bool) -> bool:
	if is_director_busy and _mode == Mode.STEP_PAUSED:
		return false
	if _panel == null:
		return false
	get_viewport().gui_release_focus()
	var parsed := _validate_panel_code()
	if parsed == null:
		return false
	_kill_delay()
	_awaiting_step = false
	reset_requested.emit()
	_load_program(parsed.commands)
	_mode = Mode.AUTO_RUN
	_panel.set_editor_locked(true)
	execution_state_changed.emit(true)
	_dispatch_next_step()
	return true


func step_once(is_director_busy: bool, is_game_over: bool) -> bool:
	if is_director_busy or _panel == null:
		return false
	get_viewport().gui_release_focus()
	if _mode == Mode.AUTO_RUN:
		_kill_delay()
		_mode = Mode.STEP_PAUSED
		_panel.set_editor_locked(false)
		_panel.set_status("Paused at step %d — click Step or Run." % _attempted_steps)
		execution_state_changed.emit(false)
		return true

	if _mode == Mode.STEP_PAUSED and not _code_dirty and not is_game_over and not _stack.is_empty():
		_dispatch_next_step()
		return true

	var parsed := _validate_panel_code()
	if parsed == null:
		return false
	_kill_delay()
	_awaiting_step = false
	reset_requested.emit()
	_load_program(parsed.commands)
	_mode = Mode.STEP_PAUSED
	_panel.set_editor_locked(false)
	_dispatch_next_step()
	return true


func stop_execution(show_message: bool) -> void:
	_kill_delay()
	var was_active := _mode != Mode.IDLE
	_mode = Mode.IDLE
	_awaiting_step = false
	_stack.clear()
	if _panel != null:
		_panel.set_editor_locked(false)
		_panel.clear_highlight()
		if show_message and was_active:
			_panel.set_status("Execution stopped.")
	if was_active:
		execution_state_changed.emit(false)


func on_step_completed(moved: bool, is_game_over: bool, current_cell: Vector2i) -> void:
	if not _awaiting_step:
		return
	_awaiting_step = false

	if not moved:
		var failed_line := _current_highlighted_or_last()
		_mode = Mode.IDLE
		_stack.clear()
		if _panel != null:
			_panel.set_editor_locked(false)
			if failed_line > 0:
				_panel.highlight_error_line(failed_line)
		execution_state_changed.emit(false)
		return

	if is_game_over:
		_mode = Mode.IDLE
		_stack.clear()
		if _panel != null:
			_panel.set_editor_locked(false)
			_panel.clear_highlight()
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
	elif _mode == Mode.STEP_PAUSED and _panel != null:
		_panel.set_status("Step %d done — click Step to continue." % _attempted_steps)


func _validate_panel_code() -> ParseResult:
	var raw := _panel.get_code_text()
	if raw.strip_edges().is_empty():
		stop_execution(false)
		_panel.set_status("Write at least one command before running.", true)
		return null
	var result := _parser.parse(raw)
	if not result.ok:
		stop_execution(false)
		_panel.highlight_error_line(result.error_line)
		_panel.set_status("Line %d: %s" % [result.error_line, result.error_message], true)
		return null
	if result.commands.is_empty():
		stop_execution(false)
		_panel.set_status("Write at least one command before running.", true)
		return null
	return result


func _load_program(commands: Array[CommandNode]) -> void:
	_stack.clear()
	for idx in range(commands.size() - 1, -1, -1):
		_stack.push_back({"node": commands[idx]})
	_attempted_steps = 0
	_code_dirty = false


func _dispatch_next_step() -> void:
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
			if _panel != null:
				_panel.highlight_line(action.source_line)
			_awaiting_step = true
			step_requested.emit(action.direction)
			return

	var cell := _context.current_cell if _context != null else Vector2i.ZERO
	_finish_without_goal(cell)


var _last_executed_line := 0


func _current_highlighted_or_last() -> int:
	return _last_executed_line


func _halt_with_error(line: int, message: String) -> void:
	_kill_delay()
	_mode = Mode.IDLE
	_awaiting_step = false
	_stack.clear()
	if _panel != null:
		_panel.set_editor_locked(false)
		_panel.highlight_error_line(line)
		_panel.set_status(message, true)
	execution_state_changed.emit(false)


func _finish_without_goal(current_cell: Vector2i) -> void:
	_kill_delay()
	_mode = Mode.IDLE
	_awaiting_step = false
	_stack.clear()
	if _panel != null:
		_panel.set_editor_locked(false)
		_panel.clear_highlight()
		var where := _level_map.cell_name(current_cell) if _level_map != null and _level_map.contains(current_cell) else "map"
		_panel.set_status("Commands finished at %s — haven't reached the toilet yet." % where)
	execution_state_changed.emit(false)


func _on_code_modified() -> void:
	_code_dirty = true
	if _mode == Mode.STEP_PAUSED:
		stop_execution(false)


func _kill_delay() -> void:
	if _delay_tween != null:
		_delay_tween.kill()
		_delay_tween = null
