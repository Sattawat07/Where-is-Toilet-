class_name PathTrailVisualizer
extends Node3D

const TRAIL_SHADER = preload("res://ui/walked_tile.gdshader")
const OVERLAY_HEIGHT := 0.09

@export var level_map: LevelMap

var _shared_mesh: PlaneMesh
var _shared_material: ShaderMaterial
var _cell_counts: Dictionary = {}
var _cell_meshes: Dictionary = {}


func _ready() -> void:
	var plane_size := (level_map.tile_size if level_map != null else 4.0) - 0.22
	_shared_mesh = PlaneMesh.new()
	_shared_mesh.size = Vector2(plane_size, plane_size)
	_shared_material = ShaderMaterial.new()
	_shared_material.shader = TRAIL_SHADER


func record_step(from_cell: Vector2i, to_cell: Vector2i) -> void:
	if _cell_counts.is_empty():
		_increment_cell(from_cell)
	_increment_cell(to_cell)


func undo_step(undone_to_cell: Vector2i, history_now_empty: bool, start_cell: Vector2i) -> void:
	_decrement_cell(undone_to_cell)
	if history_now_empty:
		_decrement_cell(start_cell)


func clear_trail() -> void:
	for mesh_val in _cell_meshes.values():
		var inst := mesh_val as MeshInstance3D
		if inst != null:
			inst.queue_free()
	_cell_meshes.clear()
	_cell_counts.clear()


func _increment_cell(cell: Vector2i) -> void:
	if level_map == null or not level_map.contains(cell):
		return
	var prev_count := int(_cell_counts.get(cell, 0))
	_cell_counts[cell] = prev_count + 1
	if prev_count == 0 and not _cell_meshes.has(cell):
		var inst := MeshInstance3D.new()
		inst.mesh = _shared_mesh
		inst.material_override = _shared_material
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(inst)
		inst.global_position = level_map.cell_plane_position(cell, OVERLAY_HEIGHT)
		inst.scale = Vector3(0.75, 1.0, 0.75)
		var pop := inst.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		pop.tween_property(inst, "scale", Vector3.ONE, 0.16)
		_cell_meshes[cell] = inst


func _decrement_cell(cell: Vector2i) -> void:
	if not _cell_counts.has(cell):
		return
	var next_count := int(_cell_counts[cell]) - 1
	if next_count <= 0:
		_cell_counts.erase(cell)
		if _cell_meshes.has(cell):
			var inst := _cell_meshes[cell] as MeshInstance3D
			_cell_meshes.erase(cell)
			if inst != null:
				inst.queue_free()
	else:
		_cell_counts[cell] = next_count
