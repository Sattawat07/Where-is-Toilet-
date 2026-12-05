class_name WalkableTileEffect
extends TileEffect

var _label: String


func _init(label := "Walkable") -> void:
	_label = label


func get_description() -> String:
	return _label
