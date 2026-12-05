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
var _last_executed_line := 0
var _awaiting_step := false
var _code_dirty := true
var _source_revision := 0
var _speed_multiplier := 1.0
var _pending_pre_step_snapshot: Dictionary = {}
var _delay_tween: Tween


func configure(level_map: LevelMap, state: GameState, panel: GamePanel) -> void:
	_level_map = level_map
	_panel = panel
	_context = CommandContext.new(level_map, state)
	if _panel != null and not _panel.code_modified.is_connected(_on_code_modified):
		_panel.code_modified.connect(_on_code_modified)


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
		if _panel != null:
			_panel.set_editor_locked(false)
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
	if _panel != null:
		_panel.set_editor_locked(false)
		if _last_executed_line > 0:
			_panel.highlight_line(_last_executed_line)
		else:
			_panel.clear_highlight()
	execution_state_changed.emit(false)
	return true


func start_auto_run(is_director_busy: bool, is_game_over: bool) -> bool:
	if is_director_busy or _panel == null:
		return false
	get_viewport().gui_release_focus()
	if _mode == Mode.STEP_PAUSED and not _code_dirty and not is_game_over and not _stack.is_empty():
		_mode = Mode.AUTO_RUN
		_panel.set_editor_locked(true)
		execution_state_changed.emit(true)
		_dispatch_next_step()
		return true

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
		_panel.set_status("Paused at step %d — click Step, Step Back, or Run." % _attempted_steps)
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
	if show_message and _mode == Mode.AUTO_RUN:
		_mode = Mode.STEP_PAUSED
		_awaiting_step = false
		if _panel != null:
			_panel.set_editor_locked(false)
			_panel.set_status("Paused at step %d — Step Back, Step, Run, or Reset." % _attempted_steps)
		execution_state_changed.emit(false)
		return

	var was_active := _mode != Mode.IDLE
	_mode = Mode.IDLE
	_awaiting_step = false
	_pending_pre_step_snapshot = {}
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
		var failed_line := _last_executed_line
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
		_panel.set_status("Step %d done — click Step or Step Back." % _attempted_steps)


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
	_last_executed_line = 0
	_pending_pre_step_snapshot = {}
	_code_dirty = false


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
			if _panel != null:
				_panel.highlight_line(action.source_line)
			_awaiting_step = true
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
	if _panel != null:
		_panel.set_editor_locked(false)
		_panel.highlight_error_line(line)
		_panel.set_status(message, true)
	execution_state_changed.emit(false)


func _finish_without_goal(current_cell: Vector2i) -> void:
	_kill_delay()
	_mode = Mode.IDLE
	_awaiting_step = false
	_pending_pre_step_snapshot = {}
	_stack.clear()
	if _panel != null:
		_panel.set_editor_locked(false)
		_panel.clear_highlight()
		var where := _level_map.cell_name(current_cell) if _level_map != null and _level_map.contains(current_cell) else "map"
		_panel.set_status("Commands finished at %s — haven't reached the toilet yet." % where)
	execution_state_changed.emit(false)


func _on_code_modified() -> void:
	_source_revision += 1
	_code_dirty = true
	if _mode == Mode.STEP_PAUSED:
		stop_execution(false)


func _kill_delay() -> void:
	if _delay_tween != null:
		_delay_tween.kill()
		_delay_tween = null
