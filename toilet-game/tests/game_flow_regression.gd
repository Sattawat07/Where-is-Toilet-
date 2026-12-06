extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	LevelProgress.save_path = "res://.godot/game_flow_regression_progress.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(LevelProgress.save_path))
	var scene := load("res://map.tscn") as PackedScene
	var map := scene.instantiate()
	root.add_child(map)
	await process_frame
	var director := map.get_node("GameDirector") as GameDirector
	var panel := map.get_node("HUD/GamePanel") as GamePanel
	var editor := panel.find_child("CommandCodeEdit", true, false) as CodeEdit
	var state := director.get("_state") as GameState
	var settings := director.get("_settings") as GameSettings
	var level := director.level_map
	if editor == null or state == null or settings == null or level == null:
		_fail("The game scene did not create its controls and state.")
		return
	if not director.overlay_ui.is_start_indicator_visible():
		_fail("The player start arrow should be visible when the game opens.")
		return
	settings.difficulty = GameSettings.Difficulty.HARD
	panel.new_round_requested.emit()
	if state.starting_time < 22 or state.starting_time > 25 or state.starting_stamina < 21 or state.starting_stamina > 24:
		_fail("Selecting a new Hard round should use the Hard resource ranges.")
		return

	state.start_new_round(level.start_cell, Vector2i(22, 22), Vector2i(21, 21))
	director.restart()
	editor.text = "moveRight(); moveUp(); moveRight(8); moveUp(); moveRight(2); moveUp(6);"
	panel.run_pressed.emit()
	await create_timer(6.5).timeout
	if not state.has_won or state.cell != level.goal_cell or state.time_left != 3 or state.stamina_left != 2:
		_fail("The lowest Hard roll should win by following the 19-step dry route.")
		return
	if director.overlay_ui.is_start_indicator_visible():
		_fail("The player start arrow should hide after the first successful move.")
		return
	var trail_counts := director.path_trail.get("_cell_counts") as Dictionary
	if not trail_counts.has(level.start_cell):
		_fail("The walked path should include the starting tile.")
		return

	director.step_back()
	await create_timer(0.2).timeout
	if state.is_over or state.cell != level.goal_cell + Vector2i.DOWN or state.time_left != 4 or state.stamina_left != 3:
		_fail("Step Back should restore the step before winning and refund its resources.")
		return

	director.restart()
	if state.cell != level.start_cell or state.time_left != 22 or state.stamina_left != 21:
		_fail("Restart should restore the same Hard roll at the start.")
		return
	if not director.overlay_ui.is_start_indicator_visible():
		_fail("Restart should show the player start arrow again.")
		return

	state.restore_state(level.start_cell, 1, 5, GameState.Outcome.RUNNING)
	director.try_step(Vector2i.RIGHT)
	await create_timer(0.3).timeout
	if not state.has_lost or state.time_left != 0 or state.stamina_left != 4:
		_fail("Running out of time should lose on the finishing step.")
		return
	director.step_back()
	await create_timer(0.2).timeout
	if state.is_over or state.cell != level.start_cell or state.time_left != 1 or state.stamina_left != 5:
		_fail("Step Back should recover from a loss.")
		return
	if not trail_counts.is_empty():
		_fail("Stepping back the only move should clear the walked path.")
		return

	state.restore_state(level.start_cell, 5, 1, GameState.Outcome.RUNNING)
	director.try_step(Vector2i.LEFT)
	if not state.has_lost or state.cell != level.start_cell or state.time_left != 5 or state.stamina_left != 0:
		_fail("Walking into the map edge should cost stamina and cause a loss at zero.")
		return
	director.step_back()
	await create_timer(0.2).timeout
	if state.is_over or state.cell != level.start_cell or state.time_left != 5 or state.stamina_left != 1:
		_fail("Step Back should refund a blocked move after a loss.")
		return

	map.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(LevelProgress.save_path))
	print("Game flow regression checks passed.")
	quit(0)


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
