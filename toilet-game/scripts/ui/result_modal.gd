class_name ResultModal
extends ColorRect

signal retry_requested
signal undo_requested
signal home_requested
signal show_solution_requested
signal ui_clicked
signal locked_buzz_requested

const INK := Color("3b2f25")
const MUTED := Color("7a6a5a")
const BACKDROP_ALPHA := 0.64
const WIN_GOLD := Color("ffe074")
const WIN_SUB := Color("eef7e8")
const WIN_BUTTON := Color("3da35d")
const WIN_BUTTON_BORDER := Color("2f8249")
const LOSE_RED := Color("c9443f")
const LOSE_BANNER_TEXT := Color("ffd6d2")
const LOSE_SUB := Color("f6e4e2")
const GOLD_STAR := Color("ffbe2e")
const EMPTY_STAR := Color(0.88, 0.84, 0.76, 0.35)
const INSET_BG := Color("f4efe5")
const INSET_BORDER := Color("e2d8c7")
const CONFETTI_COLORS := [
	Color("ffd966"),
	Color("f49742"),
	Color("59c47a"),
	Color("7ec8e3"),
	Color("fff6e8"),
]

var _confetti_canvas: Control
var _banner_panel: PanelContainer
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
var _solution_btn: Button
var _retry_btn: Button
var _home_btn: Button
var _next_btn: Button
var _filled_star_tex: ImageTexture
var _empty_star_tex: ImageTexture
var _primary_style: StyleBoxFlat
var _win_banner_style: StyleBoxFlat
var _lose_banner_style: StyleBoxFlat
var _shake_tween: Tween
var _confetti: Array[Dictionary] = []


func _ready() -> void:
	color = Color(0.0, 0.0, 0.0, BACKDROP_ALPHA)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_filled_star_tex = IconFactory.create_icon("star_filled", 32, GOLD_STAR)
	_empty_star_tex = IconFactory.create_icon("star_empty", 32, EMPTY_STAR)
	_primary_style = _make_primary_button_style()
	_win_banner_style = _make_banner_style(
		Color(0.06, 0.14, 0.09, 0.88),
		Color(1.0, 0.84, 0.36, 0.90)
	)
	_lose_banner_style = _make_banner_style(
		Color(0.16, 0.05, 0.05, 0.90),
		Color(0.92, 0.36, 0.34, 0.88)
	)
	_build_ui()
	set_process(false)
	hide()


func show_win(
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
	_banner_panel.add_theme_stylebox_override("panel", _win_banner_style)
	var time_spent := maxi(0, time_max - time_left)
	var stamina_spent := maxi(0, stamina_max - stamina_left)
	var opt_total := optimal_time + optimal_stamina
	var extra_cost := maxi(0, (time_spent + stamina_spent) - opt_total) if opt_total > 0 else 0

	var earned_stars := 1
	if used_solution_hint:
		earned_stars = 1
		_heading.text = "SOLVED WITH HINT"
		_heading.add_theme_color_override("font_color", WIN_GOLD)
		_subtitle.text = "Auto-solved via Dijkstra  ·  1 Star Max"
		_subtitle.add_theme_color_override("font_color", WIN_SUB)
	else:
		earned_stars = 3 if extra_cost == 0 else (2 if extra_cost <= 4 else 1)
		_heading.text = "LEVEL CLEAR!"
		_heading.add_theme_color_override("font_color", WIN_GOLD)
		if extra_cost == 0 and optimal_steps > 0:
			_subtitle.text = "Level 1  ·  Optimal Shortest Path! (%d steps)" % optimal_steps
		elif optimal_steps > 0:
			_subtitle.text = "Level 1  ·  +%d cost over optimal route" % extra_cost
		else:
			_subtitle.text = "Level 1  ·  Cozy Park"
		_subtitle.add_theme_color_override("font_color", WIN_SUB)

	_stars_row.show()
	for idx in range(3):
		var star_rect := _star_icons[idx]
		star_rect.texture = _filled_star_tex if idx < earned_stars else _empty_star_tex
		star_rect.scale = Vector2(0.25, 0.25)
		star_rect.pivot_offset = Vector2(16.0, 16.0)
		var stw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		stw.tween_property(star_rect, "scale", Vector2.ONE, 0.26).set_delay(0.12 + float(idx) * 0.10)

	_populate_stats(difficulty_name, time_left, time_max, stamina_left, stamina_max, steps_used, optimal_steps, extra_cost == 0 and not used_solution_hint)
	_notice_label.hide()
	_undo_btn.hide()
	_solution_btn.hide()
	_next_btn.show()
	_spawn_modal_confetti()
	_present_modal()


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
	_banner_panel.add_theme_stylebox_override("panel", _lose_banner_style)
	_heading.text = cause_title
	_heading.add_theme_color_override("font_color", LOSE_BANNER_TEXT)
	var tile_word := "tile" if tiles_to_goal == 1 else "tiles"
	_subtitle.text = "Stopped at %s  ·  %d %s from the toilet" % [stopped_cell_label, tiles_to_goal, tile_word]
	_subtitle.add_theme_color_override("font_color", LOSE_SUB)

	_stars_row.hide()
	_confetti.clear()
	_confetti_canvas.queue_redraw()
	set_process(false)
	_populate_stats(difficulty_name, time_left, time_max, stamina_left, stamina_max, steps_used, 0, false)
	_notice_label.hide()
	_next_btn.hide()
	_undo_btn.visible = can_undo
	_solution_btn.show()
	_present_modal()


func close_modal() -> void:
	_confetti.clear()
	if _confetti_canvas != null:
		_confetti_canvas.queue_redraw()
	set_process(false)
	hide()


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


func _spawn_modal_confetti() -> void:
	_confetti.clear()
	var vp_size := get_viewport_rect().size
	var origin := Vector2(vp_size.x * 0.5, vp_size.y * 0.30)
	for i in range(44):
		var angle := randf_range(-PI * 0.94, -PI * 0.06) if i % 3 != 0 else randf_range(0.0, TAU)
		var speed := randf_range(130.0, 380.0)
		_confetti.append({
			"pos": origin + Vector2(randf_range(-140.0, 140.0), randf_range(-20.0, 20.0)),
			"vel": Vector2(cos(angle), sin(angle)) * speed,
			"rot": randf_range(0.0, TAU),
			"spin": randf_range(-6.5, 6.5),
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


func _populate_stats(
	difficulty_name: String,
	time_left: int,
	time_max: int,
	stamina_left: int,
	stamina_max: int,
	steps_used: int,
	optimal_steps: int,
	is_optimal: bool
) -> void:
	_diff_val.text = difficulty_name
	_time_val.text = "%d / %ds" % [maxi(0, time_left), time_max]
	_time_val.add_theme_color_override("font_color", LOSE_RED if time_left <= 0 else INK)
	_stamina_val.text = "%d / %d" % [maxi(0, stamina_left), stamina_max]
	_stamina_val.add_theme_color_override("font_color", LOSE_RED if stamina_left <= 0 else INK)
	if optimal_steps > 0:
		_steps_val.text = "%d  (Shortest: %d)" % [steps_used, optimal_steps]
		_steps_val.add_theme_color_override("font_color", WIN_BUTTON if is_optimal else INK)
	else:
		_steps_val.text = str(steps_used)
		_steps_val.add_theme_color_override("font_color", INK)


func _present_modal() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color(0.0, 0.0, 0.0, 0.0)
	show()
	call_deferred("_sync_pivots")
	_banner_panel.scale = Vector2(0.84, 0.84)
	_banner_panel.modulate.a = 0.0
	_card.scale = Vector2(0.90, 0.90)
	_card.modulate.a = 0.0
	var pop := create_tween().set_parallel(true)
	pop.tween_property(self, "color:a", BACKDROP_ALPHA, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	pop.tween_property(_banner_panel, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(_banner_panel, "modulate:a", 1.0, 0.18)
	pop.tween_property(_card, "scale", Vector2.ONE, 0.26).set_delay(0.06).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(_card, "modulate:a", 1.0, 0.18).set_delay(0.06)


func _sync_pivots() -> void:
	if _banner_panel != null:
		_banner_panel.pivot_offset = _banner_panel.size * 0.5
	if _card != null:
		_card.pivot_offset = _card.size * 0.5


func _build_ui() -> void:
	_confetti_canvas = Control.new()
	_confetti_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confetti_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_confetti_canvas.draw.connect(_draw_confetti)
	add_child(_confetti_canvas)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(center)

	var stack := VBoxContainer.new()
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", 14)
	stack.mouse_filter = Control.MOUSE_FILTER_PASS
	center.add_child(stack)

	var title_font := SystemFont.new()
	title_font.font_names = PackedStringArray(["Avenir Next Condensed", "Franklin Gothic Heavy", "DejaVu Sans Condensed"])
	title_font.font_weight = 900

	_banner_panel = PanelContainer.new()
	_banner_panel.custom_minimum_size = Vector2(548, 0)
	_banner_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_banner_panel.add_theme_stylebox_override("panel", _win_banner_style)
	_banner_panel.resized.connect(func() -> void: _banner_panel.pivot_offset = _banner_panel.size * 0.5)
	stack.add_child(_banner_panel)

	var banner_box := VBoxContainer.new()
	banner_box.alignment = BoxContainer.ALIGNMENT_CENTER
	banner_box.add_theme_constant_override("separation", 6)
	_banner_panel.add_child(banner_box)

	_heading = Label.new()
	_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_heading.add_theme_font_override("font", title_font)
	_heading.add_theme_font_size_override("font_size", 38)
	_heading.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.03, 0.85))
	_heading.add_theme_constant_override("outline_size", 7)
	banner_box.add_child(_heading)

	_subtitle = Label.new()
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.add_theme_font_size_override("font_size", 15)
	banner_box.add_child(_subtitle)

	_stars_row = HBoxContainer.new()
	_stars_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_stars_row.add_theme_constant_override("separation", 12)
	banner_box.add_child(_stars_row)
	for _i in range(3):
		var star := TextureRect.new()
		star.custom_minimum_size = Vector2(32, 32)
		star.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		_stars_row.add_child(star)
		_star_icons.append(star)

	_card = PanelContainer.new()
	_card.theme = theme
	_card.custom_minimum_size = Vector2(536, 0)
	_card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_card.resized.connect(func() -> void: _card.pivot_offset = _card.size * 0.5)
	stack.add_child(_card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	_card.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	margin.add_child(box)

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
	btn_row.add_theme_constant_override("separation", 8)
	box.add_child(btn_row)

	_undo_btn = _make_action_button("Undo Step", IconFactory.create_icon("step_back", 16, INK))
	_undo_btn.pressed.connect(func() -> void:
		ui_clicked.emit()
		close_modal()
		undo_requested.emit()
	)
	btn_row.add_child(_undo_btn)

	_solution_btn = _make_action_button("Show Solution", IconFactory.create_icon("bulb", 16, Color("b86814")))
	_solution_btn.custom_minimum_size = Vector2(138, 40)
	_solution_btn.add_theme_color_override("font_color", Color("8c4d0e"))
	_solution_btn.pressed.connect(func() -> void:
		ui_clicked.emit()
		show_solution_requested.emit()
	)
	btn_row.add_child(_solution_btn)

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
	btn.custom_minimum_size = Vector2(106, 40)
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


static func _make_banner_style(bg: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.border_color = border
	style.set_corner_radius_all(18)
	style.content_margin_left = 32.0
	style.content_margin_right = 32.0
	style.content_margin_top = 16.0
	style.content_margin_bottom = 16.0
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.48)
	style.shadow_size = 14
	style.shadow_offset = Vector2(0, 5)
	return style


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
