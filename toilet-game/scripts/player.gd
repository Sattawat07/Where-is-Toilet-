extends Node3D

@onready var _animations: AnimationPlayer = $Model/AnimationPlayer


func _ready() -> void:
	_animations.get_animation("Idle").loop_mode = Animation.LOOP_LINEAR
	_animations.get_animation("Walk").loop_mode = Animation.LOOP_LINEAR
	play_idle()


func face_direction(cell_delta: Vector2i) -> void:
	rotation.y = atan2(float(cell_delta.x), float(cell_delta.y))


func play_idle() -> void:
	_animations.play("Idle", 0.15)


func play_walk() -> void:
	_animations.play("Walk", 0.1)


func play_victory() -> void:
	_animations.play("Victory", 0.2)
