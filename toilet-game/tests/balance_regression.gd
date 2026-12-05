extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var grid := LevelGrid.new()
	if not grid.load_from_file("res://data/level01.txt"):
		_fail("The level grid must load for balance checks.")
		return
	# A 19-step route from B9,1 to B1,12 that avoids water and obstacles.
	var route: Array[Vector2i] = []
	route.append(Vector2i(1, 8))
	for column in range(1, 10):
		route.append(Vector2i(column, 7))
	route.append(Vector2i(9, 6))
	route.append(Vector2i(10, 6))
	route.append(Vector2i(11, 6))
	for row in range(5, -1, -1):
		route.append(Vector2i(11, row))
	if route.size() != 19 or route.back() != grid.goal:
		_fail("The reference route no longer reaches the goal in 19 steps.")
		return
	var previous := grid.start
	for cell in route:
		if absi(cell.x - previous.x) + absi(cell.y - previous.y) != 1 or grid.code_at(cell) == "#" or grid.code_at(cell) == "~":
			_fail("Invalid reference step %s -> %s (tile %s)." % [previous, cell, grid.code_at(cell)])
			return
		previous = cell
	for difficulty in [GameSettings.Difficulty.EASY, GameSettings.Difficulty.MEDIUM, GameSettings.Difficulty.HARD]:
		var settings := GameSettings.new()
		settings.difficulty = difficulty
		var time_range := settings.get_time_range()
		var stamina_range := settings.get_stamina_range()
		if time_range.x > time_range.y or stamina_range.x > stamina_range.y:
			_fail("Difficulty ranges must have ascending bounds.")
			return
		for resources in [Vector2i(time_range.x, stamina_range.x), Vector2i(time_range.y, stamina_range.y)]:
			var attempt := GameState.new()
			attempt.start_new_round(grid.start, Vector2i(resources.x, resources.x), Vector2i(resources.y, resources.y))
			for cell in route:
				TileEffectFactory.create_effect(grid.code_at(cell)).apply_on_enter(attempt, cell, "")
				attempt.resolve_step(cell == grid.goal)
			if not attempt.has_won or attempt.time_left <= 0 or attempt.stamina_left <= 0:
				_fail("Every difficulty roll must allow the dry reference route to win.")
				return
	var hard := GameSettings.new()
	hard.difficulty = GameSettings.Difficulty.HARD
	if hard.get_time_range().x - route.size() > 3 or hard.get_stamina_range().x - route.size() > 2:
		_fail("The lowest Hard roll should leave only a small resource margin.")
		return
	print("Balance regression checks passed.")
	quit(0)


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
