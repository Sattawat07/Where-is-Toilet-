class_name TileEffect
extends RefCounted

enum Category {
	WALKABLE,
	BLOCKED,
	WATER,
	TRAP,
	GOAL,
}

const BASE_STEP_TIME := 1
const BASE_STEP_STAMINA := 1
const COLOR_STEP := Color("f08a24")
const COLOR_WATER := Color("4687b6")
const COLOR_TRAP := Color("c96a1b")
const COLOR_ALERT := Color("d9534f")


func is_walkable() -> bool:
	return true


func get_category() -> Category:
	return Category.WALKABLE


func get_description() -> String:
	return "Walkable"


func get_elevation_offset() -> float:
	return 0.0


func apply_on_enter(state: GameState, next_cell: Vector2i, _cell_label: String) -> StepResult:
	state.move_to(next_cell)
	state.spend_resources(BASE_STEP_TIME, BASE_STEP_STAMINA)
	return StepResult.moved(
		BASE_STEP_TIME,
		BASE_STEP_STAMINA,
		"-%ds  -%d ST" % [BASE_STEP_TIME, BASE_STEP_STAMINA],
		COLOR_STEP
	)


func apply_on_blocked(state: GameState, cell_label: String) -> StepResult:
	state.spend_resources(0, BASE_STEP_STAMINA)
	return StepResult.blocked(
		BASE_STEP_STAMINA,
		"-%d ST" % BASE_STEP_STAMINA,
		COLOR_ALERT,
		"Blocked at %s · -1 stamina" % cell_label
	)


func reset() -> void:
	pass


func save_state() -> Variant:
	return null


func load_state(_state_data: Variant) -> void:
	pass
