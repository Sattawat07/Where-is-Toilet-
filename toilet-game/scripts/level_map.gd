class_name LevelMap
extends Node3D

const NO_CELL := Vector2i(-1, -1)
const OBSTACLE_PREFIXES := {
	"Tree": "Tree",
	"Rock": "Rock",
	"Prop_Cone": "Cone",
	"Prop_Barrier": "Barrier",
	"Prop_Bench": "Bench",
	"Prop_NewsBoxes": "News boxes",
	"Prop_Bollard": "Bollard",
	"Prop_Hydrant": "Hydrant",
	"Prop_Dumpster": "Dumpster",
	"Prop_Mailbox": "Mailbox",
}

@export_file("*.txt") var level_path := "res://data/level01.txt"
@export var tile_size := 4.0
@export var grid_origin: Marker3D
@export var ground_root: Node3D
@export var spawn_marker: Marker3D
@export var goal_marker: Marker3D

var _grid := LevelGrid.new()
var _effects: Dictionary = {}
var _boundary_effect := ObstacleTileEffect.new("Map edge")
var _loaded := false

var is_loaded: bool:
	get:
		return _loaded

var start_cell: Vector2i:
	get:
		return _grid.start

var goal_cell: Vector2i:
	get:
		return _grid.goal


func _ready() -> void:
	ensure_loaded()


func ensure_loaded() -> bool:
	if _loaded:
		return true
	if grid_origin == null or not _grid.load_from_file(level_path):
		return false
	_build_effects()
	_validate_markers()
	_loaded = true
	return true


func contains(cell: Vector2i) -> bool:
	return _grid.contains(cell)


func effect_at(cell: Vector2i) -> TileEffect:
	if not _grid.contains(cell):
		return _boundary_effect
	return _effects.get(cell, _boundary_effect) as TileEffect


func is_blocked(cell: Vector2i) -> bool:
	return not effect_at(cell).is_walkable()


func reset_effects() -> void:
	for effect_val in _effects.values():
		var effect := effect_val as TileEffect
		if effect != null:
			effect.reset()


func capture_effect_states() -> Dictionary:
	var snapshot: Dictionary = {}
	for cell in _effects.keys():
		var effect := _effects[cell] as TileEffect
		var data: Variant = effect.save_state()
		if data != null:
			snapshot[cell] = data
	return snapshot


func restore_effect_states(snapshot: Dictionary) -> void:
	for cell in _effects.keys():
		var effect := _effects[cell] as TileEffect
		if snapshot.has(cell):
			effect.load_state(snapshot[cell])
		else:
			effect.reset()


func cell_name(cell: Vector2i) -> String:
	if not _grid.contains(cell):
		return "map edge"
	var suffix := "%d,%d" % [cell.y + 1, cell.x + 1]
	if ground_root != null:
		for prefix in ["B", "S", "W"]:
			if ground_root.get_node_or_null(prefix + suffix) != null:
				return prefix + suffix
	return "B" + suffix


func cell_to_world(cell: Vector2i, extra_height := 0.0) -> Vector3:
	var y_offset := extra_height + effect_at(cell).get_elevation_offset()
	return grid_origin.global_position + Vector3(cell.x * tile_size, y_offset, cell.y * tile_size)


func cell_plane_position(cell: Vector2i, height_above_origin: float) -> Vector3:
	return grid_origin.global_position + Vector3(cell.x * tile_size, height_above_origin, cell.y * tile_size)


func screen_to_cell(camera: Camera3D, screen_point: Vector2) -> Vector2i:
	if camera == null or grid_origin == null or not _loaded:
		return NO_CELL
	var ray_origin := camera.project_ray_origin(screen_point)
	var ray_normal := camera.project_ray_normal(screen_point)
	var ground := Plane(Vector3.UP, grid_origin.global_position.y)
	var hit: Variant = ground.intersects_ray(ray_origin, ray_normal)
	if hit == null:
		return NO_CELL
	var local: Vector3 = (hit as Vector3) - grid_origin.global_position
	var column := floori(local.x / tile_size + 0.5)
	var row := floori(local.z / tile_size + 0.5)
	var cell := Vector2i(column, row)
	return cell if _grid.contains(cell) else NO_CELL


func _build_effects() -> void:
	_effects.clear()
	for row in range(_grid.height):
		for column in range(_grid.width):
			var cell := Vector2i(column, row)
			var code := _grid.code_at(cell)
			var obstacle := _detect_obstacle_name(cell) if code == "#" else ""
			_effects[cell] = TileEffectFactory.create_effect(code, obstacle)


func _detect_obstacle_name(cell: Vector2i) -> String:
	if ground_root == null:
		return "Obstacle"
	var tile := ground_root.get_node_or_null(cell_name(cell))
	if tile == null:
		return "Obstacle"
	for child in tile.get_children():
		var child_name := String(child.name)
		for prefix_key in OBSTACLE_PREFIXES.keys():
			var prefix := String(prefix_key)
			if child_name.begins_with(prefix):
				return String(OBSTACLE_PREFIXES[prefix])
	return "Obstacle"


func _validate_markers() -> void:
	if spawn_marker != null and spawn_marker.global_position.distance_to(cell_to_world(_grid.start)) > 0.1:
		push_error("PlayerSpawn does not match the level grid")
	if goal_marker != null and goal_marker.global_position.distance_to(cell_to_world(_grid.goal)) > 0.1:
		push_error("ToiletEntrance does not match the level grid")
