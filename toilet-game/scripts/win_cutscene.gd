class_name WinCutscene
extends Node

signal finished

const WAVE_SHADER := preload("res://shaders/lobby_title_wave.gdshader")
const CLICK_SFX_PATH := "res://audio/sfx/click.mp3"
const CONFETTI_BURST_SFX_PATH := "res://audio/sfx/confetti-burst.wav"
const CHEER_APPLAUSE_SFX_PATH := "res://audio/sfx/cheer-applause.ogg"
const BAR_COLOR := Color("17120f")
const JET_COLOR := Color("81432b")
const CONFETTI_COLORS := [
	Color("ffd966"),
	Color("f49742"),
	Color("59c47a"),
	Color("7ec8e3"),
	Color("fff6e8"),
]

var _player: PlayerActor
var _toilet: Node3D
var _camera: Camera3D
var _camera_framer: CameraFramer
var _hud: CanvasLayer

var _overlay: CanvasLayer
var _overlay_root: Control
var _top_bar: ColorRect
var _bottom_bar: ColorRect
var _skip_hint: Label
var _flash_rect: ColorRect
var _finale_backdrop: ColorRect
var _confetti_canvas: Control
var _caption: Label
var _relief_tag: Label
var _finale_center: CenterContainer
var _finale_banner: PanelContainer
var _finale: Label
var _type_sfx: AudioStreamPlayer
var _burst_sfx: AudioStreamPlayer
var _cheer_sfx: AudioStreamPlayer
var _cheer_fade_tween: Tween
var _jet: Node3D
var _droplets: Array[MeshInstance3D] = []
var _confetti: Array[Dictionary] = []
var _tweens: Array[Tween] = []
var _type_tween: Tween
var _camera_before: Transform3D
var _camera_size_before := 59.0
var _player_before: Transform3D
var _toilet_before: Transform3D
var _hud_was_visible := true
var _active := false
var _generation := 0
var _jet_time := 0.0
var _type_tick_timer := 0.0


func configure(actor: PlayerActor, goal_toilet: Node3D, map_camera: Camera3D, framer: CameraFramer, hud: CanvasLayer) -> void:
	_player = actor
	_toilet = goal_toilet
	_camera = map_camera
	_camera_framer = framer
	_hud = hud


func _ready() -> void:
	_build_overlay()
	_build_jet()
	_build_type_audio()
	set_process(false)


func is_playing() -> bool:
	return _active


func skip_to_end() -> void:
	if not _active:
		return
	var had_cheered := _cheer_sfx != null and _cheer_sfx.playing
	_generation += 1
	_restore(false)
	if not had_cheered:
		_play_celebration_audio()
	_fade_out_cheer(1.5)
	finished.emit()


func play() -> void:
	if _active or _player == null or _toilet == null or _camera == null:
		return
	_active = true
	_generation += 1
	var run_id := _generation
	_player_before = _player.global_transform
	_toilet_before = _toilet.global_transform
	_camera_before = _camera.global_transform
	_camera_size_before = _camera.size
	_hud_was_visible = _hud.visible if _hud != null else true
	if _hud != null:
		_hud.hide()
	if _camera_framer != null:
		_camera_framer.set_process(false)
		_camera_framer.set_process_input(false)
		_camera_framer.set_process_unhandled_input(false)

	_confetti.clear()
	_confetti_canvas.queue_redraw()
	_stop_celebration_audio()
	_overlay.show()
	_overlay_root.modulate.a = 1.0
	_flash_rect.color.a = 0.0
	_finale_backdrop.color.a = 0.0
	_finale_backdrop.hide()
	_relief_tag.hide()
	_finale_center.hide()
	_jet.hide()
	_jet_time = 0.0
	set_process(true)

	var vp_h := _overlay_root.get_viewport_rect().size.y
	var top_h := vp_h * 0.085
	var bot_h := vp_h * 0.165
	_top_bar.offset_top = -top_h
	_top_bar.offset_bottom = 0.0
	_bottom_bar.offset_top = 0.0
	_bottom_bar.offset_bottom = bot_h
	_skip_hint.modulate.a = 0.0

	var focus := _toilet.global_position + Vector3.UP * 1.8
	var camera_target := Transform3D(_camera.global_basis, focus + _camera.global_basis.z * 19.0)
	var intro := _track(create_tween().set_parallel(true))
	intro.tween_property(_top_bar, "offset_top", 0.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	intro.tween_property(_top_bar, "offset_bottom", top_h, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	intro.tween_property(_bottom_bar, "offset_top", -bot_h, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	intro.tween_property(_bottom_bar, "offset_bottom", 0.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	intro.tween_property(_skip_hint, "modulate:a", 0.72, 0.5).set_delay(0.25)
	intro.tween_property(_camera, "global_transform", camera_target, 0.85).set_trans(Tween.TRANS_SINE)
	intro.tween_property(_camera, "size", 15.5, 0.85).set_trans(Tween.TRANS_SINE)
	_type_caption("Made it just in time!")
	_run_sequence(run_id)


func cancel() -> void:
	if not _active:
		_stop_celebration_audio()
		return
	_generation += 1
	_restore(true)


func _run_sequence(run_id: int) -> void:
	await get_tree().create_timer(0.95).timeout
	if not _is_current(run_id):
		return
	_type_caption("One last leap...")
	_player.play_cutscene_animation("Jump")
	var front := _toilet.global_basis.z.normalized()
	var seat := _toilet.global_position + front * 1.6 + Vector3.UP * 0.5
	_player.rotation.y = atan2(front.x, front.z)
	var jump := _track(create_tween().set_parallel(true))
	jump.tween_property(_player, "global_position:x", seat.x, 1.05).set_trans(Tween.TRANS_SINE)
	jump.tween_property(_player, "global_position:z", seat.z, 1.05).set_trans(Tween.TRANS_SINE)
	var arc := _track(create_tween())
	arc.tween_property(_player, "global_position:y", seat.y + 1.6, 0.46).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	arc.tween_property(_player, "global_position:y", seat.y, 0.59).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)

	await get_tree().create_timer(1.15).timeout
	if not _is_current(run_id):
		return
	_type_caption("Taking a seat...")
	_player.play_cutscene_animation("SitDown")

	await get_tree().create_timer(1.25).timeout
	if not _is_current(run_id):
		return
	_player.hold_cutscene_pose()
	_type_caption("Ahh... sweet relief!")
	_relief_tag.modulate.a = 0.0
	_relief_tag.show()
	var relief_tw := _track(create_tween())
	relief_tw.tween_property(_relief_tag, "modulate:a", 1.0, 0.25)

	await get_tree().create_timer(0.95).timeout
	if not _is_current(run_id):
		return
	_type_caption("Full-pressure liftoff!")
	_jet.show()
	var lift := _track(create_tween().set_parallel(true))
	lift.tween_property(_toilet, "global_position:y", _toilet.global_position.y + 5.5, 2.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	lift.tween_property(_player, "global_position:y", _player.global_position.y + 5.5, 2.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	lift.tween_property(_camera, "global_position:y", _camera.global_position.y + 4.4, 2.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	lift.tween_property(_camera, "size", 18.5, 2.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	await get_tree().create_timer(1.55).timeout
	if not _is_current(run_id):
		return
	_relief_tag.hide()
	_show_finale_banner()
	_type_caption("Mission accomplished!")

	await get_tree().create_timer(1.85).timeout
	if not _is_current(run_id):
		return
	var outro := _track(create_tween())
	outro.tween_property(_overlay_root, "modulate:a", 0.0, 0.55)
	await get_tree().create_timer(0.55).timeout
	if _is_current(run_id):
		_restore(false)
		_fade_out_cheer(1.4)
		finished.emit()


func _type_caption(text: String) -> void:
	if _type_tween != null and _type_tween.is_running():
		_type_tween.kill()
	_caption.text = text
	_caption.visible_ratio = 0.0
	_type_tick_timer = 0.0
	var duration := clampf(float(text.length()) * 0.022, 0.24, 0.58)
	_type_tween = _track(create_tween())
	_type_tween.tween_property(_caption, "visible_ratio", 1.0, duration)


func _show_finale_banner() -> void:
	_play_celebration_audio()

	_finale_backdrop.show()
	_finale_backdrop.color.a = 0.0
	var dim_tw := _track(create_tween())
	dim_tw.tween_property(_finale_backdrop, "color:a", 0.58, 0.26).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	_flash_rect.color.a = 0.48
	var flash_tw := _track(create_tween())
	flash_tw.tween_property(_flash_rect, "color:a", 0.0, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	_finale_center.show()
	call_deferred("_sync_finale_pivot")
	_finale_banner.scale = Vector2(0.28, 0.28)
	_finale_banner.modulate.a = 0.0
	if _finale.material is ShaderMaterial:
		(_finale.material as ShaderMaterial).set_shader_parameter("amplitude", 6.0)
	var pop := _track(create_tween().set_parallel(true))
	pop.tween_property(_finale_banner, "modulate:a", 1.0, 0.20)
	pop.tween_property(_finale_banner, "scale", Vector2(1.10, 1.10), 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.chain().tween_property(_finale_banner, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	_spawn_confetti()


func _sync_finale_pivot() -> void:
	if _finale_banner != null:
		_finale_banner.pivot_offset = _finale_banner.size * 0.5


func _spawn_confetti() -> void:
	_confetti.clear()
	var vp_size := _overlay_root.get_viewport_rect().size
	var origin := Vector2(vp_size.x * 0.5, vp_size.y * 0.48)
	for i in range(56):
		var angle := randf_range(-PI * 0.96, -PI * 0.04) if i % 3 != 0 else randf_range(0.0, TAU)
		var speed := randf_range(170.0, 480.0)
		_confetti.append({
			"pos": origin + Vector2(randf_range(-90.0, 90.0), randf_range(-24.0, 24.0)),
			"vel": Vector2(cos(angle), sin(angle)) * speed,
			"rot": randf_range(0.0, TAU),
			"spin": randf_range(-7.5, 7.5),
			"w": randf_range(8.0, 14.0),
			"h": randf_range(4.5, 8.5),
			"color": CONFETTI_COLORS[i % CONFETTI_COLORS.size()],
			"life": randf_range(1.3, 2.1),
			"age": 0.0,
		})


func _process(delta: float) -> void:
	if _caption.visible_ratio > 0.0 and _caption.visible_ratio < 1.0:
		_type_tick_timer -= delta
		if _type_tick_timer <= 0.0:
			_type_tick_timer = 0.055
			if _type_sfx != null and _type_sfx.stream != null:
				_type_sfx.pitch_scale = randf_range(1.36, 1.54)
				_type_sfx.play()

	if _relief_tag.visible and _camera != null and _player != null:
		var head_2d := _camera.unproject_position(_player.global_position + Vector3.UP * 3.1)
		_relief_tag.position = head_2d - Vector2(_relief_tag.size.x * 0.5, 26.0)

	if not _confetti.is_empty():
		var any_alive := false
		for item in _confetti:
			var age := float(item["age"]) + delta
			item["age"] = age
			if age < float(item["life"]):
				any_alive = true
				var vel: Vector2 = item["vel"]
				vel.y += 420.0 * delta
				vel.x *= (1.0 - 0.9 * delta)
				item["vel"] = vel
				item["pos"] = (item["pos"] as Vector2) + vel * delta
				item["rot"] = float(item["rot"]) + float(item["spin"]) * delta
		if not any_alive:
			_confetti.clear()
		_confetti_canvas.queue_redraw()

	if not _jet.visible:
		return
	_jet_time += delta
	_jet.global_position = _toilet.global_position + Vector3.DOWN * 0.4
	_jet.scale.y = clampf((_toilet.global_position.y - _toilet_before.origin.y) / 2.4, 0.15, 1.8)
	for index in range(_droplets.size()):
		var phase := fposmod(_jet_time * 1.8 + float(index) / float(_droplets.size()), 1.0)
		_droplets[index].position = Vector3(
			sin(float(index) * 2.4 + phase * 6.0) * 0.22,
			-0.45 - phase * 2.6,
			cos(float(index) * 1.7 + phase * 7.0) * 0.22
		)


func _draw_confetti() -> void:
	for item in _confetti:
		var age := float(item["age"])
		var life := float(item["life"])
		if age >= life:
			continue
		var alpha := clampf(1.0 - maxf(0.0, (age - life * 0.55) / (life * 0.45)), 0.0, 1.0)
		var base_col: Color = item["color"]
		var col := Color(base_col.r, base_col.g, base_col.b, alpha)
		var pos: Vector2 = item["pos"]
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


func _restore(stop_cheer := true) -> void:
	for tween in _tweens:
		if tween != null and tween.is_running():
			tween.kill()
	_tweens.clear()
	_confetti.clear()
	if _type_sfx != null:
		_type_sfx.stop()
	if stop_cheer:
		_stop_celebration_audio()
	if _toilet != null:
		_toilet.global_transform = _toilet_before
	if _player != null:
		_player.global_transform = _player_before
		_player.play_victory()
	if _camera != null:
		_camera.global_transform = _camera_before
		_camera.size = _camera_size_before
	if _hud != null:
		_hud.visible = _hud_was_visible
	if _camera_framer != null:
		_camera_framer.set_process(true)
		_camera_framer.set_process_input(true)
		_camera_framer.set_process_unhandled_input(true)
	_overlay.hide()
	_jet.hide()
	_active = false
	set_process(false)


func _is_current(run_id: int) -> bool:
	return _active and run_id == _generation


func _track(tween: Tween) -> Tween:
	_tweens.append(tween)
	return tween


func _build_type_audio() -> void:
	GameSettings.ensure_audio_buses()
	_type_sfx = AudioStreamPlayer.new()
	GameSettings.configure_audio_player(_type_sfx)
	_type_sfx.name = "CutsceneTypeSfx"
	_type_sfx.bus = GameSettings.BUS_SFX
	_type_sfx.volume_db = -20.0
	add_child(_type_sfx)
	var click_stream := _load_sfx_stream(CLICK_SFX_PATH)
	if click_stream is AudioStreamMP3:
		(click_stream as AudioStreamMP3).loop = false
	_type_sfx.stream = click_stream

	_burst_sfx = AudioStreamPlayer.new()
	GameSettings.configure_audio_player(_burst_sfx)
	_burst_sfx.name = "ConfettiBurstSfx"
	_burst_sfx.bus = GameSettings.BUS_SFX
	_burst_sfx.volume_db = -2.5
	_burst_sfx.stream = _load_sfx_stream(CONFETTI_BURST_SFX_PATH)
	add_child(_burst_sfx)

	_cheer_sfx = AudioStreamPlayer.new()
	GameSettings.configure_audio_player(_cheer_sfx)
	_cheer_sfx.name = "CheerApplauseSfx"
	_cheer_sfx.bus = GameSettings.BUS_SFX
	_cheer_sfx.volume_db = -4.5
	var cheer_stream := _load_sfx_stream(CHEER_APPLAUSE_SFX_PATH)
	if cheer_stream is AudioStreamOggVorbis:
		(cheer_stream as AudioStreamOggVorbis).loop = false
	_cheer_sfx.stream = cheer_stream
	add_child(_cheer_sfx)


func _load_sfx_stream(res_path: String) -> AudioStream:
	if ResourceLoader.exists(res_path):
		var loaded := load(res_path) as AudioStream
		if loaded != null:
			return loaded
	var abs_path := ProjectSettings.globalize_path(res_path)
	if not FileAccess.file_exists(abs_path):
		return null
	if res_path.ends_with(".ogg"):
		return AudioStreamOggVorbis.load_from_file(abs_path)
	if res_path.ends_with(".wav"):
		return AudioStreamWAV.load_from_file(abs_path)
	if res_path.ends_with(".mp3"):
		return AudioStreamMP3.load_from_file(abs_path)
	return null


func _play_celebration_audio() -> void:
	if _cheer_fade_tween != null and _cheer_fade_tween.is_running():
		_cheer_fade_tween.kill()
	if _burst_sfx != null and _burst_sfx.stream != null:
		_burst_sfx.volume_db = -2.5
		_burst_sfx.play()
	if _cheer_sfx != null and _cheer_sfx.stream != null:
		_cheer_sfx.volume_db = -4.5
		_cheer_sfx.play()


func _fade_out_cheer(duration: float) -> void:
	if _cheer_sfx == null or not _cheer_sfx.playing:
		return
	if _cheer_fade_tween != null and _cheer_fade_tween.is_running():
		_cheer_fade_tween.kill()
	_cheer_fade_tween = create_tween()
	_cheer_fade_tween.tween_property(_cheer_sfx, "volume_db", -38.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_cheer_fade_tween.tween_callback(_cheer_sfx.stop)


func _stop_celebration_audio() -> void:
	if _cheer_fade_tween != null and _cheer_fade_tween.is_running():
		_cheer_fade_tween.kill()
	if _burst_sfx != null:
		_burst_sfx.stop()
	if _cheer_sfx != null:
		_cheer_sfx.stop()


func _build_overlay() -> void:
	_overlay = CanvasLayer.new()
	_overlay.layer = 100
	_overlay.name = "WinCutsceneOverlay"
	add_child(_overlay)

	_overlay_root = Control.new()
	_overlay_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay_root.gui_input.connect(_on_overlay_gui_input)
	_overlay.add_child(_overlay_root)

	var body_font := SystemFont.new()
	body_font.font_names = PackedStringArray(["Avenir Next", "Segoe UI", "DejaVu Sans"])
	body_font.font_weight = 600

	var title_font := SystemFont.new()
	title_font.font_names = PackedStringArray(["Avenir Next Condensed", "Franklin Gothic Heavy", "DejaVu Sans Condensed"])
	title_font.font_weight = 900

	_top_bar = ColorRect.new()
	_top_bar.color = BAR_COLOR
	_top_bar.anchor_right = 1.0
	_top_bar.offset_bottom = 56.0
	_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_root.add_child(_top_bar)

	_skip_hint = Label.new()
	_skip_hint.text = "Click or Esc to skip"
	_skip_hint.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_skip_hint.offset_left = -220.0
	_skip_hint.offset_top = 14.0
	_skip_hint.offset_right = -22.0
	_skip_hint.offset_bottom = 42.0
	_skip_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_skip_hint.add_theme_font_override("font", body_font)
	_skip_hint.add_theme_font_size_override("font_size", 13)
	_skip_hint.add_theme_color_override("font_color", Color(0.95, 0.90, 0.82, 0.85))
	_skip_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_root.add_child(_skip_hint)

	_bottom_bar = ColorRect.new()
	_bottom_bar.color = BAR_COLOR
	_bottom_bar.anchor_top = 1.0
	_bottom_bar.anchor_right = 1.0
	_bottom_bar.anchor_bottom = 1.0
	_bottom_bar.offset_top = -104.0
	_bottom_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_root.add_child(_bottom_bar)

	_caption = Label.new()
	_caption.set_anchors_preset(Control.PRESET_FULL_RECT)
	_caption.offset_left = 24.0
	_caption.offset_right = -24.0
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption.add_theme_font_override("font", body_font)
	_caption.add_theme_font_size_override("font_size", 26)
	_caption.add_theme_color_override("font_color", Color("f8ead5"))
	_caption.add_theme_color_override("font_shadow_color", Color(0.05, 0.03, 0.02, 0.65))
	_caption.add_theme_constant_override("shadow_offset_x", 1)
	_caption.add_theme_constant_override("shadow_offset_y", 2)
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_bar.add_child(_caption)

	_relief_tag = Label.new()
	_relief_tag.text = "SWEET RELIEF!"
	_relief_tag.add_theme_font_override("font", title_font)
	_relief_tag.add_theme_font_size_override("font_size", 24)
	_relief_tag.add_theme_color_override("font_color", Color("ffe699"))
	_relief_tag.add_theme_color_override("font_outline_color", Color("2b1d12"))
	_relief_tag.add_theme_constant_override("outline_size", 7)
	_relief_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_relief_tag.hide()
	_overlay_root.add_child(_relief_tag)

	_finale_backdrop = ColorRect.new()
	_finale_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_finale_backdrop.color = Color(0.0, 0.0, 0.0, 0.0)
	_finale_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_finale_backdrop.hide()
	_overlay_root.add_child(_finale_backdrop)

	_confetti_canvas = Control.new()
	_confetti_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confetti_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_confetti_canvas.draw.connect(_draw_confetti)
	_overlay_root.add_child(_confetti_canvas)

	_finale_center = CenterContainer.new()
	_finale_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_finale_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_finale_center.hide()
	_overlay_root.add_child(_finale_center)

	_finale_banner = PanelContainer.new()
	_finale_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var banner_style := StyleBoxFlat.new()
	banner_style.bg_color = Color(0.05, 0.05, 0.06, 0.78)
	banner_style.border_width_top = 2
	banner_style.border_width_bottom = 2
	banner_style.border_width_left = 2
	banner_style.border_width_right = 2
	banner_style.border_color = Color(1.0, 0.84, 0.36, 0.85)
	banner_style.set_corner_radius_all(20)
	banner_style.content_margin_left = 48.0
	banner_style.content_margin_right = 48.0
	banner_style.content_margin_top = 20.0
	banner_style.content_margin_bottom = 20.0
	banner_style.shadow_color = Color(0.0, 0.0, 0.0, 0.52)
	banner_style.shadow_size = 16
	banner_style.shadow_offset = Vector2(0, 6)
	_finale_banner.add_theme_stylebox_override("panel", banner_style)
	_finale_banner.resized.connect(func() -> void: _finale_banner.pivot_offset = _finale_banner.size * 0.5)
	_finale_center.add_child(_finale_banner)

	var banner_box := VBoxContainer.new()
	banner_box.alignment = BoxContainer.ALIGNMENT_CENTER
	banner_box.add_theme_constant_override("separation", 4)
	banner_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_finale_banner.add_child(banner_box)

	var wave_mat := ShaderMaterial.new()
	wave_mat.shader = WAVE_SHADER
	wave_mat.set_shader_parameter("amplitude", 6.0)

	_finale = Label.new()
	_finale.text = "TOILET FOUND!"
	_finale.material = wave_mat
	_finale.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_finale.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_finale.add_theme_font_override("font", title_font)
	_finale.add_theme_font_size_override("font_size", 64)
	_finale.add_theme_color_override("font_color", Color("ffe074"))
	_finale.add_theme_color_override("font_outline_color", Color("2c1b0e"))
	_finale.add_theme_constant_override("outline_size", 11)
	_finale.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.65))
	_finale.add_theme_constant_override("shadow_offset_x", 3)
	_finale.add_theme_constant_override("shadow_offset_y", 5)
	_finale.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_box.add_child(_finale)

	var finale_sub := Label.new()
	finale_sub.text = "LEVEL 1  ·  COZY PARK CLEARED"
	finale_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	finale_sub.add_theme_font_override("font", body_font)
	finale_sub.add_theme_font_size_override("font_size", 15)
	finale_sub.add_theme_color_override("font_color", Color(0.98, 0.93, 0.80, 0.92))
	finale_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_box.add_child(finale_sub)

	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash_rect.color = Color(1.0, 0.98, 0.92, 0.0)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_root.add_child(_flash_rect)

	_overlay.hide()


func _on_overlay_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and _active:
			skip_to_end()
			_overlay_root.accept_event()


func _build_jet() -> void:
	_jet = Node3D.new()
	_jet.name = "CartoonPoopJet"
	add_child(_jet)
	var plume := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.32
	cylinder.bottom_radius = 0.12
	cylinder.height = 2.5
	plume.mesh = cylinder
	plume.position.y = -1.55
	plume.material_override = _brown_material(JET_COLOR)
	_jet.add_child(plume)
	for index in range(12):
		var droplet := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.14 + 0.04 * float(index % 3)
		sphere.height = sphere.radius * 2.0
		droplet.mesh = sphere
		droplet.material_override = _brown_material(Color("a86740") if index % 2 == 0 else JET_COLOR)
		_jet.add_child(droplet)
		_droplets.append(droplet)
	_jet.hide()


func _brown_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	return material
