class_name LevelProgress
extends RefCounted

const SAVE_PATH := "user://level_progress.cfg"

static var _cleared_in_session := false


static func level_one_completed() -> bool:
	if _cleared_in_session:
		return true
	var progress := ConfigFile.new()
	return progress.load(SAVE_PATH) == OK and progress.get_value("levels", "level_one_completed", false) == true


static func complete_level_one() -> void:
	_cleared_in_session = true
	var progress := ConfigFile.new()
	progress.load(SAVE_PATH)
	progress.set_value("levels", "level_one_completed", true)
	var result := progress.save(SAVE_PATH)
	if result != OK:
		push_warning("Could not save level progress: %s" % error_string(result))
