class_name GameDirector
extends Node

const STEP_SECONDS := 0.22
const REWIND_SECONDS := 0.13
const LOBBY_PATH := "res://lobby.tscn"
const GOAL_STOP_OFFSET := 1.45
const UNDO_COLOR := Color("3a8d7a")

@export var level_map: LevelMap
@export var player: PlayerActor
@export var panel: GamePanel
@export var overlay_ui: MapOverlayUI
@export var tile_inspector: TileInspector
@export var path_trail: PathTrailVisualizer
@export var camera_framer: CameraFramer
@export var command_runner: CommandRunner
@export var compass_widget: CompassWidget
@export var goal_toilet: Node3D
@export var hud: CanvasLayer

var _settings: GameSettings
var _state := GameState.new()
var _history: Array[TurnSnapshot] = []
var _moving := false
var _reached_goal_pending := false
var _ui_captured := false
var _speed_multiplier := 1.0
var _move_tween: Tween
var _loss_popup_tween: Tween
var _win_cutscene: WinCutscene
var _low_resource_fx: LowResourceFx
var _audio: GameAudio
var _optimal_route: DijkstraSolver
var _used_solution_hint := false
var _applying_solution_code := false


func _ready() -> void:
	_settings = GameSettings.load_or_default()
	if panel != null:
		panel.set_code_font_size(_settings.code_font_size)
	if command_runner != null:
		command_runner.configure(level_map, _state)
	_wire_signals()
	if level_map == null or not level_map.ensure_loaded():
		if panel != null:
			panel.set_status("Level data could not load.", true)
		return
	_optimal_route = DijkstraSolver.solve(level_map)
	var hud_layer := hud if hud != null else get_node_or_null("../HUD") as CanvasLayer
	if hud_layer != null and camera_framer != null:
		_low_resource_fx = LowResourceFx.new()
		_low_resource_fx.configure(player, camera_framer.camera)
		hud_layer.add_child(_low_resource_fx)
		hud_layer.move_child(_low_resource_fx, 0)
	_win_cutscene = WinCutscene.new()
	_win_cutscene.configure(player, goal_toilet, camera_framer.camera, camera_framer, hud_layer)
	_win_cutscene.finished.connect(_show_win_popup)
	add_child(_win_cutscene)
	_audio = GameAudio.new()
	_audio.name = "GameAudio"
	add_child(_audio)
	_state.start_new_round(level_map.start_cell, _settings.get_time_range(), _settings.get_stamina_range())
	restart()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"ui_cancel"):
		return
	if panel != null and panel.is_modal_open():
		return
	if _win_cutscene != null and _win_cutscene.is_playing():
		_win_cutscene.skip_to_end()
		get_viewport().set_input_as_handled()
		return
	if _audio != null:
		_audio.play_click()
	_open_settings_menu()
	get_viewport().set_input_as_handled()


func return_to_lobby() -> void:
	_cancel_loss_popup_tween()
	if _low_resource_fx != null:
		_low_resource_fx.clear_all()
	if _win_cutscene != null:
		_win_cutscene.cancel()
	if command_runner != null:
		command_runner.stop_execution(false)
	if _move_tween != null:
		_move_tween.kill()
		_move_tween = null
	get_tree().change_scene_to_file(LOBBY_PATH)


func try_step(direction: Vector2i) -> bool:
	if _moving or _state.is_over or direction == Vector2i.ZERO:
		return false
	if _move_tween != null:
		_move_tween.kill()
		_move_tween = null
	_record_snapshot()
	var next_cell := _state.cell + direction
	var cell_label := level_map.cell_name(next_cell)
	var effect := level_map.effect_at(next_cell)
	if not effect.is_walkable():
		var blocked_result := effect.apply_on_blocked(_state, cell_label)
		player.face_direction(direction)
		player.play_bump()
		_audio.play_bump()
		if tile_inspector != null:
			tile_inspector.flash_cell(next_cell)
		_present_step_result(blocked_result, player.global_position + Vector3.UP * 2.6)
		_sync_stats()
		_maybe_spawn_sweat()
		if _state.resolve_step(false) == GameState.Outcome.LOST:
			_present_outcome(false)
		if command_runner != null:
			command_runner.on_step_completed(false, _state.is_over, _state.cell)
		return false

	var from_cell := _state.cell
	var move_result := effect.apply_on_enter(_state, next_cell, cell_label)
	if path_trail != null:
		path_trail.record_step(from_cell, next_cell)
	if effect.get_category() == TileEffect.Category.WATER:
		_audio.play_water()
	else:
		_audio.play_walk()
	_reached_goal_pending = move_result.triggers_win
	_present_step_result(move_result, level_map.cell_to_world(next_cell, 2.6))
	if tile_inspector != null:
		tile_inspector.refresh_selection_badge()
	_moving = true
	player.face_direction(direction)
	player.play_walk()
	var target_position := level_map.cell_to_world(_state.cell)
	if _state.cell == level_map.goal_cell:
		target_position -= Vector3(float(direction.x), 0.0, float(direction.y)) * GOAL_STOP_OFFSET
	_move_tween = create_tween()
	_move_tween.tween_property(player, "position", target_position, _step_duration())
	_move_tween.finished.connect(_on_step_finished)
	_sync_stats()
	if not _reached_goal_pending:
		_maybe_spawn_sweat()
	return true


func step_back() -> bool:
	var returning_from_result := _state.is_over
	_cancel_loss_popup_tween()
	if panel != null:
		panel.hide_result()
	if _win_cutscene != null:
		_win_cutscene.cancel()
	if command_runner != null:
		command_runner.pause_for_step_back()
	if _move_tween != null:
		_move_tween.kill()
		_move_tween = null
	_moving = false
	_reached_goal_pending = false

	if _history.is_empty():
		if panel != null:
			panel.set_status("Already at the starting step.")
		return false

	var snap: TurnSnapshot = _history.pop_back()
	var code_changed := command_runner != null and command_runner.source_changed_since(snap.runner_snapshot)
	var cell_before_undo := _state.cell
	var refund_time := snap.time_left - _state.time_left
	var refund_stamina := snap.stamina_left - _state.stamina_left
	_state.restore_state(snap.cell, snap.time_left, snap.stamina_left, snap.outcome)
	if returning_from_result:
		_audio.start_round()
	if path_trail != null and snap.cell != cell_before_undo:
		path_trail.undo_step(cell_before_undo, not _history_has_move(), level_map.start_cell)

	player.rotation.y = snap.player_rotation_y
	player.play_idle()
	_move_tween = create_tween()
	_move_tween.tween_property(player, "position", snap.player_position, REWIND_SECONDS)

	if command_runner != null:
		command_runner.restore_snapshot(snap.runner_snapshot)

	if overlay_ui != null and (refund_time > 0 or refund_stamina > 0):
		var popup := "+%ds  +%d ST" % [refund_time, refund_stamina] if refund_time > 0 else "+%d ST" % refund_stamina
		overlay_ui.show_float(popup, snap.player_position + Vector3.UP * 2.6, UNDO_COLOR)

	if panel != null:
		if code_changed:
			panel.set_status("Stepped back. Code changed — Run will restart with the current code.")
		elif _history.is_empty():
			panel.set_status("Back at start.")
		else:
			panel.set_status("Stepped back to %s (step %d)." % [level_map.cell_name(_state.cell), _history.size()])

	if tile_inspector != null:
		tile_inspector.refresh_selection_badge()
	_sync_stats()
	return true


func restart() -> void:
	_cancel_loss_popup_tween()
	if _low_resource_fx != null:
		_low_resource_fx.clear_all()
	if _win_cutscene != null:
		_win_cutscene.cancel()
	if panel != null:
		panel.hide_result()
	if _move_tween != null:
		_move_tween.kill()
		_move_tween = null
	_moving = false
	_reached_goal_pending = false
	_history.clear()
	_state.reset_attempt()
	_audio.start_round()
	player.global_position = level_map.cell_to_world(level_map.start_cell)
	player.play_idle()
	if path_trail != null:
		path_trail.clear_trail()
	if panel != null:
		panel.set_running_state(false)
		panel.clear_highlight()
		panel.clear_status()
	if tile_inspector != null:
		tile_inspector.refresh_selection_badge()
	_sync_stats()


func _record_snapshot() -> void:
	var snap := TurnSnapshot.new()
	snap.cell = _state.cell
	snap.player_position = level_map.cell_to_world(_state.cell)
	snap.player_rotation_y = player.rotation.y
	snap.time_left = _state.time_left
	snap.stamina_left = _state.stamina_left
	snap.outcome = _state.outcome
	if command_runner != null:
		snap.runner_snapshot = command_runner.consume_pre_step_snapshot()
	_history.append(snap)


func _on_manual_reset() -> void:
	if command_runner != null:
		command_runner.stop_execution(false)
	restart()


func _wire_signals() -> void:
	if panel != null:
		panel.step_back_pressed.connect(func() -> void: step_back())
		panel.reset_pressed.connect(_on_manual_reset)
		panel.lobby_pressed.connect(return_to_lobby)
		panel.settings_opened.connect(_open_settings_menu)
		panel.new_round_requested.connect(_on_new_round_requested)
		panel.result_undo_requested.connect(func() -> void: step_back())
		panel.solution_prompt_requested.connect(_on_solution_prompt_requested)
		panel.solution_confirmed.connect(_on_solution_confirmed)
		panel.locked_buzz_requested.connect(func() -> void:
			if _audio != null:
				_audio.play_click(0.68)
		)
		panel.ui_clicked.connect(_on_ui_clicked)
		panel.run_pressed.connect(_on_run_pressed)
		panel.step_pressed.connect(_on_step_pressed)
		panel.stop_pressed.connect(_on_stop_pressed)
		panel.speed_changed.connect(_on_speed_changed)
		panel.panel_frame_changed.connect(_on_panel_frame_changed)
		panel.ui_capture_changed.connect(_on_ui_capture_changed)
	if compass_widget != null:
		compass_widget.reset_requested.connect(_on_ui_clicked)
	if camera_framer != null and tile_inspector != null:
		camera_framer.camera_framed.connect(tile_inspector.refresh_selection_badge)
	if command_runner != null:
		command_runner.step_requested.connect(func(dir: Vector2i) -> void: try_step(dir))
		command_runner.reset_requested.connect(restart)
		command_runner.execution_state_changed.connect(_on_runner_state_changed)
		if panel != null:
			panel.code_modified.connect(_on_panel_code_modified)
			command_runner.highlight_clear_requested.connect(panel.clear_highlight)
			command_runner.status_requested.connect(panel.set_status)
			command_runner.line_highlight_requested.connect(_on_runner_line_highlight_requested)


func _on_ui_clicked() -> void:
	if _audio != null:
		_audio.play_click()


func _open_settings_menu() -> void:
	if command_runner != null and command_runner.is_running():
		command_runner.stop_execution(true)
	if panel != null and not panel.is_modal_open():
		panel.open_settings(_settings)


func _on_panel_code_modified() -> void:
	if command_runner != null:
		command_runner.on_source_modified()
	if not _applying_solution_code:
		_used_solution_hint = false
		if path_trail != null:
			path_trail.clear_solution_preview()


func _on_solution_prompt_requested() -> void:
	if command_runner != null and command_runner.is_running():
		command_runner.stop_execution(true)
	if _optimal_route == null:
		_optimal_route = DijkstraSolver.solve(level_map)
	if panel != null:
		panel.open_solution_confirm(
			_optimal_route.optimal_steps,
			_optimal_route.optimal_time,
			_optimal_route.optimal_stamina
		)


func _on_solution_confirmed() -> void:
	if _optimal_route == null:
		_optimal_route = DijkstraSolver.solve(level_map)
	if not _optimal_route.found or panel == null:
		if panel != null:
			panel.set_status("Could not compute a route to the toilet.", true)
		return
	_cancel_loss_popup_tween()
	if _win_cutscene != null:
		_win_cutscene.cancel()
	if command_runner != null:
		command_runner.stop_execution(false)
	panel.hide_result()
	_applying_solution_code = true
	panel.set_code_text(_optimal_route.code_text)
	_applying_solution_code = false
	_used_solution_hint = true
	if command_runner != null:
		get_viewport().gui_release_focus()
		command_runner.start_auto_run(_optimal_route.code_text, false, false)
	if path_trail != null:
		path_trail.show_solution_preview(_optimal_route.cells)
	panel.set_status("Auto-solving shortest path via Dijkstra (%d steps) · 1 Star max" % _optimal_route.optimal_steps, false)


func _on_new_round_requested() -> void:
	if command_runner != null:
		command_runner.stop_execution(false)
	_state.start_new_round(level_map.start_cell, _settings.get_time_range(), _settings.get_stamina_range())
	restart()
	if panel != null:
		panel.set_status(
			"New %s round · Time %d, Stamina %d" % [_settings.get_difficulty_name(), _state.starting_time, _state.starting_stamina]
		)


func _on_run_pressed() -> void:
	if command_runner != null:
		get_viewport().gui_release_focus()
		command_runner.start_auto_run(panel.get_code_text() if panel != null else "", _moving, _state.is_over)


func _on_step_pressed() -> void:
	if command_runner != null:
		get_viewport().gui_release_focus()
		command_runner.step_once(panel.get_code_text() if panel != null else "", _moving, _state.is_over)


func _on_stop_pressed() -> void:
	if command_runner != null:
		command_runner.stop_execution(true)


func _on_runner_state_changed(running: bool) -> void:
	if panel != null:
		panel.set_running_state(running)
		panel.set_editor_locked(running)


func _on_runner_line_highlight_requested(line: int, is_error: bool) -> void:
	if panel == null:
		return
	if is_error:
		panel.highlight_error_line(line)
	else:
		panel.highlight_line(line)


func _history_has_move() -> bool:
	var prev := level_map.start_cell
	for item in _history:
		if item.cell != prev:
			return true
	return not _history.is_empty() and _state.cell != level_map.start_cell


func _present_step_result(result: StepResult, popup_world_pos: Vector3) -> void:
	if overlay_ui != null and not result.float_text.is_empty():
		overlay_ui.show_float(result.float_text, popup_world_pos, result.float_color)
	if panel != null:
		if result.status_text.is_empty():
			panel.clear_status()
		else:
			panel.set_status(result.status_text, result.is_alert)


func _on_step_finished() -> void:
	_moving = false
	player.play_idle()
	var outcome := _state.resolve_step(_reached_goal_pending)
	if outcome == GameState.Outcome.LOST:
		_present_outcome(false)
	elif outcome == GameState.Outcome.WON:
		_present_outcome(true)
	if command_runner != null:
		command_runner.on_step_completed(true, _state.is_over, _state.cell)


func _present_outcome(won: bool) -> void:
	_cancel_loss_popup_tween()
	if _low_resource_fx != null:
		_low_resource_fx.clear_all()
	if won:
		LevelProgress.complete_level_one()
		player.play_victory()
		_audio.play_win()
		if panel != null:
			panel.set_status("Toilet reached!", false)
		if overlay_ui != null:
			overlay_ui.show_float("Goal!", player.global_position + Vector3.UP * 3.0, Color("3da35d"))
		if _win_cutscene != null:
			_win_cutscene.play()
		else:
			_show_win_popup()
	else:
		player.play_defeat()
		_audio.play_loss()
		if panel != null:
			panel.set_status("Out of time or stamina.", true)
		if overlay_ui != null:
			overlay_ui.show_float("Out!", player.global_position + Vector3.UP * 3.0, Color("d9534f"))
		_loss_popup_tween = create_tween()
		_loss_popup_tween.tween_interval(0.75)
		_loss_popup_tween.tween_callback(_show_loss_popup)


func _show_win_popup() -> void:
	if panel == null or not _state.has_won:
		return
	if _optimal_route == null:
		_optimal_route = DijkstraSolver.solve(level_map)
	panel.show_win_result(
		_settings.get_difficulty_name(),
		_state.time_left,
		_state.starting_time,
		_state.stamina_left,
		_state.starting_stamina,
		_history.size(),
		_optimal_route.optimal_steps,
		_optimal_route.optimal_time,
		_optimal_route.optimal_stamina,
		_used_solution_hint
	)


func _show_loss_popup() -> void:
	if panel == null or not _state.has_lost:
		return
	var out_time := _state.time_left <= 0
	var out_stamina := _state.stamina_left <= 0
	var cause_title := "OUT OF TIME & STAMINA!"
	if out_time and not out_stamina:
		cause_title = "OUT OF TIME!"
	elif out_stamina and not out_time:
		cause_title = "OUT OF STAMINA!"
	var tiles_to_goal := absi(_state.cell.x - level_map.goal_cell.x) + absi(_state.cell.y - level_map.goal_cell.y)
	panel.show_loss_result(
		cause_title,
		level_map.cell_name(_state.cell),
		tiles_to_goal,
		_settings.get_difficulty_name(),
		_state.time_left,
		_state.starting_time,
		_state.stamina_left,
		_state.starting_stamina,
		_history.size(),
		not _history.is_empty()
	)


func _cancel_loss_popup_tween() -> void:
	if _loss_popup_tween != null and _loss_popup_tween.is_running():
		_loss_popup_tween.kill()
	_loss_popup_tween = null


func _sync_stats() -> void:
	if panel != null:
		panel.set_stats(_state.time_left, _state.starting_time, _state.stamina_left, _state.starting_stamina)
	if _low_resource_fx != null:
		_low_resource_fx.update_levels(_state.time_left, _state.starting_time, _state.stamina_left, _state.starting_stamina, _state.is_over)
	if _audio != null and not _state.is_over:
		_audio.update_resources(_state.time_left, _state.starting_time, _state.stamina_left, _state.starting_stamina)


func _maybe_spawn_sweat() -> void:
	if _low_resource_fx == null or _state.is_over:
		return
	var t_ratio := float(_state.time_left) / float(maxi(1, _state.starting_time))
	var s_ratio := float(_state.stamina_left) / float(maxi(1, _state.starting_stamina))
	if minf(t_ratio, s_ratio) < 0.30 or _state.time_left <= 5 or _state.stamina_left <= 5:
		_low_resource_fx.spawn_sweat_burst(_state.time_left <= 5 or _state.stamina_left <= 5)


func _on_speed_changed(multiplier: float) -> void:
	_speed_multiplier = maxf(0.25, multiplier)
	if command_runner != null:
		command_runner.set_speed_multiplier(_speed_multiplier)


func _on_panel_frame_changed(right_strip: float, collapsed: bool, safe_right_edge: float, animated: bool) -> void:
	if overlay_ui != null:
		overlay_ui.set_safe_right_edge(safe_right_edge)
		overlay_ui.hide_tile_hover()
	if camera_framer != null:
		camera_framer.apply_frame(right_strip, collapsed, animated)


func _on_ui_capture_changed(captured: bool) -> void:
	_ui_captured = captured
	if _low_resource_fx != null:
		_low_resource_fx.set_suppressed(panel != null and panel.is_modal_open())
	_sync_input_locks()
	if tile_inspector != null:
		tile_inspector.refresh_selection_badge()


func _sync_input_locks() -> void:
	if camera_framer != null:
		camera_framer.set_input_blocked(_ui_captured)


func _step_duration() -> float:
	return STEP_SECONDS / _speed_multiplier
