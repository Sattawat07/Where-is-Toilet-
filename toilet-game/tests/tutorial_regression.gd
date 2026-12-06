extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var scene := load("res://tutorial.tscn") as PackedScene
	var tutorial := scene.instantiate()
	root.add_child(tutorial)
	await process_frame
	var director := tutorial.get_node("TutorialDirector") as TutorialDirector
	var panel := director.panel
	var next_button := director.tutorial_ui.get("_next_btn") as Button
	var state := director.get("_state") as GameState
	var map_button := director.tutorial_ui.get("_map_button") as Button
	var map_page := director.tutorial_ui.get("_map_content") as VBoxContainer
	if director.level_map.goal_cell == Vector2i(-1, -1):
		_fail("Tutorial should load its first lesson map.")
		return
	if not director.overlay_ui.is_start_indicator_visible():
		_fail("The tutorial should show the player's starting position.")
		return
	map_button.pressed.emit()
	if not map_page.visible or map_button.text != "Lesson":
		_fail("The Map page should replace the lesson content in the same panel.")
		return
	map_button.pressed.emit()
	if map_page.visible or map_button.text != "Map":
		_fail("The Lesson button should return to the current lesson.")
		return

	director.call("_load_lesson", 1)
	if not director.overlay_ui.is_start_indicator_visible():
		_fail("A new lesson should show the player start arrow again.")
		return
	await _run_code(panel, "moveRight(); moveUp(); moveRight(); moveUp(); moveRight(); moveUp(); repeat(1) {}")
	if director.overlay_ui.is_start_indicator_visible():
		_fail("The tutorial start arrow should hide after walking.")
		return
	if not state.has_won or next_button.visible:
		_fail("An unused repeat block must not complete Lesson 2.")
		return
	await _run_code(panel, "repeat(1) { moveRight(); } moveUp(); moveRight(); moveUp(); moveRight(); moveUp();")
	if not state.has_won or next_button.visible:
		_fail("A one-time repeat must not count as a loop for Lesson 2.")
		return
	await _run_code(panel, "repeat(3) { moveRight(); moveUp(); }")
	if not state.has_won or not next_button.visible:
		_fail("Moves executed inside repeat should complete Lesson 2.")
		return
	var tutorial_trail := director.path_trail.get("_cell_counts") as Dictionary
	if not tutorial_trail.has(director.level_map.start_cell):
		_fail("The tutorial path should include the starting tile.")
		return

	director.call("_load_lesson", 2)
	await _run_code(panel, "moveRight(); moveUp(); moveRight(2); moveUp(); moveRight(); repeat(1) { if (blocked(\"right\")) {} }")
	if not state.has_won or next_button.visible or director.tutorial_ui.is_completion_open():
		_fail("Unused repeat and if blocks must not complete Lesson 3.")
		return
	await _run_code(panel, "repeat(1) { moveRight(); } if (blocked(\"right\")) { moveUp(); } else { moveUp(); } moveRight(2); moveUp(); moveRight();")
	if not state.has_won or director.tutorial_ui.is_completion_open():
		_fail("Separate repeat and if moves must not count as a combined solution.")
		return
	await _run_code(panel, "repeat(6) { if (blocked(\"right\")) { moveUp(); } else { moveRight(); } }")
	if not state.has_won:
		_fail("Executed moves inside repeat and if should complete Lesson 3.")
		return

	var goal_before := director.level_map.goal_cell
	var child_count := director.ground_root.get_child_count()
	var lessons: Array[TutorialLesson] = director.get("_lessons")
	var first_lesson := lessons[0]
	var original_lines := first_lesson.grid_lines
	first_lesson.grid_lines = ["S,?", "T,."]
	Engine.print_error_messages = false
	director.call("_load_lesson", 0)
	Engine.print_error_messages = true
	first_lesson.grid_lines = original_lines
	if director.get("_lesson_index") != 2 or director.level_map.goal_cell != goal_before or director.ground_root.get_child_count() != child_count:
		_fail("Invalid lesson data must keep the current map and lesson intact.")
		return

	tutorial.queue_free()
	await process_frame
	print("Tutorial regression checks passed.")
	quit(0)


func _run_code(panel: GamePanel, code: String) -> void:
	panel.set_code_text(code)
	panel.run_pressed.emit()
	await create_timer(2.2).timeout


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
