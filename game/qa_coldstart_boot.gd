extends Node
# QA: TRUE COLD-START gate bootstrap.
# Deletes the save and writes NOTHING in its place: no injected
# party, no pre-set flags, no starter. The game boots to the real
# title screen exactly as a first-time player's copy does, and the
# driver (qa_coldstart_driver.gd) plays with synthetic input only:
# title -> New Game -> walk to Sage -> hug her from the north (the
# natural approach) -> interact -> starter pick -> Felix orbs ->
# walk north out of Home Valley. It never assigns GS.area, never
# calls start_* functions, never warps.
# Run: godot --headless --path . res://game/qa_coldstart.tscn
# Log: res://qa/coldstart_log.txt

func _ready() -> void:
	# Real speed on purpose: the facing overshoot this gate catches
	# is step-phase dependent, and a sped-up clock changes the step
	# size and can land the feet in the lucky part of the window.
	Engine.time_scale = 1.0
	GS.delete_save()
	var driver = load("res://game/qa_coldstart_driver.gd").new()
	driver.name = "QaColdstartDriver"
	get_tree().root.add_child.call_deferred(driver)
	get_tree().change_scene_to_file.call_deferred("res://game/title.tscn")
