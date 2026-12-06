extends Control

const SCENE_PATH := "res://loading/level_loading.tscn"
static var _pending_scene_path := ""


static func open_scene(tree: SceneTree, destination: String) -> Error:
	_pending_scene_path = destination
	var result := tree.change_scene_to_file(SCENE_PATH)
	if result != OK:
		_pending_scene_path = ""
	return result

const DESIGN_SIZE := Vector2(1152, 648)
const MIN_LOAD_SECONDS := 2.1
const SHAKE_SECONDS := 0.26
const ARRIVAL_SECONDS := 0.56
const PATH_START := 208.0
const PATH_END := 906.0
const TOILET_X := 973.0
const FLOOR_Y := 367.0
const ZOMBIE_DISPLAY_SCALE := 0.60
const CLICK_SOUND := "res://audio/sfx/click.mp3"

@export_file("*.tscn") var level_scene := "res://map.tscn"

@onready var _progress_bar: ProgressBar = %Progress
@onready var _fade: ColorRect = %Fade
@onready var _percent: Label = %Percent
@onready var _retry: Button = %Retry
@onready var _zombie_preview: SubViewportContainer = %ZombiePreview
@onready var _zombie = %Zombie
@onready var _toilet_preview: SubViewportContainer = %ToiletPreview

var _elapsed := 0.0
var _arrival := 0.0
var _display_progress := 0.0
var _ready_level: PackedScene
var _bar_tween: Tween
var _bar_feedback := 1.0


func _ready() -> void:
	if not _pending_scene_path.is_empty():
		level_scene = _pending_scene_path
		_pending_scene_path = ""
	GameSettings.load_or_default()
	var click := AudioStreamPlayer.new()
	GameSettings.configure_audio_player(click)
	click.bus = GameSettings.BUS_SFX
	click.volume_db = -5.0
	add_child(click)
	if ResourceLoader.exists(CLICK_SOUND):
		var stream := load(CLICK_SOUND) as AudioStreamMP3
		if stream != null:
			stream.loop = false
			click.stream = stream
			click.play()
	_retry.pressed.connect(func() -> void:
		if click.stream != null:
			click.play()
		_begin_load()
	)
	resized.connect(_position_previews)
	_progress_bar.draw.connect(_draw_bar_color_flow)
	_progress_bar.value_changed.connect(_update_percent)
	_progress_bar.mouse_entered.connect(_on_bar_entered)
	_progress_bar.mouse_exited.connect(_on_bar_exited)
	_progress_bar.gui_input.connect(_on_bar_input)
	var walk_animation: AnimationPlayer = _zombie.get_node("Model/AnimationPlayer")
	walk_animation.speed_scale = 0.9
	_begin_load()


func _begin_load() -> void:
	_elapsed = 0.0
	_arrival = 0.0
	_fade.color.a = 0.0
	_display_progress = 0.0
	_ready_level = null
	_progress_bar.value = 0
	_retry.hide()
	_zombie.play_walk()
	_position_previews()
	if not ResourceLoader.exists(level_scene, "PackedScene"):
		_load_failed()
		return
	var result := ResourceLoader.load_threaded_request(level_scene, "PackedScene")
	if result != OK:
		_load_failed()
		return
	set_process(true)


func _process(delta: float) -> void:
	_elapsed += delta
	var resource_progress := 1.0
	if _ready_level == null:
		var measured_progress: Array = []
		match ResourceLoader.load_threaded_get_status(level_scene, measured_progress):
			ResourceLoader.THREAD_LOAD_LOADED:
				_ready_level = ResourceLoader.load_threaded_get(level_scene) as PackedScene
				if _ready_level == null:
					_load_failed()
					return
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				resource_progress = float(measured_progress[0]) if not measured_progress.is_empty() else 0.0
			_:
				_load_failed()
				return

	var animation_progress := smoothstep(0.0, MIN_LOAD_SECONDS, _elapsed)
	var target := maxf(_display_progress, minf(resource_progress, animation_progress))
	_display_progress = move_toward(_display_progress, target, delta * 1.6)
	_progress_bar.value = _display_progress * 100.0
	_progress_bar.queue_redraw()
	if _ready_level != null and _display_progress >= 1.0:
		if _arrival == 0.0:
			_zombie.play_idle()
		_arrival += delta
		_fade.color.a = smoothstep(SHAKE_SECONDS, ARRIVAL_SECONDS, _arrival)
		if _arrival >= ARRIVAL_SECONDS:
			set_process(false)
			if get_tree().change_scene_to_packed(_ready_level) != OK:
				_load_failed()

	_position_previews()


func _load_failed() -> void:
	_arrival = 0.0
	_fade.color.a = 0.0
	_position_previews()
	set_process(false)
	_zombie.play_idle()
	_retry.show()
	_retry.grab_focus()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)


func _position_previews() -> void:
	var zoom := minf(size.x / DESIGN_SIZE.x, size.y / DESIGN_SIZE.y)
	var x := lerpf(PATH_START, PATH_END, _display_progress)
	var sprite_scale := zoom * ZOMBIE_DISPLAY_SCALE
	_zombie_preview.scale = Vector2.ONE * sprite_scale
	var sprite_origin := Vector2(_zombie_preview.size.x * 0.5, _zombie_preview.size.y * 0.989)
	var layout_origin := (size - DESIGN_SIZE * zoom) * 0.5
	_zombie_preview.position = layout_origin + Vector2(x, FLOOR_Y) * zoom - sprite_origin * sprite_scale
	_toilet_preview.scale = Vector2.ONE * zoom
	var toilet_base := Vector2(_toilet_preview.size.x * 0.5, _toilet_preview.size.y * 8.0 / 9.0)
	_toilet_preview.position = layout_origin + (Vector2(TOILET_X, FLOOR_Y) - toilet_base) * zoom
	var shake := clampf(_arrival / SHAKE_SECONDS, 0.0, 1.0)
	_toilet_preview.position.x += sin(shake * TAU * 2.0) * (1.0 - shake) * 7.0 * zoom
	_progress_bar.position = layout_origin + Vector2(PATH_START, FLOOR_Y + 12.0) * zoom
	_progress_bar.size = Vector2(TOILET_X - PATH_START, 18.0)
	_progress_bar.pivot_offset.y = _progress_bar.size.y * 0.5
	_progress_bar.scale = Vector2(zoom, zoom * _bar_feedback)
	_percent.position = layout_origin + Vector2(TOILET_X - 70.0, FLOOR_Y + 36.0) * zoom
	_percent.size.x = 70.0
	_percent.scale = Vector2.ONE * zoom


func _update_percent(value: float) -> void:
	_percent.text = "%d%%" % floori(value)


func _on_bar_entered() -> void:
	_progress_bar.self_modulate = Color(1.08, 1.08, 1.08)
	_animate_bar(1.15)


func _on_bar_exited() -> void:
	_progress_bar.self_modulate = Color.WHITE
	_animate_bar(1.0)


func _on_bar_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_animate_bar(1.15, 0.85)


func _animate_bar(target: float, press_scale := 1.0) -> void:
	if _bar_tween:
		_bar_tween.kill()
	_bar_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if press_scale < 1.0:
		_bar_tween.tween_method(_set_bar_feedback, _bar_feedback, press_scale, 0.065)
		_bar_tween.tween_method(_set_bar_feedback, press_scale, target, 0.18)
	else:
		_bar_tween.tween_method(_set_bar_feedback, _bar_feedback, target, 0.16)


func _set_bar_feedback(value: float) -> void:
	_bar_feedback = value
	_progress_bar.scale.y = _progress_bar.scale.x * value



func _draw_bar_color_flow() -> void:
	var filled_width := _progress_bar.size.x * _display_progress
	var dark_green := Color("#224f39")
	var light_green := Color("#51945d")
	for x in range(4, floori(filled_width - 4.0), 4):
		var phase := float(x) / 230.0 - _elapsed * 0.85
		var blend := 0.5 + 0.5 * sin(phase * TAU)
		var strip_width := minf(4.0, filled_width - 4.0 - x)
		_progress_bar.draw_rect(Rect2(x, 3.0, strip_width, 11.0), dark_green.lerp(light_green, blend))
