class_name GoalTileEffect
extends TileEffect


func get_category() -> Category:
	return Category.GOAL


func get_description() -> String:
	return "Toilet (Goal)"


func apply_on_enter(state: GameState, next_cell: Vector2i, _cell_label: String) -> StepResult:
	state.move_to(next_cell)
	state.spend_resources(BASE_STEP_TIME, BASE_STEP_STAMINA)
	return StepResult.moved(
		BASE_STEP_TIME,
		BASE_STEP_STAMINA,
		"-%ds  -%d ST" % [BASE_STEP_TIME, BASE_STEP_STAMINA],
		COLOR_STEP,
		"",
		false,
		true
	)
