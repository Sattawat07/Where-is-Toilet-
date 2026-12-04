class_name WetFloorTrapEffect
extends TrapTileEffect

const EXTRA_TIME := 2
const EXTRA_STAMINA := 2


func get_description() -> String:
	return "Wet floor (+%ds, +%d⚡)" % [EXTRA_TIME, EXTRA_STAMINA]


func get_extra_time() -> int:
	return EXTRA_TIME


func get_extra_stamina() -> int:
	return EXTRA_STAMINA


func get_trap_status(cell_label: String) -> String:
	return "⚠️ Wet floor at %s · -3s / -3 stamina" % cell_label
