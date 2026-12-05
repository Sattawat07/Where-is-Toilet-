class_name ResultModal
extends ColorRect

signal retry_requested
signal undo_requested
signal home_requested
signal ui_clicked
signal locked_buzz_requested

const INK := Color("3b2f25")
const MUTED := Color("7a6a5a")
const WIN_GREEN := Color("2e8b4e")
const WIN_BUTTON := Color("3da35d")
const WIN_BUTTON_BORDER := Color("2f8249")
const LOSE_RED := Color("c9443f")
const GOLD_STAR := Color("f0a824")
const EMPTY_STAR := Color("c8bca8")
const INSET_BG := Color("f4efe5")
const INSET_BORDER := Color("e2d8c7")

var _card: PanelContainer
var _heading: Label
var _subtitle: Label
var _stars_row: HBoxContainer
var _star_icons: Array[TextureRect] = []
var _diff_val: Label
var _time_val: Label
var _stamina_val: Label
var _steps_val: Label
var _notice_label: Label
var _undo_btn: Button
var _retry_btn: Button
var _home_btn: Button
var _next_btn: Button
var _filled_star_tex: ImageTexture
var _empty_star_tex: ImageTexture
var _primary_style: StyleBoxFlat
var _shake_tween: Tween


func _ready() -> void:
	color = Color(0.16, 0.12, 0.09, 0.48)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_filled_star_tex = IconFactory.create_icon("star_filled", 30, GOLD_STAR)
	_empty_star_tex = IconFactory.create_icon("star_empty", 30, EMPTY_STAR)
	_primary_style = _make_primary_button_style()
	_build_ui()
	hide()


func show_win(
	difficulty_name: String,
	time_left: int,
	time_max: int,
	stamina_left: int,
	stamina_max: int,
	steps_used: int
) -> void:
	_heading.text = "LEVEL CLEAR!"
	_heading.add_theme_color_override("font_color", WIN_GREEN)
	_subtitle.text = "Level 1  ·  Cozy Park"
	_subtitle.add_theme_color_override("font_color", MUTED)

	var min_ratio := minf(
		float(time_left) / float(maxi(1, time_max)),
		float(stamina_left) / float(maxi(1, stamina_max))
	)
	var earned_stars := 3 if min_ratio >= 0.35 else (2 if min_ratio >= 0.15 else 1)
	_stars_row.show()
	for idx in range(3):
		var star_rect := _star_icons[idx]
		star_rect.texture = _filled_star_tex if idx < earned_stars else _empty_star_tex
		star_rect.scale = Vector2(0.3, 0.3)
		star_rect.pivot_offset = Vector2(15.0, 15.0)
		var stw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		stw.tween_property(star_rect, "scale", Vector2.ONE, 0.24).set_delay(0.10 + float(idx) * 0.10)

	_populate_stats(difficulty_name, time_left, time_max, stamina_left, stamina_max, steps_used)
	_notice_label.hide()
	_undo_btn.hide()
	_next_btn.show()
	_present_card()


func show_loss(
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
	_heading.text = cause_title
	_heading.add_theme_color_override("font_color", LOSE_RED)
	var tile_word := "tile" if tiles_to_goal == 1 else "tiles"
	_subtitle.text = "Stopped at %s  ·  %d %s from the toilet" % [stopped_cell_label, tiles_to_goal, tile_word]
	_subtitle.add_theme_color_override("font_color", INK)

	_stars_row.hide()
	_populate_stats(difficulty_name, time_left, time_max, stamina_left, stamina_max, steps_used)
	_notice_label.hide()
	_next_btn.hide()
	_undo_btn.visible = can_undo
	_present_card()


func close_modal() -> void:
	hide()


func _populate_stats(
	difficulty_name: String,
	time_left: int,
	time_max: int,
	stamina_left: int,
	stamina_max: int,
	steps_used: int
) -> void:
	_diff_val.text = difficulty_name
	_time_val.text = "%d / %ds" % [maxi(0, time_left), time_max]
	_time_val.add_theme_color_override("font_color", LOSE_RED if time_left <= 0 else INK)
	_stamina_val.text = "%d / %d" % [maxi(0, stamina_left), stamina_max]
	_stamina_val.add_theme_color_override("font_color", LOSE_RED if stamina_left <= 0 else INK)
	_steps_val.text = str(steps_used)


func _present_card() -> void:
	show()
	_card.pivot_offset = _card.size * 0.5
	_card.scale = Vector2(0.88, 0.88)
	_card.modulate.a = 0.0
	var pop := create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(_card, "scale", Vector2.ONE, 0.24)
	pop.tween_property(_card, "modulate:a", 1.0, 0.18)


func _build_ui() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(center)

	_card = PanelContainer.new()
	_card.theme = theme
	_card.custom_minimum_size = Vector2(446, 0)
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_card.resized.connect(func() -> void: _card.pivot_offset = _card.size * 0.5)
	center.add_child(_card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 20)
	_card.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	margin.add_child(box)

	var title_font := SystemFont.new()
	title_font.font_names = PackedStringArray(["Avenir Next Condensed", "Franklin Gothic Heavy", "DejaVu Sans Condensed"])
	title_font.font_weight = 900

	_heading = Label.new()
	_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_heading.add_theme_font_override("font", title_font)
	_heading.add_theme_font_size_override("font_size", 32)
	box.add_child(_heading)

	_subtitle = Label.new()
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.add_theme_font_size_override("font_size", 14)
	box.add_child(_subtitle)

	_stars_row = HBoxContainer.new()
	_stars_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_stars_row.add_theme_constant_override("separation", 10)
	box.add_child(_stars_row)
	for _i in range(3):
		var star := TextureRect.new()
		star.custom_minimum_size = Vector2(30, 30)
		star.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		_stars_row.add_child(star)
		_star_icons.append(star)

	var stats_panel := PanelContainer.new()
	var inset := StyleBoxFlat.new()
	inset.bg_color = INSET_BG
	inset.border_width_left = 1
	inset.border_width_top = 1
	inset.border_width_right = 1
	inset.border_width_bottom = 1
	inset.border_color = INSET_BORDER
	inset.set_corner_radius_all(12)
	inset.content_margin_left = 16.0
	inset.content_margin_right = 16.0
	inset.content_margin_top = 12.0
	inset.content_margin_bottom = 12.0
	stats_panel.add_theme_stylebox_override("panel", inset)
	box.add_child(stats_panel)

	var stats_box := VBoxContainer.new()
	stats_box.add_theme_constant_override("separation", 8)
	stats_panel.add_child(stats_box)

	_diff_val = _add_stat_row(stats_box, null, "Difficulty")
	_time_val = _add_stat_row(stats_box, IconFactory.create_icon("clock", 16, Color("4caf50")), "Time Left")
	_stamina_val = _add_stat_row(stats_box, IconFactory.create_icon("bolt", 16, Color("f08a24")), "Stamina Left")
	_steps_val = _add_stat_row(stats_box, null, "Steps Used")

	_notice_label = Label.new()
	_notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice_label.add_theme_font_size_override("font_size", 13)
	_notice_label.add_theme_color_override("font_color", Color("b85d19"))
	_notice_label.hide()
	box.add_child(_notice_label)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 10)
	box.add_child(btn_row)

	_undo_btn = _make_action_button("Undo Step", IconFactory.create_icon("step_back", 16, INK))
	_undo_btn.pressed.connect(func() -> void:
		ui_clicked.emit()
		close_modal()
		undo_requested.emit()
	)
	btn_row.add_child(_undo_btn)

	_retry_btn = _make_action_button("Retry", IconFactory.create_icon("reset", 16, Color.WHITE))
	_retry_btn.add_theme_stylebox_override("normal", _primary_style)
	_retry_btn.add_theme_stylebox_override("hover", _make_primary_hover_style())
	_retry_btn.add_theme_color_override("font_color", Color.WHITE)
	_retry_btn.add_theme_color_override("font_hover_color", Color.WHITE)
	_retry_btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	_retry_btn.pressed.connect(func() -> void:
		ui_clicked.emit()
		close_modal()
		retry_requested.emit()
	)
	btn_row.add_child(_retry_btn)

	_home_btn = _make_action_button("Home", IconFactory.create_icon("home", 16, INK))
	_home_btn.pressed.connect(func() -> void:
		ui_clicked.emit()
		close_modal()
		home_requested.emit()
	)
	btn_row.add_child(_home_btn)

	_next_btn = _make_action_button("Next Level", IconFactory.create_icon("next", 16, MUTED))
	_next_btn.add_theme_color_override("font_color", MUTED)
	_next_btn.resized.connect(func() -> void: _next_btn.pivot_offset = _next_btn.size * 0.5)
	_next_btn.pressed.connect(_on_next_level_pressed)
	btn_row.add_child(_next_btn)


func _add_stat_row(parent: VBoxContainer, icon_tex: ImageTexture, label_text: String) -> Label:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	if icon_tex != null:
		var tex := TextureRect.new()
		tex.texture = icon_tex
		tex.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		row.add_child(tex)
	var key_lbl := Label.new()
	key_lbl.text = label_text
	key_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	key_lbl.add_theme_font_size_override("font_size", 14)
	key_lbl.add_theme_color_override("font_color", MUTED)
	row.add_child(key_lbl)

	var val_lbl := Label.new()
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.add_theme_font_size_override("font_size", 15)
	val_lbl.add_theme_color_override("font_color", INK)
	row.add_child(val_lbl)
	return val_lbl


func _make_action_button(label_text: String, icon_tex: ImageTexture) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.icon = icon_tex
	btn.custom_minimum_size = Vector2(118, 40)
	btn.add_theme_font_size_override("font_size", 14)
	return btn


func _on_next_level_pressed() -> void:
	locked_buzz_requested.emit()
	_notice_label.text = "Level 2 is not available yet — still in development!"
	_notice_label.show()
	if _shake_tween != null and _shake_tween.is_running():
		_shake_tween.kill()
	_next_btn.pivot_offset = _next_btn.size * 0.5
	var base_x := _next_btn.position.x
	_shake_tween = create_tween()
	_shake_tween.tween_property(_next_btn, "position:x", base_x - 6.0, 0.045)
	_shake_tween.parallel().tween_property(_next_btn, "rotation", -0.035, 0.045)
	_shake_tween.tween_property(_next_btn, "position:x", base_x + 6.0, 0.055)
	_shake_tween.parallel().tween_property(_next_btn, "rotation", 0.035, 0.055)
	_shake_tween.tween_property(_next_btn, "position:x", base_x - 3.5, 0.045)
	_shake_tween.parallel().tween_property(_next_btn, "rotation", -0.02, 0.045)
	_shake_tween.tween_property(_next_btn, "position:x", base_x, 0.045)
	_shake_tween.parallel().tween_property(_next_btn, "rotation", 0.0, 0.045)


static func _make_primary_button_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = WIN_BUTTON
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.border_color = WIN_BUTTON_BORDER
	style.set_corner_radius_all(12)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	return style


static func _make_primary_hover_style() -> StyleBoxFlat:
	var style := _make_primary_button_style()
	style.bg_color = Color("46b569")
	return style
