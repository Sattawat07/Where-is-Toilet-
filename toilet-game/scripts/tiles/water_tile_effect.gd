class_name WaterTileEffect
extends TileEffect

const EXTRA_TIME := 2
const SINK_OFFSET := -0.2


func get_category() -> Category:
	return Category.WATER


func get_description() -> String:
	return "Water (+%ds extra)" % EXTRA_TIME


func get_elevation_offset() -> float:
	return SINK_OFFSET


func get_step_cost() -> Vector2i:
	return Vector2i(BASE_STEP_TIME + EXTRA_TIME, BASE_STEP_STAMINA)


func apply_on_enter(state: GameState, next_cell: Vector2i, _cell_label: String) -> StepResult:
	var total_time := BASE_STEP_TIME + EXTRA_TIME
	state.move_to(next_cell)
	state.spend_resources(total_time, BASE_STEP_STAMINA)
	return StepResult.moved(
		total_time,
		BASE_STEP_STAMINA,
		"-%ds  -%d ST" % [total_time, BASE_STEP_STAMINA],
		COLOR_WATER
	)
