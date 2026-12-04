extends Control

const MAP_SCENE := preload("res://map.tscn")
const LevelProgress = preload("res://scripts/level_progress.gd")
const GRASS_TILE := preload("res://models/Map/Models/Ground/Ground_Grass_A.glb")
const MAP_PREVIEW_NODES := [&"GROUND", &"ProbGroud", &"SunLight", &"AmbientMotion"]
const MAP_TILE_COUNT := Vector2i(12, 9)
const MAP_TILE_SIZE := 4.0
const GRASS_BORDER_TILES := 8
const GRASS_BORDER_TINT := Color(0.75, 0.69, 0.83)
const SAND_PATH_WIDTH := 1.4
# Start near the picnic area, then sweep around the ponds, goal, and spawn.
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
const SETTINGS_PATH := "user://lobby_settings.cfg"

@onready var _preview: SubViewport = %PreviewViewport
@onready var _camera: Camera3D = %OrbitCamera
@onready var _main_menu: VBoxContainer = %MainMenu
@onready var _levels_menu: VBoxContainer = %LevelsMenu
@onready var _options_menu: VBoxContainer = %OptionsMenu
@onready var _credits_menu: VBoxContainer = %CreditsMenu
@onready var _volume: HSlider = %Volume
@onready var _volume_value: Label = %VolumeValue
@onready var _rotate_map: CheckButton = %RotateMap
@onready var _title_word: Label = %TitleWord

var _tour_time := 0.0
var _settings := ConfigFile.new()
var _menu_button: Button
var _description_text: String


func _ready() -> void:
	# Keep the same terrain, props and lighting as the level. Remove gameplay nodes
	# before adding the map to the preview so their scripts never enter the tree.
	var preview_map := MAP_SCENE.instantiate()
	for child in preview_map.get_children():
		if child.name not in MAP_PREVIEW_NODES:
			child.free()
	_add_grass_border(preview_map.get_node("GROUND"))
	_preview.add_child(preview_map)
	_preview.size_changed.connect(_fit_camera)
	_fit_camera()
	_load_settings()
	_description_text = %Description.text
	%StartButton.grab_focus()
	_animate_title()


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
	# Only the lobby preview has grass beyond the playable tiles.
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
			var position := first_tile.position + Vector3(col, 0, row) * MAP_TILE_SIZE
			tiles.set_instance_transform(instance, Transform3D(tile_basis, position) * grass.transform)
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
		# Lift the path just above the grass to keep its edges visible.
		segment.position = Vector3(center.x, first_tile_center.y + 0.06, center.y)
		path.add_child(segment)


func _process(delta: float) -> void:
	if _rotate_map.button_pressed:
		_tour_time = fposmod(_tour_time + delta, TOUR_SEGMENT_SECONDS * TOUR_STOPS.size())
		_update_camera()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and not _main_menu.visible:
		get_viewport().set_input_as_handled()
		_show_main_menu()


func _fit_camera() -> void:
	var aspect := maxf(1.0, _preview.size.x) / maxf(1.0, _preview.size.y)
	var slope := sin(deg_to_rad(CAMERA_REFERENCE_ELEVATION))
	# Keep a consistent framing scale across window sizes.
	_camera.size = 2.0 * TERRAIN_VIEW_RADIUS / Vector2(1.0, 1.0 / (aspect * slope)).length()
	_update_camera()


func _update_camera() -> void:
	var progress := _tour_time / TOUR_SEGMENT_SECONDS
	var stop_count := TOUR_STOPS.size()
	var stop := floori(progress)
	# Neighboring stops give the path matching tangents at each join, including the loop.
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
	# Leave the feature being shown to the right of the menu.
	var camera_right := Vector3(cos(angle), 0.0, -sin(angle))
	var focus := subject - camera_right * (_camera.size * SUBJECT_SCREEN_OFFSET)
	_camera.position = focus + offset
	_camera.look_at(focus)


func _start_game() -> void:
	var result := get_tree().change_scene_to_file("res://loading/level_loading.tscn")
	if result != OK:
		push_error("Could not open the loading screen: %s" % error_string(result))


func _show_levels() -> void:
	var completed := LevelProgress.level_one_completed()
	var next_level_status := "Coming Soon" if completed else "Locked"
	for level in [2, 3]:
		var level_button: Button = _levels_menu.get_node("Level%dButton" % level)
		level_button.text = "Level %d  ·  %s" % [level, next_level_status]
		level_button.theme_type_variation = &"UpcomingLevelButton" if completed else &""
	%Description.text = "Select a level" if completed else "Select a level. Clear Level 1 to unlock Levels 2 and 3."
	_menu_button = %StartButton
	_main_menu.hide()
	_levels_menu.show()
	%Level1Button.grab_focus()


func _show_options() -> void:
	_menu_button = %OptionsButton
	_main_menu.hide()
	_options_menu.show()
	_volume.grab_focus()


func _show_credits() -> void:
	_menu_button = %CreditsButton
	_main_menu.hide()
	_credits_menu.show()
	%CreditsBack.grab_focus()


func _show_main_menu() -> void:
	if _options_menu.visible:
		_save_settings()
	_options_menu.hide()
	_credits_menu.hide()
	_levels_menu.hide()
	%Description.text = _description_text
	_main_menu.show()
	_menu_button.grab_focus()


func _exit_game() -> void:
	get_tree().quit()


func _load_settings() -> void:
	_settings.load(SETTINGS_PATH)
	_volume.set_value_no_signal(float(_settings.get_value("audio", "master_volume", 100.0)))
	_rotate_map.set_pressed_no_signal(bool(_settings.get_value("lobby", "rotate_map", true)))
	_apply_volume(_volume.value)


func _save_settings() -> void:
	_settings.set_value("audio", "master_volume", _volume.value)
	_settings.set_value("lobby", "rotate_map", _rotate_map.button_pressed)
	var result := _settings.save(SETTINGS_PATH)
	if result != OK:
		push_warning("Could not save lobby options: %s" % error_string(result))


func _apply_volume(percent: float) -> void:
	_volume_value.text = "%d%%" % roundi(percent)
	AudioServer.set_bus_mute(0, percent <= 0.0)
	AudioServer.set_bus_volume_linear(0, maxf(percent / 100.0, 0.0001))
