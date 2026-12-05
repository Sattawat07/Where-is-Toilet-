class_name ObstacleTileEffect
extends TileEffect

var _obstacle_name: String


func _init(obstacle_name := "Obstacle") -> void:
	_obstacle_name = obstacle_name


func is_walkable() -> bool:
	return false


func get_category() -> Category:
	return Category.BLOCKED


func get_description() -> String:
	return "%s — blocked" % _obstacle_name
