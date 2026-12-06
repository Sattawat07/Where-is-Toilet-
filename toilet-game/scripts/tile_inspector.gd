class_name TileInspector
extends Node3D

const OUTLINE_SHADER = preload("res://ui/tile_outline.gdshader")
const NO_CELL := LevelMap.NO_CELL
const TOUCH_HOLD_MS := 450
const TOUCH_MOVE_THRESHOLD_PX := 8.0

@export var level_map: LevelMap
@export var camera: Camera3D
@export var camera_framer: CameraFramer
@export var overlay_ui: MapOverlayUI
@export var panel: GamePanel
@export var compass_widget: CompassWidget
@export var extra_blocker: Control

var _hover_cell := NO_CELL
var _last_mouse_pos := Vector2(-1.0, -1.0)
var _selection_start := NO_CELL
var _selection_end := NO_CELL
var _selection_anchor := NO_CELL
var _selection_badge_text := ""
var _dragging := false
var _touch_index := -1
var _touch_start_position := Vector2.ZERO
var _touch_start_msec := 0
var _touch_selecting := false
var _touch_cancelled := false
var _hover_overlay: MeshInstance3D
var _selection_overlays: Node3D


func _ready() -> void:
	if level_map == null or not level_map.ensure_loaded():
		set_process(false)
		set_process_unhandled_input(false)
		return
	_hover_overlay = _make_outline()
	_hover_overlay.visible = false
	add_child(_hover_overlay)
	_selection_overlays = Node3D.new()
	_selection_overlays.name = "SelectedTiles"
	add_child(_selection_overlays)
	if camera_framer != null:
		camera_framer.quick_right_clicked.connect(clear_selection)


func _process(_delta: float) -> void:
	if _touch_index >= 0 and not _touch_cancelled and not _touch_selecting and Time.get_ticks_msec() - _touch_start_msec >= TOUCH_HOLD_MS and (camera_framer == null or not camera_framer.is_dragging_camera()):
		var held_cell := _cell_at_screen(_touch_start_position)
		if held_cell != NO_CELL:
			_touch_selecting = true
			if camera_framer != null:
				camera_framer.suppress_single_touch()
			_selection_start = held_cell
			_selection_end = held_cell
			_update_selection()
	if _touch_index >= 0:
		if overlay_ui != null:
			overlay_ui.hide_tile_hover()
		return
	if camera_framer != null and camera_framer.is_dragging_camera():
		if _hover_cell != NO_CELL:
			_set_hover(NO_CELL)
		return
	var mouse_position := get_viewport().get_mouse_position()
	var cell := _cell_at_screen(mouse_position)
	var cell_changed := cell != _hover_cell
	var mouse_moved := mouse_position != _last_mouse_pos
	_last_mouse_pos = mouse_position
	if cell_changed:
		_set_hover(cell)
	if _dragging and _selection_start != _selection_end:
		overlay_ui.hide_tile_hover()
	elif cell != NO_CELL and (cell_changed or mouse_moved):
		var effect := level_map.effect_at(cell)
		overlay_ui.show_tile_hover(level_map.cell_name(cell), effect.get_description(), mouse_position)
	if _dragging and cell != NO_CELL and cell != _selection_end:
		_selection_end = cell
		_update_selection()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_handle_screen_touch(event as InputEventScreenTouch)
		return
	if event is InputEventScreenDrag:
		_handle_screen_drag(event as InputEventScreenDrag)
		return
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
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
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if camera_framer != null and camera_framer.is_dragging_camera():
		return
	var mouse_event := event as InputEventMouseButton
	if _is_pointer_blocked(mouse_event.position):
		return
	if mouse_event.pressed:
		get_viewport().gui_release_focus()
	if mouse_event.button_index == MOUSE_BUTTON_LEFT and mouse_event.pressed:
		var cell := _cell_at_screen(mouse_event.position)
		if cell == NO_CELL:
			return
		if _selection_start != NO_CELL and _cell_is_selected(cell):
			clear_selection()
			get_viewport().set_input_as_handled()
			return
		_dragging = true
		_selection_start = cell
		_selection_end = cell
		_update_selection()
		get_viewport().set_input_as_handled()


func _handle_screen_touch(event: InputEventScreenTouch) -> void:
	if event.pressed:
		if _touch_index >= 0:
			_touch_cancelled = true
			if _touch_selecting:
				clear_selection()
				_touch_selecting = false
			return
		if _is_pointer_blocked(event.position):
			return
		_touch_index = event.index
		_touch_start_position = event.position
		_touch_start_msec = Time.get_ticks_msec()
		_touch_selecting = false
		_touch_cancelled = false
		return
	if event.index != _touch_index:
		return
	if _touch_selecting:
		var cell := _cell_at_screen(event.position)
		if cell != NO_CELL and cell != _selection_end:
			_selection_end = cell
			_update_selection()
	elif not _touch_cancelled and event.position.distance_to(_touch_start_position) <= TOUCH_MOVE_THRESHOLD_PX:
		var cell := _cell_at_screen(event.position)
		if cell != NO_CELL:
			if _selection_start != NO_CELL and _cell_is_selected(cell):
				clear_selection()
			else:
				_selection_start = cell
				_selection_end = cell
				_update_selection()
	_touch_index = -1
	_touch_selecting = false
	_touch_cancelled = false


func _handle_screen_drag(event: InputEventScreenDrag) -> void:
	if event.index != _touch_index:
		return
	if _touch_selecting:
		var cell := _cell_at_screen(event.position)
		if cell != NO_CELL and cell != _selection_end:
			_selection_end = cell
			_update_selection()
	elif event.position.distance_to(_touch_start_position) > TOUCH_MOVE_THRESHOLD_PX:
		_touch_cancelled = true


func refresh_selection_badge() -> void:
	if overlay_ui == null:
		return
	if _selection_badge_text.is_empty() or _selection_anchor == NO_CELL or (panel != null and panel.is_modal_open()):
		overlay_ui.hide_selection_badge()
		return
	overlay_ui.show_selection_badge_world(_selection_badge_text, level_map.cell_plane_position(_selection_anchor, 0.3))


func clear_selection() -> void:
	_dragging = false
	_selection_start = NO_CELL
	_selection_end = NO_CELL
	_selection_anchor = NO_CELL
	_selection_badge_text = ""
	if _selection_overlays != null:
		for overlay in _selection_overlays.get_children():
			overlay.queue_free()
	if overlay_ui != null:
		overlay_ui.hide_selection_badge()


func _cell_is_selected(cell: Vector2i) -> bool:
	return cell.x >= mini(_selection_start.x, _selection_end.x) and cell.x <= maxi(_selection_start.x, _selection_end.x) and cell.y >= mini(_selection_start.y, _selection_end.y) and cell.y <= maxi(_selection_start.y, _selection_end.y)


func flash_cell(cell: Vector2i) -> void:
	if level_map == null or not level_map.contains(cell):
		return
	var flash := _make_overlay(Color(0.95, 0.2, 0.17, 0.7))
	add_child(flash)
	flash.global_position = level_map.cell_plane_position(cell, 0.2)
	var tween := create_tween()
	tween.tween_property(flash, "transparency", 1.0, 0.45)
	tween.tween_callback(flash.queue_free)


func _cell_at_screen(screen_point: Vector2) -> Vector2i:
	if _is_pointer_blocked(screen_point):
		return NO_CELL
	return level_map.screen_to_cell(camera, screen_point)


func _is_pointer_blocked(screen_point: Vector2) -> bool:
	var over_panel := panel != null and panel.is_pointer_over_panel(screen_point)
	var over_compass := compass_widget != null and compass_widget.visible and compass_widget.get_global_rect().has_point(screen_point)
	var over_extra := false
	if extra_blocker != null and extra_blocker.visible:
		if extra_blocker.has_method("is_blocking_point"):
			over_extra = bool(extra_blocker.call("is_blocking_point", screen_point))
		else:
			over_extra = extra_blocker.get_global_rect().has_point(screen_point)
	return over_panel or over_compass or over_extra


func _set_hover(cell: Vector2i) -> void:
	_hover_cell = cell
	_hover_overlay.visible = cell != NO_CELL
	if cell == NO_CELL:
		overlay_ui.hide_tile_hover()
		return
	_hover_overlay.global_position = level_map.cell_plane_position(cell, 0.16)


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
	for row in range(first_row, last_row + 1):
		for column in range(first_column, last_column + 1):
			var cell := Vector2i(column, row)
			var overlay := _make_overlay(Color(1.0, 0.76, 0.18, 0.32))
			_selection_overlays.add_child(overlay)
			overlay.global_position = level_map.cell_plane_position(cell, 0.12)
			match level_map.effect_at(cell).get_category():
				TileEffect.Category.BLOCKED:
					blocked += 1
				TileEffect.Category.WATER:
					water += 1
				_:
					walkable += 1
	var columns := last_column - first_column + 1
	var rows := last_row - first_row + 1
	var total := columns * rows
	if total > 1:
		_selection_badge_text = "%d tiles (%d×%d) · Open %d · Blocked %d · Water %d" % [total, columns, rows, walkable, blocked, water]
	else:
		var single_effect := level_map.effect_at(_selection_end)
		_selection_badge_text = "%s · %s" % [level_map.cell_name(_selection_end), single_effect.get_description()]
	_selection_anchor = Vector2i(last_column, first_row)
	refresh_selection_badge()


func _make_outline() -> MeshInstance3D:
	var plane_size := level_map.tile_size - 0.08
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(plane_size, plane_size)
	var material := ShaderMaterial.new()
	material.shader = OUTLINE_SHADER
	var overlay := MeshInstance3D.new()
	overlay.mesh = mesh
	overlay.material_override = material
	overlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return overlay


func _make_overlay(color: Color) -> MeshInstance3D:
	var plane_size := level_map.tile_size - 0.12
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(plane_size, plane_size)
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
