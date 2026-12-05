extends CanvasLayer

const EDGE_MARGIN := 12.0
const CONTROL_GAP := 10.0
const HOVER_DELAY := 0.3

var _bubble: PanelContainer
var _label: Label
var _timer: Timer
var _hovered: Control


static func set_tip(control: Control, message: String) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var tip_layer := tree.root.get_node_or_null("HoverTips")
	if tip_layer == null:
		tip_layer = load("res://scripts/ui/hover_tips.gd").new()
		tip_layer.name = "HoverTips"
		tree.root.add_child(tip_layer)
	tip_layer._set_tip(control, message)


func _ready() -> void:
	layer = 100
	_bubble = PanelContainer.new()
	_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bubble.add_theme_stylebox_override("panel", _make_style())
	_bubble.hide()
	add_child(_bubble)
	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override("font_size", 16)
	_label.add_theme_color_override("font_color", Color("#35291e"))
	_bubble.add_child(_label)
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.timeout.connect(_show_pending)
	add_child(_timer)
	set_process(false)


func _set_tip(control: Control, message: String) -> void:
	control.set_meta(&"hover_tip", message)
	control.tooltip_text = ""
	if not control.has_meta(&"hover_tip_connected"):
		control.set_meta(&"hover_tip_connected", true)
		control.mouse_entered.connect(_on_entered.bind(control))
		control.mouse_exited.connect(_on_exited.bind(control))
		control.tree_exiting.connect(_on_exited.bind(control))
	if _hovered == control and _bubble.visible:
		_label.text = message
		_place_bubble()


func _on_entered(control: Control) -> void:
	_hovered = control
	_bubble.hide()
	_timer.start(HOVER_DELAY)


func _on_exited(control: Control) -> void:
	if _hovered != control:
		return
	_hovered = null
	_timer.stop()
	_bubble.hide()
	set_process(false)


func _show_pending() -> void:
	if not is_instance_valid(_hovered) or not _hovered.is_visible_in_tree():
		return
	_label.text = str(_hovered.get_meta(&"hover_tip", ""))
	if _label.text.is_empty():
		return
	_bubble.show()
	_place_bubble()
	set_process(true)


func _process(_delta: float) -> void:
	if not is_instance_valid(_hovered) or not _hovered.is_visible_in_tree():
		_bubble.hide()
		set_process(false)
		return
	_place_bubble()


func _place_bubble() -> void:
	_bubble.size = _bubble.get_combined_minimum_size()
	var viewport_size := get_viewport().get_visible_rect().size
	var control_rect := _hovered.get_global_rect()
	var x := clampf(control_rect.get_center().x - _bubble.size.x * 0.5, EDGE_MARGIN, maxf(EDGE_MARGIN, viewport_size.x - _bubble.size.x - EDGE_MARGIN))
	var y := control_rect.position.y - _bubble.size.y - CONTROL_GAP
	if y < EDGE_MARGIN:
		y = control_rect.end.y + CONTROL_GAP
	y = clampf(y, EDGE_MARGIN, maxf(EDGE_MARGIN, viewport_size.y - _bubble.size.y - EDGE_MARGIN))
	_bubble.position = Vector2(x, y)


func _make_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#fff8e8")
	style.border_color = Color("#8b7255")
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(10)
	style.shadow_color = Color(0.18, 0.12, 0.06, 0.25)
	style.shadow_size = 5
	return style
