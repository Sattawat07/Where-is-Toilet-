extends PanelContainer

signal run_pressed
signal step_pressed
signal stop_pressed
signal reset_pressed
signal speed_changed(multiplier: float)

const INK := Color("3b2f25")
const MUTED := Color("7a6a5a")
const GREEN := Color("4caf50")
const ORANGE := Color("f08a24")
const YELLOW := Color("e8b931")
const RED := Color("d9534f")
const MAP_CENTER_X := 24.01873

@onready var _camera: Camera3D = $"../../MapCamera"

var _time_label: Label
var _stamina_label: Label
var _time_bar: ProgressBar
var _stamina_bar: ProgressBar
var _code_edit: CodeEdit
var _tabs: TabContainer
var _log_text: RichTextLabel
var _tile_text: Label
var _tooltip: PanelContainer
var _tooltip_text: Label
var _badge: PanelContainer
var _badge_text: Label
var _toggle_button: Button
var _debug_tag: Label
var _help_dialog: AcceptDialog
var _log_entries: Array[String] = []
var _highlighted_line := -1
var _execution_gutter := -1
var _collapsed := false
var _layout_tween: Tween
var _speed_fast := false
var _time_ratio := 1.0
var _stamina_ratio := 1.0


func _ready() -> void:
	_build_panel()
	reset_pressed.connect($"../../WASDGame".restart)
	get_viewport().size_changed.connect(_on_viewport_resized)
	call_deferred("_finish_setup")


func _finish_setup() -> void:
	_build_map_overlays()
	_layout(false)


func _process(_delta: float) -> void:
	var pulse := 0.78 + 0.22 * sin(Time.get_ticks_msec() * 0.008)
	_time_bar.modulate.a = pulse if _time_ratio < 0.15 else 1.0
	_stamina_bar.modulate.a = pulse if _stamina_ratio < 0.15 else 1.0


func set_stats(time_left: int, time_max: int, stamina_left: int, stamina_max: int) -> void:
	_time_label.text = "⏱  %d" % time_left
	_stamina_label.text = "⚡  %d" % stamina_left
	_time_bar.max_value = maxi(1, time_max)
	_time_bar.value = maxi(0, time_left)
	_stamina_bar.max_value = maxi(1, stamina_max)
	_stamina_bar.value = maxi(0, stamina_left)
	_time_ratio = float(time_left) / float(maxi(1, time_max))
	_stamina_ratio = float(stamina_left) / float(maxi(1, stamina_max))
	_set_bar_color(_time_bar, _resource_color(_time_ratio, GREEN))
	_set_bar_color(_stamina_bar, _resource_color(_stamina_ratio, ORANGE))


func log_event(icon: String, message: String) -> void:
	var entry := (icon + " " if not icon.is_empty() else "") + message
	_log_entries.append(entry)
	while _log_entries.size() > 4:
		_log_entries.pop_front()
	_refresh_log()
	show_log()


func clear_log() -> void:
	_log_entries.clear()
	_refresh_log()


func show_log() -> void:
	_tabs.current_tab = 0


func show_tile(name: String, description: String, summary: String) -> void:
	_tile_text.text = "%s\n%s\n\n%s" % [name, description, summary]
	_tabs.current_tab = 1


func clear_tile() -> void:
	_tile_text.text = "Click a tile or drag across the map to inspect it."


func show_tile_hover(name: String, description: String, screen_position: Vector2) -> void:
	_tooltip_text.text = "%s · %s" % [name, description]
	_tooltip.show()
	_tooltip.reset_size()
	var viewport_size := get_viewport_rect().size
	var right_edge := viewport_size.x if _collapsed else global_position.x
	_tooltip.position = Vector2(
		clampf(screen_position.x + 16.0, 8.0, maxf(8.0, right_edge - _tooltip.size.x - 8.0)),
		clampf(screen_position.y - _tooltip.size.y - 14.0, 8.0, viewport_size.y - _tooltip.size.y - 8.0)
	)


func hide_tile_hover() -> void:
	_tooltip.hide()


func show_selection_badge(text: String, screen_position: Vector2) -> void:
	_badge_text.text = text
	_badge.show()
	_badge.reset_size()
	var viewport_size := get_viewport_rect().size
	var right_edge := viewport_size.x if _collapsed else global_position.x
	_badge.position = Vector2(
		clampf(screen_position.x + 10.0, 8.0, maxf(8.0, right_edge - _badge.size.x - 8.0)),
		clampf(screen_position.y - _badge.size.y - 10.0, 8.0, viewport_size.y - _badge.size.y - 8.0)
	)


func hide_selection_badge() -> void:
	_badge.hide()


func show_float(text: String, world_position: Vector3, color: Color) -> void:
	var float_label := Label.new()
	float_label.text = text
	float_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	float_label.add_theme_color_override("font_color", color)
	float_label.add_theme_color_override("font_shadow_color", Color(1, 1, 1, 0.9))
	float_label.add_theme_constant_override("shadow_offset_x", 1)
	float_label.add_theme_constant_override("shadow_offset_y", 1)
	float_label.add_theme_font_size_override("font_size", 24)
	get_parent().add_child(float_label)
	float_label.position = _camera.unproject_position(world_position) - Vector2(20, 28)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(float_label, "position", float_label.position + Vector2(0, -42), 0.8)
	tween.tween_property(float_label, "modulate:a", 0.0, 0.8)
	tween.chain().tween_callback(float_label.queue_free)


func highlight_line(line: int) -> void:
	clear_highlight()
	if line < 1 or line > _code_edit.get_line_count():
		return
	_highlighted_line = line - 1
	_code_edit.set_line_background_color(_highlighted_line, Color("eef0b8"))
	_code_edit.set_line_gutter_text(_highlighted_line, _execution_gutter, "▶")
	_code_edit.set_line_gutter_item_color(_highlighted_line, _execution_gutter, ORANGE)
	_code_edit.set_line_as_center_visible(_highlighted_line)


func clear_highlight() -> void:
	if _highlighted_line >= 0 and _highlighted_line < _code_edit.get_line_count():
		_code_edit.set_line_background_color(_highlighted_line, Color.TRANSPARENT)
		_code_edit.set_line_gutter_text(_highlighted_line, _execution_gutter, "")
	_highlighted_line = -1


func is_code_edit_focused() -> bool:
	return _code_edit.has_focus()


func is_pointer_over_panel(screen_point: Vector2) -> bool:
	return (not _collapsed and get_global_rect().has_point(screen_point)) or (_toggle_button != null and _toggle_button.get_global_rect().has_point(screen_point))


func _build_panel() -> void:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 15)
	margin.add_theme_constant_override("margin_right", 15)
	margin.add_theme_constant_override("margin_top", 13)
	margin.add_theme_constant_override("margin_bottom", 13)
	add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	margin.add_child(content)
	_build_header(content)
	_build_stats(content)
	_build_chips(content)
	_build_editor(content)
	_build_controls(content)
	_build_tabs(content)


func _build_header(content: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	content.add_child(row)
	var title := Label.new()
	title.text = "Where is Toilet"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 25)
	title.add_theme_color_override("font_color", INK)
	row.add_child(title)
	var help := Button.new()
	help.text = "?"
	help.tooltip_text = "How to play"
	help.custom_minimum_size = Vector2(32, 32)
	help.pressed.connect(_show_help)
	row.add_child(help)
	_help_dialog = AcceptDialog.new()
	_help_dialog.title = "How to play"
	_help_dialog.dialog_text = "Reach the toilet before time or stamina runs out.\n\nHover to inspect a tile. Click or drag to count tiles.\nRight click clears the selection.\n\nWASD and R work only in debug builds.\nRun, Step and Stop will work when the command runner is added."
	add_child(_help_dialog)


func _build_stats(content: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	content.add_child(row)
	var time_box := VBoxContainer.new()
	time_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(time_box)
	_time_label = Label.new()
	_time_label.add_theme_font_size_override("font_size", 23)
	time_box.add_child(_time_label)
	_time_bar = ProgressBar.new()
	_time_bar.custom_minimum_size.y = 9
	_time_bar.show_percentage = false
	_time_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	time_box.add_child(_time_bar)
	var stamina_box := VBoxContainer.new()
	stamina_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(stamina_box)
	_stamina_label = Label.new()
	_stamina_label.add_theme_font_size_override("font_size", 23)
	stamina_box.add_child(_stamina_label)
	_stamina_bar = ProgressBar.new()
	_stamina_bar.custom_minimum_size.y = 9
	_stamina_bar.show_percentage = false
	_stamina_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamina_box.add_child(_stamina_bar)


func _build_chips(content: VBoxContainer) -> void:
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 5)
	chips.add_theme_constant_override("v_separation", 5)
	chips.custom_minimum_size.y = 65
	content.add_child(chips)
	var snippets := {
		"moveUp": "moveUp();",
		"moveRight": "moveRight();",
		"moveDown": "moveDown();",
		"moveLeft": "moveLeft();",
		"repeat": "repeat(3) {\n    \n}",
		"if blocked": "if (blocked(\"up\")) {\n    \n} else {\n    \n}"
	}
	for label in snippets:
		var chip := Button.new()
		chip.text = label
		chip.add_theme_font_size_override("font_size", 14)
		chip.pressed.connect(_insert_snippet.bind(snippets[label]))
		chips.add_child(chip)


func _build_editor(content: VBoxContainer) -> void:
	_code_edit = CodeEdit.new()
	_code_edit.name = "CommandCodeEdit"
	_code_edit.custom_minimum_size.y = 120
	_code_edit.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_code_edit.gutters_draw_line_numbers = true
	_code_edit.gutters_line_numbers_min_digits = 2
	_code_edit.add_gutter()
	_execution_gutter = _code_edit.get_gutter_count() - 1
	_code_edit.set_gutter_type(_execution_gutter, TextEdit.GUTTER_TYPE_STRING)
	_code_edit.set_gutter_width(_execution_gutter, 21)
	_code_edit.text = "repeat(3) {\n    moveRight();\n}\nmoveUp(2);"
	_code_edit.add_theme_font_size_override("font_size", 17)
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["Cascadia Code", "Consolas", "Courier New"])
	_code_edit.add_theme_font_override("font", mono)
	_code_edit.add_theme_color_override("current_line_color", Color("eef0b8"))
	content.add_child(_code_edit)


func _build_controls(content: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 5)
	content.add_child(row)
	_add_control_button(row, "⏮", "Reset", func() -> void: reset_pressed.emit())
	_add_control_button(row, "▶", "Run", func() -> void: run_pressed.emit())
	_add_control_button(row, "⏭", "Step", func() -> void: step_pressed.emit())
	_add_control_button(row, "⏹", "Stop", func() -> void: stop_pressed.emit())
	var speed := _add_control_button(row, "🐢", "Speed", func() -> void: _toggle_speed())
	speed.name = "SpeedButton"
	run_pressed.connect(_runner_placeholder)
	step_pressed.connect(_runner_placeholder)
	stop_pressed.connect(_runner_placeholder)


func _add_control_button(row: HBoxContainer, label: String, hint: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = label
	button.tooltip_text = hint
	button.custom_minimum_size = Vector2(42, 38)
	button.pressed.connect(callback)
	row.add_child(button)
	return button


func _build_tabs(content: VBoxContainer) -> void:
	_tabs = TabContainer.new()
	_tabs.custom_minimum_size.y = 115
	content.add_child(_tabs)
	var log_tab := VBoxContainer.new()
	log_tab.name = "Log"
	_tabs.add_child(log_tab)
	_log_text = RichTextLabel.new()
	_log_text.bbcode_enabled = true
	_log_text.scroll_active = false
	_log_text.fit_content = false
	_log_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_log_text.add_theme_color_override("default_color", INK)
	log_tab.add_child(_log_text)
	var clear := Button.new()
	clear.text = "Clear log"
	clear.add_theme_font_size_override("font_size", 12)
	clear.pressed.connect(clear_log)
	log_tab.add_child(clear)
	var tile_tab := MarginContainer.new()
	tile_tab.name = "Tile"
	_tiles_margin(tile_tab)
	_tabs.add_child(tile_tab)
	_tile_text = Label.new()
	_tile_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tile_text.text = "Click a tile to inspect it."
	tile_tab.add_child(_tile_text)
	_tabs.current_tab = 0


func _tiles_margin(container: MarginContainer) -> void:
	container.add_theme_constant_override("margin_left", 8)
	container.add_theme_constant_override("margin_right", 8)
	container.add_theme_constant_override("margin_top", 8)
	container.add_theme_constant_override("margin_bottom", 8)


func _build_map_overlays() -> void:
	_tooltip = PanelContainer.new()
	_tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip.theme = theme
	get_parent().add_child(_tooltip)
	_tooltip_text = Label.new()
	_tooltip_text.add_theme_font_size_override("font_size", 14)
	_tooltip.add_child(_tooltip_text)
	_tooltip.hide()
	_badge = PanelContainer.new()
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.theme = theme
	get_parent().add_child(_badge)
	_badge_text = Label.new()
	_badge_text.add_theme_font_size_override("font_size", 14)
	_badge.add_child(_badge_text)
	_badge.hide()
	_toggle_button = Button.new()
	_toggle_button.text = "◀"
	_toggle_button.tooltip_text = "Collapse panel"
	_toggle_button.theme = theme
	_toggle_button.custom_minimum_size = Vector2(28, 52)
	_toggle_button.pressed.connect(_toggle_panel)
	get_parent().add_child(_toggle_button)
	_debug_tag = Label.new()
	_debug_tag.text = "DEBUG · WASD / R"
	_debug_tag.add_theme_color_override("font_color", MUTED)
	_debug_tag.add_theme_font_size_override("font_size", 13)
	_debug_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_debug_tag.visible = OS.is_debug_build()
	get_parent().add_child(_debug_tag)


func _insert_snippet(snippet: String) -> void:
	var start_line := _code_edit.get_caret_line()
	_code_edit.insert_text_at_caret(snippet)
	_code_edit.grab_focus()
	if "\n" in snippet:
		_code_edit.set_caret_line(start_line + 1)
		_code_edit.set_caret_column(4)


func _set_bar_color(bar: ProgressBar, color: Color) -> void:
	var fill := theme.get_stylebox("fill", "ProgressBar").duplicate() as StyleBoxFlat
	fill.bg_color = color
	bar.add_theme_stylebox_override("fill", fill)


func _resource_color(ratio: float, normal: Color) -> Color:
	if ratio < 0.15:
		return RED
	if ratio < 0.3:
		return YELLOW
	return normal


func _refresh_log() -> void:
	var lines: Array[String] = []
	for index in range(_log_entries.size()):
		var entry := _log_entries[index]
		lines.append("[b]%s[/b]" % entry if index == _log_entries.size() - 1 else entry)
	_log_text.text = "\n".join(lines)


func _runner_placeholder() -> void:
	log_event("", "Command runner coming soon")


func _toggle_speed() -> void:
	_speed_fast = not _speed_fast
	var button: Button = find_child("SpeedButton", true, false)
	button.text = "🐇" if _speed_fast else "🐢"
	speed_changed.emit(2.0 if _speed_fast else 1.0)


func _show_help() -> void:
	_help_dialog.popup_centered(Vector2i(440, 270))


func _toggle_panel() -> void:
	_collapsed = not _collapsed
	_toggle_button.text = "▶" if _collapsed else "◀"
	_toggle_button.tooltip_text = "Expand panel" if _collapsed else "Collapse panel"
	_tooltip.hide()
	_badge.hide()
	_layout(true)


func _on_viewport_resized() -> void:
	_layout(false)


func _layout(animated: bool) -> void:
	if _toggle_button == null:
		return
	if _layout_tween != null:
		_layout_tween.kill()
	var viewport_size := get_viewport_rect().size
	var panel_width := clampf(viewport_size.x * 0.35, 360.0, 420.0)
	var left_offset := 0.0 if _collapsed else -panel_width
	var right_offset := panel_width if _collapsed else 0.0
	var toggle_x := viewport_size.x - 30.0 if _collapsed else viewport_size.x - panel_width - 29.0
	var map_width := viewport_size.x if _collapsed else viewport_size.x - panel_width
	var camera_size := 59.0 if _collapsed else maxf(69.0, 53.0 * viewport_size.x / map_width)
	var camera_x := MAP_CENTER_X if _collapsed else MAP_CENTER_X + panel_width * 0.5 * camera_size / viewport_size.x
	var camera_position := Vector3(camera_x, _camera.position.y, _camera.position.z)
	if animated:
		_layout_tween = create_tween().set_parallel(true)
		_layout_tween.tween_property(self, "offset_left", left_offset, 0.2)
		_layout_tween.tween_property(self, "offset_right", right_offset, 0.2)
		_layout_tween.tween_property(_toggle_button, "position:x", toggle_x, 0.2)
		_layout_tween.tween_property(_camera, "position", camera_position, 0.2)
		_layout_tween.tween_property(_camera, "size", camera_size, 0.2)
	else:
		offset_left = left_offset
		offset_right = right_offset
		_toggle_button.position = Vector2(toggle_x, viewport_size.y * 0.5 - 26.0)
		_camera.position = camera_position
		_camera.size = camera_size
	_debug_tag.position = Vector2(16, viewport_size.y - 30)
