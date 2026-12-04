extends Node3D

const LevelGrid = preload("res://scripts/level_grid.gd")
const OUTLINE_SHADER = preload("res://ui/tile_outline.gdshader")
const LEVEL_PATH := "res://data/level01.txt"
const TILE_SIZE := 4.0
const NO_CELL := Vector2i(-1, -1)

@onready var _camera: Camera3D = $"../MapCamera"
@onready var _grid_origin: Marker3D = $"../GridOrigin"
@onready var _panel = $"../HUD/GamePanel"

var _level = LevelGrid.new()
var _hover_cell := NO_CELL
var _selection_start := NO_CELL
var _selection_end := NO_CELL
var _selection_anchor := NO_CELL
var _selection_badge_text := ""
var _dragging := false
var _hover_overlay: MeshInstance3D
var _selection_overlays: Node3D


func _ready() -> void:
	if not _level.load_from_file(LEVEL_PATH):
		set_process(false)
		set_process_unhandled_input(false)
		_panel.show_tile("Map data unavailable", "", "")
		return
	_hover_overlay = _make_outline()
	_hover_overlay.visible = false
	add_child(_hover_overlay)
	_selection_overlays = Node3D.new()
	_selection_overlays.name = "SelectedTiles"
	add_child(_selection_overlays)
	_panel.clear_tile()


func _process(_delta: float) -> void:
	var mouse_position := get_viewport().get_mouse_position()
	var cell := _cell_at_screen(mouse_position)
	if cell != _hover_cell:
		_set_hover(cell)
	if _dragging and _selection_start != _selection_end:
		_panel.hide_tile_hover()
	elif cell != NO_CELL:
		_panel.show_tile_hover(_cell_name(cell), _tile_description(cell), mouse_position)
	if _dragging and cell != NO_CELL and cell != _selection_end:
		_selection_end = cell
		_update_selection()
	if not _selection_badge_text.is_empty() and _selection_anchor != NO_CELL and not _panel.is_modal_open():
		_panel.show_selection_badge(_selection_badge_text, _camera.unproject_position(_overlay_position(_selection_anchor, 0.3)))
	elif _panel.is_modal_open():
		_panel.hide_selection_badge()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and _dragging:
		_dragging = false
		var release_cell := _cell_at_screen(event.position)
		if release_cell != NO_CELL and release_cell != _selection_end:
			_selection_end = release_cell
			_update_selection()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton:
		return
	if _panel.is_pointer_over_panel(event.position):
		return
	if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		_clear_selection()
		get_viewport().set_input_as_handled()
	elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var cell := _cell_at_screen(event.position)
		if cell == NO_CELL:
			return
		_dragging = true
		_selection_start = cell
		_selection_end = cell
		_update_selection()
		get_viewport().set_input_as_handled()


func _cell_at_screen(screen_point: Vector2) -> Vector2i:
	if _panel.is_pointer_over_panel(screen_point):
		return NO_CELL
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
		_panel.hide_tile_hover()
		return
	_hover_overlay.global_position = _overlay_position(cell, 0.16)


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
	var total := columns * rows
	var summary := "%d tile%s (%d × %d)\n✅ %d Walkable   🚫 %d Blocked\n💧 %d Water   ⚠️ %d Traps" % [
		total, "" if total == 1 else "s", columns, rows, walkable, blocked, water, traps
	]
	_panel.show_tile(_cell_name(_selection_end), _tile_description(_selection_end), summary)
	if total > 1:
		_selection_badge_text = "%d tiles · ✅%d 🚫%d 💧%d" % [total, walkable, blocked, water]
		if traps > 0:
			_selection_badge_text += " ⚠️%d" % traps
		_selection_anchor = Vector2i(last_column, first_row)
		_panel.show_selection_badge(_selection_badge_text, _camera.unproject_position(_overlay_position(_selection_anchor, 0.3)))
	else:
		_selection_badge_text = ""
		_selection_anchor = NO_CELL
		_panel.hide_selection_badge()


func _clear_selection() -> void:
	_dragging = false
	_selection_start = NO_CELL
	_selection_end = NO_CELL
	_selection_anchor = NO_CELL
	_selection_badge_text = ""
	for overlay in _selection_overlays.get_children():
		overlay.queue_free()
	_panel.hide_selection_badge()
	_panel.clear_tile()


func flash_cell(cell: Vector2i) -> void:
	if not _level.contains(cell):
		return
	var flash := _make_overlay(Color(0.95, 0.2, 0.17, 0.7))
	add_child(flash)
	flash.global_position = _overlay_position(cell, 0.2)
	var tween := create_tween()
	tween.tween_property(flash, "transparency", 1.0, 0.45)
	tween.tween_callback(flash.queue_free)


func _make_outline() -> MeshInstance3D:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(TILE_SIZE - 0.08, TILE_SIZE - 0.08)
	var material := ShaderMaterial.new()
	material.shader = OUTLINE_SHADER
	var overlay := MeshInstance3D.new()
	overlay.mesh = mesh
	overlay.material_override = material
	overlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return overlay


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


func _tile_description(cell: Vector2i) -> String:
	match _level.code_at(cell):
		"#":
			return "%s — blocked" % _obstacle_name(cell)
		"~":
			return "Water (+2s extra)"
		"S":
			return "Start"
		"T":
			return "Toilet entrance"
		"W", "N":
			return "Trap"
	return "Walkable"


func _obstacle_name(cell: Vector2i) -> String:
	var tile := get_node_or_null("../GROUND/" + _cell_name(cell))
	if tile == null:
		return "Obstacle"
	for child in tile.get_children():
		var child_name := String(child.name)
		if child_name.begins_with("Tree"):
			return "Tree"
		if child_name.begins_with("Rock"):
			return "Rock"
		if child_name.begins_with("Prop_Cone"):
			return "Cone"
		if child_name.begins_with("Prop_Barrier"):
			return "Barrier"
		if child_name.begins_with("Prop_Bench"):
			return "Bench"
		if child_name.begins_with("Prop_NewsBoxes"):
			return "News boxes"
		if child_name.begins_with("Prop_Bollard"):
			return "Bollard"
		if child_name.begins_with("Prop_Hydrant"):
			return "Hydrant"
		if child_name.begins_with("Prop_Dumpster"):
			return "Dumpster"
		if child_name.begins_with("Prop_Mailbox"):
			return "Mailbox"
		if child_name.to_lower().begins_with("toilet"):
			return "Toilet"
	return "Obstacle"
