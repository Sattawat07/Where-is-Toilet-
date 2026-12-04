class_name TileEffectFactory
extends RefCounted


static func create_effect(code: String, obstacle_name := "Obstacle") -> TileEffect:
	match code:
		"#":
			return ObstacleTileEffect.new(obstacle_name)
		"~":
			return WaterTileEffect.new()
		"S":
			return WalkableTileEffect.new("Start")
		"T":
			return GoalTileEffect.new()
		"W":
			return WetFloorTrapEffect.new()
		"N":
			return TalkativeNpcTrapEffect.new()
		_:
			return WalkableTileEffect.new("Walkable")
