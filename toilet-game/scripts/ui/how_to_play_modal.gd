class_name HowToPlayModal
extends ColorRect

signal closed
signal ui_clicked
signal example_code_requested(snippet: String)

const COZY_THEME := preload("res://ui/cozy_theme.tres")
const BACKDROP_ALPHA := 0.64
const INK := Color("3b2f25")
const MUTED := Color("7a6a5a")
const GOLD_TEXT := Color("ffe074")
const SUB_TEXT := Color("eef7e8")
const ACTIVE_GREEN := Color("3da35d")
const ACTIVE_BORDER := Color("2f8249")
const CARD_INSET_BG := Color("f4efe5")
const CARD_INSET_BORDER := Color("e2d8c7")
const CODE_CARD_BG := Color("fbf9f4")
const CODE_CARD_BORDER := Color("dfd5c3")
const STARTER_SNIPPET := "// Starter example: walk & step around obstacles\nrepeat(3) {\n    if (blocked(\"right\")) {\n        moveDown();\n    } else {\n        moveRight();\n    }\n}"

var _banner_panel: PanelContainer
var _card: PanelContainer
var _tab_buttons: Array[Button] = []
var _tab_pages: Array[Control] = []
var _try_example_btn: Button
var _active_tab_style: StyleBoxFlat
var _active_hover_style: StyleBoxFlat
var _banner_style: StyleBoxFlat
var _mono_font: SystemFont
var _allow_try_example := true
var _confirm_overwrite := false
var _current_code_getter: Callable


func set_allow_try_example(allowed: bool, code_getter := Callable()) -> void:
	_allow_try_example = allowed
	_current_code_getter = code_getter
	if _try_example_btn != null:
		_try_example_btn.visible = _allow_try_example


func _ready() -> void:
	theme = COZY_THEME
	color = Color(0.0, 0.0, 0.0, BACKDROP_ALPHA)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	gui_input.connect(_on_backdrop_input)

	_mono_font = SystemFont.new()
	_mono_font.font_names = PackedStringArray(["Cascadia Code", "Consolas", "Courier New"])

	_active_tab_style = _make_pill_style(ACTIVE_GREEN, ACTIVE_BORDER)
	_active_hover_style = _make_pill_style(Color("46b569"), ACTIVE_BORDER)
	_banner_style = _make_banner_style()

	_build_ui()
	_select_tab(0, false)
	hide()


func open_modal() -> void:
	_confirm_overwrite = false
	_reset_try_button_label()
	if _try_example_btn != null:
		_try_example_btn.visible = _allow_try_example
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color(0.0, 0.0, 0.0, 0.0)
	show()
	call_deferred("_sync_pivots")
	_banner_panel.scale = Vector2(0.88, 0.88)
	_banner_panel.modulate.a = 0.0
	_card.scale = Vector2(0.92, 0.92)
	_card.modulate.a = 0.0
	var pop := create_tween().set_parallel(true)
	pop.tween_property(self, "color:a", BACKDROP_ALPHA, 0.20).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	pop.tween_property(_banner_panel, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(_banner_panel, "modulate:a", 1.0, 0.16)
	pop.tween_property(_card, "scale", Vector2.ONE, 0.24).set_delay(0.04).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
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
	_banner_panel.custom_minimum_size = Vector2(600, 0)
	_banner_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_banner_panel.add_theme_stylebox_override("panel", _banner_style)
	_banner_panel.resized.connect(func() -> void: _banner_panel.pivot_offset = _banner_panel.size * 0.5)
	stack.add_child(_banner_panel)

	var banner_box := VBoxContainer.new()
	banner_box.alignment = BoxContainer.ALIGNMENT_CENTER
	banner_box.add_theme_constant_override("separation", 4)
	_banner_panel.add_child(banner_box)

	var heading := Label.new()
	heading.text = "HOW TO PLAY"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_override("font", title_font)
	heading.add_theme_font_size_override("font_size", 32)
	heading.add_theme_color_override("font_color", GOLD_TEXT)
	heading.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.03, 0.85))
	heading.add_theme_constant_override("outline_size", 6)
	banner_box.add_child(heading)

	var subtitle := Label.new()
	subtitle.text = "Program your route to the toilet before Time or Stamina runs out!"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 14)
	subtitle.add_theme_color_override("font_color", SUB_TEXT)
	banner_box.add_child(subtitle)

	_card = PanelContainer.new()
	_card.theme = COZY_THEME
	_card.custom_minimum_size = Vector2(600, 0)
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
	box.add_theme_constant_override("separation", 14)
	margin.add_child(box)

	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	box.add_child(tab_row)

	var tab_titles := ["Goal & Tiles", "Code Commands", "Controls & Camera"]
	for idx in range(tab_titles.size()):
		var tbtn := Button.new()
		tbtn.text = String(tab_titles[idx])
		tbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tbtn.custom_minimum_size.y = 36
		tbtn.add_theme_font_size_override("font_size", 14)
		tbtn.pressed.connect(_select_tab.bind(idx, true))
		tab_row.add_child(tbtn)
		_tab_buttons.append(tbtn)

	var page_holder := Control.new()
	page_holder.custom_minimum_size = Vector2(556, 268)
	box.add_child(page_holder)

	var tiles_page := _build_tiles_page()
	var commands_page := _build_commands_page()
	var controls_page := _build_controls_page()
	var pages: Array[Control] = [tiles_page, commands_page, controls_page]
	for page in pages:
		page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		page_holder.add_child(page)
		_tab_pages.append(page)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	footer.add_theme_constant_override("separation", 10)
	box.add_child(footer)

	_try_example_btn = Button.new()
	_try_example_btn.icon = IconFactory.create_icon("play", 15, INK)
	_try_example_btn.custom_minimum_size = Vector2(180, 36)
	_try_example_btn.add_theme_font_size_override("font_size", 13)
	_try_example_btn.pressed.connect(_on_try_example_pressed)
	_try_example_btn.visible = _allow_try_example
	_reset_try_button_label()
	footer.add_child(_try_example_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(spacer)

	var close_btn := Button.new()
	close_btn.text = "Got it"
	close_btn.custom_minimum_size = Vector2(112, 36)
	close_btn.add_theme_font_size_override("font_size", 14)
	close_btn.add_theme_stylebox_override("normal", _active_tab_style)
	close_btn.add_theme_stylebox_override("hover", _active_hover_style)
	close_btn.add_theme_color_override("font_color", Color.WHITE)
	close_btn.add_theme_color_override("font_hover_color", Color.WHITE)
	close_btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	close_btn.pressed.connect(func() -> void:
		ui_clicked.emit()
		close_modal()
	)
	footer.add_child(close_btn)


func _build_tiles_page() -> Control:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)

	var tip := Label.new()
	tip.text = "Every move spends Time (s) and Stamina (ST). Plan the cleanest route to the toilet!"
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.add_theme_font_size_override("font_size", 13)
	tip.add_theme_color_override("font_color", MUTED)
	page.add_child(tip)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(grid)

	_add_tile_card(grid, Color("4caf50"), "Grass & Sand Path", "-1s  ·  -1 ST", "Standard walkable park ground.")
	_add_tile_card(grid, Color("2e8bc0"), "Water Tile", "-3s  ·  -1 ST", "Wading through water costs extra time.")
	_add_tile_card(grid, Color("d9534f"), "Blocked Obstacles", "-1 ST", "Trees, rocks & props block movement.")
	_add_tile_card(grid, Color("e5a91a"), "Toilet Entrance", "GOAL!", "Reach here before hitting 0 to win.")
	_add_tile_card(grid, Color("2e8b4e"), "3-Star Optimal Route", "Shortest Path", "Match Dijkstra's lowest cost for 3 Stars.")
	_add_tile_card(grid, Color("d9821e"), "Show Solution Hint", "1 Star Max", "Bulb button loads Dijkstra's code for you.")
	return page


func _add_tile_card(grid: GridContainer, accent: Color, title_str: String, cost_str: String, desc_str: String) -> void:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var st := StyleBoxFlat.new()
	st.bg_color = CARD_INSET_BG
	st.border_width_left = 5
	st.border_width_top = 1
	st.border_width_right = 1
	st.border_width_bottom = 1
	st.border_color = accent
	st.corner_radius_top_left = 10
	st.corner_radius_bottom_left = 10
	st.corner_radius_top_right = 10
	st.corner_radius_bottom_right = 10
	st.content_margin_left = 12.0
	st.content_margin_right = 10.0
	st.content_margin_top = 8.0
	st.content_margin_bottom = 8.0
	card.add_theme_stylebox_override("panel", st)
	grid.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	card.add_child(vbox)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	vbox.add_child(top)

	var t_lbl := Label.new()
	t_lbl.text = title_str
	t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_lbl.add_theme_font_size_override("font_size", 14)
	t_lbl.add_theme_color_override("font_color", INK)
	top.add_child(t_lbl)

	var c_lbl := Label.new()
	c_lbl.text = cost_str
	c_lbl.add_theme_font_size_override("font_size", 12)
	c_lbl.add_theme_color_override("font_color", accent.darkened(0.18))
	top.add_child(c_lbl)

	var d_lbl := Label.new()
	d_lbl.text = desc_str
	d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_lbl.add_theme_font_size_override("font_size", 12)
	d_lbl.add_theme_color_override("font_color", MUTED)
	vbox.add_child(d_lbl)


func _build_commands_page() -> Control:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 9)

	_add_code_card(
		page,
		"1. Basic Movement",
		"[color=#2a6f68]moveUp[/color]();  [color=#2a6f68]moveDown[/color]();  [color=#2a6f68]moveLeft[/color]();  [color=#2a6f68]moveRight[/color]([color=#b85d19]3[/color]);",
		"Walk 1 tile — or pass a number like (3) to walk multiple steps in a row."
	)
	_add_code_card(
		page,
		"2. Repeat Loops",
		"[color=#b0413e]repeat[/color]([color=#b85d19]4[/color]) { [color=#2a6f68]moveRight[/color](); [color=#2a6f68]moveDown[/color](); }",
		"Run everything inside { ... } multiple times to keep your code short."
	)
	_add_code_card(
		page,
		"3. Check Obstacles (if / else)",
		"[color=#b0413e]if[/color] ([color=#2a6f68]blocked[/color]([color=#4c7c34]\"right\"[/color])) { [color=#2a6f68]moveDown[/color](); } [color=#b0413e]else[/color] { [color=#2a6f68]moveRight[/color](); }",
		"Test \"up\", \"down\", \"left\", or \"right\" before stepping into an obstacle."
	)
	return page


func _add_code_card(parent: VBoxContainer, heading_str: String, bbcode_code: String, desc_str: String) -> void:
	var card := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = CODE_CARD_BG
	st.border_width_left = 1
	st.border_width_top = 1
	st.border_width_right = 1
	st.border_width_bottom = 1
	st.border_color = CODE_CARD_BORDER
	st.set_corner_radius_all(10)
	st.content_margin_left = 12.0
	st.content_margin_right = 12.0
	st.content_margin_top = 7.0
	st.content_margin_bottom = 7.0
	card.add_theme_stylebox_override("panel", st)
	parent.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	card.add_child(vbox)

	var head := Label.new()
	head.text = heading_str
	head.add_theme_font_size_override("font_size", 13)
	head.add_theme_color_override("font_color", INK)
	vbox.add_child(head)

	var code_lbl := RichTextLabel.new()
	code_lbl.bbcode_enabled = true
	code_lbl.fit_content = true
	code_lbl.scroll_active = false
	code_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	code_lbl.add_theme_font_override("normal_font", _mono_font)
	code_lbl.add_theme_font_size_override("normal_font_size", 14)
	code_lbl.add_theme_color_override("default_color", INK)
	code_lbl.text = bbcode_code
	vbox.add_child(code_lbl)

	var desc := Label.new()
	desc.text = desc_str
	desc.add_theme_font_size_override("font_size", 12)
	desc.add_theme_color_override("font_color", MUTED)
	vbox.add_child(desc)


func _build_controls_page() -> Control:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(grid)

	_add_control_row(grid, IconFactory.create_icon("play", 16, ACTIVE_GREEN), "Run / Stop", "Run all code or pause mid-run.")
	_add_control_row(grid, IconFactory.create_icon("step", 16, INK), "Step Forward", "Execute 1 move at a time.")
	_add_control_row(grid, IconFactory.create_icon("step_back", 16, INK), "Step Back", "Undo 1 move & refund stats.")
	_add_control_row(grid, IconFactory.create_icon("reset", 16, INK), "Reset / 1x-2x", "Restart round or toggle 2x speed.")
	_add_control_row(grid, null, "Left-Click / Drag", "Inspect tile or measure grid area.")
	_add_control_row(grid, null, "Right-Drag  /  Q, E", "Orbit 3D camera 360° around park.")
	_add_control_row(grid, null, "Scroll  /  Shift+Drag", "Zoom in-out or pan camera view.")
	_add_control_row(grid, IconFactory.create_icon("gear", 16, INK), "Compass  /  Esc", "Reset camera (Home) or open Settings.")
	return page


func _add_control_row(grid: GridContainer, icon_tex: ImageTexture, key_title: String, desc_str: String) -> void:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var st := StyleBoxFlat.new()
	st.bg_color = CARD_INSET_BG
	st.border_width_left = 1
	st.border_width_top = 1
	st.border_width_right = 1
	st.border_width_bottom = 1
	st.border_color = CARD_INSET_BORDER
	st.set_corner_radius_all(10)
	st.content_margin_left = 10.0
	st.content_margin_right = 10.0
	st.content_margin_top = 7.0
	st.content_margin_bottom = 7.0
	card.add_theme_stylebox_override("panel", st)
	grid.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	card.add_child(vbox)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 6)
	vbox.add_child(hbox)

	if icon_tex != null:
		var irec := TextureRect.new()
		irec.texture = icon_tex
		irec.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		hbox.add_child(irec)

	var k_lbl := Label.new()
	k_lbl.text = key_title
	k_lbl.add_theme_font_size_override("font_size", 13)
	k_lbl.add_theme_color_override("font_color", INK)
	hbox.add_child(k_lbl)

	var d_lbl := Label.new()
	d_lbl.text = desc_str
	d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_lbl.add_theme_font_size_override("font_size", 12)
	d_lbl.add_theme_color_override("font_color", MUTED)
	vbox.add_child(d_lbl)


func _select_tab(tab_idx: int, emit_sound: bool) -> void:
	if emit_sound:
		ui_clicked.emit()
	_confirm_overwrite = false
	_reset_try_button_label()
	for i in range(_tab_pages.size()):
		var active := (i == tab_idx)
		_tab_pages[i].visible = active
		var btn := _tab_buttons[i]
		if active:
			btn.add_theme_stylebox_override("normal", _active_tab_style)
			btn.add_theme_stylebox_override("hover", _active_hover_style)
			btn.add_theme_color_override("font_color", Color.WHITE)
			btn.add_theme_color_override("font_hover_color", Color.WHITE)
		else:
			btn.remove_theme_stylebox_override("normal")
			btn.remove_theme_stylebox_override("hover")
			btn.remove_theme_color_override("font_color")
			btn.remove_theme_color_override("font_hover_color")


func _on_try_example_pressed() -> void:
	ui_clicked.emit()
	var existing_code := ""
	if _current_code_getter.is_valid():
		existing_code = String(_current_code_getter.call()).strip_edges()
	if not existing_code.is_empty() and existing_code != STARTER_SNIPPET.strip_edges() and not _confirm_overwrite:
		_confirm_overwrite = true
		_try_example_btn.text = "Replace current code?"
		return
	_confirm_overwrite = false
	_reset_try_button_label()
	example_code_requested.emit(STARTER_SNIPPET)
	close_modal()


func _reset_try_button_label() -> void:
	if _try_example_btn != null:
		_try_example_btn.text = "Try Starter Example"


func _on_backdrop_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		ui_clicked.emit()
		close_modal()
		get_viewport().set_input_as_handled()


static func _make_banner_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.14, 0.09, 0.90)
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.border_color = Color(1.0, 0.84, 0.36, 0.88)
	style.set_corner_radius_all(18)
	style.content_margin_left = 28.0
	style.content_margin_right = 28.0
	style.content_margin_top = 14.0
	style.content_margin_bottom = 14.0
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.46)
	style.shadow_size = 14
	style.shadow_offset = Vector2(0, 5)
	return style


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
