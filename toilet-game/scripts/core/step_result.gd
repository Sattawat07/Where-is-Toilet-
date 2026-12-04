class_name StepResult
extends RefCounted

var allowed := true
var time_cost := 0
var stamina_cost := 0
var triggers_win := false
var float_text := ""
var float_color := Color.WHITE
var status_text := ""
var is_alert := false


static func moved(
	p_time_cost: int,
	p_stamina_cost: int,
	p_float_text: String,
	p_float_color: Color,
	p_status_text := "",
	p_is_alert := false,
	p_triggers_win := false
) -> StepResult:
	var result := StepResult.new()
	result.allowed = true
	result.time_cost = p_time_cost
	result.stamina_cost = p_stamina_cost
	result.float_text = p_float_text
	result.float_color = p_float_color
	result.status_text = p_status_text
	result.is_alert = p_is_alert
	result.triggers_win = p_triggers_win
	return result


static func blocked(
	p_stamina_cost: int,
	p_float_text: String,
	p_float_color: Color,
	p_status_text: String
) -> StepResult:
	var result := StepResult.new()
	result.allowed = false
	result.time_cost = 0
	result.stamina_cost = p_stamina_cost
	result.float_text = p_float_text
	result.float_color = p_float_color
	result.status_text = p_status_text
	result.is_alert = true
	return result
