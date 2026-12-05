class_name GameState
extends RefCounted

enum Outcome {
	RUNNING,
	WON,
	LOST,
}

var _start_cell := Vector2i.ZERO
var _cell := Vector2i.ZERO
var _starting_time := 0
var _starting_stamina := 0
var _time_left := 0
var _stamina_left := 0
var _outcome := Outcome.RUNNING

var cell: Vector2i:
	get:
		return _cell

var starting_time: int:
	get:
		return _starting_time

var starting_stamina: int:
	get:
		return _starting_stamina

var time_left: int:
	get:
		return _time_left

var stamina_left: int:
	get:
		return _stamina_left

var outcome: Outcome:
	get:
		return _outcome

var is_over: bool:
	get:
		return _outcome != Outcome.RUNNING

var has_won: bool:
	get:
		return _outcome == Outcome.WON

var has_lost: bool:
	get:
		return _outcome == Outcome.LOST


func start_new_round(start_cell: Vector2i, time_range: Vector2i, stamina_range: Vector2i) -> void:
	_start_cell = start_cell
	_starting_time = randi_range(time_range.x, time_range.y)
	_starting_stamina = randi_range(stamina_range.x, stamina_range.y)
	reset_attempt()


func reset_attempt() -> void:
	_cell = _start_cell
	_time_left = _starting_time
	_stamina_left = _starting_stamina
	_outcome = Outcome.RUNNING


func move_to(next_cell: Vector2i) -> void:
	_cell = next_cell


func spend_resources(time_cost: int, stamina_cost: int) -> void:
	_time_left = maxi(0, _time_left - maxi(0, time_cost))
	_stamina_left = maxi(0, _stamina_left - maxi(0, stamina_cost))


func resolve_step(reached_goal: bool) -> Outcome:
	if _time_left <= 0 or _stamina_left <= 0:
		_outcome = Outcome.LOST
	elif reached_goal:
		_outcome = Outcome.WON
	return _outcome


func restore_state(p_cell: Vector2i, p_time_left: int, p_stamina_left: int, p_outcome: Outcome) -> void:
	_cell = p_cell
	_time_left = p_time_left
	_stamina_left = p_stamina_left
	_outcome = p_outcome
