class_name TurnSession
extends RefCounted

var _map: LevelMap
var _state: GameState
var _runner: CommandRunner
var _history: Array[TurnSnapshot]


func _init(map: LevelMap, state: GameState, runner: CommandRunner, history: Array[TurnSnapshot]) -> void:
	_map = map
	_state = state
	_runner = runner
	_history = history


func apply_step(effect: TileEffect, next_cell: Vector2i, cell_label: String, player_rotation_y: float) -> StepResult:
	var snapshot := TurnSnapshot.new()
	snapshot.cell = _state.cell
	snapshot.player_position = _map.cell_to_world(_state.cell)
	snapshot.player_rotation_y = player_rotation_y
	snapshot.time_left = _state.time_left
	snapshot.stamina_left = _state.stamina_left
	snapshot.outcome = _state.outcome
	if _runner != null:
		snapshot.runner_snapshot = _runner.consume_pre_step_snapshot()
	_history.append(snapshot)

	if effect.is_walkable():
		return effect.apply_on_enter(_state, next_cell, cell_label)
	return effect.apply_on_blocked(_state, cell_label)


func rewind() -> TurnRewind:
	if _history.is_empty():
		return null
	var result := TurnRewind.new()
	result.snapshot = _history.pop_back()
	result.previous_cell = _state.cell
	result.refund_time = result.snapshot.time_left - _state.time_left
	result.refund_stamina = result.snapshot.stamina_left - _state.stamina_left
	if _runner != null:
		result.code_changed = _runner.source_changed_since(result.snapshot.runner_snapshot)
	_state.restore_state(
		result.snapshot.cell,
		result.snapshot.time_left,
		result.snapshot.stamina_left,
		result.snapshot.outcome
	)
	result.has_move_remaining = has_move()
	if _runner != null:
		_runner.restore_snapshot(result.snapshot.runner_snapshot)
	return result


func reset_attempt() -> void:
	_history.clear()
	_state.reset_attempt()


func has_move() -> bool:
	var previous := _map.start_cell
	for snapshot in _history:
		if snapshot.cell != previous:
			return true
	return not _history.is_empty() and _state.cell != _map.start_cell
