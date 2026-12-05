class_name LevelGrid
extends RefCounted

const VALID_CODES := [".", "#", "~", "S", "T"]

var _width := 0
var _height := 0
var _start := Vector2i(-1, -1)
var _goal := Vector2i(-1, -1)
var _rows: Array[PackedStringArray] = []

var width: int:
	get:
		return _width

var height: int:
	get:
		return _height

var start: Vector2i:
	get:
		return _start

var goal: Vector2i:
	get:
		return _goal


func load_from_file(path: String) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Cannot open level data: " + path)
		return false
	var raw_lines: Array[String] = []
	while not file.eof_reached():
		raw_lines.append(file.get_line())
	return load_from_lines(raw_lines)


func load_from_lines(lines: Array[String]) -> bool:
	var parsed_rows: Array[PackedStringArray] = []
	var parsed_start := Vector2i(-1, -1)
	var parsed_goal := Vector2i(-1, -1)
	for raw in lines:
		var line := raw.strip_edges()
		if not line.is_empty():
			parsed_rows.append(line.split(","))
	var parsed_height := parsed_rows.size()
	if parsed_height == 0:
		push_error("Level data is empty")
		return false
	var parsed_width := parsed_rows[0].size()
	var start_count := 0
	var goal_count := 0
	for row in range(parsed_height):
		if parsed_rows[row].size() != parsed_width:
			push_error("Level row %d has the wrong width" % (row + 1))
			return false
		for column in range(parsed_width):
			var cell := parsed_rows[row][column]
			if cell not in VALID_CODES:
				push_error("Unknown cell code at row %d, column %d" % [row + 1, column + 1])
				return false
			if cell == "S":
				parsed_start = Vector2i(column, row)
				start_count += 1
			elif cell == "T":
				parsed_goal = Vector2i(column, row)
				goal_count += 1
	if start_count != 1 or goal_count != 1:
		push_error("Level needs exactly one start and one goal")
		return false
	_rows = parsed_rows
	_width = parsed_width
	_height = parsed_height
	_start = parsed_start
	_goal = parsed_goal
	return true


func contains(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < _width and cell.y >= 0 and cell.y < _height


func code_at(cell: Vector2i) -> String:
	if not contains(cell):
		return "#"
	return _rows[cell.y][cell.x]


func is_blocked(cell: Vector2i) -> bool:
	return code_at(cell) == "#"
