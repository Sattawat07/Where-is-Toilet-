class_name TutorialDirector
extends Node

const STEP_SECONDS := 0.22
const REWIND_SECONDS := 0.13
const LOBBY_PATH := "res://lobby.tscn"
const LEVEL_LOADING := preload("res://loading/level_loading.gd")
const WEB_RENDER_PROFILE := preload("res://scripts/web_render_profile.gd")
const LEVEL_LOADING_PATH := "res://loading/level_loading.tscn"
const GOAL_STOP_OFFSET := 1.25
const UNDO_COLOR := Color("3a8d7a")
const CONFETTI_BURST_SFX := "res://audio/sfx/confetti-burst.wav"
const CHEER_APPLAUSE_SFX := "res://audio/sfx/cheer-applause.ogg"

@export var level_map: LevelMap
@export var ground_root: Node3D
@export var player: PlayerActor
@export var panel: GamePanel
@export var overlay_ui: MapOverlayUI
@export var tutorial_ui: TutorialOverlayUI
@export var tile_inspector: TileInspector
@export var path_trail: PathTrailVisualizer
@export var camera_framer: CameraFramer
@export var command_runner: CommandRunner
@export var compass_widget: CompassWidget

var _settings: GameSettings
var _state := GameState.new()
var _history: Array[TurnSnapshot] = []
var _turn_session: TurnSession
var _lessons: Array[TutorialLesson] = []
var _lesson_index := 0
var _moving := false
var _reached_goal_pending := false
var _ui_captured := false
var _speed_multiplier := 1.0
var _move_tween: Tween
var _audio: GameAudio
var _burst_sfx: AudioStreamPlayer
var _cheer_sfx: AudioStreamPlayer
var _stage_builder: TutorialStageBuilder
var _pending_action: CommandAction
var _met_lesson_requirement := false
var _requirement_history: Array[bool] = []


func _ready() -> void:
	WEB_RENDER_PROFILE.apply(get_parent())
	_settings = GameSettings.load_or_default()
	_lessons = TutorialLessonCatalog.create_lessons()
	_stage_builder = TutorialStageBuilder.new(ground_root, level_map)
	_turn_session = TurnSession.new(level_map, _state, command_runner, _history)
	if panel != null:
		panel.set_tutorial_mode(true, "Tutorial")
		panel.set_code_font_size(_settings.code_font_size)
	if command_runner != null:
		command_runner.configure(level_map, _state)
	_setup_audio()
	_wire_signals()
	_load_lesson(0)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"ui_cancel"):
		return
	if panel != null and panel.is_modal_open():
		return
	if tutorial_ui != null and tutorial_ui.is_completion_open():
		return_to_lobby()
		get_viewport().set_input_as_handled()
		return
	if _audio != null:
		_audio.play_click()
	if command_runner != null and command_runner.is_running():
		command_runner.stop_execution(true)
	if panel != null:
		panel.open_settings(_settings)
	get_viewport().set_input_as_handled()


func return_to_lobby() -> void:
	if command_runner != null:
		command_runner.stop_execution(false)
	if _move_tween != null:
		_move_tween.kill()
		_move_tween = null
	var result := LEVEL_LOADING.open_scene(get_tree(), LOBBY_PATH)
	if result != OK:
		push_error("Could not open the home loading screen: %s" % error_string(result))


func start_level_one() -> void:
	if command_runner != null:
		command_runner.stop_execution(false)
	if _move_tween != null:
		_move_tween.kill()
		_move_tween = null
	get_tree().change_scene_to_file(LEVEL_LOADING_PATH)


func try_step(direction: Vector2i) -> bool:
	if _moving or _state.is_over or direction == Vector2i.ZERO:
		return false
	if _move_tween != null:
		_move_tween.kill()
		_move_tween = null
	_requirement_history.append(_met_lesson_requirement)
	var from_cell := _state.cell
	var next_cell := _state.cell + direction
	var cell_label := level_map.cell_name(next_cell)
	var effect := level_map.effect_at(next_cell)
	var step_result := _turn_session.apply_step(effect, next_cell, cell_label, player.rotation.y)
	if not step_result.allowed:
		_pending_action = null
		player.face_direction(direction)
		player.play_bump()
		_audio.play_bump()
		if tile_inspector != null:
			tile_inspector.flash_cell(next_cell)
		_present_step_result(step_result, player.global_position + Vector3.UP * 2.6)
		_sync_stats()
		if _state.resolve_step(false) == GameState.Outcome.LOST:
			_on_attempt_exhausted()
		if command_runner != null:
			command_runner.on_step_completed(false, _state.is_over, _state.cell)
		return false

	if _pending_action != null:
		var required := _lessons[_lesson_index].required_features
		var repeated_enough := (required & CommandAction.FEATURE_REPEAT) == 0 or _pending_action.repeat_count > 1
		if required > 0 and repeated_enough and (_pending_action.feature_mask & required) == required:
			_met_lesson_requirement = true
	_pending_action = null
	if path_trail != null:
		path_trail.record_step(from_cell, next_cell)
	if overlay_ui != null:
		overlay_ui.hide_start_indicator()
	_audio.play_walk()
	_reached_goal_pending = step_result.triggers_win
	_present_step_result(step_result, level_map.cell_to_world(next_cell, 2.6))
	if tile_inspector != null:
		tile_inspector.refresh_selection_badge()
	_moving = true
	player.face_direction(direction)
	player.play_walk()
	var target_position := level_map.cell_to_world(_state.cell)
	if _state.cell == level_map.goal_cell:
		target_position -= Vector3(float(direction.x), 0.0, float(direction.y)) * GOAL_STOP_OFFSET
	_move_tween = create_tween()
	_move_tween.tween_property(player, "position", target_position, STEP_SECONDS / _speed_multiplier)
	_move_tween.finished.connect(_on_step_finished)
	_sync_stats()
	return true


func step_back() -> bool:
	var returning_from_end := _state.is_over
	if command_runner != null:
		command_runner.pause_for_step_back()
	if _move_tween != null:
		_move_tween.kill()
		_move_tween = null
	_moving = false
	_reached_goal_pending = false
	if _history.is_empty():
		if panel != null:
			panel.set_status("Already at the starting tile.")
		return false

	var rewind := _turn_session.rewind()
	var snap := rewind.snapshot
	_met_lesson_requirement = _requirement_history.pop_back() if not _requirement_history.is_empty() else false
	_pending_action = null
	if returning_from_end:
		_audio.start_round()
	if path_trail != null and snap.cell != rewind.previous_cell:
		path_trail.undo_step(rewind.previous_cell, not rewind.has_move_remaining, level_map.start_cell)

	player.rotation.y = snap.player_rotation_y
	player.play_idle()
	_move_tween = create_tween()
	_move_tween.tween_property(player, "position", snap.player_position, REWIND_SECONDS)
	if overlay_ui != null and (rewind.refund_time > 0 or rewind.refund_stamina > 0):
		var popup := "+%ds  +%d ST" % [rewind.refund_time, rewind.refund_stamina] if rewind.refund_time > 0 else "+%d ST" % rewind.refund_stamina
		overlay_ui.show_float(popup, snap.player_position + Vector3.UP * 2.6, UNDO_COLOR)
	if tile_inspector != null:
		tile_inspector.refresh_selection_badge()
	if overlay_ui != null and _state.cell == level_map.start_cell:
		overlay_ui.show_start_indicator(player)
	_sync_stats()
	return true


func restart() -> void:
	if _move_tween != null:
		_move_tween.kill()
		_move_tween = null
	_moving = false
	_reached_goal_pending = false
	_turn_session.reset_attempt()
	_requirement_history.clear()
	_met_lesson_requirement = false
	_pending_action = null
	_audio.start_round()
	player.global_position = level_map.cell_to_world(level_map.start_cell)
	player.face_direction(Vector2i(1, 0))
	player.play_idle()
	if overlay_ui != null:
		overlay_ui.show_start_indicator(player)
	if path_trail != null:
		path_trail.clear_trail()
	if panel != null:
		panel.set_running_state(false)
		panel.set_editor_locked(false)
		panel.clear_highlight()
		panel.clear_status()
	if tile_inspector != null:
		tile_inspector.clear_selection()
		tile_inspector.refresh_selection_badge()
	_sync_stats()

func _load_lesson(index: int) -> void:
	var target_index := clampi(index, 0, _lessons.size() - 1)
	if command_runner != null:
		command_runner.stop_execution(false)

	var lesson := _lessons[target_index]
	var grid_lines := lesson.grid_lines

	if not level_map.load_custom_lines(grid_lines):
		push_error("Tutorial lesson %d has invalid level data." % (index + 1))
		return
	_stage_builder.rebuild(grid_lines)
	level_map.refresh_effects_from_scene()
	_lesson_index = target_index

	var center_cell := Vector2(float(level_map.grid_width - 1) * 0.5, float(level_map.grid_height - 1) * 0.5)
	var center_world := level_map.grid_origin.global_position + Vector3(
		center_cell.x * level_map.tile_size,
		4.0,
		center_cell.y * level_map.tile_size
	)
	var span := maxf(float(level_map.grid_width), float(level_map.grid_height)) * level_map.tile_size + 7.5
	if camera_framer != null:
		camera_framer.reset_view()
		camera_framer.set_custom_framing(center_world, span, span + 2.0, span + 6.0)

	_state.start_new_round(level_map.start_cell, Vector2i(30, 30), Vector2i(30, 30))
	if panel != null:
		panel.set_code_text("")
		panel.set_tutorial_mode(true, "Tutorial · %d/3" % (_lesson_index + 1))
	restart()

	if tutorial_ui != null:
		tutorial_ui.show_lesson(
			_lesson_index,
			_lessons.size(),
			lesson.title,
			lesson.goal,
			lesson.syntax,
			lesson.tip
		)

func _on_step_finished() -> void:
	_moving = false
	player.play_idle()
	var outcome := _state.resolve_step(_reached_goal_pending)
	if outcome == GameState.Outcome.LOST:
		_on_attempt_exhausted()
	elif outcome == GameState.Outcome.WON:
		_evaluate_lesson_goal()
	if command_runner != null:
		command_runner.on_step_completed(true, _state.is_over, _state.cell)


func _evaluate_lesson_goal() -> void:
	var lesson := _lessons[_lesson_index]
	var required_features := lesson.required_features
	if required_features > 0 and not _met_lesson_requirement:
		_audio.play_click(0.82)
		player.play_idle()
		if tutorial_ui != null:
			tutorial_ui.show_feedback(lesson.remind_text, false)
		if panel != null:
			panel.set_status(lesson.remind_text, true)
		return

	player.play_victory()
	var is_last := (_lesson_index >= _lessons.size() - 1)
	if is_last:
		_audio.play_win()
		if _burst_sfx != null and _burst_sfx.stream != null:
			_burst_sfx.play()
		if _cheer_sfx != null and _cheer_sfx.stream != null:
			_cheer_sfx.play()
	else:
		_audio.play_win()
	if overlay_ui != null:
		overlay_ui.show_float("Clear!", player.global_position + Vector3.UP * 3.0, Color("3da35d"))
	if panel != null:
		panel.set_status("Lesson %d complete!" % (_lesson_index + 1), false)
	if tutorial_ui != null:
		tutorial_ui.mark_lesson_cleared(is_last, lesson.praise_text)


func _on_attempt_exhausted() -> void:
	player.play_defeat()
	_audio.play_loss()
	if panel != null:
		panel.set_status("Ran out of stamina/time — click Reset or Fill Hint Code to try again!", true)
	if tutorial_ui != null:
		tutorial_ui.show_feedback("Oops! Click Reset (↻) or Fill Hint Code to try again.", false)


func _present_step_result(result: StepResult, popup_world_pos: Vector3) -> void:
	if overlay_ui != null and not result.float_text.is_empty():
		overlay_ui.show_float(result.float_text, popup_world_pos, result.float_color)
	if panel != null:
		if result.status_text.is_empty():
			panel.clear_status()
		else:
			panel.set_status(result.status_text, result.is_alert)


func _setup_audio() -> void:
	_audio = GameAudio.new()
	_audio.name = "GameAudio"
	add_child(_audio)

	_burst_sfx = AudioStreamPlayer.new()
	GameSettings.configure_audio_player(_burst_sfx)
	_burst_sfx.bus = GameSettings.BUS_SFX
	_burst_sfx.volume_db = -2.5
	_burst_sfx.stream = _load_sfx(CONFETTI_BURST_SFX)
	add_child(_burst_sfx)

	_cheer_sfx = AudioStreamPlayer.new()
	GameSettings.configure_audio_player(_cheer_sfx)
	_cheer_sfx.bus = GameSettings.BUS_SFX
	_cheer_sfx.volume_db = -5.0
	var cstream := _load_sfx(CHEER_APPLAUSE_SFX)
	if cstream is AudioStreamOggVorbis:
		(cstream as AudioStreamOggVorbis).loop = false
	_cheer_sfx.stream = cstream
	add_child(_cheer_sfx)


static func _load_sfx(res_path: String) -> AudioStream:
	if ResourceLoader.exists(res_path):
		var loaded := load(res_path) as AudioStream
		if loaded != null:
			return loaded
	var abs_path := ProjectSettings.globalize_path(res_path)
	if not FileAccess.file_exists(abs_path):
		return null
	if res_path.ends_with(".ogg"):
		return AudioStreamOggVorbis.load_from_file(abs_path)
	if res_path.ends_with(".wav"):
		return AudioStreamWAV.load_from_file(abs_path)
	return null


func _wire_signals() -> void:
	if panel != null:
		panel.step_back_pressed.connect(func() -> void: step_back())
		panel.reset_pressed.connect(func() -> void:
			if command_runner != null:
				command_runner.stop_execution(false)
			if tutorial_ui != null:
				tutorial_ui.clear_feedback()
			restart()
		)
		panel.lobby_pressed.connect(return_to_lobby)
		panel.settings_opened.connect(func() -> void:
			if command_runner != null and command_runner.is_running():
				command_runner.stop_execution(true)
			panel.open_settings(_settings)
		)
		panel.new_round_requested.connect(func() -> void: _load_lesson(_lesson_index))
		panel.ui_clicked.connect(func() -> void:
			if _audio != null:
				_audio.play_click()
		)
		panel.run_pressed.connect(func() -> void:
			if tutorial_ui != null:
				tutorial_ui.clear_feedback()
			if command_runner != null:
				get_viewport().gui_release_focus()
				command_runner.start_auto_run(panel.get_code_text(), _moving, _state.is_over)
		)
		panel.step_pressed.connect(func() -> void:
			if tutorial_ui != null:
				tutorial_ui.clear_feedback()
			if command_runner != null:
				get_viewport().gui_release_focus()
				command_runner.step_once(panel.get_code_text(), _moving, _state.is_over)
		)
		panel.stop_pressed.connect(func() -> void:
			if command_runner != null:
				command_runner.stop_execution(true)
		)
		panel.speed_changed.connect(func(mult: float) -> void:
			_speed_multiplier = maxf(0.25, mult)
			if command_runner != null:
				command_runner.set_speed_multiplier(_speed_multiplier)
		)
		panel.panel_frame_changed.connect(func(right_strip: float, collapsed: bool, safe_right: float, animated: bool) -> void:
			if overlay_ui != null:
				overlay_ui.set_safe_right_edge(safe_right)
				overlay_ui.hide_tile_hover()
			if camera_framer != null:
				camera_framer.apply_frame(right_strip, collapsed, animated)
		)
		panel.ui_capture_changed.connect(func(captured: bool) -> void:
			_ui_captured = captured
			if camera_framer != null:
				camera_framer.set_input_blocked(_ui_captured)
		)

	if tutorial_ui != null:
		tutorial_ui.ui_clicked.connect(func() -> void:
			if _audio != null:
				_audio.play_click()
		)
		tutorial_ui.hint_requested.connect(func() -> void:
			if command_runner != null:
				command_runner.stop_execution(false)
			restart()
			var hint_str := _lessons[_lesson_index].hint_code
			if panel != null:
				panel.set_code_text(hint_str)
				panel.set_status("Hint code inserted — click Run or Step to watch!", false)
		)
		tutorial_ui.next_lesson_requested.connect(func() -> void:
			_load_lesson(_lesson_index + 1)
		)
		tutorial_ui.lesson_selected.connect(func(idx: int) -> void:
			_load_lesson(idx)
		)
		tutorial_ui.exit_to_lobby_requested.connect(return_to_lobby)
		tutorial_ui.start_level_one_requested.connect(start_level_one)
		tutorial_ui.replay_tutorial_requested.connect(func() -> void: _load_lesson(0))

	if compass_widget != null:
		compass_widget.reset_requested.connect(func() -> void:
			if _audio != null:
				_audio.play_click()
		)
	if camera_framer != null and tile_inspector != null:
		camera_framer.camera_framed.connect(tile_inspector.refresh_selection_badge)
	if command_runner != null:
		command_runner.action_started.connect(func(action: CommandAction) -> void:
			_pending_action = action
		)
		command_runner.step_requested.connect(func(dir: Vector2i) -> void: try_step(dir))
		command_runner.reset_requested.connect(restart)
		command_runner.execution_state_changed.connect(func(running: bool) -> void:
			if panel != null:
				panel.set_running_state(running)
				panel.set_editor_locked(running)
		)
		if panel != null:
			panel.code_modified.connect(command_runner.on_source_modified)
			command_runner.highlight_clear_requested.connect(panel.clear_highlight)
			command_runner.status_requested.connect(panel.set_status)
			command_runner.line_highlight_requested.connect(func(line: int, is_err: bool) -> void:
				if is_err:
					panel.highlight_error_line(line)
				else:
					panel.highlight_line(line)
			)


func _sync_stats() -> void:
	if panel != null:
		panel.set_stats(_state.time_left, _state.starting_time, _state.stamina_left, _state.starting_stamina)
