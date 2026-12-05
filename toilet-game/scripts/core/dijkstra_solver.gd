class_name DijkstraSolver
extends RefCounted

const DIRECTIONS: Array[Vector2i] = [
	Vector2i(1, 0),
	Vector2i(0, -1),
	Vector2i(-1, 0),
	Vector2i(0, 1),
]

var found := false
var cells: Array[Vector2i] = []
var directions: Array[Vector2i] = []
var optimal_time := 0
var optimal_stamina := 0
var optimal_steps := 0
var code_text := ""

var optimal_total_cost: int:
	get:
		return optimal_time + optimal_stamina


static func solve(level_map: LevelMap) -> DijkstraSolver:
	var result := DijkstraSolver.new()
	if level_map == null or not level_map.ensure_loaded():
		return result

	var start := level_map.start_cell
	var goal := level_map.goal_cell
	var dist_total: Dictionary = {start: 0}
	var dist_time: Dictionary = {start: 0}
	var dist_stamina: Dictionary = {start: 0}
	var dist_steps: Dictionary = {start: 0}
	var came_from: Dictionary = {}
	var came_dir: Dictionary = {}
	var frontier: Array[Vector2i] = [start]
	var visited: Dictionary = {}

	while not frontier.is_empty():
		var best_idx := 0
		var best_cell := frontier[0]
		for i in range(1, frontier.size()):
			var cand := frontier[i]
			if _is_better(cand, best_cell, dist_total, dist_time, dist_steps):
				best_idx = i
				best_cell = cand
		frontier.remove_at(best_idx)

		if visited.has(best_cell):
			continue
		visited[best_cell] = true

		if best_cell == goal:
			result.found = true
			break

		var cur_total := int(dist_total[best_cell])
		var cur_time := int(dist_time[best_cell])
		var cur_stamina := int(dist_stamina[best_cell])
		var cur_steps := int(dist_steps[best_cell])

		for dir in DIRECTIONS:
			var next_cell := best_cell + dir
			if visited.has(next_cell) or not level_map.contains(next_cell):
				continue
			var effect := level_map.effect_at(next_cell)
			if not effect.is_walkable():
				continue
			var cost_vec := effect.get_step_cost()
			var next_time := cur_time + maxi(1, cost_vec.x)
			var next_stamina := cur_stamina + maxi(1, cost_vec.y)
			var next_total := cur_total + maxi(1, cost_vec.x) + maxi(1, cost_vec.y)
			var next_steps := cur_steps + 1

			var should_relax := not dist_total.has(next_cell)
			if not should_relax:
				var old_total := int(dist_total[next_cell])
				var old_time := int(dist_time[next_cell])
				var old_steps := int(dist_steps[next_cell])
				if next_total < old_total:
					should_relax = true
				elif next_total == old_total and next_time < old_time:
					should_relax = true
				elif next_total == old_total and next_time == old_time and next_steps < old_steps:
					should_relax = true

			if should_relax:
				dist_total[next_cell] = next_total
				dist_time[next_cell] = next_time
				dist_stamina[next_cell] = next_stamina
				dist_steps[next_cell] = next_steps
				came_from[next_cell] = best_cell
				came_dir[next_cell] = dir
				if not frontier.has(next_cell):
					frontier.append(next_cell)

	if not result.found:
		return result

	result.optimal_time = int(dist_time[goal])
	result.optimal_stamina = int(dist_stamina[goal])
	result.optimal_steps = int(dist_steps[goal])

	var rev_cells: Array[Vector2i] = []
	var rev_dirs: Array[Vector2i] = []
	var cursor := goal
	while cursor != start:
		rev_cells.append(cursor)
		rev_dirs.append(came_dir[cursor] as Vector2i)
		cursor = came_from[cursor] as Vector2i
	rev_cells.append(start)
	rev_cells.reverse()
	rev_dirs.reverse()
	result.cells = rev_cells
	result.directions = rev_dirs
	result.code_text = _format_commands(rev_dirs, result.optimal_steps, result.optimal_time, result.optimal_stamina)
	return result


static func _is_better(
	a: Vector2i,
	b: Vector2i,
	dist_total: Dictionary,
	dist_time: Dictionary,
	dist_steps: Dictionary
) -> bool:
	var ta := int(dist_total[a])
	var tb := int(dist_total[b])
	if ta != tb:
		return ta < tb
	var time_a := int(dist_time[a])
	var time_b := int(dist_time[b])
	if time_a != time_b:
		return time_a < time_b
	return int(dist_steps[a]) < int(dist_steps[b])


static func _format_commands(
	dirs: Array[Vector2i],
	steps: int,
	opt_time: int,
	opt_stamina: int
) -> String:
	var lines := PackedStringArray()
	lines.append("// Optimal Dijkstra Solution (%d steps · %ds · %d ST)" % [steps, opt_time, opt_stamina])
	var idx := 0
	while idx < dirs.size():
		var dir := dirs[idx]
		var run_len := 1
		while idx + run_len < dirs.size() and dirs[idx + run_len] == dir:
			run_len += 1
		var cmd := _dir_to_command_name(dir)
		if run_len == 1:
			lines.append("%s();" % cmd)
		else:
			lines.append("%s(%d);" % [cmd, run_len])
		idx += run_len
	return "\n".join(lines)


static func _dir_to_command_name(dir: Vector2i) -> String:
	if dir == Vector2i(0, -1):
		return "moveUp"
	if dir == Vector2i(0, 1):
		return "moveDown"
	if dir == Vector2i(-1, 0):
		return "moveLeft"
	return "moveRight"
