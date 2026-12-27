extends "res://game/world.gd"
## QA subclass of the real world: identical movement/collision, but
## travel triggers and wild encounters are neutralised so a walk-test
## measures displacement from the exact spawn point instead of
## teleporting away mid-drive.

func check_triggers(_t: Vector2i, _prev: Vector2i) -> bool:
	return true # claim the tile step; do not travel

func start_encounter(_forced_species: String = "", _table_id: int = 1, _forced_level: int = 0) -> void:
	pass
