extends RefCounted

var width := 0
var height := 0
var start := Vector2i(-1, -1)
var goal := Vector2i(-1, -1)
var _rows: Array[PackedStringArray] = []


func load_from_file(path: String) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Cannot open level data: " + path)
		return false
	_rows.clear()
	start = Vector2i(-1, -1)
	goal = Vector2i(-1, -1)
	while not file.eof_reached():
		var line := file.get_line().strip_edges()
		if not line.is_empty():
			_rows.append(line.split(","))
	height = _rows.size()
	if height == 0:
		push_error("Level data is empty")
		return false
	width = _rows[0].size()
	var start_count := 0
	var goal_count := 0
	for row in range(height):
		if _rows[row].size() != width:
			push_error("Level row %d has the wrong width" % (row + 1))
			return false
		for column in range(width):
			var cell := _rows[row][column]
			if cell not in [".", "#", "~", "W", "N", "S", "T"]:
				push_error("Unknown cell code at row %d, column %d" % [row + 1, column + 1])
				return false
			if cell == "S":
				start = Vector2i(column, row)
				start_count += 1
			elif cell == "T":
				goal = Vector2i(column, row)
				goal_count += 1
	if start_count != 1 or goal_count != 1:
		push_error("Level needs exactly one start and one goal")
		return false
	return true


func contains(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < width and cell.y >= 0 and cell.y < height


func code_at(cell: Vector2i) -> String:
	if not contains(cell):
		return "#"
	return _rows[cell.y][cell.x]


func is_blocked(cell: Vector2i) -> bool:
	return code_at(cell) == "#"
