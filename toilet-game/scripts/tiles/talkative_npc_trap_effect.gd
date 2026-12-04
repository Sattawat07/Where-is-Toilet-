class_name TalkativeNpcTrapEffect
extends TrapTileEffect

const FIRST_VISIT_TIME := 5

var _visited := false


func get_description() -> String:
	if _visited:
		return "Talkative NPC (already chatted)"
	return "Talkative NPC (+%ds first visit)" % FIRST_VISIT_TIME


func get_extra_time() -> int:
	return 0 if _visited else FIRST_VISIT_TIME


func get_trap_status(cell_label: String) -> String:
	if _visited:
		return ""
	return "⚠️ Chatty stranger at %s · -%ds extra" % [cell_label, FIRST_VISIT_TIME]


func _on_triggered() -> void:
	_visited = true


func reset() -> void:
	_visited = false


func save_state() -> Variant:
	return _visited


func load_state(state_data: Variant) -> void:
	_visited = bool(state_data)
