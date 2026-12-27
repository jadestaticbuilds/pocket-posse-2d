extends Node
# QA (map feature, Dec 27, 2026): input-only gate bootstrap.
# Writes a prepared save (the sanctioned injection, same as Gate A:
# a starter already picked, standing at the Home Valley spawn), then
# boots the REAL title screen. The driver (qa_map_input_driver.gd)
# plays with synthetic input only: Continue -> pause menu -> MAP,
# and the M key, asserting the map opens, names the current area,
# and leaves game state untouched.
# Run: xvfb-run godot --path . res://game/qa_map_input.tscn
# Log: res://qa/map_input_log.txt

func _ready() -> void:
	Engine.time_scale = 1.0
	GS.delete_save()
	GS.party.clear(); GS.box.clear(); GS.badges.clear(); GS.flags.clear()
	GS.party.append(GS.new_member("embercalf", 5))
	GS.starter_choice = "embercalf"
	GS.orbs = 5
	GS.money = 0
	GS.area = "home_valley"
	GS.player_pos = Vector2(984, 1968)
	GS.player_facing = "down"
	GS.time_min = 600
	GS.day = 0
	GS.save_game()
	var driver = load("res://game/qa_map_input_driver.gd").new()
	driver.name = "QaMapInputDriver"
	get_tree().root.add_child.call_deferred(driver)
	get_tree().change_scene_to_file.call_deferred("res://game/title.tscn")
