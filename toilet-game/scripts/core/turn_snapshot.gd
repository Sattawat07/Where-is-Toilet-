class_name TurnSnapshot
extends RefCounted

var cell := Vector2i.ZERO
var player_position := Vector3.ZERO
var player_rotation_y := 0.0
var time_left := 0
var stamina_left := 0
var outcome := GameState.Outcome.RUNNING
var effect_states: Dictionary = {}
var runner_snapshot: Dictionary = {}
