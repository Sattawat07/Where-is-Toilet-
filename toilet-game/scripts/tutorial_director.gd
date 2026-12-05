class_name TutorialDirector
extends Node

const STEP_SECONDS := 0.22
const REWIND_SECONDS := 0.13
const LOBBY_PATH := "res://lobby.tscn"
const LEVEL_LOADING_PATH := "res://loading/level_loading.tscn"
const GOAL_STOP_OFFSET := 1.25
const UNDO_COLOR := Color("3a8d7a")
const BORDER_TILES := 7
const BORDER_TINT := Color(0.84, 0.88, 0.78)
const NEIGHBOR_DIRS: Array[Vector2i] = [
	Vector2i(1, 0),
	Vector2i(-1, 0),
	Vector2i(0, 1),
	Vector2i(0, -1),
]
const CONFETTI_BURST_SFX := "res://audio/sfx/confetti-burst.wav"
const CHEER_APPLAUSE_SFX := "res://audio/sfx/cheer-applause.ogg"

const GRASS_TILE := preload("res://models/Map/Models/Ground/Ground_Grass_A.glb")
const SAND_TILE := preload("res://models/Map/Models/Ground/Ground_Sand.glb")
const TOILET_MODEL := preload("res://models/Bath/toilet.glb")
const CONE_MODEL := preload("res://models/Street Props/Prop_Cone.glb")
const ROCK_MODEL := preload("res://models/Nature/Assets/Rock_2_D_Color1.gltf")
const TREE_MODEL := preload("res://models/Nature/Assets/Tree_2_B_Color1.gltf")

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
var _lessons: Array[Dictionary] = []
var _lesson_index := 0
var _moving := false
var _reached_goal_pending := false
var _ui_captured := false
var _speed_multiplier := 1.0
var _move_tween: Tween
var _audio: GameAudio
var _burst_sfx: AudioStreamPlayer
var _cheer_sfx: AudioStreamPlayer


func _ready() -> void:
	_settings = GameSettings.load_or_default()
	_define_lessons()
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
	get_tree().change_scene_to_file(LOBBY_PATH)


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
		if _state.resolve_step(false) == GameState.Outcome.LOST:
			_on_attempt_exhausted()
		if command_runner != null:
			command_runner.on_step_completed(false, _state.is_over, _state.cell)
		return false

	var from_cell := _state.cell
	var move_result := effect.apply_on_enter(_state, next_cell, cell_label)
	if path_trail != null:
		path_trail.record_step(from_cell, next_cell)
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

	var snap: TurnSnapshot = _history.pop_back()
	var cell_before := _state.cell
	var refund_time := snap.time_left - _state.time_left
	var refund_stamina := snap.stamina_left - _state.stamina_left
	_state.restore_state(snap.cell, snap.time_left, snap.stamina_left, snap.outcome)
	if returning_from_end:
		_audio.start_round()
	if path_trail != null and snap.cell != cell_before:
		path_trail.undo_step(cell_before, not _history_has_move(), level_map.start_cell)

	player.rotation.y = snap.player_rotation_y
	player.play_idle()
	_move_tween = create_tween()
	_move_tween.tween_property(player, "position", snap.player_position, REWIND_SECONDS)
	if command_runner != null:
		command_runner.restore_snapshot(snap.runner_snapshot)
	if overlay_ui != null and (refund_time > 0 or refund_stamina > 0):
		var popup := "+%ds  +%d ST" % [refund_time, refund_stamina] if refund_time > 0 else "+%d ST" % refund_stamina
		overlay_ui.show_float(popup, snap.player_position + Vector3.UP * 2.6, UNDO_COLOR)
	if tile_inspector != null:
		tile_inspector.refresh_selection_badge()
	_sync_stats()
	return true


func restart() -> void:
	if _move_tween != null:
		_move_tween.kill()
		_move_tween = null
	_moving = false
	_reached_goal_pending = false
	_history.clear()
	_state.reset_attempt()
	_audio.start_round()
	player.global_position = level_map.cell_to_world(level_map.start_cell)
	player.face_direction(Vector2i(1, 0))
	player.play_idle()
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


func _define_lessons() -> void:
	_lessons = [
		{
			"title": "1. Basic Movement (move)",
			"goal": "Type a move command on the right and click the green Run button to walk 4 tiles right to the toilet!",
			"syntax": "[color=#2a6f68]moveRight[/color]();\n[color=#9a8b7a]// Tip: pass a number for multiple steps:[/color]\n[color=#2a6f68]moveRight[/color]([color=#b85d19]4[/color]);",
			"tip": "Available directions: moveUp(), moveDown(), moveLeft(), moveRight(). Don't forget the semicolon ; at the end!",
			"hint_code": "// Walk 4 tiles right to the toilet\nmoveRight(4);",
			"required_keywords": [],
			"remind_text": "",
			"praise_text": "Great job! You reached the toilet. Click Next Lesson to learn repeat loops!",
			"grid": [
				"#,#,#,#,#",
				"S,.,.,.,T",
				"#,#,#,#,#",
			],
		},
		{
			"title": "2. Repeat Loops (repeat)",
			"goal": "Climb the 3-step staircase to the toilet using a repeat(3) { ... } loop instead of repeating yourself!",
			"syntax": "[color=#b0413e]repeat[/color]([color=#b85d19]3[/color]) {\n    [color=#2a6f68]moveRight[/color]();\n    [color=#2a6f68]moveUp[/color]();\n}",
			"tip": "Everything inside { ... } runs 3 times in order: Right -> Up -> Right -> Up -> Right -> Up!",
			"hint_code": "// Climb all 3 stairs with a loop\nrepeat(3) {\n    moveRight();\n    moveUp();\n}",
			"required_keywords": ["repeat"],
			"remind_text": "You reached the toilet, nice! Now solve it using repeat(3) { ... } to pass Lesson 2.",
			"praise_text": "Awesome! Loops keep your code short and clean. One final lesson left!",
			"grid": [
				"#,#,#,T,#",
				"#,#,.,.,#",
				"#,.,.,#,#",
				"S,.,#,#,#",
				"#,#,#,#,#",
			],
		},
		{
			"title": "3. Obstacle Check (if / else)",
			"goal": "Cones block the path! Combine repeat(6) with if (blocked(\"right\")) to dodge upward whenever blocked.",
			"syntax": "[color=#b0413e]repeat[/color]([color=#b85d19]6[/color]) {\n    [color=#b0413e]if[/color] ([color=#2a6f68]blocked[/color]([color=#4c7c34]\"right\"[/color])) {\n        [color=#2a6f68]moveUp[/color]();\n    } [color=#b0413e]else[/color] {\n        [color=#2a6f68]moveRight[/color]();\n    }\n}",
			"tip": "blocked(\"right\") checks the tile to your right before moving — so you never waste stamina bumping obstacles!",
			"hint_code": "// Smart auto-dodge in 6 steps!\nrepeat(6) {\n    if (blocked(\"right\")) {\n        moveUp();\n    } else {\n        moveRight();\n    }\n}",
			"required_keywords": ["if", "blocked"],
			"remind_text": "You made it! Now use if (blocked(\"right\")) in your code to master Lesson 3!",
			"praise_text": "Brilliant! You mastered all 3 core commands!",
			"grid": [
				"#,#,#,.,T",
				"#,.,.,.,#",
				"S,.,#,#,#",
				"#,#,#,#,#",
			],
		},
	]


func _load_lesson(index: int) -> void:
	_lesson_index = clampi(index, 0, _lessons.size() - 1)
	if command_runner != null:
		command_runner.stop_execution(false)

	var data: Dictionary = _lessons[_lesson_index]
	var raw_grid: Array = data["grid"] as Array
	var grid_lines: Array[String] = []
	for line_item in raw_grid:
		grid_lines.append(String(line_item))

	_rebuild_visual_stage(grid_lines)
	level_map.load_custom_lines(grid_lines)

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
			String(data["title"]),
			String(data["goal"]),
			String(data["syntax"]),
			String(data["tip"])
		)


func _rebuild_visual_stage(grid_lines: Array[String]) -> void:
	if ground_root == null or level_map == null or level_map.grid_origin == null:
		return
	for child in ground_root.get_children():
		child.free()

	var rows: Array[PackedStringArray] = []
	for line in grid_lines:
		rows.append(line.split(","))
	var h := rows.size()
	var w := rows[0].size() if h > 0 else 0
	var origin := level_map.grid_origin.position
	var tsize := level_map.tile_size

	for r in range(h):
		for c in range(w):
			var code := rows[r][c]
			var is_wall := (code == "#")
			var tile_scene := GRASS_TILE if is_wall else SAND_TILE
			var tile_node := tile_scene.instantiate() as Node3D
			var prefix := "B" if is_wall else "S"
			tile_node.name = "%s%d,%d" % [prefix, r + 1, c + 1]
			tile_node.position = Vector3(origin.x + float(c) * tsize, 2.0, origin.z + float(r) * tsize)
			ground_root.add_child(tile_node)

			if code == "T":
				var toilet := TOILET_MODEL.instantiate() as Node3D
				toilet.name = "TutorialToilet"
				toilet.scale = Vector3(4.0, 4.0, 4.0)
				toilet.rotation.y = deg_to_rad(-39.0)
				tile_node.add_child(toilet)
			elif is_wall:
				var is_adjacent_path := _has_walkable_neighbor(rows, c, r, w, h)
				if is_adjacent_path:
					var prop := _pick_obstacle_prop(c, r)
					tile_node.add_child(prop)

	_add_surrounding_grass(origin, w, h, tsize)


static func _has_walkable_neighbor(rows: Array[PackedStringArray], cx: int, cy: int, w: int, h: int) -> bool:
	for delta in NEIGHBOR_DIRS:
		var nx := cx + delta.x
		var ny := cy + delta.y
		if nx >= 0 and nx < w and ny >= 0 and ny < h:
			if rows[ny][nx] != "#":
				return true
	return false


static func _pick_obstacle_prop(cx: int, cy: int) -> Node3D:
	var selector := (cx * 3 + cy * 5) % 3
	if selector == 0:
		var cone := CONE_MODEL.instantiate() as Node3D
		cone.name = "Prop_Cone"
		cone.scale = Vector3(2.3, 2.3, 2.3)
		return cone
	if selector == 1:
		var rock := ROCK_MODEL.instantiate() as Node3D
		rock.name = "Rock_Obstacle"
		rock.scale = Vector3(1.15, 1.15, 1.15)
		rock.rotation.y = float(cx + cy) * 0.9
		return rock
	var tree := TREE_MODEL.instantiate() as Node3D
	tree.name = "Tree_Obstacle"
	tree.scale = Vector3(0.85, 0.85, 0.85)
	return tree


func _add_surrounding_grass(origin: Vector3, w: int, h: int, tsize: float) -> void:
	var sample := GRASS_TILE.instantiate()
	var grass_mesh_inst := sample.get_node("Ground_Grass_A") as MeshInstance3D
	var mat := grass_mesh_inst.get_active_material(0).duplicate() as StandardMaterial3D
	mat.albedo_color *= BORDER_TINT

	var total_w := w + BORDER_TILES * 2
	var total_h := h + BORDER_TILES * 2
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = grass_mesh_inst.mesh
	mm.instance_count = total_w * total_h - w * h

	var basis_scaled := Basis.from_scale(Vector3(1.002, 1.0, 1.002))
	var inner_rect := Rect2i(Vector2i.ZERO, Vector2i(w, h))
	var idx := 0
	for r in range(-BORDER_TILES, h + BORDER_TILES):
		for c in range(-BORDER_TILES, w + BORDER_TILES):
			if inner_rect.has_point(Vector2i(c, r)):
				continue
			var pos := Vector3(origin.x + float(c) * tsize, 2.0, origin.z + float(r) * tsize)
			mm.set_instance_transform(idx, Transform3D(basis_scaled, pos) * grass_mesh_inst.transform)
			idx += 1
	sample.free()

	var border_inst := MultiMeshInstance3D.new()
	border_inst.name = "SurroundingGrass"
	border_inst.multimesh = mm
	border_inst.material_override = mat
	border_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground_root.add_child(border_inst)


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
	var data: Dictionary = _lessons[_lesson_index]
	var req_keywords: Array = data["required_keywords"] as Array
	var clean_code := _strip_comments(panel.get_code_text() if panel != null else "")
	for kw_item in req_keywords:
		var kw := String(kw_item)
		if not _contains_identifier(clean_code, kw):
			_audio.play_click(0.82)
			player.play_idle()
			if tutorial_ui != null:
				tutorial_ui.show_feedback(String(data["remind_text"]), false)
			if panel != null:
				panel.set_status(String(data["remind_text"]), true)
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
		tutorial_ui.mark_lesson_cleared(is_last, String(data["praise_text"]))


func _on_attempt_exhausted() -> void:
	player.play_defeat()
	_audio.play_loss()
	if panel != null:
		panel.set_status("Ran out of stamina/time — click Reset or Fill Hint Code to try again!", true)
	if tutorial_ui != null:
		tutorial_ui.show_feedback("Oops! Click Reset (↻) or Fill Hint Code to try again.", false)


static func _strip_comments(code: String) -> String:
	var out := PackedStringArray()
	for line in code.split("\n"):
		var slash := line.find("//")
		out.append(line.substr(0, slash) if slash >= 0 else line)
	return "\n".join(out)


static func _contains_identifier(code: String, word: String) -> bool:
	var rx := RegEx.new()
	rx.compile("\\b" + word + "\\b")
	return rx.search(code) != null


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


func _setup_audio() -> void:
	_audio = GameAudio.new()
	_audio.name = "GameAudio"
	add_child(_audio)

	_burst_sfx = AudioStreamPlayer.new()
	_burst_sfx.bus = GameSettings.BUS_SFX
	_burst_sfx.volume_db = -2.5
	_burst_sfx.stream = _load_sfx(CONFETTI_BURST_SFX)
	add_child(_burst_sfx)

	_cheer_sfx = AudioStreamPlayer.new()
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
			var hint_str := String(_lessons[_lesson_index]["hint_code"])
			if panel != null:
				panel.set_code_text(hint_str)
				panel.set_status("Hint code inserted — click Run (▶) or Step (▶|) to watch!", false)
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
