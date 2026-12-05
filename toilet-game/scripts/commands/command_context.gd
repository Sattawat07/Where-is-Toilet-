class_name CommandContext
extends RefCounted

var _level_map: LevelMap
var _state: GameState

var current_cell: Vector2i:
	get:
		return _state.cell if _state != null else Vector2i.ZERO


func _init(level_map: LevelMap, state: GameState) -> void:
	_level_map = level_map
	_state = state


func is_direction_blocked(direction: Vector2i) -> bool:
	if _level_map == null or _state == null:
		return true
	return _level_map.is_blocked(_state.cell + direction)
