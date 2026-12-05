extends SceneTree

const HOVER_TIPS := preload("res://scripts/ui/hover_tips.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var map := (load("res://map.tscn") as PackedScene).instantiate()
	root.add_child(map)
	await create_timer(0.2).timeout
	var speed := map.find_child("SpeedButton", true, false) as Button
	var compass := map.get_node("HUD/CompassWidget") as Control
	var tips := root.get_node_or_null("HoverTips")
	if speed == null or tips == null or not speed.tooltip_text.is_empty():
		_fail("Game controls should use the shared hover tip instead of a native tooltip.")
		return
	var bubble := tips.get("_bubble") as PanelContainer
	speed.mouse_entered.emit()
	await create_timer(0.4).timeout
	if not bubble.visible or bubble.get_global_rect().end.y > speed.get_global_rect().position.y:
		_fail("The bottom control tip should appear above its button.")
		return
	if not root.get_visible_rect().encloses(bubble.get_global_rect()):
		_fail("The bottom control tip should stay inside the viewport.")
		return
	HOVER_TIPS.set_tip(speed, "Updated speed hint")
	if (tips.get("_label") as Label).text != "Updated speed hint":
		_fail("A visible tip should update when the button hint changes.")
		return
	speed.mouse_exited.emit()
	if bubble.visible:
		_fail("The bottom control tip should hide on mouse exit.")
		return
	compass.mouse_entered.emit()
	await create_timer(0.4).timeout
	if not bubble.visible or bubble.get_global_rect().position.y < compass.get_global_rect().end.y:
		_fail("The top control tip should appear below the compass.")
		return
	compass.mouse_exited.emit()
	map.queue_free()
	await process_frame
	var tutorial := (load("res://tutorial.tscn") as PackedScene).instantiate()
	root.add_child(tutorial)
	await create_timer(0.2).timeout
	var tutorial_ui := tutorial.get_node("HUD/TutorialOverlay") as TutorialOverlayUI
	var lesson_toggle := tutorial_ui.get("_lesson_toggle") as Button
	if not lesson_toggle.tooltip_text.is_empty():
		_fail("Tutorial controls should use the shared hover tip.")
		return
	lesson_toggle.mouse_entered.emit()
	await create_timer(0.4).timeout
	if not bubble.visible or not root.get_visible_rect().encloses(bubble.get_global_rect()):
		_fail("The tutorial tip should stay readable inside the viewport.")
		return
	lesson_toggle.mouse_exited.emit()
	tutorial.queue_free()
	await process_frame
	print("Hover tip regression checks passed.")
	quit(0)


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
