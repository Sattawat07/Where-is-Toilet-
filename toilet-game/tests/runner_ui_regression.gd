extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var map_scene := load("res://map.tscn") as PackedScene
	var map := map_scene.instantiate()
	root.add_child(map)
	await process_frame

	var panel := map.get_node("HUD/GamePanel") as GamePanel
	var director := map.get_node("GameDirector") as GameDirector
	var editor := panel.find_child("CommandCodeEdit", true, false) as CodeEdit
	var state := director.get("_state") as GameState
	if editor == null or state == null:
		_fail("The map did not create the command editor or game state.")
		return
	var start := state.cell
	var initial_time := state.time_left

	editor.text = "moveRight();"
	panel.run_pressed.emit()
	if editor.editable:
		_fail("Run should lock the editor while commands execute.")
		return
	await create_timer(0.40).timeout
	if state.cell != start + Vector2i.RIGHT or state.time_left != initial_time - 1 or not editor.editable:
		_fail("Run did not complete and unlock the editor.")
		return

	panel.step_back_pressed.emit()
	await create_timer(0.20).timeout
	if state.cell != start or state.time_left != initial_time:
		_fail("Step Back did not restore the first move.")
		return

	editor.text = "moveUp();"
	panel.step_pressed.emit()
	await create_timer(0.40).timeout
	if state.cell != start + Vector2i.UP:
		_fail("Step did not use the current editor text: start=%s, cell=%s, status=%s." % [start, state.cell, panel.get("_status_label").text])
		return

	editor.text = "moveUp(2);"
	panel.run_pressed.emit()
	panel.stop_pressed.emit()
	await create_timer(0.30).timeout
	if state.cell != start + Vector2i.UP or not editor.editable:
		_fail("Stop should pause after the active move and unlock the editor.")
		return
	panel.run_pressed.emit()
	await create_timer(0.60).timeout
	if state.cell != start + Vector2i.UP * 2:
		_fail("Run should resume the remaining move after Stop.")
		return

	map.queue_free()
	await process_frame
	print("Runner UI regression checks passed.")
	quit(0)


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
