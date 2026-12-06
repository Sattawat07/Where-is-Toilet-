extends Control

const MAP_SCENE := preload("res://map.tscn")
const WEB_RENDER_PROFILE := preload("res://scripts/web_render_profile.gd")
const LEVEL_LOADING := preload("res://loading/level_loading.gd")
const GRASS_TILE := preload("res://models/Map/Models/Ground/Ground_Grass_A.glb")
const INTRO_MUSIC_PATH := "res://audio/music/intro-home.mp3"
const CLICK_SFX_PATH := "res://audio/sfx/click.mp3"
const INTRO_MUSIC_DB := -14.0
const CLICK_VOLUME_DB := -5.0
const HOVER_TICK_DB := -17.0
const MAP_PREVIEW_NODES := [&"GROUND", &"ProbGroud", &"SunLight", &"AmbientMotion"]
const MAP_TILE_COUNT := Vector2i(12, 9)
const MAP_TILE_SIZE := 4.0
const GRASS_BORDER_TILES := 8
const GRASS_BORDER_TINT := Color(0.75, 0.69, 0.83)
const SAND_PATH_WIDTH := 1.4
const TOUR_STOPS: Array[Vector3] = [
	Vector3(24.0, 2.5, 18.0),
	Vector3(4.0, 2.5, 4.0),
	Vector3(24.0, 2.5, 3.0),
	Vector3(45.0, 2.5, 3.0),
	Vector3(36.0, 2.5, 18.0),
	Vector3(44.0, 2.5, 32.0),
	Vector3(24.0, 2.5, 33.0),
	Vector3(3.0, 2.5, 33.0),
	Vector3(4.0, 2.5, 18.0),
]
const TOUR_SEGMENT_SECONDS := 8.5
const SWEEP_CENTER_DEGREES := -12.0
const SWEEP_RANGE_DEGREES := 32.0
const SUBJECT_SCREEN_OFFSET := 0.18
const CAMERA_DISTANCE := 122.88612614937458
const CAMERA_REFERENCE_ELEVATION := 55.275358164878135
const CAMERA_MIN_ELEVATION := 51.0
const CAMERA_MAX_ELEVATION := 65.0
const TERRAIN_VIEW_RADIUS := 19.0

@onready var _preview: SubViewport = %PreviewViewport
@onready var _camera: Camera3D = %OrbitCamera
@onready var _main_menu: VBoxContainer = %MainMenu
@onready var _levels_menu: VBoxContainer = %LevelsMenu
@onready var _difficulty_menu: VBoxContainer = %DifficultyMenu
@onready var _options_menu: VBoxContainer = %OptionsMenu
@onready var _credits_menu: VBoxContainer = %CreditsMenu
@onready var _volume: HSlider = %Volume
@onready var _volume_value: Label = %VolumeValue
@onready var _rotate_map: CheckButton = %RotateMap
@onready var _title_word: Label = %TitleWord

var _tour_time := 0.0
var _game_settings: GameSettings
var _menu_button: Button
var _description_text: String
var _levels_prompt_text: String
var _intro_music: AudioStreamPlayer
var _click_sfx: AudioStreamPlayer
var _hover_sfx: AudioStreamPlayer
var _button_tweens: Dictionary = {}


func _ready() -> void:
	var preview_map := MAP_SCENE.instantiate()
	for child in preview_map.get_children():
		if child.name not in MAP_PREVIEW_NODES:
			child.free()
	_add_grass_border(preview_map.get_node("GROUND"))
	if OS.has_feature("web"):
		$MapPreview.stretch_shrink = 2
		$MapPreview.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_preview.add_child(preview_map)
	WEB_RENDER_PROFILE.apply(preview_map, $MapPreview/PreviewViewport/PreviewLighting, true)
	_preview.size_changed.connect(_fit_camera)
	_fit_camera()
	_setup_audio()
	_load_settings()
	_description_text = %Description.text
	_setup_interactive_buttons()
	%StartButton.grab_focus()
	_animate_title()


func _exit_tree() -> void:
	for player in [_intro_music, _click_sfx, _hover_sfx]:
		if player != null:
			player.stop()
			player.stream = null


func _setup_audio() -> void:
	GameSettings.ensure_audio_buses()
	_intro_music = AudioStreamPlayer.new()
	GameSettings.configure_audio_player(_intro_music)
	_intro_music.name = "IntroMusic"
	_intro_music.bus = GameSettings.BUS_MUSIC
	add_child(_intro_music)
	if ResourceLoader.exists(INTRO_MUSIC_PATH):
		var music_stream := load(INTRO_MUSIC_PATH) as AudioStreamMP3
		if music_stream != null:
			music_stream.loop = true
			_intro_music.stream = music_stream
			_intro_music.volume_db = -38.0
			_intro_music.play()
			var fade := create_tween()
			fade.tween_property(_intro_music, "volume_db", INTRO_MUSIC_DB, 0.65)

	_click_sfx = AudioStreamPlayer.new()
	GameSettings.configure_audio_player(_click_sfx)
	_click_sfx.name = "ClickSfx"
	_click_sfx.bus = GameSettings.BUS_SFX
	_click_sfx.volume_db = CLICK_VOLUME_DB
	add_child(_click_sfx)

	_hover_sfx = AudioStreamPlayer.new()
	GameSettings.configure_audio_player(_hover_sfx)
	_hover_sfx.name = "HoverSfx"
	_hover_sfx.bus = GameSettings.BUS_SFX
	_hover_sfx.volume_db = HOVER_TICK_DB
	_hover_sfx.pitch_scale = 1.28
	add_child(_hover_sfx)

	if ResourceLoader.exists(CLICK_SFX_PATH):
		var click_stream := load(CLICK_SFX_PATH) as AudioStreamMP3
		if click_stream != null:
			click_stream.loop = false
			_click_sfx.stream = click_stream
			_hover_sfx.stream = click_stream


func _play_click(pitch := 1.0) -> void:
	if _click_sfx != null and _click_sfx.stream != null:
		_click_sfx.pitch_scale = pitch
		_click_sfx.play()


func _play_hover_tick() -> void:
	if _hover_sfx != null and _hover_sfx.stream != null and not _click_sfx.playing:
		_hover_sfx.play()


func _setup_interactive_buttons() -> void:
	for container in [_main_menu, _levels_menu, _difficulty_menu, _options_menu, _credits_menu]:
		for child in container.get_children():
			if child is Button:
				var btn := child as Button
				btn.mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN if btn.disabled else Control.CURSOR_POINTING_HAND
				btn.resized.connect(func() -> void: btn.pivot_offset = Vector2(0.0, btn.size.y * 0.5))
				btn.pivot_offset = Vector2(0.0, btn.size.y * 0.5)
				btn.pressed.connect(func() -> void: _play_click(1.0))
				btn.mouse_entered.connect(_on_button_hover.bind(btn, true))
				btn.mouse_exited.connect(_on_button_hover.bind(btn, false))
				btn.focus_entered.connect(_on_button_hover.bind(btn, true))
				btn.focus_exited.connect(_on_button_hover.bind(btn, false))
				if container == _levels_menu and btn.name in ["Level2Button", "Level3Button"]:
					btn.gui_input.connect(_on_locked_level_input.bind(btn))


func _on_button_hover(btn: Button, entered: bool) -> void:
	var existing := _button_tweens.get(btn, null) as Tween
	if existing != null and existing.is_running():
		existing.kill()

	var is_level_menu := btn.get_parent() == _levels_menu
	var is_diff_menu := btn.get_parent() == _difficulty_menu
	if btn.disabled:
		var locked_tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_button_tweens[btn] = locked_tween
		locked_tween.tween_property(btn, "scale", Vector2(1.018, 1.018) if entered else Vector2.ONE, 0.14)
		btn.self_modulate = Color(1.04, 1.03, 0.96, 1.0) if entered else Color.WHITE
		if is_level_menu and _levels_menu.visible:
			if entered:
				var cleared := LevelProgress.level_one_completed()
				%Description.text = "Coming in a future update!" if cleared else "Locked — clear Level 1 first to unlock!"
			else:
				%Description.text = _levels_prompt_text
		return

	if entered and btn.is_visible_in_tree():
		_play_hover_tick()

	var target_scale := Vector2(1.055, 1.055) if (is_level_menu or is_diff_menu) and entered else (Vector2(1.035, 1.035) if entered else Vector2.ONE)
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_button_tweens[btn] = tw
	tw.tween_property(btn, "scale", target_scale, 0.16)

	if is_level_menu and btn != _rotate_map:
		if btn.name == "Level1Button":
			_set_menu_hover_icon(btn, entered, "chevron_right")
			if entered and _levels_menu.visible:
				%Description.text = "Guide the hero across Cozy Park to the toilet!"
		elif btn.name == "LevelsBack":
			_set_menu_hover_icon(btn, entered, "chevron_left")
			if entered and _levels_menu.visible:
				%Description.text = _levels_prompt_text
	elif is_diff_menu:
		if btn.name == "DifficultyBack":
			_set_menu_hover_icon(btn, entered, "chevron_left")
			if entered and _difficulty_menu.visible:
				%Description.text = "Choose difficulty for Level 1 · Cozy Park."
		else:
			_set_menu_hover_icon(btn, entered, "chevron_right")
			if entered and _difficulty_menu.visible:
				match btn.name:
					"EasyButton":
						%Description.text = "Generous time and stamina — plenty of room to explore."
					"MediumButton":
						%Description.text = "Balanced challenge — plan your route and avoid extra delays."
					"HardButton":
						%Description.text = "Tight resources — every single step counts!"


func _set_menu_hover_icon(btn: Button, entered: bool, kind: String) -> void:
	btn.icon = IconFactory.create_icon(kind, 14, Color.WHITE if btn.theme_type_variation == &"PrimaryButton" else Color("314323")) if entered else null
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT


func _on_locked_level_input(event: InputEvent, btn: Button) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and btn.disabled:
			_play_click(0.68)
			var existing := _button_tweens.get(btn, null) as Tween
			if existing != null and existing.is_running():
				existing.kill()
			var base_y := btn.size.y * 0.5
			var shake := create_tween()
			_button_tweens[btn] = shake
			shake.tween_property(btn, "pivot_offset", Vector2(-8.0, base_y), 0.045)
			shake.tween_property(btn, "pivot_offset", Vector2(8.0, base_y), 0.055)
			shake.tween_property(btn, "pivot_offset", Vector2(-4.0, base_y), 0.045)
			shake.tween_property(btn, "pivot_offset", Vector2(0.0, base_y), 0.045)
			btn.accept_event()


func _animate_menu_items(menu: VBoxContainer) -> void:
	var delay := 0.0
	for child in menu.get_children():
		if child is Control:
			var ctrl := child as Control
			ctrl.pivot_offset = Vector2(0.0, ctrl.size.y * 0.5)
			ctrl.modulate.a = 0.0
			ctrl.scale = Vector2(0.94, 0.94)
			var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(ctrl, "modulate:a", 1.0, 0.18).set_delay(delay)
			tw.tween_property(ctrl, "scale", Vector2.ONE, 0.22).set_delay(delay)
			delay += 0.045


func _animate_title() -> void:
	var title_frame := _title_word.get_parent() as Control
	title_frame.custom_minimum_size = _title_word.get_combined_minimum_size()
	var lead: Label = %Lead
	lead.modulate.a = 0.0
	_title_word.offset_top = 14.0
	_title_word.offset_bottom = 14.0
	_title_word.modulate.a = 0.0
	_title_word.scale = Vector2.ONE * 0.91
	var title_motion := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	title_motion.tween_property(lead, "modulate:a", 1.0, 0.20)
	title_motion.tween_property(_title_word, "offset_top", 0.0, 0.30).set_delay(0.08)
	title_motion.tween_property(_title_word, "offset_bottom", 0.0, 0.30).set_delay(0.08)
	title_motion.tween_property(_title_word, "modulate:a", 1.0, 0.22).set_delay(0.08)
	title_motion.tween_property(_title_word, "scale", Vector2.ONE * 1.04, 0.26).set_delay(0.08)
	title_motion.chain().tween_property(_title_word, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	title_motion.chain().tween_property(_title_word.material, "shader_parameter/amplitude", 5.0, 0.35)


func _add_grass_border(ground: Node3D) -> void:
	var tile := GRASS_TILE.instantiate()
	var grass := tile.get_node("Ground_Grass_A") as MeshInstance3D
	var first_tile := ground.get_node("B1,1") as Node3D
	var muted_grass := grass.get_active_material(0).duplicate() as StandardMaterial3D
	muted_grass.albedo_color *= GRASS_BORDER_TINT
	var border_size := MAP_TILE_COUNT + Vector2i.ONE * (GRASS_BORDER_TILES * 2)
	var tiles := MultiMesh.new()
	tiles.transform_format = MultiMesh.TRANSFORM_3D
	tiles.mesh = grass.mesh
	tiles.instance_count = border_size.x * border_size.y - MAP_TILE_COUNT.x * MAP_TILE_COUNT.y
	var tile_basis := Basis.from_scale(Vector3(1.001, 1.0, 1.001))
	var map_cells := Rect2i(Vector2i.ZERO, MAP_TILE_COUNT)
	var instance := 0
	for row in range(-GRASS_BORDER_TILES, MAP_TILE_COUNT.y + GRASS_BORDER_TILES):
		for col in range(-GRASS_BORDER_TILES, MAP_TILE_COUNT.x + GRASS_BORDER_TILES):
			if map_cells.has_point(Vector2i(col, row)):
				continue
			var tile_pos := first_tile.position + Vector3(col, 0, row) * MAP_TILE_SIZE
			tiles.set_instance_transform(instance, Transform3D(tile_basis, tile_pos) * grass.transform)
			instance += 1
	tile.free()

	var border := MultiMeshInstance3D.new()
	border.name = "LobbyGrassBorder"
	border.multimesh = tiles
	border.material_override = muted_grass
	border.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground.add_child(border)
	_add_sand_path(ground, first_tile.position)


func _add_sand_path(ground: Node3D, first_tile_center: Vector3) -> void:
	var map_size := Vector2(MAP_TILE_COUNT) * MAP_TILE_SIZE
	var corner := Vector2(first_tile_center.x, first_tile_center.z) - Vector2.ONE * MAP_TILE_SIZE * 0.5
	var width := SAND_PATH_WIDTH
	var strips: Array[Rect2] = [
		Rect2(-width, -width, map_size.x + width * 2.0, width),
		Rect2(-width, map_size.y, map_size.x + width * 2.0, width),
		Rect2(-width, 0.0, width, map_size.y),
		Rect2(map_size.x, 0.0, width, map_size.y),
	]
	var sand := StandardMaterial3D.new()
	sand.albedo_color = Color("fefefeff")
	var path := Node3D.new()
	path.name = "LobbySandPath"
	ground.add_child(path)
	for strip in strips:
		var plane := PlaneMesh.new()
		plane.size = strip.size
		plane.material = sand
		var segment := MeshInstance3D.new()
		segment.mesh = plane
		segment.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var center := corner + strip.get_center()
		segment.position = Vector3(center.x, first_tile_center.y + 0.06, center.y)
		path.add_child(segment)


func _process(delta: float) -> void:
	if _rotate_map.button_pressed:
		_tour_time = fposmod(_tour_time + delta, TOUR_SEGMENT_SECONDS * TOUR_STOPS.size())
		_update_camera()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and not _main_menu.visible:
		_play_click(0.92)
		get_viewport().set_input_as_handled()
		if _difficulty_menu.visible:
			_back_to_levels()
		else:
			_show_main_menu()


func _fit_camera() -> void:
	var aspect := maxf(1.0, _preview.size.x) / maxf(1.0, _preview.size.y)
	var slope := sin(deg_to_rad(CAMERA_REFERENCE_ELEVATION))
	_camera.size = 2.0 * TERRAIN_VIEW_RADIUS / Vector2(1.0, 1.0 / (aspect * slope)).length()
	_update_camera()


func _update_camera() -> void:
	var progress := _tour_time / TOUR_SEGMENT_SECONDS
	var stop_count := TOUR_STOPS.size()
	var stop := floori(progress)
	var subject := TOUR_STOPS[stop].cubic_interpolate(
		TOUR_STOPS[(stop + 1) % stop_count],
		TOUR_STOPS[posmod(stop - 1, stop_count)],
		TOUR_STOPS[(stop + 2) % stop_count],
		progress - stop
	)
	var phase := TAU * progress / stop_count
	var angle := deg_to_rad(SWEEP_CENTER_DEGREES + SWEEP_RANGE_DEGREES * sin(phase))
	var tilt_weight := 0.5 + 0.5 * sin(phase)
	var elevation := deg_to_rad(lerpf(CAMERA_MIN_ELEVATION, CAMERA_MAX_ELEVATION, tilt_weight))
	var orbit_radius := CAMERA_DISTANCE * cos(elevation)
	var offset := Vector3(
		sin(angle) * orbit_radius,
		CAMERA_DISTANCE * sin(elevation),
		cos(angle) * orbit_radius
	)
	var camera_right := Vector3(cos(angle), 0.0, -sin(angle))
	var focus := subject - camera_right * (_camera.size * SUBJECT_SCREEN_OFFSET)
	_camera.position = focus + offset
	_camera.look_at(focus)


func _start_game_with_difficulty(diff: GameSettings.Difficulty) -> void:
	if _game_settings == null:
		_game_settings = GameSettings.load_or_default()
	_game_settings.difficulty = diff
	_game_settings.save()
	var result := LEVEL_LOADING.open_scene(get_tree(), "res://map.tscn")
	if result != OK:
		push_error("Could not open the loading screen: %s" % error_string(result))


func _select_easy() -> void:
	_start_game_with_difficulty(GameSettings.Difficulty.EASY)


func _select_medium() -> void:
	_start_game_with_difficulty(GameSettings.Difficulty.MEDIUM)


func _select_hard() -> void:
	_start_game_with_difficulty(GameSettings.Difficulty.HARD)


func _show_difficulty() -> void:
	if _game_settings == null:
		_game_settings = GameSettings.load_or_default()
	var easy_btn: Button = %EasyButton
	var med_btn: Button = %MediumButton
	var hard_btn: Button = %HardButton
	easy_btn.theme_type_variation = &"PrimaryButton" if _game_settings.difficulty == GameSettings.Difficulty.EASY else &""
	med_btn.theme_type_variation = &"PrimaryButton" if _game_settings.difficulty == GameSettings.Difficulty.MEDIUM else &""
	hard_btn.theme_type_variation = &"PrimaryButton" if _game_settings.difficulty == GameSettings.Difficulty.HARD else &""
	%Description.text = "Choose difficulty for Level 1 · Cozy Park."
	_levels_menu.hide()
	_difficulty_menu.show()
	_animate_menu_items(_difficulty_menu)
	match _game_settings.difficulty:
		GameSettings.Difficulty.EASY:
			easy_btn.grab_focus()
		GameSettings.Difficulty.HARD:
			hard_btn.grab_focus()
		_:
			med_btn.grab_focus()


func _back_to_levels() -> void:
	_difficulty_menu.hide()
	_show_levels()


func _show_levels() -> void:
	var completed := LevelProgress.level_one_completed()
	var next_level_status := "Coming Soon" if completed else "Locked"
	for level in [2, 3]:
		var level_button: Button = _levels_menu.get_node("Level%dButton" % level)
		var label_text := "Level %d  ·  %s" % [level, next_level_status]
		level_button.text = label_text
		level_button.theme_type_variation = &"UpcomingLevelButton" if completed else &""
	_levels_prompt_text = "Select a level" if completed else "Select a level. Clear Level 1 to unlock Levels 2 and 3."
	%Description.text = _levels_prompt_text
	_menu_button = %StartButton
	_main_menu.hide()
	_levels_menu.show()
	_animate_menu_items(_levels_menu)
	%Level1Button.grab_focus()


func _show_options() -> void:
	_menu_button = %OptionsButton
	_main_menu.hide()
	_options_menu.show()
	_animate_menu_items(_options_menu)
	_volume.grab_focus()


func _start_tutorial() -> void:
	var result := LEVEL_LOADING.open_scene(get_tree(), "res://tutorial.tscn")
	if result != OK:
		push_error("Could not open the tutorial loading screen: %s" % error_string(result))


func _show_credits() -> void:
	_menu_button = %CreditsButton
	_main_menu.hide()
	_credits_menu.show()
	_animate_menu_items(_credits_menu)
	%CreditsBack.grab_focus()


func _show_main_menu() -> void:
	if _options_menu.visible:
		_save_settings()
	_options_menu.hide()
	_credits_menu.hide()
	_levels_menu.hide()
	_difficulty_menu.hide()
	%Description.text = _description_text
	_main_menu.show()
	_animate_menu_items(_main_menu)
	_menu_button.grab_focus()


func _exit_game() -> void:
	get_tree().quit()


func _load_settings() -> void:
	_game_settings = GameSettings.load_or_default()
	_volume.set_value_no_signal(_game_settings.master_volume)
	_rotate_map.set_pressed_no_signal(_game_settings.rotate_lobby_map)
	_volume_value.text = "%d%%" % roundi(_volume.value)


func _save_settings() -> void:
	if _game_settings == null:
		_game_settings = GameSettings.load_or_default()
	_game_settings.master_volume = _volume.value
	_game_settings.rotate_lobby_map = _rotate_map.button_pressed
	_game_settings.apply_audio()
	_game_settings.save()


func _apply_volume(percent: float) -> void:
	_volume_value.text = "%d%%" % roundi(percent)
	if _game_settings == null:
		_game_settings = GameSettings.load_or_default()
	_game_settings.master_volume = percent
	if percent > 0.0 and _game_settings.muted:
		_game_settings.muted = false
	_game_settings.apply_audio()
