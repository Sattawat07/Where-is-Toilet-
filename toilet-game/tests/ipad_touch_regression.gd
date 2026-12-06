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
		_fail("One finger should not move the camera.")
		return
	framer._input(_touch(1, Vector2(300, 200), true))
	if not framer.is_dragging_camera():
		_fail("Two fingers should start a camera gesture.")
		return
	var drag := InputEventScreenDrag.new()
	drag.index = 1
	drag.position = Vector2(350, 230)
	framer._input(drag)
	if float(framer.get("_target_zoom")) >= 1.0:
		_fail("Spreading two fingers should zoom in.")
		return
	if (framer.get("_target_pan") as Vector3).is_zero_approx():
		_fail("Dragging two fingers should pan the map.")
		return
	if is_zero_approx(float(framer.get("_target_yaw"))):
		_fail("Twisting two fingers should rotate the map.")
		return
	framer._input(_touch(1, Vector2(350, 230), false))
	if framer.is_dragging_camera():
		_fail("Releasing a finger should end the camera gesture.")
		return
	framer.set_input_blocked(true)
	framer._input(_touch(1, Vector2(300, 200), true))
	if framer.is_dragging_camera():
		_fail("A modal should block camera gestures.")
		return
	print("iPad touch regression checks passed.")
	scene.queue_free()
	quit()


func _touch(index: int, position: Vector2, pressed: bool) -> InputEventScreenTouch:
	var touch := InputEventScreenTouch.new()
	touch.index = index
	touch.position = position
	touch.pressed = pressed
	return touch


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
