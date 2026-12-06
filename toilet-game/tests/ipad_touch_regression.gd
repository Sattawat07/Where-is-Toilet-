extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var scene := Node3D.new()
	root.add_child(scene)
	var camera := Camera3D.new()
	scene.add_child(camera)
	var framer := CameraFramer.new()
	framer.camera = camera
	scene.add_child(framer)
	await process_frame

	framer._input(_touch(0, Vector2(200, 200), true))
	if framer.is_dragging_camera():
		_fail("A tap should not rotate the camera.")
		return
	framer._input(_drag(0, Vector2(250, 220)))
	if not framer.is_dragging_camera() or is_zero_approx(float(framer.get("_target_yaw"))):
		_fail("Dragging one finger should orbit the camera.")
		return
	framer._input(_touch(0, Vector2(250, 220), false))
	if framer.is_dragging_camera():
		_fail("Lifting the finger should end orbiting.")
		return
	framer._input(_touch(0, Vector2(200, 200), true))
	framer.suppress_single_touch()
	var yaw_before_selection := float(framer.get("_target_yaw"))
	framer._input(_drag(0, Vector2(250, 220)))
	if not is_equal_approx(float(framer.get("_target_yaw")), yaw_before_selection):
		_fail("A held tile selection should prevent camera orbiting.")
		return
	framer._input(_touch(0, Vector2(250, 220), false))
	framer._input(_touch(0, Vector2(200, 200), true))
	framer._input(_touch(1, Vector2(300, 200), true))
	if not framer.is_dragging_camera():
		_fail("Two fingers should start a camera gesture.")
		return
	var yaw_before_pair := float(framer.get("_target_yaw"))
	framer._input(_drag(1, Vector2(350, 230)))
	if float(framer.get("_target_zoom")) >= 1.0:
		_fail("Spreading two fingers should zoom in.")
		return
	if (framer.get("_target_pan") as Vector3).is_zero_approx():
		_fail("Dragging two fingers should pan the map.")
		return
	if not is_equal_approx(float(framer.get("_target_yaw")), yaw_before_pair):
		_fail("Two fingers should pan and zoom without rotating.")
		return
	var yaw_before_button := float(framer.get("_target_yaw"))
	framer.rotate_left()
	framer.rotate_right()
	if not is_equal_approx(float(framer.get("_target_yaw")), yaw_before_button):
		_fail("Touch rotation buttons should rotate in opposite directions.")
		return
	framer._input(_touch(1, Vector2(350, 230), false))
	if framer.is_dragging_camera():
		_fail("Releasing a finger should end the camera gesture.")
		return
	framer._input(_drag(0, Vector2(240, 240)))
	if not is_equal_approx(float(framer.get("_target_yaw")), yaw_before_pair):
		_fail("The remaining finger must stay suppressed until lifted.")
		return
	framer._input(_touch(0, Vector2(240, 240), false))
	framer.set_input_blocked(true)
	framer._input(_touch(1, Vector2(300, 200), true))
	if framer.is_dragging_camera():
		_fail("A modal should block camera gestures.")
		return
	var inspector := TileInspector.new()
	inspector.set("_selection_start", Vector2i(2, 3))
	inspector.set("_selection_end", Vector2i(4, 5))
	if not inspector._cell_is_selected(Vector2i(3, 4)) or inspector._cell_is_selected(Vector2i(5, 4)):
		_fail("A tap inside the selected tiles should be able to clear them.")
		return
	inspector.free()
	print("iPad touch regression checks passed.")
	scene.queue_free()
	quit()


func _touch(index: int, position: Vector2, pressed: bool) -> InputEventScreenTouch:
	var touch := InputEventScreenTouch.new()
	touch.index = index
	touch.position = position
	touch.pressed = pressed
	return touch


func _drag(index: int, position: Vector2) -> InputEventScreenDrag:
	var drag := InputEventScreenDrag.new()
	drag.index = index
	drag.position = position
	return drag


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
