class_name TurnRewind
extends RefCounted

var snapshot: TurnSnapshot
var previous_cell := Vector2i.ZERO
var refund_time := 0
var refund_stamina := 0
var code_changed := false
var has_move_remaining := false
