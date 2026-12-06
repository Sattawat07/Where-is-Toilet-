class_name TutorialStageBuilder
extends RefCounted

const BORDER_TILES := 7
const BORDER_TINT := Color(0.84, 0.88, 0.78)
const NEIGHBOR_DIRS: Array[Vector2i] = [
	Vector2i(1, 0),
	Vector2i(-1, 0),
	Vector2i(0, 1),
	Vector2i(0, -1),
]
const GRASS_TILE := preload("res://models/Map/Models/Ground/Ground_Grass_A.glb")
const SAND_TILE := preload("res://models/Map/Models/Ground/Ground_Sand.glb")
const WEB_RENDER_PROFILE := preload("res://scripts/web_render_profile.gd")
const TOILET_MODEL := preload("res://models/Bath/toilet.glb")
const CONE_MODEL := preload("res://models/Street Props/Prop_Cone.glb")
const ROCK_MODEL := preload("res://models/Nature/Assets/Rock_2_D_Color1.gltf")
const TREE_MODEL := preload("res://models/Nature/Assets/Tree_2_B_Color1.gltf")

var _ground_root: Node3D
var _level_map: LevelMap


func _init(ground_root: Node3D, level_map: LevelMap) -> void:
	_ground_root = ground_root
	_level_map = level_map


func rebuild(grid_lines: Array[String]) -> void:
	if _ground_root == null or _level_map == null or _level_map.grid_origin == null:
		return
	for child in _ground_root.get_children():
		child.free()

	var rows: Array[PackedStringArray] = []
	for line in grid_lines:
		rows.append(line.split(","))
	var h := rows.size()
	var w := rows[0].size() if h > 0 else 0
	var origin := _level_map.grid_origin.position
	var tsize := _level_map.tile_size

	for r in range(h):
		for c in range(w):
			var code := rows[r][c]
			var is_wall := (code == "#")
			var tile_scene := GRASS_TILE if is_wall else SAND_TILE
			var tile_node := tile_scene.instantiate() as Node3D
			var prefix := "B" if is_wall else "S"
			tile_node.name = "%s%d,%d" % [prefix, r + 1, c + 1]
			tile_node.position = Vector3(origin.x + float(c) * tsize, 2.0, origin.z + float(r) * tsize)
			_ground_root.add_child(tile_node)

			if code == "T":
				var toilet := TOILET_MODEL.instantiate() as Node3D
				toilet.name = "TutorialToilet"
				toilet.scale = Vector3(4.0, 4.0, 4.0)
				toilet.rotation.y = deg_to_rad(-39.0)
				tile_node.add_child(toilet)
			elif is_wall:
				var is_adjacent_path := _has_walkable_neighbor(rows, c, r, w, h)
				if is_adjacent_path:
					var prop := _pick_obstacle_prop(c, r)
					tile_node.add_child(prop)

	_add_surrounding_grass(origin, w, h, tsize)
	WEB_RENDER_PROFILE.batch_ground(_ground_root)


static func _has_walkable_neighbor(rows: Array[PackedStringArray], cx: int, cy: int, w: int, h: int) -> bool:
	for delta in NEIGHBOR_DIRS:
		var nx := cx + delta.x
		var ny := cy + delta.y
		if nx >= 0 and nx < w and ny >= 0 and ny < h:
			if rows[ny][nx] != "#":
				return true
	return false


static func _pick_obstacle_prop(cx: int, cy: int) -> Node3D:
	var selector := (cx * 3 + cy * 5) % 3
	if selector == 0:
		var cone := CONE_MODEL.instantiate() as Node3D
		cone.name = "Prop_Cone"
		cone.scale = Vector3(2.3, 2.3, 2.3)
		return cone
	if selector == 1:
		var rock := ROCK_MODEL.instantiate() as Node3D
		rock.name = "Rock_Obstacle"
		rock.scale = Vector3(1.15, 1.15, 1.15)
		rock.rotation.y = float(cx + cy) * 0.9
		return rock
	var tree := TREE_MODEL.instantiate() as Node3D
	tree.name = "Tree_Obstacle"
	tree.scale = Vector3(0.85, 0.85, 0.85)
	return tree


func _add_surrounding_grass(origin: Vector3, w: int, h: int, tsize: float) -> void:
	var sample := GRASS_TILE.instantiate()
	var grass_mesh_inst := sample.get_node("Ground_Grass_A") as MeshInstance3D
	var mat := grass_mesh_inst.get_active_material(0).duplicate() as StandardMaterial3D
	mat.albedo_color *= BORDER_TINT
	WEB_RENDER_PROFILE.tint_ground_material(mat, "Ground_Grass_A")

	var total_w := w + BORDER_TILES * 2
	var total_h := h + BORDER_TILES * 2
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = grass_mesh_inst.mesh
	mm.instance_count = total_w * total_h - w * h

	var basis_scaled := Basis.from_scale(Vector3(1.002, 1.0, 1.002))
	var inner_rect := Rect2i(Vector2i.ZERO, Vector2i(w, h))
	var idx := 0
	for r in range(-BORDER_TILES, h + BORDER_TILES):
		for c in range(-BORDER_TILES, w + BORDER_TILES):
			if inner_rect.has_point(Vector2i(c, r)):
				continue
			var pos := Vector3(origin.x + float(c) * tsize, 2.0, origin.z + float(r) * tsize)
			mm.set_instance_transform(idx, Transform3D(basis_scaled, pos) * grass_mesh_inst.transform)
			idx += 1
	sample.free()

	var border_inst := MultiMeshInstance3D.new()
	border_inst.name = "SurroundingGrass"
	border_inst.multimesh = mm
	border_inst.material_override = mat
	border_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ground_root.add_child(border_inst)
