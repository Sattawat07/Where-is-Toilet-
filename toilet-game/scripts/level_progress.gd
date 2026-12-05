class_name LevelProgress
extends RefCounted

const SAVE_PATH := "user://level_progress.cfg"

static var _cleared_in_session := false
static var save_path := SAVE_PATH


static func level_one_completed() -> bool:
	if _cleared_in_session:
		return true
	var progress := ConfigFile.new()
	return progress.load(save_path) == OK and progress.get_value("levels", "level_one_completed", false) == true


static func complete_level_one() -> void:
	_cleared_in_session = true
	var progress := ConfigFile.new()
	progress.load(save_path)
	progress.set_value("levels", "level_one_completed", true)
	var result := progress.save(save_path)
	if result != OK:
		push_warning("Could not save level progress: %s" % error_string(result))
