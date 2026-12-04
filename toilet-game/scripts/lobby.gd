extends Control

const MAP_SCENE := preload("res://map.tscn")
const MAP_PREVIEW_NODES := [&"GROUND", &"ProbGroud", &"SunLight", &"AmbientMotion"]
const MAP_CENTER := Vector3(24.0, 3.0, 18.0)
const ORBIT_SPEED := 0.10
const SETTINGS_PATH := "user://lobby_settings.cfg"

@onready var _preview: SubViewport = %PreviewViewport
@onready var _camera: Camera3D = %OrbitCamera
@onready var _main_menu: VBoxContainer = %MainMenu
@onready var _options_menu: VBoxContainer = %OptionsMenu
@onready var _credits_menu: VBoxContainer = %CreditsMenu
@onready var _volume: HSlider = %Volume
@onready var _volume_value: Label = %VolumeValue
@onready var _rotate_map: CheckButton = %RotateMap

var _orbit_angle := deg_to_rad(-24.0)
var _settings := ConfigFile.new()
var _menu_button: Button


func _ready() -> void:
	# Keep the same terrain, props and lighting as the level. Remove gameplay nodes
	# before adding the map to the preview so their scripts never enter the tree.
	var preview_map := MAP_SCENE.instantiate()
	for child in preview_map.get_children():
		if child.name not in MAP_PREVIEW_NODES:
			child.free()
	_preview.add_child(preview_map)
	_preview.size_changed.connect(_fit_camera)
	_fit_camera()
	_update_camera()
	_load_settings()
	%StartButton.grab_focus()


func _process(delta: float) -> void:
	if _rotate_map.button_pressed:
		_orbit_angle = fposmod(_orbit_angle + delta * ORBIT_SPEED, TAU)
		_update_camera()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and not _main_menu.visible:
		get_viewport().set_input_as_handled()
		_show_main_menu()


func _fit_camera() -> void:
	var aspect := float(_preview.size.x) / maxf(1.0, _preview.size.y)
	_camera.size = maxf(69.0, 52.0 * aspect)


func _update_camera() -> void:
	var offset := Vector3(sin(_orbit_angle) * 74.0, 70.0, cos(_orbit_angle) * 74.0)
	_camera.position = MAP_CENTER + offset
	_camera.look_at(MAP_CENTER)


func _start_game() -> void:
	var result := get_tree().change_scene_to_packed(MAP_SCENE)
	if result != OK:
		push_error("Could not start the map: %s" % error_string(result))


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
