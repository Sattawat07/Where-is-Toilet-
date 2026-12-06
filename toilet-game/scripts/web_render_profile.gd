extends RefCounted

const GRASS_TINT := Color(0.86, 0.76, 0.84)
const SAND_TINT := Color(0.85, 0.82, 0.78)


# The Web export uses the Compatibility renderer, which lights this map more
# strongly than Forward+ on desktop. Keep the desktop scene values intact.
static func apply(map_root: Node3D, environment_node: WorldEnvironment = null, preview := false) -> void:
	if not OS.has_feature("web"):
		return
	batch_ground(map_root.get_node_or_null("GROUND") as Node3D)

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


# Keep tile nodes for game logic, but render repeated flat meshes in batches.
static func batch_ground(ground: Node3D) -> void:
	if not OS.has_feature("web") or ground == null:
		return
	var groups: Dictionary = {}
	for tile in ground.get_children():
		for part in tile.get_children():
			if not (part is MeshInstance3D):
				continue
			var mesh_part := part as MeshInstance3D
			if not mesh_part.name.begins_with("Ground_") or mesh_part.mesh == null or mesh_part.material_override != null:
				continue
			var mesh_id := mesh_part.mesh.get_instance_id()
			if not groups.has(mesh_id):
				groups[mesh_id] = []
			groups[mesh_id].append(mesh_part)

	var ground_inverse := ground.global_transform.affine_inverse()
	for grouped in groups.values():
		var parts: Array = grouped
		if parts.size() < 2:
			continue
		var batched := MultiMesh.new()
		batched.transform_format = MultiMesh.TRANSFORM_3D
		batched.mesh = (parts[0] as MeshInstance3D).mesh
		batched.instance_count = parts.size()
		for index in range(parts.size()):
			var mesh_part := parts[index] as MeshInstance3D
			batched.set_instance_transform(index, ground_inverse * mesh_part.global_transform)
			mesh_part.visible = false
		var visual := MultiMeshInstance3D.new()
		visual.name = "BatchedGround"
		visual.multimesh = batched
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sample := parts[0] as MeshInstance3D
		var source_material := sample.get_active_material(0) as StandardMaterial3D
		if source_material != null:
			var web_material := source_material.duplicate() as StandardMaterial3D
			tint_ground_material(web_material, sample.name)
			visual.material_override = web_material
		ground.add_child(visual)


static func tint_ground_material(material: StandardMaterial3D, part_name: String) -> void:
	if not OS.has_feature("web"):
		return
	if part_name.begins_with("Ground_Grass"):
		material.albedo_color *= GRASS_TINT
	elif part_name.begins_with("Ground_Sand"):
		material.albedo_color *= SAND_TINT
