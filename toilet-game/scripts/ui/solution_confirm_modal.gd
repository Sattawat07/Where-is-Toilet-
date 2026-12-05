class_name SolutionConfirmModal
extends ColorRect

signal confirmed
signal closed
signal ui_clicked

const COZY_THEME := preload("res://ui/cozy_theme.tres")
const BACKDROP_ALPHA := 0.64
const INK := Color("3b2f25")
const MUTED := Color("7a6a5a")
const GOLD_TEXT := Color("ffe074")
const SUB_TEXT := Color("f8eed6")
const AMBER_BTN := Color("d9821e")
const AMBER_BTN_HOVER := Color("e6922e")
const AMBER_BTN_BORDER := Color("a85f10")
const WARN_BG := Color("fcf3de")
const WARN_BORDER := Color("e8c274")
const WARN_INK := Color("8c4d0e")

var _banner_panel: PanelContainer
var _card: PanelContainer
var _route_info_label: Label


func _ready() -> void:
	theme = COZY_THEME
	color = Color(0.0, 0.0, 0.0, BACKDROP_ALPHA)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	gui_input.connect(_on_backdrop_input)
	_build_ui()
	hide()


func open_with_route(optimal_steps: int, optimal_time: int, optimal_stamina: int) -> void:
	if _route_info_label != null and optimal_steps > 0:
		_route_info_label.text = "Shortest route found: %d steps  ·  %ds Time  ·  %d Stamina" % [
			optimal_steps,
			optimal_time,
			optimal_stamina,
		]
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color(0.0, 0.0, 0.0, 0.0)
	show()
	call_deferred("_sync_pivots")
	_banner_panel.scale = Vector2(0.86, 0.86)
	_banner_panel.modulate.a = 0.0
	_card.scale = Vector2(0.90, 0.90)
	_card.modulate.a = 0.0
	var pop := create_tween().set_parallel(true)
	pop.tween_property(self, "color:a", BACKDROP_ALPHA, 0.20).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	pop.tween_property(_banner_panel, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(_banner_panel, "modulate:a", 1.0, 0.16)
	pop.tween_property(_card, "scale", Vector2.ONE, 0.25).set_delay(0.04).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(_card, "modulate:a", 1.0, 0.16).set_delay(0.04)


func close_modal() -> void:
	if not visible:
		return
	hide()
	closed.emit()


func _sync_pivots() -> void:
	if _banner_panel != null:
		_banner_panel.pivot_offset = _banner_panel.size * 0.5
	if _card != null:
		_card.pivot_offset = _card.size * 0.5


func _build_ui() -> void:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(center)

	var stack := VBoxContainer.new()
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", 12)
	stack.mouse_filter = Control.MOUSE_FILTER_PASS
	center.add_child(stack)

	var title_font := SystemFont.new()
	title_font.font_names = PackedStringArray(["Avenir Next Condensed", "Franklin Gothic Heavy", "DejaVu Sans Condensed"])
	title_font.font_weight = 900

	_banner_panel = PanelContainer.new()
	_banner_panel.custom_minimum_size = Vector2(486, 0)
	_banner_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_banner_panel.add_theme_stylebox_override("panel", _make_banner_style())
	_banner_panel.resized.connect(func() -> void: _banner_panel.pivot_offset = _banner_panel.size * 0.5)
	stack.add_child(_banner_panel)

	var banner_box := VBoxContainer.new()
	banner_box.alignment = BoxContainer.ALIGNMENT_CENTER
	banner_box.add_theme_constant_override("separation", 4)
	_banner_panel.add_child(banner_box)

	var heading := Label.new()
	heading.text = "SHOW SOLUTION?"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_override("font", title_font)
	heading.add_theme_font_size_override("font_size", 32)
	heading.add_theme_color_override("font_color", GOLD_TEXT)
	heading.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.03, 0.85))
	heading.add_theme_constant_override("outline_size", 6)
	banner_box.add_child(heading)

	var subtitle := Label.new()
	subtitle.text = "Generate Shortest Path Commands via Dijkstra"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 14)
	subtitle.add_theme_color_override("font_color", SUB_TEXT)
	banner_box.add_child(subtitle)

	_card = PanelContainer.new()
	_card.theme = COZY_THEME
	_card.custom_minimum_size = Vector2(468, 0)
	_card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_card.resized.connect(func() -> void: _card.pivot_offset = _card.size * 0.5)
	stack.add_child(_card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	_card.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	margin.add_child(box)

	var desc := Label.new()
	desc.text = "This will replace your current code with the shortest path commands calculated by Dijkstra's algorithm. You can then press Run or Step to play it yourself."
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.add_theme_font_size_override("font_size", 14)
	desc.add_theme_color_override("font_color", INK)
	box.add_child(desc)

	_route_info_label = Label.new()
	_route_info_label.text = "Shortest route ready"
	_route_info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_route_info_label.add_theme_font_size_override("font_size", 13)
	_route_info_label.add_theme_color_override("font_color", MUTED)
	box.add_child(_route_info_label)

	var warn_panel := PanelContainer.new()
	var warn_style := StyleBoxFlat.new()
	warn_style.bg_color = WARN_BG
	warn_style.border_width_left = 4
	warn_style.border_width_top = 1
	warn_style.border_width_right = 1
	warn_style.border_width_bottom = 1
	warn_style.border_color = WARN_BORDER
	warn_style.set_corner_radius_all(10)
	warn_style.content_margin_left = 14.0
	warn_style.content_margin_right = 14.0
	warn_style.content_margin_top = 10.0
	warn_style.content_margin_bottom = 10.0
	warn_panel.add_theme_stylebox_override("panel", warn_style)
	box.add_child(warn_panel)

	var warn_lbl := Label.new()
	warn_lbl.text = "Clearing the level with Show Solution awards 1 Star max.\nWrite or edit your own code afterward to earn up to 3 Stars!"
	warn_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warn_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	warn_lbl.add_theme_font_size_override("font_size", 13)
	warn_lbl.add_theme_color_override("font_color", WARN_INK)
	warn_panel.add_child(warn_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 12)
	box.add_child(btn_row)

	var cancel_btn := Button.new()
	cancel_btn.text = "Cancel"
	cancel_btn.custom_minimum_size = Vector2(126, 40)
	cancel_btn.add_theme_font_size_override("font_size", 14)
	cancel_btn.pressed.connect(func() -> void:
		ui_clicked.emit()
		close_modal()
	)
	btn_row.add_child(cancel_btn)

	var confirm_btn := Button.new()
	confirm_btn.text = "Show Solution (1 Star)"
	confirm_btn.icon = IconFactory.create_icon("bulb", 16, Color.WHITE)
	confirm_btn.custom_minimum_size = Vector2(214, 40)
	confirm_btn.add_theme_font_size_override("font_size", 14)
	confirm_btn.add_theme_stylebox_override("normal", _make_confirm_style(AMBER_BTN))
	confirm_btn.add_theme_stylebox_override("hover", _make_confirm_style(AMBER_BTN_HOVER))
	confirm_btn.add_theme_color_override("font_color", Color.WHITE)
	confirm_btn.add_theme_color_override("font_hover_color", Color.WHITE)
	confirm_btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	confirm_btn.pressed.connect(func() -> void:
		ui_clicked.emit()
		hide()
		confirmed.emit()
	)
	btn_row.add_child(confirm_btn)


func _on_backdrop_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		ui_clicked.emit()
		close_modal()
		get_viewport().set_input_as_handled()


static func _make_banner_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.16, 0.11, 0.04, 0.92)
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.border_color = Color(1.0, 0.80, 0.30, 0.90)
	style.set_corner_radius_all(18)
	style.content_margin_left = 28.0
	style.content_margin_right = 28.0
	style.content_margin_top = 14.0
	style.content_margin_bottom = 14.0
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.48)
	style.shadow_size = 14
	style.shadow_offset = Vector2(0, 5)
	return style


static func _make_confirm_style(bg: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.border_color = AMBER_BTN_BORDER
	style.set_corner_radius_all(12)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	return style
