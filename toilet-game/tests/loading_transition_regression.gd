extends SceneTree

const LEVEL_LOADING := preload("res://loading/level_loading.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if change_scene_to_file("res://lobby.tscn") != OK:
		_fail("Lobby could not open.")
		return
	await create_timer(0.1).timeout
	current_scene.get_node("MenuArea/Content/MenuSlot/MainMenu/TutorialButton").pressed.emit()
	await create_timer(0.1).timeout
	if not _is_loading("res://tutorial.tscn"):
		_fail("Tutorial button should open the loading screen for the tutorial.")
		return
	await create_timer(4.0).timeout
	if not _is_scene("res://tutorial.tscn"):
		_fail("Tutorial loading should reach the tutorial.")
		return

	current_scene.get_node("TutorialDirector").return_to_lobby()
	await create_timer(0.1).timeout
	if not _is_loading("res://lobby.tscn"):
		_fail("Tutorial Home should load the lobby.")
		return
	await create_timer(4.0).timeout
	if not _is_scene("res://lobby.tscn"):
		_fail("Tutorial Home loading should reach the lobby.")
		return

	for won in [true, false]:
		if change_scene_to_file("res://map.tscn") != OK:
			_fail("Map could not open.")
			return
		await create_timer(0.2).timeout
		var director := current_scene.get_node("GameDirector") as GameDirector
		var state := director.get("_state") as GameState
		var outcome := GameState.Outcome.WON if won else GameState.Outcome.LOST
		state.restore_state(director.level_map.start_cell, 1, 1, outcome)
		if won:
			director.call("_show_win_popup")
		else:
			director.call("_show_loss_popup")
		var result := director.panel.get("_result_modal") as ResultModal
		if not result.visible:
			_fail("The result modal should be visible before returning Home.")
			return
		result.home_requested.emit()
		await create_timer(0.1).timeout
		if not _is_loading("res://lobby.tscn"):
			_fail("Result Home should load the lobby after %s." % ("win" if won else "loss"))
			return
		await create_timer(4.0).timeout
		if not _is_scene("res://lobby.tscn"):
			_fail("Result Home loading should reach the lobby.")
			return

	print("Loading transition regression checks passed.")
	quit(0)


func _is_loading(destination: String) -> bool:
	return _is_scene(LEVEL_LOADING.SCENE_PATH) and current_scene.get("level_scene") == destination


func _is_scene(path: String) -> bool:
	return current_scene != null and current_scene.scene_file_path == path


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
