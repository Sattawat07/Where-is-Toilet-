class_name TrapTileEffect
extends TileEffect


func get_category() -> Category:
	return Category.TRAP


func get_extra_time() -> int:
	return 0


func get_extra_stamina() -> int:
	return 0


func get_trap_status(_cell_label: String) -> String:
	return ""


func apply_on_enter(state: GameState, next_cell: Vector2i, cell_label: String) -> StepResult:
	var total_time := BASE_STEP_TIME + get_extra_time()
	var total_stamina := BASE_STEP_STAMINA + get_extra_stamina()
	var status := get_trap_status(cell_label)
	state.move_to(next_cell)
	state.spend_resources(total_time, total_stamina)
	_on_triggered()
	return StepResult.moved(
		total_time,
		total_stamina,
		"-%ds  -%d ST" % [total_time, total_stamina],
		COLOR_TRAP,
		status,
		not status.is_empty()
	)


func _on_triggered() -> void:
	pass
