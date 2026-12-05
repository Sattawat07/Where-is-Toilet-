extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	LevelProgress.save_path = "res://.godot/release_smoke_progress.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(LevelProgress.save_path))
	if change_scene_to_file("res://lobby.tscn") != OK:
		_fail("Lobby scene could not open.")
		return
	await create_timer(0.1).timeout
	var lobby := current_scene
	if lobby == null:
		_fail("Lobby did not become the current scene.")
		return
	lobby.get_node("MenuArea/Content/MenuSlot/MainMenu/CreditsButton").pressed.emit()
	var credits := lobby.get_node("MenuArea/Content/MenuSlot/CreditsMenu") as VBoxContainer
	var names := credits.get_node("Names") as Label
	if not credits.visible or not names.text.contains("SATTAWAT BOONTEM") or not names.text.contains("RONNAKON THANETTHAMMAKHUN") or not names.text.contains("RADTAPOL AIAMAUEAYUT"):
		_fail("Credits should list all three developers.")
		return
	credits.get_node("CreditsBack").pressed.emit()
	lobby.get_node("MenuArea/Content/MenuSlot/MainMenu/StartButton").pressed.emit()
	var levels := lobby.get_node("MenuArea/Content/MenuSlot/LevelsMenu") as VBoxContainer
	if not levels.visible:
		_fail("Start should show the level menu.")
		return
	levels.get_node("Level1Button").pressed.emit()
	if not (lobby.get_node("MenuArea/Content/MenuSlot/DifficultyMenu") as VBoxContainer).visible:
		_fail("Level 1 should show difficulty selection.")
		return

	if change_scene_to_file("res://loading/level_loading.tscn") != OK:
		_fail("Loading scene could not open.")
		return
	await create_timer(4.0).timeout
	if current_scene == null or current_scene.scene_file_path != "res://map.tscn":
		_fail("Loading did not reach the game scene.")
		return
	var director := current_scene.get_node("GameDirector") as GameDirector
	var panel := director.panel
	var audio := director.get("_audio") as GameAudio
	if audio == null or (audio.get("_normal") as AudioStreamPlayer).stream == null or (audio.get("_walk") as AudioStreamPlayer).stream == null:
		_fail("Music or walking sound failed to load.")
		return
	var settings := director.get("_settings") as GameSettings
	panel.open_settings(settings)
	var settings_modal := panel.get("_settings_modal") as SettingsModal
	if not settings_modal.visible:
		_fail("Settings modal should open.")
		return
	settings_modal.hide()
	panel.call("_emit_capture_state")
	var framer := director.camera_framer
	var yaw_before: float = framer.get("_target_yaw")
	framer.call("_orbit_by_pixels", Vector2(80.0, 0.0))
	if is_equal_approx(float(framer.get("_target_yaw")), yaw_before):
		_fail("Camera orbit control did not change its target.")
		return
	framer.reset_view()

	var state := director.get("_state") as GameState
	state.start_new_round(director.level_map.start_cell, Vector2i(22, 22), Vector2i(21, 21))
	director.restart()
	panel.set_code_text("moveRight(); moveUp(); moveRight(8); moveUp(); moveRight(2); moveUp(6);")
	panel.run_pressed.emit()
	await create_timer(6.5).timeout
	if not state.has_won or not (director.get("_win_cutscene") as WinCutscene).is_playing():
		_fail("Winning should start the end cutscene.")
		return
	await create_timer(10.0).timeout
	var result := panel.get("_result_modal") as ResultModal
	if not result.visible or (director.get("_win_cutscene") as WinCutscene).is_playing() or not director.hud.visible:
		_fail("The cutscene should finish and show the win result.")
		return

	director.restart()
	state.restore_state(director.level_map.start_cell, 5, 1, GameState.Outcome.RUNNING)
	director.try_step(Vector2i.LEFT)
	await create_timer(1.0).timeout
	if not state.has_lost or not result.visible or not (result.get("_heading") as Label).text.contains("STAMINA"):
		_fail("Resource loss should show the correct result.")
		return
	result.retry_requested.emit()
	if state.is_over or result.visible:
		_fail("Retry should restart the same round and close the result.")
		return

	current_scene.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(LevelProgress.save_path))
	print("Release flow regression checks passed.")
	quit(0)

func _fail(message: String) -> void:
	push_error(message)
	quit(1)
