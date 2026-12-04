extends Node

const LevelGrid = preload("res://scripts/level_grid.gd")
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
@onready var _stats: Label = $"../HUD/Stats"
@onready var _message: Label = $"../HUD/Message"
@onready var _time_bar: ProgressBar = $"../HUD/TimeBar"
@onready var _stamina_bar: ProgressBar = $"../HUD/StaminaBar"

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
var _move_tween: Tween


func _ready() -> void:
	if not _level.load_from_file(LEVEL_PATH):
		set_process(false)
		set_physics_process(false)
		_message.text = "Level data could not load."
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
	_move_cooldown = maxf(0.0, _move_cooldown - delta)
	if _moving or _game_over or _move_cooldown > 0.0:
		return
	var direction := _held_direction()
	if direction != Vector2i.ZERO:
		try_step(direction)
		_move_cooldown = STEP_SECONDS


func _input(event: InputEvent) -> void:
	if not _wasd_test_enabled():
		return
	if not event is InputEventKey:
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
			_move_cooldown = STEP_SECONDS
		get_viewport().set_input_as_handled()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		get_tree().change_scene_to_file(LOBBY_PATH)


func try_step(direction: Vector2i) -> bool:
	if _moving or _game_over or direction == Vector2i.ZERO:
		return false
	var next_cell := _cell + direction
	if _level.is_blocked(next_cell):
		_stamina_left -= 1
		_message.text = "Blocked! -1 stamina"
		_update_stats()
		if _stamina_left <= 0:
			_finish(false)
		return false
	var tile_code: String = _level.code_at(next_cell)
	_time_left -= 1
	_stamina_left -= 1
	if tile_code == "~":
		_time_left -= 2
		_message.text = "Water! -3 seconds total"
	else:
		_message.text = "Moving to row %d, column %d" % [next_cell.y + 1, next_cell.x + 1]
	_cell = next_cell
	_moving = true
	_player.face_direction(direction)
	_player.play_walk()
	_move_tween = create_tween()
	_move_tween.tween_property(_player, "position", _world_position(_cell), STEP_SECONDS)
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
	if _wasd_test_enabled():
		_message.text = "TEST MODE: WASD move   R restart   Reach the toilet"
	else:
		_message.text = "Reach the toilet"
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
		_player.play_victory()
		_message.text = "Toilet reached!"
	else:
		_message.text = "Out of time or stamina."
	if _wasd_test_enabled():
		_message.text += " Press R to restart."


func _update_stats() -> void:
	_stats.text = "Time: %d    Stamina: %d" % [_time_left, _stamina_left]
	_time_bar.max_value = _starting_time
	_time_bar.value = max(0, _time_left)
	_stamina_bar.max_value = _starting_stamina
	_stamina_bar.value = max(0, _stamina_left)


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


func _wasd_test_enabled() -> bool:
	return OS.is_debug_build() and enable_wasd_test_controls
