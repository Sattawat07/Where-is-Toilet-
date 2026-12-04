extends Node3D

const LevelGrid = preload("res://scripts/level_grid.gd")
const LEVEL_PATH := "res://data/level01.txt"
const TILE_SIZE := 4.0
const NO_CELL := Vector2i(-1, -1)

@onready var _camera: Camera3D = $"../MapCamera"
@onready var _grid_origin: Marker3D = $"../GridOrigin"
@onready var _tile_info: Label = $"../HUD/TileInfo"
@onready var _selection_info: Label = $"../HUD/SelectionInfo"

var _level = LevelGrid.new()
var _hover_cell := NO_CELL
var _selection_start := NO_CELL
var _selection_end := NO_CELL
var _dragging := false
var _hover_overlay: MeshInstance3D
var _selection_overlays: Node3D


func _ready() -> void:
	if not _level.load_from_file(LEVEL_PATH):
		set_process(false)
		set_process_unhandled_input(false)
		_tile_info.text = "Map data unavailable"
		return
	_hover_overlay = _make_overlay(Color(0.2, 0.7, 1.0, 0.42))
	_hover_overlay.visible = false
	add_child(_hover_overlay)
	_selection_overlays = Node3D.new()
	_selection_overlays.name = "SelectedTiles"
	add_child(_selection_overlays)
	_tile_info.text = "Hover over a tile to inspect it"
	_selection_info.text = "Selected: 0 tiles"


func _process(_delta: float) -> void:
	var cell := _cell_at_screen(get_viewport().get_mouse_position())
	if cell != _hover_cell:
		_set_hover(cell)
	if _dragging and cell != NO_CELL and cell != _selection_end:
		_selection_end = cell
		_update_selection()


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton:
		return
	if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		_clear_selection()
		get_viewport().set_input_as_handled()
	elif event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var cell := _cell_at_screen(event.position)
			if cell == NO_CELL:
				return
			_dragging = true
			_selection_start = cell
			_selection_end = cell
			_update_selection()
			get_viewport().set_input_as_handled()
		elif _dragging:
			_dragging = false
			var cell := _cell_at_screen(event.position)
			if cell != NO_CELL and cell != _selection_end:
				_selection_end = cell
				_update_selection()
			get_viewport().set_input_as_handled()


func _cell_at_screen(screen_point: Vector2) -> Vector2i:
	var ray_origin := _camera.project_ray_origin(screen_point)
	var ray_normal := _camera.project_ray_normal(screen_point)
	var ground := Plane(Vector3.UP, _grid_origin.global_position.y)
	var hit: Variant = ground.intersects_ray(ray_origin, ray_normal)
	if hit == null:
		return NO_CELL
	var local: Vector3 = hit - _grid_origin.global_position
	var column := floori(local.x / TILE_SIZE + 0.5)
	var row := floori(local.z / TILE_SIZE + 0.5)
	var cell := Vector2i(column, row)
	if not _level.contains(cell):
		return NO_CELL
	return cell


func _set_hover(cell: Vector2i) -> void:
	_hover_cell = cell
	_hover_overlay.visible = cell != NO_CELL
	if cell == NO_CELL:
		_tile_info.text = "Hover over a tile to inspect it"
		return
	_hover_overlay.global_position = _overlay_position(cell, 0.16)
	_tile_info.text = "%s  •  %s" % [_cell_name(cell), _tile_description(_level.code_at(cell))]


func _update_selection() -> void:
	for overlay in _selection_overlays.get_children():
		overlay.queue_free()
	var first_column := mini(_selection_start.x, _selection_end.x)
	var last_column := maxi(_selection_start.x, _selection_end.x)
	var first_row := mini(_selection_start.y, _selection_end.y)
	var last_row := maxi(_selection_start.y, _selection_end.y)
	var walkable := 0
	var blocked := 0
	var water := 0
	var traps := 0
	for row in range(first_row, last_row + 1):
		for column in range(first_column, last_column + 1):
			var cell := Vector2i(column, row)
			var overlay := _make_overlay(Color(1.0, 0.76, 0.18, 0.32))
			_selection_overlays.add_child(overlay)
			overlay.global_position = _overlay_position(cell, 0.12)
			match _level.code_at(cell):
				"#":
					blocked += 1
				"~":
					water += 1
				"W", "N":
					traps += 1
				_:
					walkable += 1
	var columns := last_column - first_column + 1
	var rows := last_row - first_row + 1
	_selection_info.text = "Selected: %d tiles (%d x %d)\nWalkable %d  Blocked %d\nWater %d  Traps %d" % [columns * rows, columns, rows, walkable, blocked, water, traps]


func _clear_selection() -> void:
	_dragging = false
	_selection_start = NO_CELL
	_selection_end = NO_CELL
	for overlay in _selection_overlays.get_children():
		overlay.queue_free()
	_selection_info.text = "Selected: 0 tiles"


func _make_overlay(color: Color) -> MeshInstance3D:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(TILE_SIZE - 0.12, TILE_SIZE - 0.12)
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = color
	var overlay := MeshInstance3D.new()
	overlay.mesh = mesh
	overlay.material_override = material
	overlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return overlay


func _overlay_position(cell: Vector2i, height: float) -> Vector3:
	return _grid_origin.global_position + Vector3(cell.x * TILE_SIZE, height, cell.y * TILE_SIZE)


func _cell_name(cell: Vector2i) -> String:
	var suffix := "%d,%d" % [cell.y + 1, cell.x + 1]
	for prefix in ["B", "S", "W"]:
		if get_node_or_null("../GROUND/" + prefix + suffix) != null:
			return prefix + suffix
	return suffix


func _tile_description(code: String) -> String:
	match code:
		"#":
			return "Blocked: -1 stamina if hit"
		"~":
			return "Water: +2 time to enter"
		"S":
			return "Start"
		"T":
			return "Toilet entrance"
		"W", "N":
			return "Trap"
	return "Walkable"
