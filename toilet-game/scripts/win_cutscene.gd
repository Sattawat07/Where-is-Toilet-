class_name WinCutscene
extends Node

signal finished

const BAR_COLOR := Color("17120f")
const JET_COLOR := Color("81432b")

var _player: PlayerActor
var _toilet: Node3D
var _camera: Camera3D
var _camera_framer: CameraFramer
var _hud: CanvasLayer

var _overlay: CanvasLayer
var _overlay_root: Control
var _caption: Label
var _face: Label
var _finale: Label
var _jet: Node3D
var _droplets: Array[MeshInstance3D] = []
var _tweens: Array[Tween] = []
var _camera_before: Transform3D
var _camera_size_before := 59.0
var _player_before: Transform3D
var _toilet_before: Transform3D
var _hud_was_visible := true
var _active := false
var _generation := 0
var _jet_time := 0.0


func configure(actor: PlayerActor, goal_toilet: Node3D, map_camera: Camera3D, framer: CameraFramer, hud: CanvasLayer) -> void:
	_player = actor
	_toilet = goal_toilet
	_camera = map_camera
	_camera_framer = framer
	_hud = hud


func _ready() -> void:
	_build_overlay()
	_build_jet()
	set_process(false)


func is_playing() -> bool:
	return _active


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
	_overlay.show()
	_overlay_root.modulate.a = 0.0
	_caption.text = "Made it!"
	_face.hide()
	_finale.hide()
	_jet.hide()
	_jet_time = 0.0
	set_process(true)

	var focus := _toilet.global_position + Vector3.UP * 1.8
	var camera_target := Transform3D(_camera.global_basis, focus + _camera.global_basis.z * 19.0)
	var intro := _track(create_tween().set_parallel(true))
	intro.tween_property(_overlay_root, "modulate:a", 1.0, 0.55)
	intro.tween_property(_camera, "global_transform", camera_target, 0.85).set_trans(Tween.TRANS_SINE)
	intro.tween_property(_camera, "size", 15.5, 0.85).set_trans(Tween.TRANS_SINE)
	_run_sequence(run_id)


func cancel() -> void:
	if not _active:
		return
	_generation += 1
	_restore()


func _run_sequence(run_id: int) -> void:
	await get_tree().create_timer(0.9).timeout
	if not _is_current(run_id):
		return
	_caption.text = "One last jump!"
	_player.play_cutscene_animation("Jump")
	var front := _toilet.global_basis.z.normalized()
	var seat := _toilet.global_position + front * 1.6 + Vector3.UP * 0.5
	_player.rotation.y = atan2(front.x, front.z)
	var jump := _track(create_tween().set_parallel(true))
	jump.tween_property(_player, "global_position:x", seat.x, 1.1).set_trans(Tween.TRANS_SINE)
	jump.tween_property(_player, "global_position:z", seat.z, 1.1).set_trans(Tween.TRANS_SINE)
	var arc := _track(create_tween())
	arc.tween_property(_player, "global_position:y", seat.y + 1.6, 0.48).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	arc.tween_property(_player, "global_position:y", seat.y, 0.62).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)

	await get_tree().create_timer(1.2).timeout
	if not _is_current(run_id):
		return
	_caption.text = "Take a seat..."
	_player.play_cutscene_animation("SitDown")

	await get_tree().create_timer(1.3).timeout
	if not _is_current(run_id):
		return
	_player.hold_cutscene_pose()
	_caption.text = "Ahh... sweet relief!"
	_face.show()

	await get_tree().create_timer(1.0).timeout
	if not _is_current(run_id):
		return
	_caption.text = "Poop-powered liftoff!"
	_jet.show()
	var lift := _track(create_tween().set_parallel(true))
	lift.tween_property(_toilet, "global_position:y", _toilet.global_position.y + 5.5, 2.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	lift.tween_property(_player, "global_position:y", _player.global_position.y + 5.5, 2.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	lift.tween_property(_camera, "global_position:y", _camera.global_position.y + 4.4, 2.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	lift.tween_property(_camera, "size", 18.5, 2.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	await get_tree().create_timer(2.8).timeout
	if not _is_current(run_id):
		return
	_caption.text = "Mission complete!"
	_finale.show()

	await get_tree().create_timer(1.0).timeout
	if not _is_current(run_id):
		return
	var outro := _track(create_tween())
	outro.tween_property(_overlay_root, "modulate:a", 0.0, 0.8)
	await get_tree().create_timer(0.8).timeout
	if _is_current(run_id):
		_restore()
		finished.emit()


func _process(delta: float) -> void:
	if _face.visible:
		_face.position = _camera.unproject_position(_player.global_position + Vector3.UP * 2.9) - Vector2(0, 20)
	if not _jet.visible:
		return
	_jet_time += delta
	_jet.global_position = _toilet.global_position + Vector3.DOWN * 0.4
	_jet.scale.y = clampf((_toilet.global_position.y - _toilet_before.origin.y) / 2.4, 0.15, 1.8)
	for index in range(_droplets.size()):
		var phase := fposmod(_jet_time * 1.8 + float(index) / float(_droplets.size()), 1.0)
		_droplets[index].position = Vector3(sin(float(index) * 2.4 + phase * 6.0) * 0.22, -0.45 - phase * 2.6, cos(float(index) * 1.7 + phase * 7.0) * 0.22)


func _restore() -> void:
	for tween in _tweens:
		if tween != null and tween.is_running():
			tween.kill()
	_tweens.clear()
	_toilet.global_transform = _toilet_before
	_player.global_transform = _player_before
	_player.play_victory()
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


func _build_overlay() -> void:
	_overlay = CanvasLayer.new()
	_overlay.layer = 100
	_overlay.name = "WinCutsceneOverlay"
	add_child(_overlay)
	_overlay_root = Control.new()
	_overlay_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.add_child(_overlay_root)
	var top_bar := ColorRect.new()
	top_bar.color = BAR_COLOR
	top_bar.anchor_right = 1.0
	top_bar.anchor_bottom = 0.075
	_overlay_root.add_child(top_bar)
	var bottom_bar := ColorRect.new()
	bottom_bar.color = BAR_COLOR
	bottom_bar.anchor_top = 0.82
	bottom_bar.anchor_right = 1.0
	bottom_bar.anchor_bottom = 1.0
	_overlay_root.add_child(bottom_bar)
	_caption = Label.new()
	_caption.anchor_top = 0.82
	_caption.anchor_right = 1.0
	_caption.anchor_bottom = 1.0
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption.add_theme_font_size_override("font_size", 27)
	_caption.add_theme_color_override("font_color", Color("f8ead5"))
	_overlay_root.add_child(_caption)
	_face = Label.new()
	_face.text = "😌"
	_face.add_theme_font_size_override("font_size", 42)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_root.add_child(_face)
	_finale = Label.new()
	_finale.text = "TOILET FOUND!"
	_finale.anchor_left = 0.2
	_finale.anchor_right = 0.8
	_finale.anchor_top = 0.17
	_finale.anchor_bottom = 0.28
	_finale.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_finale.add_theme_font_size_override("font_size", 36)
	_finale.add_theme_color_override("font_color", Color("ffdd82"))
	_overlay_root.add_child(_finale)
	_overlay.hide()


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
