class_name GamePanel
extends PanelContainer

signal run_pressed
signal step_back_pressed
signal step_pressed
signal stop_pressed
signal reset_pressed
signal lobby_pressed
signal settings_opened
signal new_round_requested
signal result_undo_requested
signal solution_prompt_requested
signal solution_confirmed
signal locked_buzz_requested
signal ui_clicked
signal speed_changed(multiplier: float)
signal panel_frame_changed(right_strip: float, collapsed: bool, safe_right_edge: float, animated: bool)
signal ui_capture_changed(captured: bool)
signal code_modified

const INK := Color("3b2f25")
const GREEN := Color("4caf50")
const PLAY_GREEN := Color("3da35d")
const PLAY_GREEN_HOVER := Color("46b569")
const PLAY_GREEN_PRESSED := Color("318a4e")
const STOP_RED := Color("d9534f")
const STOP_RED_HOVER := Color("e46460")
const STOP_RED_PRESSED := Color("b93f3b")
const ORANGE := Color("f08a24")
const WARN_TEXT := Color("c96a16")
const YELLOW := Color("e8b931")
const RED := Color("d9534f")
const HIGHLIGHT_BG := Color("eef0b8")
const ERROR_LINE_BG := Color("f7d6d2")
const PANEL_BG := Color("fbf8f2")
const BORDER := Color("e4dcce")
const PANEL_MARGIN := 12.0
const HOVER_TIPS := preload("res://scripts/ui/hover_tips.gd")

var _time_head: HBoxContainer
var _stamina_head: HBoxContainer
var _clock_icon: TextureRect
var _bolt_icon: TextureRect
var _time_label: Label
var _stamina_label: Label
var _time_bar: ProgressBar
var _stamina_bar: ProgressBar
var _code_edit: CodeEdit
var _status_label: Label
var _play_button: Button
var _speed_button: Button
var _toggle_button: Button
var _title_label: Label
var _bulb_button: Button
var _help_modal: HowToPlayModal
var _settings_modal: SettingsModal
var _result_modal: ResultModal
var _solution_modal: SolutionConfirmModal
var _exec_arrow_icon: ImageTexture
var _play_icon: ImageTexture
var _stop_icon: ImageTexture
var _play_styles: Dictionary = {}
var _stop_styles: Dictionary = {}
var _bar_styles: Dictionary = {}
var _highlighted_line := -1
var _collapsed := false
var _is_running := false
var _layout_tween: Tween
var _time_fx_tween: Tween
var _stamina_fx_tween: Tween
var _speed_fast := false
var _time_ratio := 1.0
var _stamina_ratio := 1.0
var _prev_time_val := -1
var _prev_stamina_val := -1
var _time_critical := false
var _stamina_critical := false
var _touch_ui := false


func _ready() -> void:
	_touch_ui = OS.has_feature("web") and DisplayServer.is_touchscreen_available()
	_exec_arrow_icon = IconFactory.create_icon("exec_arrow", 14, ORANGE)
	_play_icon = IconFactory.create_icon("play", 20, Color.WHITE)
	_stop_icon = IconFactory.create_icon("stop", 18, Color.WHITE)
	_prepare_bar_styles()
	_prepare_action_styles()
	_build_panel()
	_build_shell_controls()
	get_viewport().size_changed.connect(_on_viewport_resized)
	call_deferred("_attach_shell_controls")


func _attach_shell_controls() -> void:
	var hud := get_parent()
	if hud == null:
		return
	for control in [_toggle_button, _help_modal, _settings_modal, _result_modal, _solution_modal]:
		if control != null and control.get_parent() == null:
			hud.add_child(control)
	_layout(false)
	_emit_capture_state()


func _process(_delta: float) -> void:
	if _time_bar == null or _stamina_bar == null:
		return
	var pulse := 0.68 + 0.32 * sin(Time.get_ticks_msec() * 0.009)
	var icon_beat := 1.0 + 0.14 * maxf(0.0, sin(Time.get_ticks_msec() * 0.011))
	_time_bar.modulate.a = pulse if _time_critical else 1.0
	_stamina_bar.modulate.a = pulse if _stamina_critical else 1.0
	if _clock_icon != null:
		_clock_icon.scale = Vector2.ONE * icon_beat if _time_critical else Vector2.ONE
	if _bolt_icon != null:
		_bolt_icon.scale = Vector2.ONE * icon_beat if _stamina_critical else Vector2.ONE


func _unhandled_input(event: InputEvent) -> void:
	var key_event := event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.keycode != KEY_ESCAPE:
		return
	if _solution_modal != null and _solution_modal.visible:
		ui_clicked.emit()
		_solution_modal.close_modal()
		get_viewport().set_input_as_handled()
	elif _help_modal != null and _help_modal.visible:
		ui_clicked.emit()
		_help_modal.close_modal()
		get_viewport().set_input_as_handled()
	elif _settings_modal != null and _settings_modal.visible:
		ui_clicked.emit()
		_settings_modal.close_modal()
		get_viewport().set_input_as_handled()
	elif _result_modal != null and _result_modal.visible:
		get_viewport().set_input_as_handled()


func set_stats(time_left: int, time_max: int, stamina_left: int, stamina_max: int) -> void:
	_time_label.text = "Time  %d" % time_left
	_stamina_label.text = "Stamina  %d" % stamina_left
	_time_bar.max_value = maxi(1, time_max)
	_time_bar.value = maxi(0, time_left)
	_stamina_bar.max_value = maxi(1, stamina_max)
	_stamina_bar.value = maxi(0, stamina_left)
	_time_ratio = float(time_left) / float(maxi(1, time_max))
	_stamina_ratio = float(stamina_left) / float(maxi(1, stamina_max))
	_time_critical = time_left > 0 and (_time_ratio <= 0.15 or time_left <= 5)
	_stamina_critical = stamina_left > 0 and (_stamina_ratio <= 0.15 or stamina_left <= 5)
	var time_warn := time_left > 0 and _time_ratio < 0.30
	var stamina_warn := stamina_left > 0 and _stamina_ratio < 0.30

	_time_label.add_theme_color_override("font_color", RED if (_time_critical or time_left <= 0) else (WARN_TEXT if time_warn else INK))
	_stamina_label.add_theme_color_override("font_color", RED if (_stamina_critical or stamina_left <= 0) else (WARN_TEXT if stamina_warn else INK))
	_time_bar.add_theme_stylebox_override("fill", _pick_bar_style(_time_ratio, time_left, "green"))
	_stamina_bar.add_theme_stylebox_override("fill", _pick_bar_style(_stamina_ratio, stamina_left, "orange"))

	if _prev_time_val >= 0 and time_left < _prev_time_val and (time_warn or _time_critical):
		_animate_stat_alert(true, _time_critical)
	if _prev_stamina_val >= 0 and stamina_left < _prev_stamina_val and (stamina_warn or _stamina_critical):
		_animate_stat_alert(false, _stamina_critical)

	_prev_time_val = time_left
	_prev_stamina_val = stamina_left


func _animate_stat_alert(is_time: bool, is_critical: bool) -> void:
	var target_ctrl := _time_head if is_time else _stamina_head
	if target_ctrl == null:
		return
	var prev_tw := _time_fx_tween if is_time else _stamina_fx_tween
	if prev_tw != null and prev_tw.is_running():
		prev_tw.kill()
	target_ctrl.pivot_offset = Vector2(target_ctrl.size.x * 0.35, target_ctrl.size.y * 0.5)
	var peak := 1.15 if is_critical else 1.08
	var tw := create_tween()
	if is_time:
		_time_fx_tween = tw
	else:
		_stamina_fx_tween = tw
	tw.tween_property(target_ctrl, "scale", Vector2(peak, peak), 0.065).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if is_critical:
		tw.parallel().tween_property(target_ctrl, "rotation", -0.045, 0.05)
		tw.tween_property(target_ctrl, "rotation", 0.045, 0.055)
		tw.tween_property(target_ctrl, "rotation", -0.025, 0.045)
		tw.tween_property(target_ctrl, "rotation", 0.0, 0.045)
		tw.parallel().tween_property(target_ctrl, "scale", Vector2.ONE, 0.09)
	else:
		tw.tween_property(target_ctrl, "scale", Vector2.ONE, 0.13).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func set_status(message: String, is_alert := false) -> void:
	if _status_label == null:
		return
	_status_label.text = message
	_status_label.add_theme_color_override("font_color", RED if is_alert else INK)
	_status_label.visible = not message.strip_edges().is_empty()


func clear_status() -> void:
	if _status_label == null:
		return
	_status_label.text = ""
	_status_label.hide()


func get_code_text() -> String:
	return _code_edit.text if _code_edit != null else ""


func set_code_text(new_code: String) -> void:
	if _code_edit == null:
		return
	clear_highlight()
	_code_edit.text = new_code
	code_modified.emit()


func highlight_line(line: int) -> void:
	clear_highlight()
	if line < 1 or line > _code_edit.get_line_count():
		return
	_highlighted_line = line - 1
	_code_edit.set_line_background_color(_highlighted_line, HIGHLIGHT_BG)
	_code_edit.set_line_as_executing(_highlighted_line, true)
	_code_edit.set_line_as_center_visible(_highlighted_line)


func highlight_error_line(line: int) -> void:
	clear_highlight()
	if line < 1 or line > _code_edit.get_line_count():
		return
	_highlighted_line = line - 1
	_code_edit.set_line_background_color(_highlighted_line, ERROR_LINE_BG)
	_code_edit.set_line_as_center_visible(_highlighted_line)


func set_editor_locked(locked: bool) -> void:
	if _code_edit != null:
		_code_edit.editable = not locked


func set_running_state(running: bool) -> void:
	_is_running = running
	if _play_button == null:
		return
	var styles := _stop_styles if running else _play_styles
	_play_button.icon = _stop_icon if running else _play_icon
	HOVER_TIPS.set_tip(_play_button, "Stop" if running else "Run")
	_play_button.add_theme_stylebox_override("normal", styles["normal"] as StyleBoxFlat)
	_play_button.add_theme_stylebox_override("hover", styles["hover"] as StyleBoxFlat)
	_play_button.add_theme_stylebox_override("pressed", styles["pressed"] as StyleBoxFlat)


func set_code_font_size(px_size: int) -> void:
	if _code_edit != null:
		_code_edit.add_theme_font_size_override("font_size", clampi(px_size, 13, 22))


func set_tutorial_mode(enabled: bool, title_text := "Tutorial") -> void:
	if _title_label != null:
		_title_label.text = title_text if enabled else "Where is Toilet"
	if _bulb_button != null:
		_bulb_button.visible = not enabled


func open_settings(settings: GameSettings) -> void:
	if _settings_modal == null:
		return
	if _help_modal != null and _help_modal.visible:
		_help_modal.close_modal()
	if _solution_modal != null and _solution_modal.visible:
		_solution_modal.close_modal()
	_settings_modal.open_with_settings(settings)
	_emit_capture_state()


func open_solution_confirm(optimal_steps: int, optimal_time: int, optimal_stamina: int) -> void:
	if _solution_modal == null:
		return
	if _help_modal != null and _help_modal.visible:
		_help_modal.close_modal()
	if _settings_modal != null and _settings_modal.visible:
		_settings_modal.close_modal()
	_solution_modal.open_with_route(optimal_steps, optimal_time, optimal_stamina)
	_emit_capture_state()


func show_win_result(
	difficulty_name: String,
	time_left: int,
	time_max: int,
	stamina_left: int,
	stamina_max: int,
	steps_used: int,
	optimal_steps := 0,
	optimal_time := 0,
	optimal_stamina := 0,
	used_solution_hint := false
) -> void:
	if _result_modal == null:
		return
	if _help_modal != null and _help_modal.visible:
		_help_modal.close_modal()
	if _settings_modal != null and _settings_modal.visible:
		_settings_modal.close_modal()
	if _solution_modal != null and _solution_modal.visible:
		_solution_modal.close_modal()
	_result_modal.show_win(
		difficulty_name,
		time_left,
		time_max,
		stamina_left,
		stamina_max,
		steps_used,
		optimal_steps,
		optimal_time,
		optimal_stamina,
		used_solution_hint
	)
	_emit_capture_state()


func show_loss_result(
	cause_title: String,
	stopped_cell_label: String,
	tiles_to_goal: int,
	difficulty_name: String,
	time_left: int,
	time_max: int,
	stamina_left: int,
	stamina_max: int,
	steps_used: int,
	can_undo: bool
) -> void:
	if _result_modal == null:
		return
	if _help_modal != null and _help_modal.visible:
		_help_modal.close_modal()
	if _settings_modal != null and _settings_modal.visible:
		_settings_modal.close_modal()
	_result_modal.show_loss(
		cause_title,
		stopped_cell_label,
		tiles_to_goal,
		difficulty_name,
		time_left,
		time_max,
		stamina_left,
		stamina_max,
		steps_used,
		can_undo
	)
	_emit_capture_state()


func hide_result() -> void:
	if _solution_modal != null and _solution_modal.visible:
		_solution_modal.close_modal()
	if _result_modal != null and _result_modal.visible:
		_result_modal.close_modal()
	_emit_capture_state()


func clear_highlight() -> void:
	if _highlighted_line >= 0 and _highlighted_line < _code_edit.get_line_count():
		_code_edit.set_line_background_color(_highlighted_line, Color.TRANSPARENT)
	_code_edit.clear_executing_lines()
	_highlighted_line = -1


func is_code_edit_focused() -> bool:
	return _code_edit != null and _code_edit.has_focus()


func is_modal_open() -> bool:
	var help_open := _help_modal != null and _help_modal.is_inside_tree() and _help_modal.visible
	var settings_open := _settings_modal != null and _settings_modal.is_inside_tree() and _settings_modal.visible
	var result_open := _result_modal != null and _result_modal.is_inside_tree() and _result_modal.visible
	var solution_open := _solution_modal != null and _solution_modal.is_inside_tree() and _solution_modal.visible
	return help_open or settings_open or result_open or solution_open


func is_pointer_over_panel(screen_point: Vector2) -> bool:
	if is_modal_open():
		return true
	var over_panel := not _collapsed and get_global_rect().has_point(screen_point)
	var over_toggle := _toggle_button != null and _toggle_button.is_inside_tree() and _toggle_button.get_global_rect().has_point(screen_point)
	return over_panel or over_toggle


func _prepare_bar_styles() -> void:
	var base := theme.get_stylebox("fill", "ProgressBar") if theme != null else null
	var colors := {
		"green": GREEN,
		"orange": ORANGE,
		"yellow": YELLOW,
		"red": RED,
	}
	for key in colors.keys():
		var fill := (base.duplicate() as StyleBoxFlat) if base is StyleBoxFlat else StyleBoxFlat.new()
		fill.bg_color = colors[key]
		_bar_styles[key] = fill


func _prepare_action_styles() -> void:
	_play_styles = {
		"normal": _make_circle_style(PLAY_GREEN, Color("2f8249")),
		"hover": _make_circle_style(PLAY_GREEN_HOVER, Color("2f8249")),
		"pressed": _make_circle_style(PLAY_GREEN_PRESSED, Color("246839")),
	}
	_stop_styles = {
		"normal": _make_circle_style(STOP_RED, Color("a63734")),
		"hover": _make_circle_style(STOP_RED_HOVER, Color("a63734")),
		"pressed": _make_circle_style(STOP_RED_PRESSED, Color("8d2d2a")),
	}


func _pick_bar_style(ratio: float, units_left: int, normal_key: String) -> StyleBoxFlat:
	if ratio <= 0.15 or units_left <= 5:
		return _bar_styles["red"] as StyleBoxFlat
	if ratio < 0.30:
		return _bar_styles["yellow"] as StyleBoxFlat
	return _bar_styles[normal_key] as StyleBoxFlat


func _build_panel() -> void:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	margin.add_child(content)
	_build_header(content)
	_build_stats(content)
	_build_editor(content)
	_build_status(content)
	_build_controls(content)


func _build_header(content: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	content.add_child(row)
	_title_label = Label.new()
	_title_label.text = "Where is Toilet"
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 19 if _touch_ui else 23)
	_title_label.add_theme_color_override("font_color", INK)
	row.add_child(_title_label)
	var gear_btn := Button.new()
	gear_btn.icon = IconFactory.create_icon("gear", 18, INK)
	gear_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	HOVER_TIPS.set_tip(gear_btn, "Settings (Esc)")
	gear_btn.custom_minimum_size = Vector2(44, 44) if _touch_ui else Vector2(32, 32)
	gear_btn.pressed.connect(func() -> void:
		ui_clicked.emit()
		settings_opened.emit()
	)
	row.add_child(gear_btn)
	_bulb_button = Button.new()
	_bulb_button.icon = IconFactory.create_icon("bulb", 18, Color("d9821e"))
	_bulb_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	HOVER_TIPS.set_tip(_bulb_button, "Show Solution (Dijkstra)")
	_bulb_button.custom_minimum_size = Vector2(44, 44) if _touch_ui else Vector2(32, 32)
	_bulb_button.pressed.connect(func() -> void:
		ui_clicked.emit()
		solution_prompt_requested.emit()
	)
	row.add_child(_bulb_button)
	var help := Button.new()
	help.text = "?"
	HOVER_TIPS.set_tip(help, "How to play")
	help.custom_minimum_size = Vector2(44, 44) if _touch_ui else Vector2(32, 32)
	help.add_theme_font_size_override("font_size", 15)
	help.pressed.connect(func() -> void:
		ui_clicked.emit()
		_show_help()
	)
	row.add_child(help)


func _build_stats(content: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	content.add_child(row)

	var time_box := VBoxContainer.new()
	time_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	time_box.add_theme_constant_override("separation", 4)
	row.add_child(time_box)
	_time_head = HBoxContainer.new()
	_time_head.add_theme_constant_override("separation", 6)
	time_box.add_child(_time_head)
	_clock_icon = TextureRect.new()
	_clock_icon.texture = IconFactory.create_icon("clock", 18, GREEN)
	_clock_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_clock_icon.pivot_offset = Vector2(9.0, 9.0)
	_clock_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_time_head.add_child(_clock_icon)
	_time_label = Label.new()
	_time_label.text = "Time  --"
	_time_label.add_theme_font_size_override("font_size", 19)
	_time_head.add_child(_time_label)
	_time_bar = ProgressBar.new()
	_time_bar.custom_minimum_size.y = 8
	_time_bar.show_percentage = false
	_time_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	time_box.add_child(_time_bar)

	var stamina_box := VBoxContainer.new()
	stamina_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stamina_box.add_theme_constant_override("separation", 4)
	row.add_child(stamina_box)
	_stamina_head = HBoxContainer.new()
	_stamina_head.add_theme_constant_override("separation", 6)
	stamina_box.add_child(_stamina_head)
	_bolt_icon = TextureRect.new()
	_bolt_icon.texture = IconFactory.create_icon("bolt", 18, ORANGE)
	_bolt_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_bolt_icon.pivot_offset = Vector2(9.0, 9.0)
	_bolt_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamina_head.add_child(_bolt_icon)
	_stamina_label = Label.new()
	_stamina_label.text = "Stamina  --"
	_stamina_label.add_theme_font_size_override("font_size", 19)
	_stamina_head.add_child(_stamina_label)
	_stamina_bar = ProgressBar.new()
	_stamina_bar.custom_minimum_size.y = 8
	_stamina_bar.show_percentage = false
	_stamina_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamina_box.add_child(_stamina_bar)


func _build_editor(content: VBoxContainer) -> void:
	_code_edit = CodeEdit.new()
	_code_edit.name = "CommandCodeEdit"
	_code_edit.custom_minimum_size.y = 160 if _touch_ui else 220
	_code_edit.virtual_keyboard_enabled = true
	_code_edit.virtual_keyboard_show_on_focus = true
	_code_edit.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_code_edit.gutters_draw_line_numbers = true
	_code_edit.gutters_line_numbers_min_digits = 2
	_code_edit.gutters_draw_executing_lines = true
	_code_edit.add_theme_icon_override("executing_line", _exec_arrow_icon)
	_code_edit.add_theme_color_override("font_placeholder_color", Color(0.48, 0.42, 0.35, 0.48))
	_code_edit.text = ""
	_code_edit.placeholder_text = "// Write commands here, e.g.\nmoveRight();\nrepeat(3) {\n    moveUp();\n}"
	_code_edit.syntax_highlighter = _make_syntax_highlighter()
	_code_edit.add_theme_font_size_override("font_size", 16)
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["Cascadia Code", "Consolas", "Courier New"])
	_code_edit.add_theme_font_override("font", mono)
	_code_edit.focus_entered.connect(_emit_capture_state)
	_code_edit.focus_exited.connect(_emit_capture_state)
	_code_edit.text_changed.connect(_on_code_text_changed)
	content.add_child(_code_edit)


func _build_status(content: VBoxContainer) -> void:
	_status_label = Label.new()
	_status_label.name = "StatusLabel"
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 13)
	_status_label.add_theme_color_override("font_color", INK)
	_status_label.hide()
	content.add_child(_status_label)


func _build_controls(content: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	content.add_child(row)
	var small_button_size := Vector2(44, 44) if _touch_ui else Vector2(36, 36)
	_add_icon_button(row, "step_back", "Step Back (undo 1 step)", INK, small_button_size, func() -> void: step_back_pressed.emit())
	_add_play_button(row)
	_add_icon_button(row, "step", "Step Forward (1 step)", INK, small_button_size, func() -> void: step_pressed.emit())
	_add_icon_button(row, "reset", "Reset to start", INK, small_button_size, func() -> void: reset_pressed.emit())
	_speed_button = Button.new()
	_speed_button.name = "SpeedButton"
	_speed_button.text = "1x"
	HOVER_TIPS.set_tip(_speed_button, "Toggle walk speed (Normal 1x / Fast 2x)")
	_speed_button.toggle_mode = true
	_speed_button.custom_minimum_size = Vector2(58, 44) if _touch_ui else Vector2(58, 36)
	_speed_button.add_theme_font_size_override("font_size", 14)
	_speed_button.pressed.connect(_toggle_speed)
	row.add_child(_speed_button)


func _add_icon_button(row: HBoxContainer, icon_kind: String, hint: String, color: Color, min_size: Vector2, callback: Callable) -> Button:
	var button := Button.new()
	button.icon = IconFactory.create_icon(icon_kind, 18, color)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	HOVER_TIPS.set_tip(button, hint)
	button.custom_minimum_size = min_size
	button.pressed.connect(func() -> void:
		ui_clicked.emit()
		callback.call()
	)
	row.add_child(button)
	return button


func _add_play_button(row: HBoxContainer) -> void:
	_play_button = Button.new()
	_play_button.name = "PlayButton"
	_play_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_play_button.custom_minimum_size = Vector2(48, 48) if _touch_ui else Vector2(44, 44)
	var focus_ring := StyleBoxFlat.new()
	focus_ring.draw_center = false
	focus_ring.border_width_left = 2
	focus_ring.border_width_top = 2
	focus_ring.border_width_right = 2
	focus_ring.border_width_bottom = 2
	focus_ring.border_color = Color(0.91, 0.66, 0.35, 0.75)
	focus_ring.set_corner_radius_all(22)
	_play_button.add_theme_stylebox_override("focus", focus_ring)
	_play_button.pressed.connect(func() -> void:
		ui_clicked.emit()
		if _is_running:
			stop_pressed.emit()
		else:
			run_pressed.emit()
	)
	row.add_child(_play_button)
	set_running_state(false)


func _build_shell_controls() -> void:
	_toggle_button = Button.new()
	_toggle_button.icon = IconFactory.create_icon("chevron_left", 13, INK)
	_toggle_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	HOVER_TIPS.set_tip(_toggle_button, "Collapse panel")
	_toggle_button.theme = theme
	_toggle_button.custom_minimum_size = Vector2(44, 56) if _touch_ui else Vector2(26, 52)
	_toggle_button.add_theme_font_size_override("font_size", 13)
	_apply_toggle_styles()
	_toggle_button.pressed.connect(func() -> void:
		ui_clicked.emit()
		_toggle_panel()
	)
	_build_help_modal()
	_build_settings_modal()
	_build_result_modal()
	_build_solution_modal()


func _build_solution_modal() -> void:
	_solution_modal = SolutionConfirmModal.new()
	_solution_modal.hide()
	_solution_modal.closed.connect(_emit_capture_state)
	_solution_modal.ui_clicked.connect(func() -> void: ui_clicked.emit())
	_solution_modal.confirmed.connect(func() -> void:
		solution_confirmed.emit()
		_emit_capture_state()
	)


func _build_result_modal() -> void:
	_result_modal = ResultModal.new()
	_result_modal.theme = theme
	_result_modal.hide()
	_result_modal.retry_requested.connect(func() -> void:
		reset_pressed.emit()
		_emit_capture_state()
	)
	_result_modal.undo_requested.connect(func() -> void:
		result_undo_requested.emit()
		_emit_capture_state()
	)
	_result_modal.home_requested.connect(func() -> void: lobby_pressed.emit())
	_result_modal.show_solution_requested.connect(func() -> void: solution_prompt_requested.emit())
	_result_modal.ui_clicked.connect(func() -> void: ui_clicked.emit())
	_result_modal.locked_buzz_requested.connect(func() -> void: locked_buzz_requested.emit())


func _build_settings_modal() -> void:
	_settings_modal = SettingsModal.new()
	_settings_modal.theme = theme
	_settings_modal.hide()
	_settings_modal.closed.connect(_emit_capture_state)
	_settings_modal.new_round_requested.connect(func() -> void: new_round_requested.emit())
	_settings_modal.code_font_size_changed.connect(set_code_font_size)
	_settings_modal.return_to_lobby_requested.connect(func() -> void: lobby_pressed.emit())
	_settings_modal.ui_clicked.connect(func() -> void: ui_clicked.emit())


func _build_help_modal() -> void:
	_help_modal = HowToPlayModal.new()
	_help_modal.set_allow_try_example(true, get_code_text)
	_help_modal.hide()
	_help_modal.closed.connect(_emit_capture_state)
	_help_modal.ui_clicked.connect(func() -> void: ui_clicked.emit())
	_help_modal.example_code_requested.connect(func(snippet: String) -> void:
		set_code_text(snippet)
		set_status("Starter example loaded — click Run or Step to watch!", false)
	)


func _on_code_text_changed() -> void:
	clear_highlight()
	code_modified.emit()


func _make_syntax_highlighter() -> CodeHighlighter:
	var hl := CodeHighlighter.new()
	hl.number_color = Color("b85d19")
	hl.symbol_color = Color("6d5d4e")
	hl.function_color = Color("2a6f68")
	hl.member_variable_color = INK
	for ctrl_kw in ["repeat", "if", "else"]:
		hl.add_keyword_color(ctrl_kw, Color("b0413e"))
	for fn_kw in ["moveUp", "moveRight", "moveDown", "moveLeft", "blocked"]:
		hl.add_keyword_color(fn_kw, Color("2a6f68"))
	hl.add_color_region("\"", "\"", Color("4c7c34"), true)
	hl.add_color_region("//", "", Color("9a8b7a"), true)
	return hl


func _toggle_speed() -> void:
	ui_clicked.emit()
	_speed_fast = not _speed_fast
	if _speed_button != null:
		_speed_button.button_pressed = _speed_fast
		_speed_button.text = "2x" if _speed_fast else "1x"
	speed_changed.emit(2.0 if _speed_fast else 1.0)


func _show_help() -> void:
	if _help_modal == null:
		return
	if _settings_modal != null and _settings_modal.visible:
		_settings_modal.close_modal()
	if _solution_modal != null and _solution_modal.visible:
		_solution_modal.close_modal()
	_help_modal.open_modal()
	_emit_capture_state()


func _emit_capture_state() -> void:
	ui_capture_changed.emit(is_code_edit_focused() or is_modal_open())


func _toggle_panel() -> void:
	_collapsed = not _collapsed
	_toggle_button.icon = IconFactory.create_icon("chevron_right" if _collapsed else "chevron_left", 13, INK)
	HOVER_TIPS.set_tip(_toggle_button, "Expand panel" if _collapsed else "Collapse panel")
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
	var toggle_width := _toggle_button.custom_minimum_size.x
	var left_offset := 18.0 if _collapsed else -right_strip
	var right_offset := panel_width + 18.0 if _collapsed else -PANEL_MARGIN
	var toggle_x := viewport_size.x - toggle_width if _collapsed else viewport_size.x - right_strip - toggle_width + 1.0
	var toggle_y := viewport_size.y * 0.5 - 26.0
	var safe_right := viewport_size.x - 32.0 if _collapsed else toggle_x - 8.0
	offset_top = PANEL_MARGIN
	offset_bottom = -PANEL_MARGIN
	_toggle_button.position.y = toggle_y
	if animated:
		_layout_tween = create_tween().set_parallel(true)
		_layout_tween.tween_property(self, "offset_left", left_offset, 0.2)
		_layout_tween.tween_property(self, "offset_right", right_offset, 0.2)
		_layout_tween.tween_property(_toggle_button, "position:x", toggle_x, 0.2)
	else:
		offset_left = left_offset
		offset_right = right_offset
		_toggle_button.position = Vector2(toggle_x, toggle_y)
	panel_frame_changed.emit(right_strip, _collapsed, safe_right, animated)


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
