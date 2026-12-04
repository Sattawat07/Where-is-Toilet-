class_name MapOverlayUI
extends Control

const PANEL_BG := Color("fbf8f2")
const BORDER := Color("e4dcce")
const MUTED := Color("7a6a5a")

@export var camera: Camera3D

var _tooltip: PanelContainer
var _tooltip_text: Label
var _badge: PanelContainer
var _badge_text: Label
var _debug_tag: Label
var _safe_right_edge := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pill_style := _make_pill_style()

	_tooltip = PanelContainer.new()
	_tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip.theme = theme
	_tooltip.add_theme_stylebox_override("panel", pill_style)
	_tooltip_text = Label.new()
	_tooltip_text.add_theme_font_size_override("font_size", 13)
	_tooltip.add_child(_tooltip_text)
	_tooltip.hide()
	add_child(_tooltip)

	_badge = PanelContainer.new()
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.theme = theme
	_badge.add_theme_stylebox_override("panel", pill_style)
	_badge_text = Label.new()
	_badge_text.add_theme_font_size_override("font_size", 13)
	_badge.add_child(_badge_text)
	_badge.hide()
	add_child(_badge)

	_debug_tag = Label.new()
	_debug_tag.text = "DEBUG · WASD / R"
	_debug_tag.add_theme_color_override("font_color", Color(MUTED.r, MUTED.g, MUTED.b, 0.78))
	_debug_tag.add_theme_font_size_override("font_size", 12)
	_debug_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_debug_tag.visible = OS.is_debug_build()
	add_child(_debug_tag)

	get_viewport().size_changed.connect(_position_debug_tag)
	call_deferred("_position_debug_tag")


func set_safe_right_edge(right_x: float) -> void:
	_safe_right_edge = right_x


func show_tile_hover(tile_name: String, description: String, screen_position: Vector2) -> void:
	if _tooltip == null:
		return
	var next_text := "%s · %s" % [tile_name, description]
	if _tooltip_text.text != next_text or not _tooltip.visible:
		_tooltip_text.text = next_text
		_tooltip.show()
		_tooltip.reset_size()
	_place_pill(_tooltip, screen_position, Vector2(16.0, -14.0))


func hide_tile_hover() -> void:
	if _tooltip != null:
		_tooltip.hide()


func show_selection_badge_world(text: String, world_position: Vector3) -> void:
	if _badge == null or camera == null:
		return
	if _badge_text.text != text or not _badge.visible:
		_badge_text.text = text
		_badge.show()
		_badge.reset_size()
	var screen_point := camera.unproject_position(world_position)
	_place_pill(_badge, screen_point, Vector2(10.0, -10.0))


func hide_selection_badge() -> void:
	if _badge != null:
		_badge.hide()


func show_float(text: String, world_position: Vector3, color: Color) -> void:
	if camera == null:
		return
	var float_label := Label.new()
	float_label.text = text
	float_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	float_label.add_theme_color_override("font_color", color)
	float_label.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.96))
	float_label.add_theme_constant_override("outline_size", 5)
	float_label.add_theme_color_override("font_shadow_color", Color(0.2, 0.15, 0.1, 0.25))
	float_label.add_theme_constant_override("shadow_offset_x", 1)
	float_label.add_theme_constant_override("shadow_offset_y", 2)
	float_label.add_theme_font_size_override("font_size", 22)
	add_child(float_label)
	float_label.position = camera.unproject_position(world_position) - Vector2(24, 28)
	var tween := float_label.create_tween().set_parallel(true)
	tween.tween_property(float_label, "position", float_label.position + Vector2(0, -40), 0.8)
	tween.tween_property(float_label, "modulate:a", 0.0, 0.8)
	tween.chain().tween_callback(float_label.queue_free)


func _place_pill(pill: PanelContainer, anchor_point: Vector2, offset_vec: Vector2) -> void:
	var viewport_size := get_viewport_rect().size
	var right_limit := _safe_right_edge if _safe_right_edge > 0.0 else viewport_size.x - 8.0
	pill.position = Vector2(
		clampf(anchor_point.x + offset_vec.x, 8.0, maxf(8.0, right_limit - pill.size.x)),
		clampf(anchor_point.y - pill.size.y + offset_vec.y, 8.0, viewport_size.y - pill.size.y - 8.0)
	)


func _position_debug_tag() -> void:
	if _debug_tag != null:
		var viewport_size := get_viewport_rect().size
		_debug_tag.position = Vector2(16, viewport_size.y - 28)


func _make_pill_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_BG
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.border_color = BORDER
	style.set_corner_radius_all(10)
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 5.0
	style.content_margin_bottom = 5.0
	style.shadow_color = Color(0.22, 0.17, 0.12, 0.14)
	style.shadow_size = 4
	style.shadow_offset = Vector2(0, 2)
	return style
