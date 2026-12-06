class_name TutorialOverlayUI
extends Control

signal hint_requested
signal next_lesson_requested
signal lesson_selected(index: int)
signal exit_to_lobby_requested
signal start_level_one_requested
signal replay_tutorial_requested
signal ui_clicked

const COZY_THEME := preload("res://ui/cozy_theme.tres")
const HOVER_TIPS := preload("res://scripts/ui/hover_tips.gd")
const INK := Color("3b2f25")
const MUTED := Color("7a6a5a")
const PRIMARY_GREEN := Color("3da35d")
const PRIMARY_HOVER := Color("46b569")
const PRIMARY_BORDER := Color("2f8249")
const GOLD_TEXT := Color("ffe074")
const SUB_TEXT := Color("eef7e8")
const CODE_BG := Color("fbf9f4")
const CODE_BORDER := Color("dfd5c3")
const OK_BG := Color("e6f4ea")
const OK_BORDER := Color("59b36e")
const OK_INK := Color("1f6b37")
const WARN_BG := Color("fcf3de")
const WARN_BORDER := Color("e8c274")
const WARN_INK := Color("8c4d0e")
const CONFETTI_COLORS := [
	Color("ffd966"),
	Color("f49742"),
	Color("59c47a"),
	Color("7ec8e3"),
	Color("fff6e8"),
]

var _coach_card: PanelContainer
var _lesson_content: VBoxContainer
var _map_content: VBoxContainer
var _map_button: Button
var _lesson_toggle: Button
var _lesson_collapsed := false
var _lesson_layout_tween: Tween
var _lesson_fit_pending := false
var _step_buttons: Array[Button] = []
var _lesson_badge: Label
var _title_label: Label
var _goal_label: Label
var _code_box: RichTextLabel
var _tip_label: Label
var _feedback_panel: PanelContainer
var _feedback_label: Label
var _hint_btn: Button
var _next_btn: Button
var _complete_backdrop: ColorRect
var _complete_banner: PanelContainer
var _complete_card: PanelContainer
var _confetti_canvas: Control
var _confetti: Array[Dictionary] = []
var _mono_font: SystemFont
var _primary_style: StyleBoxFlat
var _primary_hover_style: StyleBoxFlat
var _ok_feedback_style: StyleBoxFlat
var _warn_feedback_style: StyleBoxFlat


func _ready() -> void:
	theme = COZY_THEME
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_mono_font = SystemFont.new()
	_mono_font.font_names = PackedStringArray(["Cascadia Code", "Consolas", "Courier New"])
	_primary_style = _make_pill_style(PRIMARY_GREEN, PRIMARY_BORDER)
	_primary_hover_style = _make_pill_style(PRIMARY_HOVER, PRIMARY_BORDER)
	_ok_feedback_style = _make_Callout_style(OK_BG, OK_BORDER)
	_warn_feedback_style = _make_Callout_style(WARN_BG, WARN_BORDER)

	_build_coach_card()
	_build_completion_modal()
	get_viewport().size_changed.connect(func() -> void:
		_schedule_lesson_fit()
	)
	_schedule_lesson_fit()
	set_process(false)


func is_blocking_point(screen_point: Vector2) -> bool:
	if _complete_backdrop != null and _complete_backdrop.visible:
		return true
	if _coach_card != null and _coach_card.visible and _coach_card.get_global_rect().has_point(screen_point):
		return true
	if _lesson_toggle != null and _lesson_toggle.get_global_rect().has_point(screen_point):
		return true
	return false


func is_completion_open() -> bool:
	return _complete_backdrop != null and _complete_backdrop.visible


func show_lesson(
	lesson_idx: int,
	total_lessons: int,
	title_text: String,
	goal_text: String,
	syntax_bbcode: String,
	tip_text: String
) -> void:
	if _complete_backdrop != null:
		_complete_backdrop.hide()
	_show_lesson_page()
	_confetti.clear()
	if _confetti_canvas != null:
		_confetti_canvas.queue_redraw()
	set_process(false)

	_lesson_badge.text = "LESSON %d / %d" % [lesson_idx + 1, total_lessons]
	_title_label.text = title_text
	_goal_label.text = goal_text
	_code_box.text = syntax_bbcode
	_tip_label.text = tip_text
	_feedback_panel.hide()
	_next_btn.hide()
	_hint_btn.show()

	for i in range(_step_buttons.size()):
		var sbtn := _step_buttons[i]
		if i == lesson_idx:
			sbtn.add_theme_stylebox_override("normal", _primary_style)
			sbtn.add_theme_stylebox_override("hover", _primary_hover_style)
			sbtn.add_theme_color_override("font_color", Color.WHITE)
			sbtn.add_theme_color_override("font_hover_color", Color.WHITE)
		else:
			sbtn.remove_theme_stylebox_override("normal")
			sbtn.remove_theme_stylebox_override("hover")
			sbtn.remove_theme_color_override("font_color")
			sbtn.remove_theme_color_override("font_hover_color")

	_coach_card.pivot_offset = Vector2(0.0, _coach_card.size.y * 0.3)
	_coach_card.scale = Vector2(0.95, 0.95)
	_coach_card.modulate.a = 0.0
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_coach_card, "scale", Vector2.ONE, 0.22)
	tw.tween_property(_coach_card, "modulate:a", 1.0, 0.16)
	_schedule_lesson_fit()


func show_feedback(message: String, is_success: bool) -> void:
	_feedback_panel.add_theme_stylebox_override("panel", _ok_feedback_style if is_success else _warn_feedback_style)
	_feedback_label.text = message
	_feedback_label.add_theme_color_override("font_color", OK_INK if is_success else WARN_INK)
	_feedback_panel.show()
	_schedule_lesson_fit()


func clear_feedback() -> void:
	if _feedback_panel != null:
		_feedback_panel.hide()
		_schedule_lesson_fit()


func mark_lesson_cleared(is_final_lesson: bool, praise_text: String) -> void:
	show_feedback(praise_text, true)
	if not is_final_lesson:
		_next_btn.show()
		_next_btn.pivot_offset = _next_btn.size * 0.5
		_next_btn.scale = Vector2(0.82, 0.82)
		var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(_next_btn, "scale", Vector2.ONE, 0.24)
	else:
		_hint_btn.hide()
		var delay_tw := create_tween()
		delay_tw.tween_interval(0.55)
		delay_tw.tween_callback(_open_completion_modal)
	_schedule_lesson_fit()


func _open_completion_modal() -> void:
	_complete_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_complete_backdrop.color = Color(0.0, 0.0, 0.0, 0.0)
	_complete_backdrop.show()
	call_deferred("_sync_complete_pivots")
	_complete_banner.scale = Vector2(0.84, 0.84)
	_complete_banner.modulate.a = 0.0
	_complete_card.scale = Vector2(0.90, 0.90)
	_complete_card.modulate.a = 0.0
	var pop := create_tween().set_parallel(true)
	pop.tween_property(_complete_backdrop, "color:a", 0.64, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	pop.tween_property(_complete_banner, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(_complete_banner, "modulate:a", 1.0, 0.18)
	pop.tween_property(_complete_card, "scale", Vector2.ONE, 0.26).set_delay(0.05).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(_complete_card, "modulate:a", 1.0, 0.18).set_delay(0.05)
	_spawn_confetti()


func _sync_complete_pivots() -> void:
	if _complete_banner != null:
		_complete_banner.pivot_offset = _complete_banner.size * 0.5
	if _complete_card != null:
		_complete_card.pivot_offset = _complete_card.size * 0.5


func _process(delta: float) -> void:
	if _confetti.is_empty():
		set_process(false)
		return
	var any_alive := false
	for item in _confetti:
		var age := float(item["age"]) + delta
		item["age"] = age
		if age < float(item["life"]):
			any_alive = true
			var vel := item["vel"] as Vector2
			vel.y += 320.0 * delta
			vel.x *= (1.0 - 0.85 * delta)
			item["vel"] = vel
			item["pos"] = (item["pos"] as Vector2) + vel * delta
			item["rot"] = float(item["rot"]) + float(item["spin"]) * delta
	if not any_alive:
		_confetti.clear()
		set_process(false)
	_confetti_canvas.queue_redraw()


func _spawn_confetti() -> void:
	_confetti.clear()
	var vp_size := get_viewport_rect().size
	var origin := Vector2(vp_size.x * 0.5, vp_size.y * 0.32)
	for i in range(48):
		var angle := randf_range(-PI * 0.95, -PI * 0.05) if i % 3 != 0 else randf_range(0.0, TAU)
		var speed := randf_range(140.0, 410.0)
		_confetti.append({
			"pos": origin + Vector2(randf_range(-130.0, 130.0), randf_range(-20.0, 20.0)),
			"vel": Vector2(cos(angle), sin(angle)) * speed,
			"rot": randf_range(0.0, TAU),
			"spin": randf_range(-6.8, 6.8),
			"w": randf_range(7.0, 13.0),
			"h": randf_range(4.0, 8.0),
			"color": CONFETTI_COLORS[i % CONFETTI_COLORS.size()],
			"life": randf_range(1.4, 2.3),
			"age": 0.0,
		})
	set_process(true)


func _draw_confetti() -> void:
	for item in _confetti:
		var age := float(item["age"])
		var life := float(item["life"])
		if age >= life:
			continue
		var alpha := clampf(1.0 - maxf(0.0, (age - life * 0.55) / (life * 0.45)), 0.0, 1.0)
		var base_col := item["color"] as Color
		var col := Color(base_col.r, base_col.g, base_col.b, alpha)
		var pos := item["pos"] as Vector2
		var rot := float(item["rot"])
		var hw := float(item["w"]) * 0.5
		var hh := float(item["h"]) * 0.5 * (0.35 + 0.65 * absf(cos(rot * 1.5)))
		var ax := Vector2(cos(rot), sin(rot)) * hw
		var ay := Vector2(-sin(rot), cos(rot)) * hh
		var quad := PackedVector2Array([
			pos - ax - ay,
			pos + ax - ay,
			pos + ax + ay,
			pos - ax + ay,
		])
		_confetti_canvas.draw_colored_polygon(quad, col)


func _build_coach_card() -> void:
	_coach_card = PanelContainer.new()
	_coach_card.theme = COZY_THEME
	_coach_card.position = Vector2(16.0, 88.0)
	_coach_card.custom_minimum_size = Vector2(362.0, 0.0)
	_coach_card.mouse_filter = Control.MOUSE_FILTER_STOP
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.985, 0.974, 0.950, 0.96)
	card_style.border_width_left = 2
	card_style.border_width_top = 2
	card_style.border_width_right = 2
	card_style.border_width_bottom = 2
	card_style.border_color = Color("d8ccb8")
	card_style.set_corner_radius_all(16)
	card_style.shadow_color = Color(0.14, 0.10, 0.06, 0.18)
	card_style.shadow_size = 10
	card_style.shadow_offset = Vector2(0, 4)
	_coach_card.add_theme_stylebox_override("panel", card_style)
	add_child(_coach_card)
	_coach_card.resized.connect(func() -> void:
		if _coach_card.size.y > _coach_card.get_combined_minimum_size().y + 1.0:
			_schedule_lesson_fit()
	)

	_lesson_toggle = Button.new()
	_lesson_toggle.theme = COZY_THEME
	_lesson_toggle.icon = IconFactory.create_icon("chevron_left", 13, INK)
	_lesson_toggle.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	HOVER_TIPS.set_tip(_lesson_toggle, "Hide lesson")
	_lesson_toggle.custom_minimum_size = Vector2(44.0, 56.0) if OS.has_feature("web") and DisplayServer.is_touchscreen_available() else Vector2(26.0, 52.0)
	_lesson_toggle.add_theme_font_size_override("font_size", 13)
	_lesson_toggle.mouse_filter = Control.MOUSE_FILTER_STOP
	for state in ["normal", "hover", "pressed"]:
		var toggle_style := StyleBoxFlat.new()
		toggle_style.bg_color = Color("fcf2d6") if state == "hover" else (Color("ede6d8") if state == "pressed" else Color("fbf8f2"))
		toggle_style.border_width_top = 1
		toggle_style.border_width_right = 1
		toggle_style.border_width_bottom = 1
		toggle_style.border_color = Color("e8a859") if state == "hover" else Color("e4dcce")
		toggle_style.corner_radius_top_right = 12
		toggle_style.corner_radius_bottom_right = 12
		toggle_style.shadow_color = Color(0.22, 0.17, 0.12, 0.14)
		toggle_style.shadow_size = 4
		toggle_style.shadow_offset = Vector2(1, 1)
		_lesson_toggle.add_theme_stylebox_override(state, toggle_style)
	_lesson_toggle.pressed.connect(func() -> void:
		ui_clicked.emit()
		_toggle_lesson_panel()
	)
	add_child(_lesson_toggle)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	_coach_card.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	margin.add_child(box)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 6)
	box.add_child(top_row)

	_lesson_badge = Label.new()
	_lesson_badge.text = "LESSON 1 / 3"
	_lesson_badge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lesson_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lesson_badge.add_theme_font_size_override("font_size", 12)
	_lesson_badge.add_theme_color_override("font_color", PRIMARY_GREEN.darkened(0.15))
	top_row.add_child(_lesson_badge)

	_map_button = Button.new()
	_map_button.text = "Map"
	HOVER_TIPS.set_tip(_map_button, "Show map controls in this panel")
	_map_button.custom_minimum_size = Vector2(58, 26)
	_map_button.add_theme_font_size_override("font_size", 12)
	_map_button.pressed.connect(func() -> void:
		ui_clicked.emit()
		if _map_content.visible:
			_show_lesson_page()
		else:
			_show_map_page()
	)
	top_row.add_child(_map_button)

	var home_btn := Button.new()
	home_btn.text = "Home"
	home_btn.icon = IconFactory.create_icon("home", 14, INK)
	home_btn.custom_minimum_size = Vector2(78, 26)
	home_btn.add_theme_font_size_override("font_size", 12)
	home_btn.pressed.connect(func() -> void:
		ui_clicked.emit()
		exit_to_lobby_requested.emit()
	)
	top_row.add_child(home_btn)

	var tabs_row := HBoxContainer.new()
	tabs_row.add_theme_constant_override("separation", 6)
	box.add_child(tabs_row)
	var step_names := ["1 · move", "2 · repeat", "3 · if"]
	for idx in range(step_names.size()):
		var sbtn := Button.new()
		sbtn.text = String(step_names[idx])
		sbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sbtn.custom_minimum_size.y = 26
		sbtn.add_theme_font_size_override("font_size", 12)
		sbtn.pressed.connect(func() -> void:
			ui_clicked.emit()
			_show_lesson_page()
			lesson_selected.emit(idx)
		)
		tabs_row.add_child(sbtn)
		_step_buttons.append(sbtn)

	_lesson_content = VBoxContainer.new()
	_lesson_content.add_theme_constant_override("separation", 6)
	box.add_child(_lesson_content)

	_title_label = Label.new()
	_title_label.add_theme_font_size_override("font_size", 18)
	_title_label.add_theme_color_override("font_color", INK)
	_lesson_content.add_child(_title_label)

	_goal_label = Label.new()
	_goal_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_goal_label.add_theme_font_size_override("font_size", 13)
	_goal_label.add_theme_color_override("font_color", INK)
	_lesson_content.add_child(_goal_label)

	var code_panel := PanelContainer.new()
	var cst := StyleBoxFlat.new()
	cst.bg_color = CODE_BG
	cst.border_width_left = 1
	cst.border_width_top = 1
	cst.border_width_right = 1
	cst.border_width_bottom = 1
	cst.border_color = CODE_BORDER
	cst.set_corner_radius_all(10)
	cst.content_margin_left = 12.0
	cst.content_margin_right = 12.0
	cst.content_margin_top = 6.0
	cst.content_margin_bottom = 6.0
	code_panel.add_theme_stylebox_override("panel", cst)
	_lesson_content.add_child(code_panel)

	_code_box = RichTextLabel.new()
	_code_box.bbcode_enabled = true
	_code_box.fit_content = true
	_code_box.scroll_active = false
	_code_box.autowrap_mode = TextServer.AUTOWRAP_OFF
	_code_box.add_theme_font_override("normal_font", _mono_font)
	_code_box.add_theme_font_size_override("normal_font_size", 13)
	_code_box.add_theme_color_override("default_color", INK)
	code_panel.add_child(_code_box)

	_tip_label = Label.new()
	_tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_label.add_theme_font_size_override("font_size", 12)
	_tip_label.add_theme_color_override("font_color", MUTED)
	_lesson_content.add_child(_tip_label)

	_feedback_panel = PanelContainer.new()
	_feedback_panel.add_theme_stylebox_override("panel", _ok_feedback_style)
	_feedback_panel.hide()
	_lesson_content.add_child(_feedback_panel)

	_feedback_label = Label.new()
	_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_label.add_theme_font_size_override("font_size", 12)
	_feedback_panel.add_child(_feedback_label)

	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 8)
	_lesson_content.add_child(action_row)

	_hint_btn = Button.new()
	_hint_btn.text = "Fill Hint Code"
	_hint_btn.icon = IconFactory.create_icon("bulb", 15, Color("c87416"))
	_hint_btn.custom_minimum_size = Vector2(142, 32)
	_hint_btn.add_theme_font_size_override("font_size", 13)
	_hint_btn.pressed.connect(func() -> void:
		ui_clicked.emit()
		hint_requested.emit()
	)
	action_row.add_child(_hint_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_row.add_child(spacer)

	_next_btn = Button.new()
	_next_btn.text = "Next Lesson"
	_next_btn.icon = IconFactory.create_icon("next", 15, Color.WHITE)
	_next_btn.custom_minimum_size = Vector2(142, 32)
	_next_btn.add_theme_font_size_override("font_size", 13)
	_next_btn.add_theme_stylebox_override("normal", _primary_style)
	_next_btn.add_theme_stylebox_override("hover", _primary_hover_style)
	_next_btn.add_theme_color_override("font_color", Color.WHITE)
	_next_btn.add_theme_color_override("font_hover_color", Color.WHITE)
	_next_btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	_next_btn.resized.connect(func() -> void: _next_btn.pivot_offset = _next_btn.size * 0.5)
	_next_btn.pressed.connect(func() -> void:
		ui_clicked.emit()
		next_lesson_requested.emit()
	)
	_next_btn.hide()
	action_row.add_child(_next_btn)
	_build_map_page(box)


func _build_map_page(parent: VBoxContainer) -> void:
	_map_content = VBoxContainer.new()
	_map_content.add_theme_constant_override("separation", 8)
	_map_content.hide()
	parent.add_child(_map_content)

	var title := Label.new()
	title.text = "Move the map"
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", INK)
	_map_content.add_child(title)

	var intro := Label.new()
	intro.text = "Try these controls on the map while the lesson is open."
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.add_theme_font_size_override("font_size", 12)
	intro.add_theme_color_override("font_color", MUTED)
	_map_content.add_child(intro)

	if OS.has_feature("web") and DisplayServer.is_touchscreen_available():
		_add_map_control("Rotate", "Drag one finger on the map, or tap the buttons beside the compass.")
		_add_map_control("Zoom", "Pinch two fingers together or apart.")
		_add_map_control("Pan", "Drag with two fingers to move the view.")
		_add_map_control("Tiles", "Tap a tile to select it; hold and drag to select a range.")
	else:
		_add_map_control("Rotate", "Right-drag on the map, or press Q / E.")
		_add_map_control("Zoom", "Scroll the mouse wheel over the map.")
		_add_map_control("Pan", "Hold Shift and right-drag to move the view.")

	var reset := Label.new()
	reset.text = "Tap the compass to reset the view." if OS.has_feature("web") and DisplayServer.is_touchscreen_available() else "Press Home or click the compass to reset the view."
	reset.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	reset.add_theme_font_size_override("font_size", 12)
	reset.add_theme_color_override("font_color", MUTED)
	_map_content.add_child(reset)


func _add_map_control(heading: String, instruction: String) -> void:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	_map_content.add_child(row)
	var label := Label.new()
	label.text = heading
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", PRIMARY_GREEN.darkened(0.15))
	row.add_child(label)
	var detail := Label.new()
	detail.text = instruction
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.add_theme_font_size_override("font_size", 12)
	detail.add_theme_color_override("font_color", INK)
	row.add_child(detail)


func _show_map_page() -> void:
	_lesson_content.hide()
	_map_content.show()
	_map_button.text = "Lesson"
	HOVER_TIPS.set_tip(_map_button, "Return to the current lesson")
	_schedule_lesson_fit()


func _show_lesson_page() -> void:
	if _lesson_content == null or _map_content == null:
		return
	_map_content.hide()
	_lesson_content.show()
	_map_button.text = "Map"
	HOVER_TIPS.set_tip(_map_button, "Show map controls in this panel")
	_schedule_lesson_fit()




func _toggle_lesson_panel() -> void:
	_lesson_collapsed = not _lesson_collapsed
	_lesson_toggle.icon = IconFactory.create_icon("chevron_right" if _lesson_collapsed else "chevron_left", 13, INK)
	HOVER_TIPS.set_tip(_lesson_toggle, "Show lesson" if _lesson_collapsed else "Hide lesson")
	_layout_lesson_panel(true)


func _schedule_lesson_fit() -> void:
	if _lesson_fit_pending:
		return
	_lesson_fit_pending = true
	call_deferred("_fit_lesson_panel")
	get_tree().create_timer(0.06).timeout.connect(_finish_lesson_fit)


func _finish_lesson_fit() -> void:
	_lesson_fit_pending = false
	_fit_lesson_panel()


func _fit_lesson_panel() -> void:
	if _coach_card == null or not _coach_card.is_inside_tree():
		return
	_coach_card.reset_size()
	_layout_lesson_panel(false)


func _layout_lesson_panel(animated: bool) -> void:
	if _coach_card == null or _lesson_toggle == null or not _lesson_toggle.is_inside_tree():
		return
	if _lesson_layout_tween != null:
		_lesson_layout_tween.kill()
	var card_x := -_coach_card.size.x - 16.0 if _lesson_collapsed else 16.0
	var toggle_x := 0.0 if _lesson_collapsed else 16.0 + _coach_card.size.x - 1.0
	var viewport_height := get_viewport_rect().size.y
	_lesson_toggle.position.y = clampf(88.0 + _coach_card.size.y * 0.5 - 26.0, 88.0, maxf(88.0, viewport_height - 60.0))
	if animated:
		_lesson_layout_tween = create_tween().set_parallel(true)
		_lesson_layout_tween.tween_property(_coach_card, "position:x", card_x, 0.2)
		_lesson_layout_tween.tween_property(_lesson_toggle, "position:x", toggle_x, 0.2)
	else:
		_coach_card.position.x = card_x
		_lesson_toggle.position.x = toggle_x


func _build_completion_modal() -> void:
	_complete_backdrop = ColorRect.new()
	_complete_backdrop.color = Color(0.0, 0.0, 0.0, 0.64)
	_complete_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_complete_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_complete_backdrop.hide()
	add_child(_complete_backdrop)

	_confetti_canvas = Control.new()
	_confetti_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confetti_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_confetti_canvas.draw.connect(_draw_confetti)
	_complete_backdrop.add_child(_confetti_canvas)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	_complete_backdrop.add_child(center)

	var stack := VBoxContainer.new()
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", 14)
	stack.mouse_filter = Control.MOUSE_FILTER_PASS
	center.add_child(stack)

	var title_font := SystemFont.new()
	title_font.font_names = PackedStringArray(["Avenir Next Condensed", "Franklin Gothic Heavy", "DejaVu Sans Condensed"])
	title_font.font_weight = 900

	_complete_banner = PanelContainer.new()
	_complete_banner.custom_minimum_size = Vector2(520, 0)
	_complete_banner.mouse_filter = Control.MOUSE_FILTER_STOP
	var bst := StyleBoxFlat.new()
	bst.bg_color = Color(0.06, 0.14, 0.09, 0.90)
	bst.border_width_left = 2
	bst.border_width_top = 2
	bst.border_width_right = 2
	bst.border_width_bottom = 2
	bst.border_color = Color(1.0, 0.84, 0.36, 0.90)
	bst.set_corner_radius_all(18)
	bst.content_margin_left = 30.0
	bst.content_margin_right = 30.0
	bst.content_margin_top = 16.0
	bst.content_margin_bottom = 16.0
	bst.shadow_color = Color(0.0, 0.0, 0.0, 0.48)
	bst.shadow_size = 14
	bst.shadow_offset = Vector2(0, 5)
	_complete_banner.add_theme_stylebox_override("panel", bst)
	_complete_banner.resized.connect(func() -> void: _complete_banner.pivot_offset = _complete_banner.size * 0.5)
	stack.add_child(_complete_banner)

	var bbox := VBoxContainer.new()
	bbox.alignment = BoxContainer.ALIGNMENT_CENTER
	bbox.add_theme_constant_override("separation", 4)
	_complete_banner.add_child(bbox)

	var heading := Label.new()
	heading.text = "TUTORIAL COMPLETE!"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_override("font", title_font)
	heading.add_theme_font_size_override("font_size", 36)
	heading.add_theme_color_override("font_color", GOLD_TEXT)
	heading.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.03, 0.85))
	heading.add_theme_constant_override("outline_size", 7)
	bbox.add_child(heading)

	var sub := Label.new()
	sub.text = "You mastered move, repeat, and if (blocked)!"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 15)
	sub.add_theme_color_override("font_color", SUB_TEXT)
	bbox.add_child(sub)

	_complete_card = PanelContainer.new()
	_complete_card.theme = COZY_THEME
	_complete_card.custom_minimum_size = Vector2(490, 0)
	_complete_card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_complete_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_complete_card.resized.connect(func() -> void: _complete_card.pivot_offset = _complete_card.size * 0.5)
	stack.add_child(_complete_card)

	var cm := MarginContainer.new()
	cm.add_theme_constant_override("margin_left", 24)
	cm.add_theme_constant_override("margin_right", 24)
	cm.add_theme_constant_override("margin_top", 20)
	cm.add_theme_constant_override("margin_bottom", 20)
	_complete_card.add_child(cm)

	var cbox := VBoxContainer.new()
	cbox.add_theme_constant_override("separation", 14)
	cm.add_child(cbox)

	var ready_lbl := Label.new()
	ready_lbl.text = "You are ready for the real park! Find the shortest route in Level 1 to earn all 3 Stars."
	ready_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ready_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ready_lbl.add_theme_font_size_override("font_size", 14)
	ready_lbl.add_theme_color_override("font_color", INK)
	cbox.add_child(ready_lbl)

	var brow := HBoxContainer.new()
	brow.alignment = BoxContainer.ALIGNMENT_CENTER
	brow.add_theme_constant_override("separation", 10)
	cbox.add_child(brow)

	var replay_btn := Button.new()
	replay_btn.text = "Replay"
	replay_btn.icon = IconFactory.create_icon("reset", 15, INK)
	replay_btn.custom_minimum_size = Vector2(114, 40)
	replay_btn.add_theme_font_size_override("font_size", 14)
	replay_btn.pressed.connect(func() -> void:
		ui_clicked.emit()
		_complete_backdrop.hide()
		replay_tutorial_requested.emit()
	)
	brow.add_child(replay_btn)

	var home_btn := Button.new()
	home_btn.text = "Home"
	home_btn.icon = IconFactory.create_icon("home", 15, INK)
	home_btn.custom_minimum_size = Vector2(114, 40)
	home_btn.add_theme_font_size_override("font_size", 14)
	home_btn.pressed.connect(func() -> void:
		ui_clicked.emit()
		exit_to_lobby_requested.emit()
	)
	brow.add_child(home_btn)

	var play_btn := Button.new()
	play_btn.text = "Play Level 1"
	play_btn.icon = IconFactory.create_icon("play", 15, Color.WHITE)
	play_btn.custom_minimum_size = Vector2(162, 40)
	play_btn.add_theme_font_size_override("font_size", 14)
	play_btn.add_theme_stylebox_override("normal", _primary_style)
	play_btn.add_theme_stylebox_override("hover", _primary_hover_style)
	play_btn.add_theme_color_override("font_color", Color.WHITE)
	play_btn.add_theme_color_override("font_hover_color", Color.WHITE)
	play_btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	play_btn.pressed.connect(func() -> void:
		ui_clicked.emit()
		start_level_one_requested.emit()
	)
	brow.add_child(play_btn)


static func _make_Callout_style(bg: Color, border: Color) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_width_left = 4
	st.border_width_top = 1
	st.border_width_right = 1
	st.border_width_bottom = 1
	st.border_color = border
	st.set_corner_radius_all(8)
	st.content_margin_left = 10.0
	st.content_margin_right = 10.0
	st.content_margin_top = 7.0
	st.content_margin_bottom = 7.0
	return st


static func _make_pill_style(bg: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.border_color = border
	style.set_corner_radius_all(12)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 5.0
	style.content_margin_bottom = 5.0
	return style
