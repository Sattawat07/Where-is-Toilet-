extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var state := GameState.new()
	state.start_new_round(Vector2i.ZERO, Vector2i(1, 1), Vector2i(2, 2))
	state.spend_resources(3, 5)
	if state.time_left != 0 or state.stamina_left != 0:
		_fail("Resources must stop at zero after an expensive move.")
		return
	if state.resolve_step(false) != GameState.Outcome.LOST:
		_fail("Depleted resources must end the round.")
		return

	var runner := CommandRunner.new()
	root.add_child(runner)
	var previous_program := {
		"active": true,
		"stack": [{"node": MoveCommand.new(Vector2i.RIGHT, 1, 1)}],
		"attempted_steps": 1,
		"last_line": 1,
		"code_dirty": false,
		"source_revision": 0,
	}
	if not runner.restore_snapshot(previous_program) or not runner.is_running():
		_fail("Step Back should restore an unchanged program.")
		return
	runner.on_source_modified()
	if not runner.source_changed_since(previous_program):
		_fail("Editing code must invalidate an older program snapshot.")
		return
	if runner.restore_snapshot(previous_program) or runner.is_running():
		_fail("Step Back must not resume code from before an edit.")
		return

	var requested_steps: Array[Vector2i] = []
	var reported_errors: Array[String] = []
	runner.configure(null, state)
	runner.step_requested.connect(func(direction: Vector2i) -> void: requested_steps.append(direction))
	runner.status_requested.connect(func(message: String, is_alert: bool) -> void:
		if is_alert:
			reported_errors.append(message)
	)
	if runner.step_once("moveWrong();", false, false) or reported_errors.is_empty():
		_fail("The runner should report parser errors without a GamePanel.")
		return
	if not runner.step_once("moveRight();", false, false) or requested_steps != [Vector2i.RIGHT]:
		_fail("The runner should request a parsed step without a GamePanel.")
		return

	print("Core regression checks passed.")
	quit(0)


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
