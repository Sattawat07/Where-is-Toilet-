class_name PathTrailVisualizer
extends Node3D

const TRAIL_SHADER = preload("res://ui/walked_tile.gdshader")
const OVERLAY_HEIGHT := 0.09
const PREVIEW_HEIGHT := 0.065

@export var level_map: LevelMap

var _shared_mesh: PlaneMesh
var _preview_mesh: PlaneMesh
var _shared_material: ShaderMaterial
var _preview_material: StandardMaterial3D
var _cell_counts: Dictionary = {}
var _cell_meshes: Dictionary = {}
var _preview_meshes: Array[MeshInstance3D] = []


func _ready() -> void:
	var tile_w := level_map.tile_size if level_map != null else 4.0
	var plane_size := tile_w - 0.22
	_shared_mesh = PlaneMesh.new()
	_shared_mesh.size = Vector2(plane_size, plane_size)
	_shared_material = ShaderMaterial.new()
	_shared_material.shader = TRAIL_SHADER

	_preview_mesh = PlaneMesh.new()
	_preview_mesh.size = Vector2(tile_w * 0.46, tile_w * 0.46)
	_preview_material = StandardMaterial3D.new()
	_preview_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_preview_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_preview_material.albedo_color = Color(1.0, 0.84, 0.28, 0.42)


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
	clear_solution_preview()


func show_solution_preview(cells: Array[Vector2i]) -> void:
	clear_solution_preview()
	if level_map == null:
		return
	for idx in range(cells.size()):
		var cell := cells[idx]
		if not level_map.contains(cell):
			continue
		var inst := MeshInstance3D.new()
		inst.mesh = _preview_mesh
		inst.material_override = _preview_material
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(inst)
		inst.global_position = level_map.cell_plane_position(cell, PREVIEW_HEIGHT)
		inst.scale = Vector3(0.2, 1.0, 0.2)
		var tw := inst.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(inst, "scale", Vector3.ONE, 0.18).set_delay(float(idx) * 0.014)
		_preview_meshes.append(inst)


func clear_solution_preview() -> void:
	for inst in _preview_meshes:
		if inst != null:
			inst.queue_free()
	_preview_meshes.clear()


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
