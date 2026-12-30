extends Node
# QA (Dec 27, 2026): spawn displacement measurement bootstrap.
# TRUE cold start (save deleted, nothing written), real title screen,
# the driver presses New Game by input and then holds each movement
# action with Input.action_press — the same path a real key hold
# takes — measuring the player's actual position delta per direction
# from the true New Game spawn. Written for the GameCast-side report
# that a held ArrowDown showed ~0 visual change from spawn: settle it
# with numbers, from the real input path.
# Run: godot --headless --path . res://game/qa_spawnmeasure.tscn
# Log: res://qa/spawn_measure_log.txt

func _ready() -> void:
	Engine.time_scale = 1.0
	GS.delete_save()
	var driver = load("res://game/qa_spawnmeasure_driver.gd").new()
	driver.name = "QaSpawnMeasureDriver"
	get_tree().root.add_child.call_deferred(driver)
	get_tree().change_scene_to_file.call_deferred("res://game/title.tscn")
