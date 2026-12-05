extends RefCounted


# The Web export uses the Compatibility renderer, which lights this map more
# strongly than Forward+ on desktop. Keep the desktop scene values intact.
static func apply(map_root: Node3D, environment_node: WorldEnvironment = null, preview := false) -> void:
	if not OS.has_feature("web"):
		return

	var sun := map_root.get_node_or_null("SunLight") as DirectionalLight3D
	if sun != null:
		sun.light_energy = 0.58
		sun.light_color = Color(1.0, 0.96, 0.91)
		sun.shadow_blur = 1.25
		sun.directional_shadow_max_distance = 65.0
		if preview:
			sun.shadow_enabled = false

	var world := environment_node
	if world == null:
		world = map_root.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world != null and world.environment != null:
		world.environment = world.environment.duplicate() as Environment
		world.environment.ambient_light_energy = 0.28 if preview else 0.24
		world.environment.ambient_light_color = Color(0.82, 0.86, 0.92)
