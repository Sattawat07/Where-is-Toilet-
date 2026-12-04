extends Node

var _targets: Array[Node3D] = []
var _base_rotations: Array[Vector3] = []
var _amplitudes: Array[float] = []
var _phases: Array[float] = []
var _elapsed := 0.0


func _ready() -> void:
	var map_root := get_parent()
	var index := 0
	for plant in map_root.get_node("ProbGroud").get_children():
		if plant is Node3D:
			_register(plant, 0.08, index)
			index += 1
	for tile in map_root.get_node("GROUND").get_children():
		for prop in tile.get_children():
			if prop is MeshInstance3D and prop.name.begins_with("Ground_"):
				prop.scale = Vector3(1.001, 1.0, 1.001)
				if prop.name == "Ground_Sand":
					prop.position.y += 0.0005
			elif prop is Node3D and prop.name.begins_with("Tree_"):
				_register(prop, 0.015, index)
				index += 1


func _process(delta: float) -> void:
	_elapsed += delta
	for index in range(_targets.size()):
		var sway := sin(_elapsed * 1.4 + _phases[index]) * _amplitudes[index]
		var base := _base_rotations[index]
		_targets[index].rotation = Vector3(
			base.x + sin(_elapsed * 1.1 + _phases[index]) * _amplitudes[index] * 0.4,
			base.y,
			base.z + sway
		)


func _register(target: Node3D, amplitude: float, index: int) -> void:
	_targets.append(target)
	_base_rotations.append(target.rotation)
	_amplitudes.append(amplitude)
	_phases.append(index * 1.7)
