extends Node

const LevelGrid = preload("res://scripts/level_grid.gd")
const LevelProgress = preload("res://scripts/level_progress.gd")
const LEVEL_PATH := "res://data/level01.txt"
const LOBBY_PATH := "res://lobby.tscn"
const STEP_SECONDS := 0.22
const TILE_SIZE := 4.0

# Temporary keyboard controls for testing the level in Godot.
# Exported release builds ignore this switch; future code commands can call try_step().
@export var enable_wasd_test_controls := true

@onready var _player = $"../Player"
@onready var _grid_origin: Marker3D = $"../GridOrigin"
@onready var _spawn_marker: Marker3D = $"../PlayerSpawn"
@onready var _goal_marker: Marker3D = $"../ToiletEntrance"
@onready var _panel = $"../HUD/GamePanel"
@onready var _tile_inspector = $"../TileInspector"

var _level = LevelGrid.new()
var _cell := Vector2i.ZERO
var _starting_time := 0
var _starting_stamina := 0
var _time_left := 0
var _stamina_left := 0
var _move_cooldown := 0.0
var _held_keys: Dictionary = {}
var _moving := false
var _game_over := false
var _speed_multiplier := 1.0
var _move_tween: Tween


func _ready() -> void:
	_panel.reset_pressed.connect(restart)
	_panel.speed_changed.connect(_on_speed_changed)
	if not _level.load_from_file(LEVEL_PATH):
		set_process(false)
		set_physics_process(false)
		_panel.set_status("⚠️ Level data could not load.", true)
		return
	if _spawn_marker.global_position.distance_to(_world_position(_level.start)) > 0.1:
		push_error("PlayerSpawn does not match the level grid")
	if _goal_marker.global_position.distance_to(_world_position(_level.goal)) > 0.1:
		push_error("ToiletEntrance does not match the level grid")
	_starting_time = randi_range(41, 49)
	_starting_stamina = randi_range(38, 46)
	restart()


func _physics_process(delta: float) -> void:
	if not _wasd_test_enabled():
		return
	if _panel.is_code_edit_focused() or _panel.is_modal_open():
		_held_keys.clear()
		return
	_move_cooldown = maxf(0.0, _move_cooldown - delta)
	if _moving or _game_over or _move_cooldown > 0.0:
		return
	var direction := _held_direction()
	if direction != Vector2i.ZERO:
		try_step(direction)
		_move_cooldown = _step_duration()


func _input(event: InputEvent) -> void:
	if not _wasd_test_enabled():
		return
	if not event is InputEventKey:
		return
	if _panel.is_code_edit_focused() or _panel.is_modal_open():
		_held_keys.clear()
		return
	var key: Key = event.keycode
	if key == KEY_NONE:
		key = DisplayServer.keyboard_get_keycode_from_physical(event.physical_keycode)
	if key == KEY_NONE:
		key = event.physical_keycode
	if key in [KEY_W, KEY_A, KEY_S, KEY_D]:
		_held_keys[key] = event.pressed
	if not event.pressed or event.echo:
		return
	if key == KEY_R:
		restart()
		get_viewport().set_input_as_handled()
		return
	var direction := _direction_for_key(key)
	if direction != Vector2i.ZERO:
		if not _moving and not _game_over and _move_cooldown <= 0.0:
			try_step(direction)
			_move_cooldown = _step_duration()
		get_viewport().set_input_as_handled()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and not _panel.is_modal_open():
		get_viewport().set_input_as_handled()
		get_tree().change_scene_to_file(LOBBY_PATH)


func try_step(direction: Vector2i) -> bool:
	if _moving or _game_over or direction == Vector2i.ZERO:
		return false
	var next_cell := _cell + direction
	if _level.is_blocked(next_cell):
		_stamina_left -= 1
		var target_label := "B%d,%d" % [next_cell.y + 1, next_cell.x + 1] if _level.contains(next_cell) else "map edge"
		_panel.set_status("🚫 Blocked at %s · -1 stamina" % target_label, true)
		_panel.show_float("-1⚡", _player.global_position + Vector3.UP * 2.6, Color("d9534f"))
		_player.play_bump()
		_tile_inspector.flash_cell(next_cell)
		_update_stats()
		if _stamina_left <= 0:
			_finish(false)
		return false
	var tile_code: String = _level.code_at(next_cell)
	_time_left -= 1
	_stamina_left -= 1
	_panel.clear_status()
	if tile_code == "~":
		_time_left -= 2
		_panel.show_float("-3s  -1⚡", _world_position(next_cell) + Vector3.UP * 2.6, Color("4687b6"))
	else:
		_panel.show_float("-1s  -1⚡", _world_position(next_cell) + Vector3.UP * 2.6, Color("f08a24"))
	_cell = next_cell
	_moving = true
	_player.face_direction(direction)
	_player.play_walk()
	var target_position := _world_position(_cell)
	if _cell == _level.goal:
		target_position -= Vector3(float(direction.x), 0.0, float(direction.y)) * 1.45
	_move_tween = create_tween()
	_move_tween.tween_property(_player, "position", target_position, _step_duration())
	_move_tween.finished.connect(_on_step_finished)
	_update_stats()
	return true


func restart() -> void:
	if _move_tween != null:
		_move_tween.kill()
		_move_tween = null
	_cell = _level.start
	_time_left = _starting_time
	_stamina_left = _starting_stamina
	_move_cooldown = 0.0
	_held_keys.clear()
	_moving = false
	_game_over = false
	_player.global_position = _spawn_marker.global_position
	_player.play_idle()
	_panel.clear_highlight()
	_panel.clear_status()
	_update_stats()


func _on_step_finished() -> void:
	_moving = false
	_player.play_idle()
	if _time_left <= 0 or _stamina_left <= 0:
		_finish(false)
	elif _cell == _level.goal:
		_finish(true)


func _finish(won: bool) -> void:
	_game_over = true
	if won:
		LevelProgress.complete_level_one()
		_player.play_victory()
		_panel.set_status("🏁 Toilet reached!", false)
		_panel.show_float("🏁 Goal!", _player.global_position + Vector3.UP * 3.0, Color("3da35d"))
	else:
		_panel.set_status("💀 Out of time or stamina.", true)
		_panel.show_float("💀 Out!", _player.global_position + Vector3.UP * 3.0, Color("d9534f"))


func _update_stats() -> void:
	_panel.set_stats(_time_left, _starting_time, _stamina_left, _starting_stamina)


func _world_position(cell: Vector2i) -> Vector3:
	var position := _grid_origin.global_position + Vector3(cell.x * TILE_SIZE, 0.0, cell.y * TILE_SIZE)
	if _level.code_at(cell) == "~":
		position.y -= 0.2
	return position


func _held_direction() -> Vector2i:
	if _held_keys.get(KEY_W, false):
		return Vector2i.UP
	if _held_keys.get(KEY_S, false):
		return Vector2i.DOWN
	if _held_keys.get(KEY_A, false):
		return Vector2i.LEFT
	if _held_keys.get(KEY_D, false):
		return Vector2i.RIGHT
	return Vector2i.ZERO


func _direction_for_key(key: Key) -> Vector2i:
	match key:
		KEY_W:
			return Vector2i.UP
		KEY_S:
			return Vector2i.DOWN
		KEY_A:
			return Vector2i.LEFT
		KEY_D:
			return Vector2i.RIGHT
	return Vector2i.ZERO


func _on_speed_changed(multiplier: float) -> void:
	_speed_multiplier = maxf(0.25, multiplier)


func _step_duration() -> float:
	return STEP_SECONDS / _speed_multiplier


func _wasd_test_enabled() -> bool:
	return OS.is_debug_build() and enable_wasd_test_controls
