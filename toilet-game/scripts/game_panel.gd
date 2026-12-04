extends PanelContainer

signal run_pressed
signal step_pressed
signal stop_pressed
signal reset_pressed
signal speed_changed(multiplier: float)

const INK := Color("3b2f25")
const MUTED := Color("7a6a5a")
const GREEN := Color("4caf50")
const PLAY_GREEN := Color("3da35d")
const PLAY_GREEN_HOVER := Color("46b569")
const PLAY_GREEN_PRESSED := Color("318a4e")
const ORANGE := Color("f08a24")
const YELLOW := Color("e8b931")
const RED := Color("d9534f")
const HIGHLIGHT_BG := Color("eef0b8")
const PANEL_BG := Color("fbf8f2")
const BORDER := Color("e4dcce")
const MAP_CENTER_X := 24.01873
const PANEL_MARGIN := 12.0

var _camera: Camera3D
var _time_label: Label
var _stamina_label: Label
var _time_bar: ProgressBar
var _stamina_bar: ProgressBar
var _code_edit: CodeEdit
var _speed_button: Button
var _tabs: TabContainer
var _log_text: RichTextLabel
var _tile_text: Label
var _tooltip: PanelContainer
var _tooltip_text: Label
var _badge: PanelContainer
var _badge_text: Label
var _toggle_button: Button
var _debug_tag: Label
var _help_backdrop: ColorRect
var _exec_arrow_icon: ImageTexture
var _log_entries: Array[String] = []
var _highlighted_line := -1
var _collapsed := false
var _layout_tween: Tween
var _speed_fast := false
var _time_ratio := 1.0
var _stamina_ratio := 1.0


func _ready() -> void:
	_camera = get_node_or_null("../../MapCamera") as Camera3D
	_exec_arrow_icon = _make_icon_texture("exec_arrow", 14, ORANGE)
	_build_panel()
	_build_map_overlays()
	get_viewport().size_changed.connect(_on_viewport_resized)
	call_deferred("_attach_overlays")


func _attach_overlays() -> void:
	var hud := get_parent()
	if hud == null:
		return
	for overlay in [_tooltip, _badge, _toggle_button, _debug_tag, _help_backdrop]:
		if overlay != null and overlay.get_parent() == null:
			hud.add_child(overlay)
	_layout(false)


func _process(_delta: float) -> void:
	if _time_bar == null or _stamina_bar == null:
		return
	var pulse := 0.72 + 0.28 * sin(Time.get_ticks_msec() * 0.008)
	_time_bar.modulate.a = pulse if _time_ratio < 0.15 else 1.0
	_stamina_bar.modulate.a = pulse if _stamina_ratio < 0.15 else 1.0


func _unhandled_input(event: InputEvent) -> void:
	var key_event := event as InputEventKey
	if is_modal_open() and key_event != null and key_event.pressed and key_event.keycode == KEY_ESCAPE:
		_hide_help()
		get_viewport().set_input_as_handled()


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


func show_tile(tile_name: String, description: String, summary: String) -> void:
	_tile_text.text = "%s\n%s\n\n%s" % [tile_name, description, summary]
	_tabs.current_tab = 1


func clear_tile() -> void:
	_tile_text.text = "Click a tile or drag across the map to inspect it."


func show_tile_hover(tile_name: String, description: String, screen_position: Vector2) -> void:
	if _tooltip == null or not _tooltip.is_inside_tree():
		return
	_tooltip_text.text = "%s · %s" % [tile_name, description]
	_tooltip.show()
	_tooltip.reset_size()
	var viewport_size := get_viewport_rect().size
	var panel_left := global_position.x
	if not _collapsed and _toggle_button != null and _toggle_button.is_inside_tree():
		panel_left = minf(panel_left, _toggle_button.global_position.x)
	var right_edge := viewport_size.x - 8.0 if _collapsed else panel_left - 8.0
	_tooltip.position = Vector2(
		clampf(screen_position.x + 16.0, 8.0, maxf(8.0, right_edge - _tooltip.size.x)),
		clampf(screen_position.y - _tooltip.size.y - 14.0, 8.0, viewport_size.y - _tooltip.size.y - 8.0)
	)


func hide_tile_hover() -> void:
	if _tooltip != null:
		_tooltip.hide()


func show_selection_badge(text: String, screen_position: Vector2) -> void:
	if _badge == null or not _badge.is_inside_tree():
		return
	_badge_text.text = text
	_badge.show()
	_badge.reset_size()
	var viewport_size := get_viewport_rect().size
	var panel_left := global_position.x
	if not _collapsed and _toggle_button != null and _toggle_button.is_inside_tree():
		panel_left = minf(panel_left, _toggle_button.global_position.x)
	var right_edge := viewport_size.x - 8.0 if _collapsed else panel_left - 8.0
	_badge.position = Vector2(
		clampf(screen_position.x + 10.0, 8.0, maxf(8.0, right_edge - _badge.size.x)),
		clampf(screen_position.y - _badge.size.y - 10.0, 8.0, viewport_size.y - _badge.size.y - 8.0)
	)


func hide_selection_badge() -> void:
	if _badge != null:
		_badge.hide()


func show_float(text: String, world_position: Vector3, color: Color) -> void:
	if _camera == null or get_parent() == null:
		return
	var float_label := Label.new()
	float_label.text = text
	float_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	float_label.add_theme_color_override("font_color", color)
	float_label.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.96))
	float_label.add_theme_constant_override("outline_size", 5)
	float_label.add_theme_color_override("font_shadow_color", Color(0.2, 0.15, 0.1, 0.25))
	float_label.add_theme_constant_override("shadow_offset_x", 1)
	float_label.add_theme_constant_override("shadow_offset_y", 2)
	float_label.add_theme_font_size_override("font_size", 22)
	get_parent().add_child(float_label)
	float_label.position = _camera.unproject_position(world_position) - Vector2(24, 28)
	var tween := float_label.create_tween().set_parallel(true)
	tween.tween_property(float_label, "position", float_label.position + Vector2(0, -40), 0.8)
	tween.tween_property(float_label, "modulate:a", 0.0, 0.8)
	tween.chain().tween_callback(float_label.queue_free)


func highlight_line(line: int) -> void:
	clear_highlight()
	if line < 1 or line > _code_edit.get_line_count():
		return
	_highlighted_line = line - 1
	_code_edit.set_line_background_color(_highlighted_line, HIGHLIGHT_BG)
	_code_edit.set_line_as_executing(_highlighted_line, true)
	_code_edit.set_line_as_center_visible(_highlighted_line)


func clear_highlight() -> void:
	if _highlighted_line >= 0 and _highlighted_line < _code_edit.get_line_count():
		_code_edit.set_line_background_color(_highlighted_line, Color.TRANSPARENT)
	_code_edit.clear_executing_lines()
	_highlighted_line = -1


func is_code_edit_focused() -> bool:
	return _code_edit != null and _code_edit.has_focus()


func is_modal_open() -> bool:
	return _help_backdrop != null and _help_backdrop.visible


func is_pointer_over_panel(screen_point: Vector2) -> bool:
	if is_modal_open():
		return true
	var over_panel := not _collapsed and get_global_rect().has_point(screen_point)
	var over_toggle := _toggle_button != null and _toggle_button.is_inside_tree() and _toggle_button.get_global_rect().has_point(screen_point)
	return over_panel or over_toggle


func _build_panel() -> void:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 7)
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
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", INK)
	row.add_child(title)
	var help := Button.new()
	help.text = "?"
	help.tooltip_text = "How to play"
	help.custom_minimum_size = Vector2(32, 32)
	help.add_theme_font_size_override("font_size", 15)
	help.pressed.connect(_show_help)
	row.add_child(help)


func _build_stats(content: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	content.add_child(row)
	var time_box := VBoxContainer.new()
	time_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	time_box.add_theme_constant_override("separation", 3)
	row.add_child(time_box)
	_time_label = Label.new()
	_time_label.text = "⏱  --"
	_time_label.add_theme_font_size_override("font_size", 22)
	time_box.add_child(_time_label)
	_time_bar = ProgressBar.new()
	_time_bar.custom_minimum_size.y = 8
	_time_bar.show_percentage = false
	_time_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	time_box.add_child(_time_bar)
	var stamina_box := VBoxContainer.new()
	stamina_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stamina_box.add_theme_constant_override("separation", 3)
	row.add_child(stamina_box)
	_stamina_label = Label.new()
	_stamina_label.text = "⚡  --"
	_stamina_label.add_theme_font_size_override("font_size", 22)
	stamina_box.add_child(_stamina_label)
	_stamina_bar = ProgressBar.new()
	_stamina_bar.custom_minimum_size.y = 8
	_stamina_bar.show_percentage = false
	_stamina_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamina_box.add_child(_stamina_bar)


func _build_chips(content: VBoxContainer) -> void:
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 5)
	chips.add_theme_constant_override("v_separation", 5)
	chips.custom_minimum_size.y = 62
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
		chip.add_theme_font_size_override("font_size", 13)
		chip.pressed.connect(_insert_snippet.bind(snippets[label]))
		chips.add_child(chip)


func _build_editor(content: VBoxContainer) -> void:
	_code_edit = CodeEdit.new()
	_code_edit.name = "CommandCodeEdit"
	_code_edit.custom_minimum_size.y = 110
	_code_edit.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_code_edit.gutters_draw_line_numbers = true
	_code_edit.gutters_line_numbers_min_digits = 2
	_code_edit.gutters_draw_executing_lines = true
	_code_edit.add_theme_icon_override("executing_line", _exec_arrow_icon)
	_code_edit.text = "repeat(3) {\n    moveRight();\n}\nmoveUp(2);"
	_code_edit.add_theme_font_size_override("font_size", 16)
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["Cascadia Code", "Consolas", "Courier New"])
	_code_edit.add_theme_font_override("font", mono)
	content.add_child(_code_edit)


func _build_controls(content: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	content.add_child(row)
	_add_icon_button(row, "reset", "Reset", INK, Vector2(36, 36), func() -> void: reset_pressed.emit())
	_add_play_button(row)
	_add_icon_button(row, "step", "Step", INK, Vector2(36, 36), func() -> void: step_pressed.emit())
	_add_icon_button(row, "stop", "Stop", INK, Vector2(36, 36), func() -> void: stop_pressed.emit())
	_speed_button = Button.new()
	_speed_button.name = "SpeedButton"
	_speed_button.text = "🐢 1x"
	_speed_button.tooltip_text = "Toggle walk speed (Normal / Fast)"
	_speed_button.toggle_mode = true
	_speed_button.custom_minimum_size = Vector2(72, 36)
	_speed_button.add_theme_font_size_override("font_size", 14)
	_speed_button.pressed.connect(_toggle_speed)
	row.add_child(_speed_button)
	run_pressed.connect(_runner_placeholder)
	step_pressed.connect(_runner_placeholder)
	stop_pressed.connect(_runner_placeholder)


func _add_icon_button(row: HBoxContainer, icon_kind: String, hint: String, color: Color, min_size: Vector2, callback: Callable) -> Button:
	var button := Button.new()
	button.icon = _make_icon_texture(icon_kind, 18, color)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.tooltip_text = hint
	button.custom_minimum_size = min_size
	button.pressed.connect(callback)
	row.add_child(button)
	return button


func _add_play_button(row: HBoxContainer) -> void:
	var button := Button.new()
	button.name = "PlayButton"
	button.icon = _make_icon_texture("play", 20, Color.WHITE)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.tooltip_text = "Run"
	button.custom_minimum_size = Vector2(44, 44)
	button.add_theme_stylebox_override("normal", _make_circle_style(PLAY_GREEN, Color("2f8249")))
	button.add_theme_stylebox_override("hover", _make_circle_style(PLAY_GREEN_HOVER, Color("2f8249")))
	button.add_theme_stylebox_override("pressed", _make_circle_style(PLAY_GREEN_PRESSED, Color("246839")))
	var focus_ring := StyleBoxFlat.new()
	focus_ring.draw_center = false
	focus_ring.border_width_left = 2
	focus_ring.border_width_top = 2
	focus_ring.border_width_right = 2
	focus_ring.border_width_bottom = 2
	focus_ring.border_color = Color(0.91, 0.66, 0.35, 0.75)
	focus_ring.set_corner_radius_all(22)
	button.add_theme_stylebox_override("focus", focus_ring)
	button.pressed.connect(func() -> void: run_pressed.emit())
	row.add_child(button)


func _build_tabs(content: VBoxContainer) -> void:
	_tabs = TabContainer.new()
	_tabs.custom_minimum_size.y = 148
	content.add_child(_tabs)

	var log_tab := VBoxContainer.new()
	log_tab.name = "Log"
	log_tab.add_theme_constant_override("separation", 4)
	_tabs.add_child(log_tab)
	_log_text = RichTextLabel.new()
	_log_text.bbcode_enabled = true
	_log_text.scroll_active = true
	_log_text.scroll_following = true
	_log_text.fit_content = false
	_log_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log_text.add_theme_color_override("default_color", INK)
	_log_text.add_theme_font_size_override("normal_font_size", 13)
	_log_text.add_theme_font_size_override("bold_font_size", 13)
	log_tab.add_child(_log_text)
	var log_footer := HBoxContainer.new()
	log_tab.add_child(log_footer)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	log_footer.add_child(spacer)
	var clear := Button.new()
	clear.text = "Clear"
	clear.add_theme_font_size_override("font_size", 12)
	clear.custom_minimum_size = Vector2(62, 24)
	clear.pressed.connect(clear_log)
	log_footer.add_child(clear)

	var tile_tab := ScrollContainer.new()
	tile_tab.name = "Tile"
	tile_tab.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tabs.add_child(tile_tab)
	var tile_margin := MarginContainer.new()
	tile_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile_margin.add_theme_constant_override("margin_left", 6)
	tile_margin.add_theme_constant_override("margin_right", 6)
	tile_margin.add_theme_constant_override("margin_top", 4)
	tile_margin.add_theme_constant_override("margin_bottom", 4)
	tile_tab.add_child(tile_margin)
	_tile_text = Label.new()
	_tile_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tile_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tile_text.add_theme_font_size_override("font_size", 13)
	_tile_text.text = "Click a tile or drag across the map to inspect it."
	tile_margin.add_child(_tile_text)
	_tabs.current_tab = 0


func _build_map_overlays() -> void:
	var pill_style := _make_pill_style()
	_tooltip = PanelContainer.new()
	_tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip.theme = theme
	_tooltip.add_theme_stylebox_override("panel", pill_style)
	_tooltip_text = Label.new()
	_tooltip_text.add_theme_font_size_override("font_size", 13)
	_tooltip.add_child(_tooltip_text)
	_tooltip.hide()

	_badge = PanelContainer.new()
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.theme = theme
	_badge.add_theme_stylebox_override("panel", pill_style)
	_badge_text = Label.new()
	_badge_text.add_theme_font_size_override("font_size", 13)
	_badge.add_child(_badge_text)
	_badge.hide()

	_toggle_button = Button.new()
	_toggle_button.text = "◀"
	_toggle_button.tooltip_text = "Collapse panel"
	_toggle_button.theme = theme
	_toggle_button.custom_minimum_size = Vector2(26, 52)
	_toggle_button.add_theme_font_size_override("font_size", 13)
	_apply_toggle_styles()
	_toggle_button.pressed.connect(_toggle_panel)

	_debug_tag = Label.new()
	_debug_tag.text = "DEBUG · WASD / R"
	_debug_tag.add_theme_color_override("font_color", Color(MUTED.r, MUTED.g, MUTED.b, 0.78))
	_debug_tag.add_theme_font_size_override("font_size", 12)
	_debug_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_debug_tag.visible = OS.is_debug_build()

	_build_help_modal()


func _build_help_modal() -> void:
	_help_backdrop = ColorRect.new()
	_help_backdrop.color = Color(0.18, 0.14, 0.10, 0.35)
	_help_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_help_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_help_backdrop.gui_input.connect(_on_help_backdrop_input)
	_help_backdrop.hide()

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	_help_backdrop.add_child(center)

	var card := PanelContainer.new()
	card.theme = theme
	card.custom_minimum_size = Vector2(440, 0)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	card.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	margin.add_child(box)

	var heading := Label.new()
	heading.text = "How to Play"
	heading.add_theme_font_size_override("font_size", 21)
	heading.add_theme_color_override("font_color", INK)
	box.add_child(heading)

	var body := Label.new()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 14)
	body.add_theme_color_override("font_color", INK)
	body.text = "Reach the toilet before time or stamina runs out.\n\n• Hover a tile to inspect it.\n• Click or drag to inspect an area in the Tile tab.\n• Right-click clears the selection.\n• Use shortcut chips to insert commands at the cursor.\n• Reset restarts the level. Run, Step and Stop will activate once the command runner is added.\n• Debug builds also allow WASD to step and R to reset."
	box.add_child(body)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	box.add_child(footer)
	var close_btn := Button.new()
	close_btn.text = "Got it"
	close_btn.custom_minimum_size = Vector2(90, 34)
	close_btn.add_theme_font_size_override("font_size", 14)
	close_btn.pressed.connect(_hide_help)
	footer.add_child(close_btn)


func _on_help_backdrop_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_hide_help()
		get_viewport().set_input_as_handled()


func _insert_snippet(snippet: String) -> void:
	var start_line := _code_edit.get_caret_line()
	var before_caret := _code_edit.get_line(start_line).substr(0, _code_edit.get_caret_column())
	if "\n" in snippet and not before_caret.strip_edges().is_empty():
		_code_edit.insert_text_at_caret("\n" + snippet)
		start_line += 1
	else:
		_code_edit.insert_text_at_caret(snippet)
	_code_edit.grab_focus()
	if "\n" in snippet:
		_code_edit.set_caret_line(start_line + 1)
		_code_edit.set_caret_column(4)


func _set_bar_color(bar: ProgressBar, color: Color) -> void:
	var base := theme.get_stylebox("fill", "ProgressBar")
	if base == null:
		return
	var fill := base.duplicate() as StyleBoxFlat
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
	if _speed_button != null:
		_speed_button.button_pressed = _speed_fast
		_speed_button.text = "🐇 2x" if _speed_fast else "🐢 1x"
	speed_changed.emit(2.0 if _speed_fast else 1.0)


func _show_help() -> void:
	if _help_backdrop != null:
		_help_backdrop.show()
		hide_tile_hover()


func _hide_help() -> void:
	if _help_backdrop != null:
		_help_backdrop.hide()


func _toggle_panel() -> void:
	_collapsed = not _collapsed
	_toggle_button.text = "▶" if _collapsed else "◀"
	_toggle_button.tooltip_text = "Expand panel" if _collapsed else "Collapse panel"
	hide_tile_hover()
	hide_selection_badge()
	_layout(true)


func _on_viewport_resized() -> void:
	_layout(false)


func _layout(animated: bool) -> void:
	if _toggle_button == null or not _toggle_button.is_inside_tree():
		return
	var viewport_size := get_viewport_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	if _layout_tween != null:
		_layout_tween.kill()
	var panel_width := clampf(viewport_size.x * 0.35 - PANEL_MARGIN, 360.0, 412.0)
	var right_strip := panel_width + PANEL_MARGIN
	var left_offset := 18.0 if _collapsed else -right_strip
	var right_offset := panel_width + 18.0 if _collapsed else -PANEL_MARGIN
	var toggle_x := viewport_size.x - 26.0 if _collapsed else viewport_size.x - right_strip - 25.0
	var toggle_y := viewport_size.y * 0.5 - 26.0
	var map_width := viewport_size.x if _collapsed else maxf(1.0, viewport_size.x - right_strip)
	var camera_size := 59.0 if _collapsed else maxf(69.0, 53.0 * viewport_size.x / map_width)
	var camera_x := MAP_CENTER_X if _collapsed else MAP_CENTER_X + right_strip * 0.5 * camera_size / viewport_size.x
	offset_top = PANEL_MARGIN
	offset_bottom = -PANEL_MARGIN
	_toggle_button.position.y = toggle_y
	if animated:
		_layout_tween = create_tween().set_parallel(true)
		_layout_tween.tween_property(self, "offset_left", left_offset, 0.2)
		_layout_tween.tween_property(self, "offset_right", right_offset, 0.2)
		_layout_tween.tween_property(_toggle_button, "position:x", toggle_x, 0.2)
		if _camera != null:
			var camera_position := Vector3(camera_x, _camera.position.y, _camera.position.z)
			_layout_tween.tween_property(_camera, "position", camera_position, 0.2)
			_layout_tween.tween_property(_camera, "size", camera_size, 0.2)
	else:
		offset_left = left_offset
		offset_right = right_offset
		_toggle_button.position = Vector2(toggle_x, toggle_y)
		if _camera != null:
			_camera.position = Vector3(camera_x, _camera.position.y, _camera.position.z)
			_camera.size = camera_size
	if _debug_tag != null:
		_debug_tag.position = Vector2(16, viewport_size.y - 28)


func _make_circle_style(bg: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.border_color = border
	style.set_corner_radius_all(22)
	style.shadow_color = Color(0.18, 0.28, 0.18, 0.22)
	style.shadow_size = 4
	style.shadow_offset = Vector2(0, 2)
	return style


func _make_pill_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_BG
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.border_color = BORDER
	style.set_corner_radius_all(10)
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 5.0
	style.content_margin_bottom = 5.0
	style.shadow_color = Color(0.22, 0.17, 0.12, 0.14)
	style.shadow_size = 4
	style.shadow_offset = Vector2(0, 2)
	return style


func _apply_toggle_styles() -> void:
	for state in ["normal", "hover", "pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("fcf2d6") if state == "hover" else (Color("ede6d8") if state == "pressed" else PANEL_BG)
		style.border_width_left = 1
		style.border_width_top = 1
		style.border_width_bottom = 1
		style.border_color = Color("e8a859") if state == "hover" else BORDER
		style.corner_radius_top_left = 12
		style.corner_radius_bottom_left = 12
		style.shadow_color = Color(0.22, 0.17, 0.12, 0.14)
		style.shadow_size = 4
		style.shadow_offset = Vector2(-1, 1)
		_toggle_button.add_theme_stylebox_override(state, style)


func _make_icon_texture(kind: String, icon_size: int, color: Color) -> ImageTexture:
	var oversample := 2
	var s := icon_size * oversample
	var img := Image.create_empty(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	match kind:
		"play":
			_fill_triangle(img, Vector2(s * 0.30, s * 0.18), Vector2(s * 0.30, s * 0.82), Vector2(s * 0.82, s * 0.50), color)
		"exec_arrow":
			_fill_triangle(img, Vector2(s * 0.22, s * 0.18), Vector2(s * 0.22, s * 0.82), Vector2(s * 0.84, s * 0.50), color)
		"reset":
			_fill_rect(img, int(s * 0.18), int(s * 0.22), int(s * 0.30), int(s * 0.78), color)
			_fill_triangle(img, Vector2(s * 0.78, s * 0.22), Vector2(s * 0.78, s * 0.78), Vector2(s * 0.34, s * 0.50), color)
		"step":
			_fill_triangle(img, Vector2(s * 0.22, s * 0.22), Vector2(s * 0.22, s * 0.78), Vector2(s * 0.66, s * 0.50), color)
			_fill_rect(img, int(s * 0.70), int(s * 0.22), int(s * 0.82), int(s * 0.78), color)
		"stop":
			_fill_rect(img, int(s * 0.24), int(s * 0.24), int(s * 0.76), int(s * 0.76), color)
	img.resize(icon_size, icon_size, Image.INTERPOLATE_BILINEAR)
	return ImageTexture.create_from_image(img)


static func _fill_rect(img: Image, x0: int, y0: int, x1: int, y1: int, color: Color) -> void:
	for py in range(maxi(0, y0), mini(img.get_height(), y1)):
		for px in range(maxi(0, x0), mini(img.get_width(), x1)):
			img.set_pixel(px, py, color)


static func _fill_triangle(img: Image, a: Vector2, b: Vector2, c: Vector2, color: Color) -> void:
	var min_x := maxi(0, floori(minf(a.x, minf(b.x, c.x))))
	var max_x := mini(img.get_width() - 1, ceili(maxf(a.x, maxf(b.x, c.x))))
	var min_y := maxi(0, floori(minf(a.y, minf(b.y, c.y))))
	var max_y := mini(img.get_height() - 1, ceili(maxf(a.y, maxf(b.y, c.y))))
	for py in range(min_y, max_y + 1):
		for px in range(min_x, max_x + 1):
			if Geometry2D.point_is_inside_triangle(Vector2(px + 0.5, py + 0.5), a, b, c):
				img.set_pixel(px, py, color)
