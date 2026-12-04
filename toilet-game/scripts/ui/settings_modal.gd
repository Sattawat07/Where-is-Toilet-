class_name SettingsModal
extends ColorRect

signal closed
signal new_round_requested(difficulty: GameSettings.Difficulty)
signal code_font_size_changed(font_size: int)
signal return_to_lobby_requested
signal ui_clicked

const INK := Color("3b2f25")
const MUTED := Color("7a6a5a")
const ACTIVE_BG := Color("3da35d")
const ACTIVE_BORDER := Color("2f8249")

var _settings: GameSettings
var _master_slider: HSlider
var _master_val: Label
var _mute_btn: Button
var _music_slider: HSlider
var _music_val: Label
var _sfx_slider: HSlider
var _sfx_val: Label
var _diff_buttons: Dictionary = {}
var _diff_summary: Label
var _font_buttons: Dictionary = {}
var _active_pill_style: StyleBoxFlat


func _ready() -> void:
	color = Color(0.18, 0.14, 0.10, 0.40)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	gui_input.connect(_on_backdrop_input)
	_active_pill_style = _make_active_style()
	_build_card()
	hide()


func open_with_settings(settings: GameSettings) -> void:
	_settings = settings if settings != null else GameSettings.load_or_default()
	_sync_controls_from_settings()
	show()


func close_modal() -> void:
	if not visible:
		return
	if _settings != null:
		_settings.save()
	hide()
	closed.emit()


func _build_card() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(center)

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

	var title_row := HBoxContainer.new()
	box.add_child(title_row)
	var heading := Label.new()
	heading.text = "Settings"
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_theme_font_size_override("font_size", 22)
	heading.add_theme_color_override("font_color", INK)
	title_row.add_child(heading)

	_mute_btn = Button.new()
	_mute_btn.custom_minimum_size = Vector2(88, 30)
	_mute_btn.add_theme_font_size_override("font_size", 13)
	_mute_btn.pressed.connect(_on_mute_toggled)
	title_row.add_child(_mute_btn)

	_build_slider_row(box, "Master Volume", func(s: HSlider, l: Label) -> void:
		_master_slider = s
		_master_val = l
		s.value_changed.connect(_on_master_changed)
	)
	_build_slider_row(box, "Music", func(s: HSlider, l: Label) -> void:
		_music_slider = s
		_music_val = l
		s.value_changed.connect(_on_music_changed)
	)
	_build_slider_row(box, "Sound Effects", func(s: HSlider, l: Label) -> void:
		_sfx_slider = s
		_sfx_val = l
		s.value_changed.connect(_on_sfx_changed)
	)

	box.add_child(_make_divider())

	var diff_header := HBoxContainer.new()
	box.add_child(diff_header)
	var diff_title := Label.new()
	diff_title.text = "Difficulty"
	diff_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	diff_title.add_theme_font_size_override("font_size", 15)
	diff_title.add_theme_color_override("font_color", INK)
	diff_header.add_child(diff_title)

	_diff_summary = Label.new()
	_diff_summary.add_theme_font_size_override("font_size", 13)
	_diff_summary.add_theme_color_override("font_color", MUTED)
	diff_header.add_child(_diff_summary)

	var diff_row := HBoxContainer.new()
	diff_row.add_theme_constant_override("separation", 8)
	box.add_child(diff_row)
	for diff_key in [GameSettings.Difficulty.EASY, GameSettings.Difficulty.MEDIUM, GameSettings.Difficulty.HARD]:
		var btn := Button.new()
		btn.text = String(GameSettings.DIFFICULTY_RANGES[diff_key]["name"])
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size.y = 34
		btn.add_theme_font_size_override("font_size", 14)
		btn.pressed.connect(_on_difficulty_selected.bind(diff_key))
		diff_row.add_child(btn)
		_diff_buttons[diff_key] = btn

	var reroll_btn := Button.new()
	reroll_btn.text = "New Round (Re-roll Time & Stamina)"
	reroll_btn.custom_minimum_size.y = 34
	reroll_btn.add_theme_font_size_override("font_size", 13)
	reroll_btn.pressed.connect(_on_reroll_pressed)
	box.add_child(reroll_btn)

	box.add_child(_make_divider())

	var font_row := HBoxContainer.new()
	font_row.add_theme_constant_override("separation", 8)
	box.add_child(font_row)
	var font_label := Label.new()
	font_label.text = "Code Font Size"
	font_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	font_label.add_theme_font_size_override("font_size", 15)
	font_label.add_theme_color_override("font_color", INK)
	font_row.add_child(font_label)

	var sizes := {14: "S", 16: "M", 19: "L"}
	for px_size: int in sizes:
		var fbtn := Button.new()
		fbtn.text = sizes[px_size]
		fbtn.custom_minimum_size = Vector2(42, 32)
		fbtn.add_theme_font_size_override("font_size", 13)
		fbtn.pressed.connect(_on_font_size_selected.bind(px_size))
		font_row.add_child(fbtn)
		_font_buttons[px_size] = fbtn

	box.add_child(_make_divider())

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	box.add_child(footer)

	var lobby_btn := Button.new()
	lobby_btn.text = "Return to Lobby"
	lobby_btn.custom_minimum_size = Vector2(148, 38)
	lobby_btn.add_theme_font_size_override("font_size", 14)
	lobby_btn.pressed.connect(func() -> void:
		ui_clicked.emit()
		if _settings != null:
			_settings.save()
		return_to_lobby_requested.emit()
	)
	footer.add_child(lobby_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(spacer)

	var resume_btn := Button.new()
	resume_btn.text = "Resume"
	resume_btn.custom_minimum_size = Vector2(110, 38)
	resume_btn.add_theme_font_size_override("font_size", 14)
	resume_btn.add_theme_stylebox_override("normal", _active_pill_style)
	resume_btn.add_theme_color_override("font_color", Color.WHITE)
	resume_btn.add_theme_color_override("font_hover_color", Color.WHITE)
	resume_btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	resume_btn.pressed.connect(func() -> void:
		ui_clicked.emit()
		close_modal()
	)
	footer.add_child(resume_btn)


func _build_slider_row(parent: VBoxContainer, title_str: String, register_cb: Callable) -> void:
	var group := VBoxContainer.new()
	group.add_theme_constant_override("separation", 3)
	parent.add_child(group)

	var header := HBoxContainer.new()
	group.add_child(header)
	var lbl := Label.new()
	lbl.text = title_str
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", INK)
	header.add_child(lbl)

	var val_lbl := Label.new()
	val_lbl.text = "100%"
	val_lbl.add_theme_font_size_override("font_size", 13)
	val_lbl.add_theme_color_override("font_color", MUTED)
	header.add_child(val_lbl)

	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 100.0
	slider.step = 1.0
	slider.custom_minimum_size.y = 22
	group.add_child(slider)
	register_cb.call(slider, val_lbl)


func _sync_controls_from_settings() -> void:
	if _settings == null:
		return
	_master_slider.set_value_no_signal(_settings.master_volume)
	_master_val.text = "%d%%" % roundi(_settings.master_volume)
	_music_slider.set_value_no_signal(_settings.music_volume)
	_music_val.text = "%d%%" % roundi(_settings.music_volume)
	_sfx_slider.set_value_no_signal(_settings.sfx_volume)
	_sfx_val.text = "%d%%" % roundi(_settings.sfx_volume)
	_refresh_mute_button()
	_refresh_difficulty_buttons()
	_refresh_font_buttons()


func _refresh_mute_button() -> void:
	if _mute_btn == null or _settings == null:
		return
	_mute_btn.text = "Muted" if _settings.muted else "Sound On"


func _refresh_difficulty_buttons() -> void:
	if _settings == null:
		return
	_diff_summary.text = _settings.get_difficulty_summary()
	for diff_key in _diff_buttons:
		var btn := _diff_buttons[diff_key] as Button
		var active := (diff_key == _settings.difficulty)
		_style_segmented_button(btn, active)


func _refresh_font_buttons() -> void:
	if _settings == null:
		return
	for px_size: int in _font_buttons:
		var btn := _font_buttons[px_size] as Button
		var active := (px_size == _settings.code_font_size)
		_style_segmented_button(btn, active)


func _style_segmented_button(btn: Button, active: bool) -> void:
	if active:
		btn.add_theme_stylebox_override("normal", _active_pill_style)
		btn.add_theme_stylebox_override("hover", _active_pill_style)
		btn.add_theme_color_override("font_color", Color.WHITE)
		btn.add_theme_color_override("font_hover_color", Color.WHITE)
	else:
		btn.remove_theme_stylebox_override("normal")
		btn.remove_theme_stylebox_override("hover")
		btn.remove_theme_color_override("font_color")
		btn.remove_theme_color_override("font_hover_color")


func _on_mute_toggled() -> void:
	if _settings == null:
		return
	_settings.muted = not _settings.muted
	_settings.apply_audio()
	_settings.save()
	_refresh_mute_button()
	if not _settings.muted:
		ui_clicked.emit()


func _on_master_changed(val: float) -> void:
	_master_val.text = "%d%%" % roundi(val)
	if _settings != null:
		_settings.master_volume = val
		if val > 0.0 and _settings.muted:
			_settings.muted = false
			_refresh_mute_button()
		_settings.apply_audio()


func _on_music_changed(val: float) -> void:
	_music_val.text = "%d%%" % roundi(val)
	if _settings != null:
		_settings.music_volume = val
		_settings.apply_audio()


func _on_sfx_changed(val: float) -> void:
	_sfx_val.text = "%d%%" % roundi(val)
	if _settings != null:
		_settings.sfx_volume = val
		_settings.apply_audio()


func _on_difficulty_selected(diff: GameSettings.Difficulty) -> void:
	if _settings == null:
		return
	ui_clicked.emit()
	_settings.difficulty = diff
	_settings.save()
	_refresh_difficulty_buttons()
	new_round_requested.emit(diff)


func _on_reroll_pressed() -> void:
	if _settings == null:
		return
	ui_clicked.emit()
	_settings.save()
	new_round_requested.emit(_settings.difficulty)
	close_modal()


func _on_font_size_selected(px_size: int) -> void:
	if _settings == null:
		return
	ui_clicked.emit()
	_settings.code_font_size = px_size
	_settings.save()
	_refresh_font_buttons()
	code_font_size_changed.emit(px_size)


func _on_backdrop_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		ui_clicked.emit()
		close_modal()
		get_viewport().set_input_as_handled()


static func _make_divider() -> ColorRect:
	var line := ColorRect.new()
	line.color = Color("e4dcce")
	line.custom_minimum_size.y = 1
	return line


static func _make_active_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = ACTIVE_BG
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.border_color = ACTIVE_BORDER
	style.set_corner_radius_all(11)
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 5.0
	style.content_margin_bottom = 5.0
	return style
