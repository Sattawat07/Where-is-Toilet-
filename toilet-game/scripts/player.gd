class_name PlayerActor
extends Node3D

@onready var _model: Node3D = $Model
@onready var _animations: AnimationPlayer = $Model/AnimationPlayer
var _bump_tween: Tween


func _ready() -> void:
	_animations.get_animation("Idle").loop_mode = Animation.LOOP_LINEAR
	_animations.get_animation("Walk").loop_mode = Animation.LOOP_LINEAR
	play_idle()


func face_direction(cell_delta: Vector2i) -> void:
	if cell_delta != Vector2i.ZERO:
		rotation.y = atan2(float(cell_delta.x), float(cell_delta.y))


func play_idle() -> void:
	_animations.play("Idle", 0.15)


func play_walk() -> void:
	_animations.play("Walk", 0.1)


func play_victory() -> void:
	_animations.play("Victory", 0.2)


func play_defeat() -> void:
	if _animations.has_animation("Defeat"):
		_animations.get_animation("Defeat").loop_mode = Animation.LOOP_NONE
		_animations.play("Defeat", 0.2)
	elif _animations.has_animation("Death"):
		_animations.get_animation("Death").loop_mode = Animation.LOOP_NONE
		_animations.play("Death", 0.2)


func play_cutscene_animation(animation_name: StringName) -> void:
	if _animations.has_animation(animation_name):
		_animations.play(animation_name, 0.1)


func hold_cutscene_pose() -> void:
	_animations.pause()


func play_bump() -> void:
	if _bump_tween != null:
		_bump_tween.kill()
	_model.position = Vector3.ZERO
	_bump_tween = create_tween()
	_bump_tween.tween_property(_model, "position:z", 0.22, 0.06)
	_bump_tween.tween_property(_model, "position:z", -0.08, 0.08)
	_bump_tween.tween_property(_model, "position:z", 0.0, 0.06)
